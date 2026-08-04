import SwiftUI
import MapKit
import CoreLocation
import UniformTypeIdentifiers
import Observation
import AppCore
import DesignSystem
import Domain
import RouteCore
import WorkoutImportKit
import RouteGuidanceKit
import WorkoutFileImportKit
import CompletionMatchingKit
import PublishedResultKit
import RoomData

public enum FeatureRunBoundary { public static let isBootstrap = false }
public enum LocationAvailability: Equatable, Sendable { case notDetermined, unavailable, denied, available }
public enum TrackingMethod: String, CaseIterable, Identifiable, Sendable { case preferredWorkoutApp, healthKitReadOnlyImport, gpxExport, guideOnly, manualFileImport, manualCompletion; public var id: String { rawValue } }
public enum GuideDemoEvent: String, Equatable, Sendable { case ready, active, offRoute, paused, resumed, ending }
public enum GuideFlowPhase: Equatable, Sendable { case methodSelection, gpxExportReady, importFallback(String), multipleWorkoutSelection, guiding, completionReview, manualCompletionReview, manualCompletionSaved, sanitizedShareConfirmation }
public protocol LocationPermissionPriming: Sendable { func status() async -> LocationAvailability; func requestAfterPrimer() async -> LocationAvailability }
public struct UnavailableLocationPermissionPrimer: LocationPermissionPriming {
    public init() {}
    public func status() async -> LocationAvailability { .unavailable }
    public func requestAfterPrimer() async -> LocationAvailability { .unavailable }
}

public typealias ApprovedPublicationHandler = @Sendable (ApprovedPublishedShapeResult) async throws -> Void

public struct ManualCompletionRecord: Codable, Equatable, Sendable { public let routeID: UUID; public let recordedAt: Date; public let hasRouteProof: Bool }
public actor LocalManualCompletionStore {
    private let fileURL: URL
    public init(fileURL: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("ShapeRoom/manual-completions.json")) { self.fileURL = fileURL }
    public func save(routeID: UUID, at date: Date = Date()) throws {
        var records = (try? JSONDecoder().decode([ManualCompletionRecord].self, from: Data(contentsOf: fileURL))) ?? []
        records.append(ManualCompletionRecord(routeID: routeID, recordedAt: date, hasRouteProof: false))
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(records).write(to: fileURL, options: .atomic)
    }
}

@MainActor
public final class CoreLocationPermissionPrimer: NSObject, LocationPermissionPriming, @preconcurrency CLLocationManagerDelegate, @unchecked Sendable {
    private let manager: CLLocationManager
    private var continuation: CheckedContinuation<LocationAvailability, Never>?
    public init(manager: CLLocationManager = CLLocationManager()) {
        self.manager = manager
        super.init()
        self.manager.delegate = self
    }
    public func status() async -> LocationAvailability { availability(manager.authorizationStatus) }
    public func requestAfterPrimer() async -> LocationAvailability {
        let current = availability(manager.authorizationStatus)
        guard current == .notDetermined else { return current }
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestWhenInUseAuthorization()
        }
    }
    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus != .notDetermined, let continuation else { return }
        self.continuation = nil
        continuation.resume(returning: availability(manager.authorizationStatus))
    }
    private func availability(_ status: CLAuthorizationStatus) -> LocationAvailability {
        switch status {
        case .authorizedAlways, .authorizedWhenInUse: .available
        case .denied, .restricted: .denied
        case .notDetermined: .notDetermined
        @unknown default: .unavailable
        }
    }
}

@MainActor @Observable
public final class RunViewModel {
    public private(set) var liveAvailability: LocationAvailability = .notDetermined
    public private(set) var demoEvent: GuideDemoEvent = .ready
    public private(set) var isDemoRunning = false
    public var selectedMethod: TrackingMethod = .guideOnly
    public private(set) var guidePhase: GuideFlowPhase = .methodSelection
    public var sanitizedShareConfirmed = false
    public private(set) var submissionMessage: String?
    public var selectedImportedWorkout = 0
    public private(set) var candidateWorkouts: [ImportedWorkoutSummary] = []
    public private(set) var plannedGPXData = Data()
    public private(set) var shareRooms: [PrivateRoom] = []
    public var selectedShareRoom = 0
    private let permissions: any LocationPermissionPriming
    private let importer: any WorkoutImporting
    private let guidance: any RouteGuiding
    private let fileImporter: any WorkoutFileImporting
    private let routeID: UUID
    private let matcher: any PlannedRouteMatching
    private let roomRepository: any RoomRepository
    private let publicationHandler: ApprovedPublicationHandler?
    private let manualCompletionStore: LocalManualCompletionStore
    private let memberSession: any RoomMemberSessionProviding
    private let candidate: RouteCandidate
    private let normalizedArtwork: NormalizedPath
    private var completionLocalPath: LocalRoutePath
    public var plannedPath: LocalRoutePath { candidate.localPath }
    public init(permissions: (any LocationPermissionPriming)? = nil, importer: any WorkoutImporting = HealthKitReadOnlyWorkoutImporter(), guidance: (any RouteGuiding)? = nil, fileImporter: any WorkoutFileImporting = LocalWorkoutFileImporter(), roomRepository: (any RoomRepository)? = nil, plannedCandidate: RouteCandidate? = nil, routeID: UUID = UUID(), publicationHandler: ApprovedPublicationHandler? = nil, manualCompletionStore: LocalManualCompletionStore = LocalManualCompletionStore(), memberSession: (any RoomMemberSessionProviding)? = nil, currentMemberID: RoomMemberID? = nil) {
        self.permissions = permissions ?? CoreLocationPermissionPrimer()
        self.importer = importer
        self.fileImporter = fileImporter
        self.matcher = try! DefaultPlannedRouteMatcher()
        let fallbackPoints = [try! GeographicPoint(latitude: 37.5665, longitude: 126.9780), try! GeographicPoint(latitude: 37.5667, longitude: 126.9783)]
        let fallbackPath = try! LocalRoutePath(points: fallbackPoints)
        let fallbackNormalized = try! NormalizedPath(strokes: [try! NormalizedStroke(points: [try! NormalizedPoint(x: 0.2, y: 0.7), try! NormalizedPoint(x: 0.5, y: 0.25), try! NormalizedPoint(x: 0.8, y: 0.7)])])
        let resolvedCandidate = plannedCandidate ?? (try! RouteCandidate(id: RouteID(rawValue: routeID), normalizedPath: fallbackNormalized, localPath: fallbackPath, estimatedDistanceMeters: 1_020, score: 92))
        self.routeID = resolvedCandidate.id.rawValue
        self.guidance = guidance ?? CoreLocationGuideOnly(plannedRoute: resolvedCandidate.localPath)
        self.normalizedArtwork = resolvedCandidate.normalizedPath
        self.candidate = resolvedCandidate
        self.completionLocalPath = resolvedCandidate.localPath
        let roomURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("ShapeRoom/rooms.json")
        self.roomRepository = roomRepository ?? RoomRepositoryFactory.local(fileURL: roomURL)
        self.publicationHandler = publicationHandler
        self.manualCompletionStore = manualCompletionStore
        if let memberSession { self.memberSession = memberSession }
        else if let currentMemberID { self.memberSession = StaticRoomMemberSession(identity: try? RoomMemberSessionIdentity(memberID: currentMemberID, profileID: currentMemberID.rawValue.uuidString, initials: "ME")) }
        else { self.memberSession = SignedOutRoomMemberSession() }
    }
    public func checkLiveAvailability() async { liveAvailability = await permissions.status() }
    public func requestLiveAfterPrimer() async { liveAvailability = await permissions.requestAfterPrimer() }
    public func startDemo() { isDemoRunning = true; demoEvent = .active }
    public func pauseOrResume() { demoEvent = demoEvent == .paused ? .resumed : .paused }
    public func showOffRoute() { demoEvent = .offRoute }
    public func endDemo() { demoEvent = .ending; isDemoRunning = false }
    public func continueAfterMethodSelection() async {
        switch selectedMethod {
        case .guideOnly:
            let state = await guidance.beginGuideOnly(); if state == .guiding { startDemo(); guidePhase = .guiding } else { guidePhase = .importFallback(SRStrings.localized("Location is unavailable. You can import a completed workout instead.", "위치를 사용할 수 없습니다. 대신 완료한 운동을 가져올 수 있습니다.")) }
        case .preferredWorkoutApp, .healthKitReadOnlyImport:
            let source: WorkoutImportSource = selectedMethod == .preferredWorkoutApp ? .preferredWorkoutApp : .healthKitReadOnly
            switch await importer.importWorkout(forRouteID: routeID, source: source) {
            case .success(let summary):
                if evaluateImportedPath(summary.localPath) { await (importer as? any WorkoutImportCommitting)?.markImported(summary.id) }
            case .failure(.multipleWorkouts):
                candidateWorkouts = await (importer as? any WorkoutCandidateDiscovering)?.candidateWorkouts(forRouteID: routeID, source: source) ?? []
                guidePhase = candidateWorkouts.isEmpty ? .importFallback(SRStrings.localized("Multiple workouts match, but their route previews are unavailable. Try again or use a file.", "여러 운동이 일치하지만 경로 미리보기를 사용할 수 없습니다. 다시 시도하거나 파일을 사용하세요.")) : .multipleWorkoutSelection
            case .failure(let issue): guidePhase = .importFallback(message(for: issue))
            }
        case .gpxExport:
            plannedGPXData = LocalPlannedRouteGPXExporter().export(candidate.localPath)
            guidePhase = .gpxExportReady
        case .manualFileImport:
            switch fileImporter.validate(.init(fileName: "", kind: .unsupported)) { case .accepted: guidePhase = .completionReview; case .rejected: guidePhase = .importFallback(SRStrings.localized("Choose a GPX, FIT, or TCX file. Corrupt files are rejected before import.", "GPX, FIT 또는 TCX 파일을 선택하세요. 손상된 파일은 가져오기 전에 거부됩니다.")) }
        case .manualCompletion:
            guidePhase = .manualCompletionReview
        }
    }
    public func finishGuidance() async {
        if let trace = await guidance.temporaryLocalPath() { evaluateImportedPath(trace) }
        else { guidePhase = .importFallback(SRStrings.localized("No local Guide Only trace is available. Import a completed workout or file instead.", "로컬 Guide Only 궤적이 없습니다. 대신 완료한 운동이나 파일을 가져오세요.")) }
        await guidance.discardTemporaryTrace()
        endDemo()
    }
    public func chooseImportedWorkout() async {
        guard candidateWorkouts.indices.contains(selectedImportedWorkout) else { return }
        let workout = candidateWorkouts[selectedImportedWorkout]
        if evaluateImportedPath(workout.localPath) { await (importer as? any WorkoutImportCommitting)?.markImported(workout.id) }
    }
    public func importDocument(data: Data, filename: String, kind: WorkoutFileKind) {
        switch fileImporter.validate(.init(fileName: filename, kind: kind, data: data)) {
        case .accepted(let parsed):
            guard let path = parsed.localPath else { guidePhase = .importFallback(SRStrings.localized("The selected file has no usable route.", "선택한 파일에 사용할 수 있는 경로가 없습니다.")); return }
            evaluateImportedPath(path)
        case .rejected(let failure): guidePhase = .importFallback(SRStrings.localized("Import rejected: \(failure)", "가져오기 거부: \(failure)"))
        }
    }
    public func loadShareRooms() async { shareRooms = (try? await roomRepository.rooms()) ?? []; if !shareRooms.indices.contains(selectedShareRoom) { selectedShareRoom = 0 } }
    public func saveManualCompletion() async {
        do { try await manualCompletionStore.save(routeID: routeID); submissionMessage = SRStrings.localized("Saved locally without route proof. It was not shared to a room.", "경로 증명 없이 로컬에 저장했습니다. 룸에는 공유하지 않았습니다."); guidePhase = .manualCompletionSaved }
        catch { submissionMessage = SRStrings.localized("Manual completion could not be saved.", "수동 완료를 저장할 수 없습니다.") }
    }
    public func beginShareConfirmation() async {
        guard sanitizedShareConfirmed else { return }
        do {
            guard let currentIdentity = await memberSession.currentIdentity() else { throw RoomDataError.authenticationRequired }
            let currentMemberID = currentIdentity.memberID
            if shareRooms.isEmpty { await loadShareRooms() }
            guard shareRooms.indices.contains(selectedShareRoom) else { throw RoomDataError.invalidRoom }
            let room = shareRooms[selectedShareRoom]
            let submissionRoom: PrivateRoom
            if try await roomRepository.challenge(roomID: room.id) == nil {
                guard room.hostID == currentMemberID else { throw RoomDataError.invalidMember }
                let capsule = try RouteCapsule(
                    shapeID: ShapeID(),
                    routeID: candidate.id,
                    normalizedPath: normalizedArtwork,
                    estimatedDistanceMeters: candidate.estimatedDistanceMeters
                )
                let now = Date()
                let firstMission = try RoomChallenge(
                    id: ChallengeID(),
                    roomID: room.id,
                    capsule: capsule,
                    state: .active,
                    revealState: .eligible,
                    guestRoutePass: .notNeeded,
                    startsAt: now,
                    endsAt: now.addingTimeInterval(7 * 24 * 60 * 60)
                )
                submissionRoom = try await roomRepository.saveChallenge(firstMission, expected: room.revision)
            } else {
                submissionRoom = room
            }
            // Conservative launch policy shares the planned normalized artwork and a coarse
            // completion band, never a geometry transform of the imported workout trace.
            let approved = try PublishedResultPolicy().approve(roomID: room.id, normalizedArtwork: normalizedArtwork, completionBand: .completed, revealState: .eligible, message: nil, userExplicitlyApproved: true)
            guard let canonicalResultID = UUID(uuidString: approved.result.id.opaqueValue) else { throw RoomDataError.invalidCompletion }
            let completion = try NormalizedCompletion(id: CompletionID(rawValue: canonicalResultID), roomID: room.id, normalizedPath: approved.result.normalizedArtwork, completedAt: Date(), message: nil)
            let syncResult = try await roomRepository.submit(completion, expected: submissionRoom.revision)
            switch syncResult {
            case .conflict:
                submissionMessage = SRStrings.localized("The room changed before this result was submitted. Review the room and try again.", "결과를 제출하기 전에 룸이 변경되었습니다. 룸을 검토하고 다시 시도하세요.")
                guidePhase = .completionReview
                return
            case .pending:
                submissionMessage = SRStrings.localized("Approved normalized result is queued locally and will submit when the private room is available.", "승인한 정규화 결과가 로컬에 대기 중이며 비공개 룸을 사용할 수 있을 때 제출됩니다.")
                guidePhase = .sanitizedShareConfirmation
                return
            case .confirmed:
                break
            }
            if let publicationHandler {
                do {
                    try await publicationHandler(approved)
                    submissionMessage = SRStrings.localized("Approved normalized result saved locally and published to the accepted private room share.", "승인한 정규화 결과를 로컬에 저장하고 수락한 비공개 룸에 게시했습니다.")
                } catch {
                    submissionMessage = SRStrings.localized("Saved locally. If the room share is accepted but offline, publication is queued; otherwise accept that room’s iCloud share and confirm again.", "로컬에 저장했습니다. 룸 공유를 수락했지만 오프라인이면 게시가 대기열에 저장됩니다. 아직 수락하지 않았다면 해당 iCloud 공유를 수락하고 다시 확인하세요.")
                }
            } else {
                submissionMessage = SRStrings.localized("Approved normalized result saved to the private room on this device.", "승인한 정규화 결과를 이 기기의 비공개 룸에 저장했습니다.")
            }
            guidePhase = .sanitizedShareConfirmation
        } catch { submissionMessage = SRStrings.localized("Could not submit this result. You can retry.", "결과를 제출할 수 없습니다. 다시 시도할 수 있습니다.") }
    }
    public func pauseGuidance() { guidance.pause(); pauseOrResume() }
    public func resumeGuidance() { guidance.resume(); pauseOrResume() }
    @discardableResult private func evaluateImportedPath(_ path: LocalRoutePath) -> Bool { do { guard let match = try matcher.match(actualPath: path, against: [candidate]), match.confidence.band != .notMatched else { guidePhase = .importFallback(SRStrings.localized("The imported route does not match this planned course.", "가져온 경로가 계획 코스와 일치하지 않습니다.")); return false }; completionLocalPath = path; guidePhase = .completionReview; return true } catch { guidePhase = .importFallback(SRStrings.localized("Imported route could not be safely matched.", "가져온 경로를 안전하게 매칭할 수 없습니다.")); return false } }
    private func message(for issue: WorkoutImportIssue) -> String { switch issue { case .missingRoute: SRStrings.localized("The selected workout has no usable route.", "선택한 운동에 사용할 수 있는 경로가 없습니다."); case .permissionDenied: SRStrings.localized("Read-only Health access was not granted.", "읽기 전용 건강 접근이 허용되지 않았습니다."); case .multipleWorkouts: SRStrings.localized("More than one workout matches. Choose one before importing.", "여러 운동이 일치합니다. 가져오기 전에 하나를 선택하세요."); case .duplicate: SRStrings.localized("That workout was already imported.", "이미 가져온 운동입니다."); case .unsupportedFile: SRStrings.localized("This file format is unsupported.", "지원하지 않는 파일 형식입니다."); case .corruptFile: SRStrings.localized("This file is corrupt.", "파일이 손상되었습니다."); case .unavailable: SRStrings.localized("Import is unavailable right now.", "지금은 가져오기를 사용할 수 없습니다.") } }
}

public struct RunHomeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var primerModel: RunViewModel?
    private let plannedCandidate: RouteCandidate?
    private let usesDemoAdapters: Bool
    private let roomRepository: (any RoomRepository)?
    private let publicationHandler: ApprovedPublicationHandler?
    private let memberSession: (any RoomMemberSessionProviding)?
    public init(plannedCandidate: RouteCandidate? = nil, usesDemoAdapters: Bool = false, roomRepository: (any RoomRepository)? = nil, publicationHandler: ApprovedPublicationHandler? = nil, memberSession: (any RoomMemberSessionProviding)? = nil) {
        self.plannedCandidate = plannedCandidate
        self.usesDemoAdapters = usesDemoAdapters
        self.roomRepository = roomRepository
        self.publicationHandler = publicationHandler
        self.memberSession = memberSession
    }
    public var body: some View {
        Group {
            if let plannedCandidate {
                DemoRunView(plannedCandidate: plannedCandidate, roomRepository: roomRepository, usesDemoAdapters: usesDemoAdapters, publicationHandler: publicationHandler, memberSession: memberSession) {}
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                            Text("RUN / 02").font(SRTokens.font(.badge)).foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                            Text(SRStrings.localized("Guide or import", "가이드 또는 가져오기")).font(SRTokens.font(.display)).accessibilityIdentifier("tab.run")
                            Text(SRStrings.localized("Create or open a route first. Then bring the completion back from the workout app you already use.", "먼저 코스를 만들거나 여세요. 그다음 이미 쓰는 운동 앱에서 완료 기록을 가져오세요."))
                                .font(SRTokens.font(.body))
                                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                        }
                        SRCard(variant: .standard, isTappable: false, accessibilityLabel: SRStrings.localized("No route selected", "선택된 코스 없음")) {
                            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                                Image(systemName: "figure.run.circle")
                                    .font(.system(size: 56, weight: .light))
                                    .foregroundStyle(SRTokens.color(.inkRouteSecondary, scheme: colorScheme))
                                Text(SRStrings.localized("No course in the run dock", "달리기 도크에 코스가 없습니다")).font(SRTokens.font(.title2))
                                Text(SRStrings.localized("Choose a generated or room route in Create. ShapeRoom guides and verifies; it does not replace your workout recorder.", "만들기에서 생성한 코스나 룸 코스를 고르세요. ShapeRoom은 안내와 검증을 하며 운동 기록 앱을 대체하지 않습니다."))
                                    .font(SRTokens.font(.caption))
                                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                            }
                        }
                        SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Guide Only permission primer") {
                            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                                SRPrivacyLabel(kind: .permissionPrimer, title: "Guide Only", message: SRStrings.text("create.local"), accessibilityHint: "Location is requested only after your choice")
                                SRButton(title: SRStrings.localized("Check Guide Only access", "Guide Only 접근 확인"), systemImage: "location.circle", style: .secondary, accessibilityHint: "Request location only after this primer") { Task { await requestLiveAfterPrimer() } }
                                    .accessibilityIdentifier("run.guide-primer")
                                Text(liveMessage).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                            }
                        }
                    }
                    .padding(SRTokens.spacing(.four))
                    .padding(.bottom, SRTokens.spacing(.eight))
                }
                .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme))
                .task { await checkLiveAvailability() }
            }
        }
    }
    private var liveMessage: String { switch primerModel?.liveAvailability ?? .notDetermined { case .available: SRStrings.localized("Location is ready after your explicit choice.", "명시적으로 선택해 위치를 사용할 준비가 되었습니다."); case .notDetermined: SRStrings.localized("Location was not requested.", "위치 권한을 요청하지 않았습니다."); case .denied: SRStrings.localized("Location is denied; import and manual completion remain available.", "위치가 거부되었습니다. 가져오기와 수동 완료는 계속 사용할 수 있습니다."); case .unavailable: SRStrings.localized("Location is unavailable; import and manual completion remain available.", "위치를 사용할 수 없습니다. 가져오기와 수동 완료는 계속 사용할 수 있습니다.") } }
    @MainActor private func checkLiveAvailability() async { await resolvedPrimerModel().checkLiveAvailability() }
    @MainActor private func requestLiveAfterPrimer() async { await resolvedPrimerModel().requestLiveAfterPrimer() }
    @MainActor private func resolvedPrimerModel() -> RunViewModel {
        if let primerModel { return primerModel }
        let model: RunViewModel
        if ProcessInfo.processInfo.arguments.contains("-SRDemoFixture") {
            model = RunViewModel(permissions: UnavailableLocationPermissionPrimer(), importer: DemoWorkoutImporter(), guidance: DemoRouteGuidance(), roomRepository: roomRepository, memberSession: memberSession)
        } else {
            model = RunViewModel(roomRepository: roomRepository, memberSession: memberSession)
        }
        primerModel = model
        return model
    }
}

@MainActor private final class RunViewModelStore: ObservableObject {
    let model: RunViewModel
    init(model: RunViewModel) { self.model = model }
}

public struct DemoRunView: View {
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var modelStore: RunViewModelStore
    @State private var showingDocumentImporter = false
    @State private var showingGPXExporter = false
    private let usesDemoAdapters: Bool
    private let onFinish: () -> Void
    public init(plannedCandidate: RouteCandidate? = nil, roomRepository: (any RoomRepository)? = nil, usesDemoAdapters: Bool = true, publicationHandler: ApprovedPublicationHandler? = nil, memberSession: (any RoomMemberSessionProviding)? = nil, onFinish: @escaping () -> Void) {
        if usesDemoAdapters {
            _modelStore = StateObject(wrappedValue: RunViewModelStore(model: RunViewModel(permissions: UnavailableLocationPermissionPrimer(), importer: DemoWorkoutImporter(), guidance: DemoRouteGuidance(plannedRoute: plannedCandidate?.localPath), roomRepository: roomRepository, plannedCandidate: plannedCandidate, publicationHandler: publicationHandler, memberSession: memberSession)))
        } else {
            _modelStore = StateObject(wrappedValue: RunViewModelStore(model: RunViewModel(roomRepository: roomRepository, plannedCandidate: plannedCandidate, publicationHandler: publicationHandler, memberSession: memberSession)))
        }
        self.usesDemoAdapters = usesDemoAdapters
        self.onFinish = onFinish
    }
    private var model: RunViewModel { modelStore.model }
    public var body: some View { ZStack {
        SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
        ScrollView {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                HStack {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                        Text("RUN / 02").font(SRTokens.font(.badge)).foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                        Text(SRStrings.localized("Route follow-up", "코스 따라가기")).font(SRTokens.font(.display)).accessibilityIdentifier("tab.run")
                    }
                    Spacer()
                    if usesDemoAdapters { SRBadge(kind: .demo, title: SRStrings.text("demo.badge"), accessibilityLabel: "Demo").accessibilityIdentifier("demo.badge") }
                    else { SRBadge(kind: .privacy, title: "LOCAL FIRST", accessibilityLabel: "Road course local first") }
                }
                flowContent
            }
            .padding(SRTokens.spacing(.four))
            .padding(.bottom, SRTokens.spacing(.eight))
        }
    }.fileImporter(isPresented: $showingDocumentImporter, allowedContentTypes: [.xml, .data]) { result in
        guard case .success(let url) = result else { return }
        let granted = url.startAccessingSecurityScopedResource(); defer { if granted { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        let ext = url.pathExtension.lowercased(); let kind: WorkoutFileKind = ext == "gpx" ? .gpx : (ext == "tcx" ? .tcx : (ext == "fit" ? .fit : .unsupported))
        model.importDocument(data: data, filename: url.lastPathComponent, kind: kind)
    }.fileExporter(isPresented: $showingGPXExporter, document: GPXRouteDocument(data: model.plannedGPXData), contentType: .xml, defaultFilename: "ShapeRoom-route.gpx") { _ in } }
    @ViewBuilder private var flowContent: some View {
        @Bindable var model = model
        switch model.guidePhase {
    case .methodSelection:
        Text(SRStrings.localized("Choose where the completion comes from. ShapeRoom never starts a workout session.", "완료 기록을 어디에서 가져올지 고르세요. ShapeRoom은 운동 세션을 시작하지 않습니다."))
            .font(SRTokens.font(.body))
            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            .accessibilityIdentifier("run.tracking-method")
        VStack(spacing: SRTokens.spacing(.two)) {
            ForEach(TrackingMethod.allCases) { method in
                RunSelectionCard(title: label(method), detail: methodDetail(method), systemImage: methodIcon(method), isSelected: model.selectedMethod == method) { model.selectedMethod = method }
                    .accessibilityIdentifier("run.method.\(method.rawValue)")
            }
        }
        SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Original GPS stays local") {
            Text(SRStrings.localized("Guide Only keeps a deletable temporary trace for cues. Health and file imports are read-only. Original routes are not published.", "Guide Only는 안내를 위해 삭제 가능한 임시 궤적만 유지합니다. 건강 및 파일 가져오기는 읽기 전용이며 원본 경로는 게시하지 않습니다."))
                .font(SRTokens.font(.caption))
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
        }
        SRButton(title: SRStrings.localized("Continue with this method", "이 방식으로 계속"), systemImage: "arrow.right", style: .primary, size: .large, accessibilityHint: "Continue with the selected completion method") { if model.selectedMethod == .manualFileImport { showingDocumentImporter = true } else { Task { await model.continueAfterMethodSelection() } } }
            .accessibilityIdentifier("run.method.continue")
    case .gpxExportReady:
        RunStateCard(icon: "square.and.arrow.up", title: SRStrings.localized("Take this course to your workout app", "이 코스를 운동 앱으로 가져가기"), message: SRStrings.localized("Export the planned GPX, finish it in your preferred recorder, then bring the completed route back.", "계획 GPX를 내보내 선호 운동 앱에서 완료한 뒤 완료 경로를 다시 가져오세요."))
        SRButton(title: SRStrings.localized("Export planned GPX", "계획 코스 GPX 내보내기"), systemImage: "square.and.arrow.up", style: .primary, accessibilityHint: "Export the planned route GPX") { showingGPXExporter = true }.accessibilityIdentifier("run.gpx.export")
        SRButton(title: SRStrings.localized("Import completed route", "완료 경로 가져오기"), systemImage: "square.and.arrow.down", style: .secondary, accessibilityHint: "Import a completed route file") { showingDocumentImporter = true }.accessibilityIdentifier("run.gpx.import")
    case .importFallback(let message):
        RunStateCard(icon: "arrow.trianglehead.branch", title: SRStrings.localized("Choose a fallback", "대체 방식을 선택하세요"), message: message)
        SRButton(title: SRStrings.localized("Use Guide Only", "Guide Only 사용"), systemImage: "location.north.line.fill", style: .primary, accessibilityHint: "Use local Guide Only instead") { model.selectedMethod = .guideOnly; Task { await model.continueAfterMethodSelection() } }
    case .multipleWorkoutSelection:
        RunStateCard(icon: "figure.run", title: SRStrings.localized("Which workout was this?", "어떤 운동이었나요?"), message: SRStrings.localized("More than one completed workout matches this time window.", "이 시간대에 여러 완료 운동이 일치합니다."))
        ForEach(model.candidateWorkouts.indices, id: \.self) { index in
            let workout = model.candidateWorkouts[index]
            RunSelectionCard(title: SRStrings.localized("\(Int(workout.distanceMeters)) m", "\(Int(workout.distanceMeters))m"), detail: SRStrings.localized("\(workout.durationSeconds / 60) min · read-only import", "\(workout.durationSeconds / 60)분 · 읽기 전용 가져오기"), systemImage: "figure.run", isSelected: model.selectedImportedWorkout == index) { model.selectedImportedWorkout = index }
        }
        SRButton(title: SRStrings.localized("Use selected workout", "선택한 운동 사용"), systemImage: "checkmark", style: .primary, accessibilityHint: "Import the selected workout") { Task { await model.chooseImportedWorkout() } }.accessibilityIdentifier("run.import.select")
    case .guiding:
        GuideOnlyMap(path: model.plannedPath).accessibilityIdentifier("run.guide.map")
        HStack { VStack(alignment: .leading) { Text(eventLabel).font(SRTokens.font(.title2)).accessibilityIdentifier("demo.event"); Text(SRStrings.text("demo.noRecording")).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }; Spacer(); Circle().fill(model.demoEvent == .offRoute ? SRTokens.color(.semanticCritical, scheme: colorScheme) : SRTokens.color(.inkRouteSecondary, scheme: colorScheme)).frame(width: 16, height: 16) }
        HStack { SRButton(title: model.demoEvent == .paused ? SRStrings.text("run.resume") : SRStrings.text("run.pause"), systemImage: model.demoEvent == .paused ? "play.fill" : "pause.fill", style: .secondary, accessibilityHint: "Pause or resume local guidance") { model.demoEvent == .paused ? model.resumeGuidance() : model.pauseGuidance() }.accessibilityIdentifier("demo.pause"); SRButton(title: SRStrings.text("run.offRoute"), systemImage: "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90", style: .tertiary, accessibilityHint: "Show the off route state") { model.showOffRoute() }.accessibilityIdentifier("demo.offroute") }
        SRButton(title: SRStrings.localized("Review completion", "완료 검토"), systemImage: "checkmark.circle", style: .primary, size: .large, accessibilityHint: "Finish guidance and review normalized completion") { Task { await model.finishGuidance() } }.accessibilityIdentifier("demo.finish")
    case .completionReview:
        RunStateCard(icon: "checkmark.shield.fill", title: SRStrings.localized("Completion review", "완료 검토"), message: SRStrings.localized("Only normalized artwork and a coarse completion band can enter a private room.", "정규화된 모양과 간단한 완료 상태만 비공개 룸에 들어갈 수 있습니다."))
        if !model.shareRooms.isEmpty {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                Text(SRStrings.localized("Private room", "비공개 룸")).font(SRTokens.font(.title3))
                ForEach(model.shareRooms.indices, id: \.self) { index in
                    RunSelectionCard(title: model.shareRooms[index].title, detail: SRStrings.localized("Invitation-only canvas", "초대 전용 캔버스"), systemImage: "person.3.fill", isSelected: model.selectedShareRoom == index) { model.selectedShareRoom = index }
                }
            }
            .accessibilityIdentifier("run.room-picker")
        }
        Button { model.sanitizedShareConfirmed.toggle() } label: {
            HStack(spacing: SRTokens.spacing(.three)) { Image(systemName: model.sanitizedShareConfirmed ? "checkmark.square.fill" : "square").font(.title2); Text(SRStrings.localized("I approve this normalized room share", "정규화된 룸 공유를 승인합니다")).font(SRTokens.font(.bodyEmphasis)); Spacer() }
                .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                .padding(SRTokens.spacing(.four))
                .background(SRTokens.color(model.sanitizedShareConfirmed ? .surfacePrivacy : .surfacePrimary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(SRTokens.color(model.sanitizedShareConfirmed ? .focus : .borderSubtle, scheme: colorScheme), lineWidth: model.sanitizedShareConfirmed ? 3 : 1) }
        }
        .buttonStyle(SRPressScaleButtonStyle())
        .accessibilityIdentifier("run.sanitized-confirmation")
        SRButton(title: SRStrings.localized("Continue to private room", "비공개 룸으로 계속"), systemImage: "person.3.fill", style: .primary, size: .large, isDisabled: !model.sanitizedShareConfirmed, accessibilityHint: "Submit only the approved normalized result") { Task { await model.beginShareConfirmation() } }.accessibilityIdentifier("run.room-submit")
            .task { await model.loadShareRooms() }
    case .manualCompletionReview:
        RunStateCard(icon: "hand.raised.fill", title: SRStrings.localized("Manual completion · no route proof", "수동 완료 · 경로 증명 없음"), message: SRStrings.localized("This stays in local history and cannot create a room result because no route was verified.", "경로를 검증하지 않았으므로 로컬 기록에만 남고 룸 결과를 만들 수 없습니다."))
        SRButton(title: SRStrings.localized("Save local manual completion", "로컬 수동 완료 저장"), systemImage: "internaldrive", style: .secondary, accessibilityHint: "Save an unverified local completion") { Task { await model.saveManualCompletion() } }.accessibilityIdentifier("run.manual.save")
    case .manualCompletionSaved:
        RunStateCard(icon: "internaldrive.fill", title: SRStrings.localized("Saved locally", "로컬에 저장됨"), message: model.submissionMessage ?? SRStrings.localized("Saved locally without route proof.", "경로 증명 없이 로컬에 저장했습니다."))
        SRButton(title: SRStrings.localized("Finish", "마침"), systemImage: "checkmark", style: .primary, accessibilityHint: "Finish this local completion", action: onFinish).accessibilityIdentifier("run.manual.finish")
    case .sanitizedShareConfirmation:
        RunStateCard(icon: "person.3.sequence.fill", title: SRStrings.localized("Added to the room canvas", "룸 캔버스에 추가됨"), message: model.submissionMessage ?? SRStrings.localized("Private-room submission is ready. Blind recap reveal follows the mission’s completion rule.", "비공개 룸 제출이 준비되었습니다. 블라인드 리캡은 미션 완료 규칙에 따라 공개됩니다."))
        SRButton(title: SRStrings.localized("Reveal result", "결과 공개"), systemImage: "sparkles", style: .primary, size: .large, accessibilityHint: "Open the normalized result", action: onFinish).accessibilityIdentifier("run.reveal-result")
        }
    }
    private var eventLabel: String { switch model.demoEvent { case .ready: SRStrings.text("run.ready"); case .active, .resumed: SRStrings.text("run.active"); case .offRoute: SRStrings.text("run.offRoute"); case .paused: SRStrings.text("run.pause"); case .ending: SRStrings.text("demo.finish") } }
    private func label(_ method: TrackingMethod) -> String { switch method { case .preferredWorkoutApp: SRStrings.localized("Preferred workout app", "선호 운동 앱"); case .healthKitReadOnlyImport: SRStrings.localized("Read-only Health import", "읽기 전용 건강 가져오기"); case .gpxExport: SRStrings.localized("GPX export", "GPX 내보내기"); case .guideOnly: "Guide Only"; case .manualFileImport: SRStrings.localized("Manual file import", "파일 수동 가져오기"); case .manualCompletion: SRStrings.localized("Manual completion · no route proof", "수동 완료 · 경로 증명 없음") } }
    private func methodIcon(_ method: TrackingMethod) -> String { switch method { case .preferredWorkoutApp: "applewatch.radiowaves.left.and.right"; case .healthKitReadOnlyImport: "heart.text.clipboard"; case .gpxExport: "square.and.arrow.up"; case .guideOnly: "location.north.line.fill"; case .manualFileImport: "doc.badge.plus"; case .manualCompletion: "hand.raised.fill" } }
    private func methodDetail(_ method: TrackingMethod) -> String { switch method { case .preferredWorkoutApp: SRStrings.localized("Finish in the recorder you already use", "이미 쓰는 기록 앱에서 완료"); case .healthKitReadOnlyImport: SRStrings.localized("Read Workout and Workout Route only", "운동과 운동 경로만 읽기"); case .gpxExport: SRStrings.localized("Export the plan, then import completion", "계획을 내보내고 완료 기록 가져오기"); case .guideOnly: SRStrings.localized("Local cues and deletable temporary trace", "로컬 안내와 삭제 가능한 임시 궤적"); case .manualFileImport: SRStrings.localized("GPX, FIT, or TCX boundary", "GPX, FIT 또는 TCX 경계"); case .manualCompletion: SRStrings.localized("Local history without route proof", "경로 증명 없는 로컬 기록") } }
}

private struct RunSelectionCard: View {
    let title: String
    let detail: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        Button(action: action) {
            HStack(spacing: SRTokens.spacing(.three)) {
                Image(systemName: systemImage).font(.title2.weight(.semibold)).frame(width: 38)
                VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) { Text(title).font(SRTokens.font(.bodyEmphasis)); Text(detail).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle").font(.title3)
            }
            .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
            .padding(SRTokens.spacing(.four))
            .background(SRTokens.color(isSelected ? .surfacePrivacy : .surfacePrimary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(SRTokens.color(isSelected ? .focus : .borderSubtle, scheme: colorScheme), lineWidth: isSelected ? 3 : 1) }
        }
        .buttonStyle(SRPressScaleButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct RunStateCard: View {
    let icon: String
    let title: String
    let message: String
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: title) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Image(systemName: icon).font(.system(size: 42, weight: .semibold)).foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                Text(title).font(SRTokens.font(.title2))
                Text(message).font(SRTokens.font(.body)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            }
        }
    }
}

private struct GuideOnlyMap: View {
    private let coordinates: [CLLocationCoordinate2D]
    @State private var position: MapCameraPosition
    @Environment(\.colorScheme) private var colorScheme
    init(path: LocalRoutePath) {
        let coordinates = path.points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        self.coordinates = coordinates
        let latitudes = coordinates.map(\.latitude), longitudes = coordinates.map(\.longitude)
        let center = CLLocationCoordinate2D(latitude: ((latitudes.min() ?? 0) + (latitudes.max() ?? 0)) / 2, longitude: ((longitudes.min() ?? 0) + (longitudes.max() ?? 0)) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.006, (latitudes.max() ?? 0) - (latitudes.min() ?? 0) + 0.003), longitudeDelta: max(0.006, (longitudes.max() ?? 0) - (longitudes.min() ?? 0) + 0.003))
        _position = State(initialValue: .region(MKCoordinateRegion(center: center, span: span)))
    }
    var body: some View {
        Map(position: $position) {
            MapPolyline(coordinates: coordinates).stroke(SRTokens.color(.inkRoute, scheme: colorScheme), lineWidth: 8)
            if let first = coordinates.first { Marker(SRStrings.localized("Route start", "코스 시작"), coordinate: first).tint(SRTokens.color(.inkRouteVisited, scheme: colorScheme)) }
        }
        .mapStyle(.standard(elevation: .realistic, emphasis: .muted, pointsOfInterest: .excludingAll))
        .frame(height: 390)
        .clipShape(RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous).stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1) }
    }
}

private struct GPXRouteDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.xml] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
