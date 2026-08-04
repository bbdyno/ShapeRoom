import SwiftUI
import Foundation
import Observation
import UserNotifications
import AppCore
import DesignSystem
import Domain
import RoomData
import PurchaseKit

public enum FeatureRoomsBoundary { public static let isBootstrap = false }
public enum RoomFixtureState: String, CaseIterable, Sendable { case content, empty, offline, iCloudUnavailable }
public struct RoomMemberDisplayModel: Identifiable, Equatable, Sendable { public let id: UUID; public let initials: String; public init(id: UUID, initials: String) { self.id = id; self.initials = initials } }
public struct RoomDisplayModel: Identifiable, Equatable, Sendable { public let id: UUID; public let title: String; public let memberCount: Int; public let members: [RoomMemberDisplayModel]; public let activeMission: String; public let routeCapsule: RouteCapsule?; public let guestPass: GuestRoutePass; public let repeatCadence: RoomRepeatCadence?; public init(id: UUID = UUID(), title: String, memberCount: Int, members: [RoomMemberDisplayModel] = [], activeMission: String, routeCapsule: RouteCapsule? = nil, guestPass: GuestRoutePass = .notNeeded, repeatCadence: RoomRepeatCadence? = nil) { self.id = id; self.title = title; self.memberCount = memberCount; self.members = members; self.activeMission = activeMission; self.routeCapsule = routeCapsule; self.guestPass = guestPass; self.repeatCadence = repeatCadence } }
public struct RoomLogDisplayModel: Identifiable, Equatable, Sendable { public let id: UUID; public let author: String; public let summary: String; public let reactions: [String: Int]; public let normalizedPath: NormalizedPath?; public init(id: UUID = UUID(), author: String, summary: String, reactions: [String: Int], normalizedPath: NormalizedPath? = nil) { self.id = id; self.author = author; self.summary = summary; self.reactions = reactions; self.normalizedPath = normalizedPath } }
public protocol RoomExperienceProviding: Sendable {
    func rooms() async -> [RoomDisplayModel]
    func logs(roomID: UUID) async -> [RoomLogDisplayModel]
    func react(logID: UUID, roomID: UUID) async throws
    func createRoom(title: String) async throws -> String?
    func joinRoom(code: String) async throws
    func planState() async -> PurchaseState
    func guestPassesRemaining() async -> Int
    func scheduleMission(roomID: UUID, repeats: Bool, grantsGuestPass: Bool) async throws
    func report(memberID: UUID, roomID: UUID) async throws
    func block(memberID: UUID, roomID: UUID) async throws
    func handleSessionEnd(_ event: RoomSensitiveStateEvent) async throws
}
public extension RoomExperienceProviding {
    func logs(roomID _: UUID) async -> [RoomLogDisplayModel] { [] }
    func react(logID _: UUID, roomID _: UUID) async throws {}
    func createRoom(title _: String) async throws -> String? { throw RoomDataError.invalidRoom }
    func joinRoom(code _: String) async throws { throw RoomDataError.invalidRoom }
    func planState() async -> PurchaseState { .free }
    func guestPassesRemaining() async -> Int { 0 }
    func scheduleMission(roomID _: UUID, repeats _: Bool, grantsGuestPass _: Bool) async throws { throw RoomDataError.invalidChallenge }
    func handleSessionEnd(_: RoomSensitiveStateEvent) async throws {}
}

/// A durable reservation retains a failed Guest Pass mission attempt so retry uses the same ledger receipt.
/// This prevents a mission from being persisted when its quota consumption cannot be guaranteed.
public actor GuestPassMissionReservationStore {
    private let defaults: UserDefaults
    private let key: String
    public init(defaults: UserDefaults = .standard, key: String = "shaperoom.guestPassMissionReservations.v1") { self.defaults = defaults; self.key = key }
    public func mission(for roomID: RoomID) -> RoomChallenge? { values()[roomID.rawValue.uuidString.lowercased()] }
    public func reserve(_ mission: RoomChallenge) { var current = values(); current[mission.roomID.rawValue.uuidString.lowercased()] = mission; write(current) }
    public func clear(roomID: RoomID) { var current = values(); current.removeValue(forKey: roomID.rawValue.uuidString.lowercased()); write(current) }
    private func values() -> [String: RoomChallenge] { guard let data = defaults.data(forKey: key) else { return [:] }; return (try? JSONDecoder().decode([String: RoomChallenge].self, from: data)) ?? [:] }
    private func write(_ values: [String: RoomChallenge]) { defaults.set(try? JSONEncoder().encode(values), forKey: key) }
}
public struct DemoRoomExperience: RoomExperienceProviding {
    public init() {}
    public func rooms() async -> [RoomDisplayModel] { [.init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!, title: "Morning Shapes", memberCount: 4, members: [RoomMemberDisplayModel(id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!, initials: "MJ"), RoomMemberDisplayModel(id: UUID(uuidString: "00000000-0000-0000-0000-000000000012")!, initials: "AR")], activeMission: "Weekend Heart mission")] }
    public func report(memberID _: UUID, roomID _: UUID) async throws {}
    public func block(memberID _: UUID, roomID _: UUID) async throws {}
}

/// Maps the RoomData repository into feature-safe display values. The runtime
/// factory starts empty; fixtures are restricted to explicit demo paths.
public actor RepositoryRoomExperience: RoomExperienceProviding {
    private let repository: any RoomRepository
    private let purchases: any PurchaseProviding
    private let createShare: @Sendable (RoomID) async throws -> String?
    private let quotaLedger: ProjectQuotaLedger
    private let guestPassReservations: GuestPassMissionReservationStore
    private let memberSession: any RoomMemberSessionProviding
    public init(repository: any RoomRepository, purchases: any PurchaseProviding = StoreKitPurchaseProvider(), createShare: @escaping @Sendable (RoomID) async throws -> String? = { _ in nil }, identityDefaults: UserDefaults = .standard, quotaLedger: ProjectQuotaLedger = ProjectQuotaLedger(), guestPassReservations: GuestPassMissionReservationStore? = nil, memberSession: (any RoomMemberSessionProviding)? = nil, currentMemberID providedMemberID: RoomMemberID? = nil) {
        self.repository = repository
        self.purchases = purchases
        self.createShare = createShare
        self.quotaLedger = quotaLedger
        self.guestPassReservations = guestPassReservations ?? GuestPassMissionReservationStore(defaults: identityDefaults)
        if let memberSession { self.memberSession = memberSession }
        else if let providedMemberID { self.memberSession = StaticRoomMemberSession(identity: try! RoomMemberSessionIdentity(memberID: providedMemberID, profileID: providedMemberID.rawValue.uuidString, initials: "ME")) }
        else { self.memberSession = SignedOutRoomMemberSession() }
    }
    public static func runtime() -> RepositoryRoomExperience {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return RepositoryRoomExperience(repository: RoomRepositoryFactory.local(fileURL: base.appendingPathComponent("ShapeRoom/rooms.json")))
    }
    public func rooms() async -> [RoomDisplayModel] {
        guard let rooms = try? await repository.rooms() else { return [] }
        var values: [RoomDisplayModel] = []
        for room in rooms {
            let challenge = try? await repository.challenge(roomID: room.id)
            values.append(RoomDisplayModel(id: room.id.rawValue, title: room.title, memberCount: room.members.count, members: room.members.map { RoomMemberDisplayModel(id: $0.id.rawValue, initials: $0.initials) }, activeMission: challenge == nil ? SRStrings.localized("Create the first shape mission", "첫 모양 미션 만들기") : SRStrings.localized("Shared shape mission", "공유 모양 미션"), routeCapsule: challenge?.capsule, guestPass: challenge?.guestRoutePass ?? .notNeeded, repeatCadence: challenge?.repeatCadence))
        }
        return values
    }
    public func logs(roomID: UUID) async -> [RoomLogDisplayModel] {
        guard let room = try? await room(rawID: roomID), let recap = try? await repository.recap(roomID: room.id) else { return [] }
        return recap.routeLogs.map { completion in
            let author = room.members.first(where: { $0.id == completion.memberID })?.initials ?? "Member"
            let counts = Dictionary(grouping: recap.reactions.filter { $0.completionID == completion.id }, by: { $0.emoji.rawValue }).mapValues(\.count)
            return RoomLogDisplayModel(id: completion.id.rawValue, author: author, summary: completion.message ?? SRStrings.localized("Shared a normalized shape", "정규화된 모양을 공유했습니다"), reactions: counts, normalizedPath: completion.normalizedPath)
        }
    }
    public func react(logID: UUID, roomID: UUID) async throws {
        let identity = try await authenticatedMember()
        let room = try await room(rawID: roomID)
        _ = try await repository.react(
            RoomReaction(id: ReactionID(), completionID: CompletionID(rawValue: logID), emoji: .heart, memberID: identity.memberID, roomID: room.id, authorSocialProfileID: identity.socialProfileID),
            expected: room.revision
        )
    }
    public func createRoom(title: String) async throws -> String? {
        let identity = try await authenticatedMember()
        let existing = try await repository.rooms()
        let state = await purchases.state()
        let quota = try RoomQuota(isPro: state == .pro, activeRooms: existing.filter { $0.hostID == identity.memberID }.count)
        let host = try RoomMember(id: identity.memberID, role: .host, initials: identity.initials, socialProfileID: identity.socialProfileID)
        let room = try await repository.create(try PrivateRoom(id: RoomID(), title: title, hostID: identity.memberID, members: [host]), quota: quota)
        return try await createShare(room.id)
    }
    public func joinRoom(code: String) async throws {
        let identity = try await authenticatedMember()
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        let raw = trimmed.hasPrefix("room-") ? String(trimmed.dropFirst("room-".count)) : trimmed
        guard let uuid = UUID(uuidString: raw) else { throw RoomDataError.invitationCorrupted }
        let member = try RoomMember(id: identity.memberID, role: .member, initials: identity.initials, socialProfileID: identity.socialProfileID)
        _ = try await repository.join(roomID: RoomID(rawValue: uuid), member: member)
    }
    public func planState() async -> PurchaseState { await purchases.state() }
    public func guestPassesRemaining() async -> Int { await quotaLedger.snapshot(state: await purchases.state()).guestPassRemaining }
    public func scheduleMission(roomID: UUID, repeats: Bool, grantsGuestPass: Bool) async throws {
        let identity = try await authenticatedMember()
        let state = await purchases.state()
        guard !repeats || state == .pro, !grantsGuestPass || state == .pro else { throw RoomDataError.quotaExceeded }
        let room = try await room(rawID: roomID)
        guard room.hostID == identity.memberID else { throw RoomDataError.invalidMember }
        guard let current = try await repository.challenge(roomID: room.id) else { throw RoomDataError.invalidChallenge }
        let starts = Date().addingTimeInterval(24 * 60 * 60)
        let proposed = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: current.capsule, state: .upcoming, revealState: .concealed, guestRoutePass: grantsGuestPass ? .granted : .notNeeded, startsAt: starts, endsAt: starts.addingTimeInterval(3 * 24 * 60 * 60), repeatCadence: repeats ? .weekly : nil)
        let mission: RoomChallenge
        if grantsGuestPass {
            if let reserved = await guestPassReservations.mission(for: room.id) {
                mission = reserved
            } else {
                mission = proposed
                await guestPassReservations.reserve(mission)
            }
            // The durable ledger receipt is idempotent for this mission ID. If save fails, the
            // reservation is retained so a retry does not consume another pass.
            guard await quotaLedger.consumeAfterSuccessfulPersistence(.guestPassMission, state: state, persistenceID: mission.id.rawValue) else {
                await guestPassReservations.clear(roomID: room.id)
                throw RoomDataError.quotaExceeded
            }
        } else { mission = proposed }
        do {
            _ = try await repository.saveChallenge(mission, expected: room.revision)
            if grantsGuestPass { await guestPassReservations.clear(roomID: room.id) }
        } catch {
            // Keep the reservation and consumed receipt for idempotent retry of this exact mission.
            throw error
        }
    }
    public func report(memberID: UUID, roomID: UUID) async throws {
        let room = try await room(rawID: roomID)
        let target = RoomMemberID(rawValue: memberID)
        guard room.members.contains(where: { $0.id == target }) else { throw RoomDataError.invalidMember }
        try await repository.report(memberID: target, roomID: room.id)
    }
    public func block(memberID: UUID, roomID: UUID) async throws {
        let room = try await room(rawID: roomID)
        let target = RoomMemberID(rawValue: memberID)
        guard room.members.contains(where: { $0.id == target }) else { throw RoomDataError.invalidMember }
        try await repository.block(memberID: target)
    }
    public func handleSessionEnd(_ event: RoomSensitiveStateEvent) async throws {
        guard let sensitiveStore = repository as? any RoomSensitiveStateClearing else { return }
        try await sensitiveStore.clearSensitiveState(for: event)
    }
    private func authenticatedMember() async throws -> RoomMemberSessionIdentity {
        guard let identity = await memberSession.currentIdentity() else { throw RoomDataError.authenticationRequired }
        return identity
    }
    private func room(rawID: UUID) async throws -> PrivateRoom {
        guard let room = try await repository.rooms().first(where: { $0.id.rawValue == rawID }) else { throw RoomDataError.invalidRoom }
        return room
    }
}

public enum RoomDeepLink: Hashable, Sendable { case room(UUID), mission(UUID) }
public protocol RoomReminderScheduling: Sendable { func schedule(roomID: UUID, title: String, at date: Date) async throws; func cancel(roomID: UUID) async }
public struct LocalRoomReminderScheduler: RoomReminderScheduling {
    public init() {}
    public func schedule(roomID: UUID, title: String, at date: Date) async throws {
        let center = UNUserNotificationCenter.current()
        let allowed = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        guard allowed else { throw ReminderError.denied }
        let content = UNMutableNotificationContent(); content.title = title; content.body = SRStrings.localized("Your private ShapeRoom mission is ready.", "비공개 ShapeRoom 미션이 준비되었습니다."); content.userInfo = ["shaperoom.deepLink": "room:\(roomID.uuidString)"]
        let trigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date), repeats: false)
        let request = UNNotificationRequest(identifier: "shaperoom.room.\(roomID.uuidString)", content: content, trigger: trigger)
        center.removePendingNotificationRequests(withIdentifiers: [request.identifier]); try await center.add(request)
    }
    public func cancel(roomID: UUID) async { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["shaperoom.room.\(roomID.uuidString)"]) }
}
public enum ReminderError: Error, Sendable { case denied }

@MainActor @Observable
public final class RoomsViewModel {
    public enum SocialAccessState: Equatable { case ready, signInRequired }
    public var fixture: RoomFixtureState = .content
    public private(set) var rooms: [RoomDisplayModel] = []
    public private(set) var logs: [UUID: [RoomLogDisplayModel]] = [:]
    public private(set) var message: String?
    public private(set) var socialAccess: SocialAccessState = .ready
    public var confirmation: Confirmation?
    public var newRoomTitle = ""
    public var invitationCode = ""
    public private(set) var invitationLink: String?
    public private(set) var isPro = false
    public private(set) var guestPassesRemaining = 0
    public enum Confirmation: Identifiable { case report(roomID: UUID, memberID: UUID), block(roomID: UUID, memberID: UUID); public var id: UUID { switch self { case .report(_, let memberID), .block(_, let memberID): memberID } } }
    private let provider: any RoomExperienceProviding
    private let reminders: any RoomReminderScheduling
    public init(provider: any RoomExperienceProviding = DemoRoomExperience(), reminders: any RoomReminderScheduling = LocalRoomReminderScheduler()) { self.provider = provider; self.reminders = reminders }
    public func load() async {
        isPro = await provider.planState() == .pro
        guestPassesRemaining = await provider.guestPassesRemaining()
        rooms = await provider.rooms()
        for room in rooms { logs[room.id] = await provider.logs(roomID: room.id) }
    }
    public func react(to log: RoomLogDisplayModel, in room: RoomDisplayModel) async {
        do { try await provider.react(logID: log.id, roomID: room.id); logs[room.id] = await provider.logs(roomID: room.id) }
        catch RoomDataError.authenticationRequired { requireSignIn() }
        catch { message = SRStrings.localized("Reaction will retry when the room is available.", "룸을 사용할 수 있을 때 반응을 다시 시도합니다.") }
    }
    public func createRoom() async { do { invitationLink = try await provider.createRoom(title: newRoomTitle); newRoomTitle = ""; await load(); message = invitationLink == nil ? SRStrings.localized("Private room created locally. iCloud invitation is unavailable.", "비공개 룸을 로컬에 만들었습니다. iCloud 초대는 사용할 수 없습니다.") : SRStrings.localized("Private room created. Share the invitation link below.", "비공개 룸을 만들었습니다. 아래 초대 링크를 공유하세요.") } catch RoomDataError.authenticationRequired { requireSignIn() } catch RoomDataError.quotaExceeded { message = SRStrings.localized("Your active created-room limit has been reached.", "만든 활성 룸 한도에 도달했습니다.") } catch { message = SRStrings.localized("The room could not be created.", "룸을 만들 수 없습니다.") } }
    public func joinRoom() async { do { try await provider.joinRoom(code: invitationCode); invitationCode = ""; await load(); message = SRStrings.localized("Joined the private room.", "비공개 룸에 참여했습니다.") } catch RoomDataError.authenticationRequired { requireSignIn() } catch { message = SRStrings.localized("This invitation is unavailable or invalid.", "이 초대를 사용할 수 없거나 올바르지 않습니다.") } }
    public func scheduleMission(_ room: RoomDisplayModel, repeats: Bool, grantsGuestPass: Bool) async {
        do { try await provider.scheduleMission(roomID: room.id, repeats: repeats, grantsGuestPass: grantsGuestPass); await load(); message = repeats ? SRStrings.localized("Weekly room mission scheduled.", "매주 반복 룸 미션을 예약했습니다.") : SRStrings.localized("Room mission scheduled.", "룸 미션을 예약했습니다.") }
        catch RoomDataError.quotaExceeded { message = SRStrings.localized("This mission option requires Pro or an available Guest Pass.", "이 미션 옵션은 Pro 또는 사용 가능한 Guest Pass가 필요합니다.") }
        catch { message = SRStrings.localized("The mission could not be scheduled.", "미션을 예약할 수 없습니다.") }
    }
    public func confirm() async { guard let confirmation else { return }; self.confirmation = nil; do { switch confirmation { case .report(let roomID, let memberID): try await provider.report(memberID: memberID, roomID: roomID); message = SRStrings.localized("Report submitted locally.", "신고를 로컬에 저장했습니다."); case .block(let roomID, let memberID): try await provider.block(memberID: memberID, roomID: roomID); message = SRStrings.localized("Member blocked locally.", "멤버를 로컬에서 차단했습니다.") } } catch RoomDataError.authenticationRequired { requireSignIn() } catch { message = SRStrings.localized("This action could not be completed.", "이 작업을 완료할 수 없습니다.") } }
    /// This is called only from the post-room mission button; no launch-time permission request occurs.
    public func schedule(_ room: RoomDisplayModel) async { do { try await reminders.schedule(roomID: room.id, title: room.activeMission, at: Date().addingTimeInterval(24 * 60 * 60)); message = SRStrings.localized("Local reminder scheduled.", "로컬 알림을 예약했습니다.") } catch { message = SRStrings.localized("Notifications are unavailable.", "알림을 사용할 수 없습니다.") } }
    public func cancelReminder(_ room: RoomDisplayModel) async { await reminders.cancel(roomID: room.id); message = SRStrings.localized("Local reminder cancelled.", "로컬 알림을 취소했습니다.") }
    public func openMission(_ room: RoomDisplayModel) { message = SRStrings.localized("\(room.activeMission) is open. Choose its received route from the Run tab to follow it.", "\(room.activeMission) 미션을 열었습니다. 달리기 탭에서 받은 코스를 선택해 따라가세요.") }
    private func requireSignIn() {
        socialAccess = .signInRequired
        message = SRStrings.localized("Sign in to create, join, share, and react in private rooms.", "비공개 룸을 만들고, 참여하고, 공유하거나 반응하려면 로그인하세요.")
    }
}

public struct RoomsView: View {
    @State private var model: RoomsViewModel
    private let showsFixtureControls: Bool
    private let onFollowRoute: (RouteCapsule) -> Void
    @Environment(\.colorScheme) private var colorScheme
    public init(provider: any RoomExperienceProviding = DemoRoomExperience(), reminders: any RoomReminderScheduling = LocalRoomReminderScheduler(), onFollowRoute: @escaping (RouteCapsule) -> Void = { _ in }) {
        _model = State(initialValue: RoomsViewModel(provider: provider, reminders: reminders))
        showsFixtureControls = ProcessInfo.processInfo.arguments.contains("-SRDemoFixture")
        self.onFollowRoute = onFollowRoute
    }
    public var body: some View {
        ZStack {
            SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                    header
                    if showsFixtureControls { fixtureControls }
                    privacyBanner
                    roomEntryCard
                    if model.socialAccess == .signInRequired { signInCard }
                    if model.confirmation != nil { confirmationCard }
                    content
                    if let message = model.message { statusCard(message) }
                    Color.clear.frame(height: 98)
                }
                .padding(.horizontal, SRTokens.spacing(.four))
                .padding(.top, SRTokens.spacing(.three))
            }
        }
        .task { await model.load() }
        .accessibilityIdentifier("tab.rooms")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            HStack {
                Text("ROOMS / 03").font(SRTokens.font(.badge)).tracking(1.6)
                Spacer()
                SRBadge(kind: .privacy, title: SRStrings.localized("INVITE ONLY", "초대 전용"), accessibilityLabel: SRStrings.localized("Invitation only rooms", "초대 전용 룸"))
            }
            .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
            Text(SRStrings.localized("Run apart.\nLeave it together.", "따로 달리고,\n함께 남겨요."))
                .font(SRTokens.font(.display))
                .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
            Text(SRStrings.localized("A short-lived canvas for routes, reactions and the next shared mission.", "코스와 반응, 다음 미션이 쌓이는 짧고 선명한 공동 캔버스입니다."))
                .font(SRTokens.font(.callout))
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
        }
    }

    private var fixtureControls: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: SRTokens.spacing(.two)) {
                ForEach(RoomFixtureState.allCases, id: \.self) { state in
                    SRChip(role: .selectable, title: state.rawValue.capitalized, systemImage: nil, isSelected: model.fixture == state, isDisabled: false, accessibilityHint: "Room preview state") { model.fixture = state }
                }
            }
        }
        .accessibilityLabel(SRStrings.localized("Room state fixture", "룸 상태 픽스처"))
    }

    private var privacyBanner: some View {
        HStack(spacing: SRTokens.spacing(.three)) {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.title3.weight(.semibold))
                .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
            VStack(alignment: .leading, spacing: 2) {
                Text(SRStrings.localized("The route is social. GPS is not.", "경로는 함께, GPS 원본은 로컬."))
                    .font(SRTokens.font(.bodyEmphasis))
                Text(SRStrings.text("rooms.safety"))
                    .font(SRTokens.font(.caption))
                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            }
        }
        .padding(SRTokens.spacing(.four))
        .background(SRTokens.color(.surfacePrivacy, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
    }

    private var roomEntryCard: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: SRStrings.localized("Create or join a private room", "비공개 룸 만들기 또는 참여")) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                    Text(SRStrings.localized("Start a small circle", "작은 러닝 서클 시작하기")).font(SRTokens.font(.title3))
                    Text(SRStrings.localized("Free creates one active room. Joining invitations stays unlimited.", "Free는 활성 룸 1개를 만들 수 있고, 초대받은 방 참여는 무제한입니다."))
                        .font(SRTokens.font(.caption))
                        .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                }
                SRTextInput(title: SRStrings.localized("New private room", "새 비공개 룸"), placeholder: SRStrings.localized("Sunday shape club", "일요일 모양 클럽"), systemImage: "person.2.fill", text: $model.newRoomTitle)
                SRButton(title: SRStrings.localized("Create room", "룸 만들기"), systemImage: "plus", isDisabled: model.newRoomTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) { Task { await model.createRoom() } }
                    .accessibilityIdentifier("room.create")
                HStack { Rectangle().frame(height: 1); Text(SRStrings.localized("OR INVITATION", "또는 초대")).font(SRTokens.font(.badge)); Rectangle().frame(height: 1) }
                    .foregroundStyle(SRTokens.color(.borderSubtle, scheme: colorScheme))
                SRTextInput(title: SRStrings.localized("Invitation code", "초대 코드"), placeholder: SRStrings.localized("Paste a private room code", "비공개 룸 코드를 붙여넣으세요"), systemImage: "link", text: $model.invitationCode)
                SRButton(title: SRStrings.localized("Join the room", "룸 참여하기"), systemImage: "arrow.right", style: .secondary, isDisabled: model.invitationCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) { Task { await model.joinRoom() } }
                    .accessibilityIdentifier("room.join")
                if let link = model.invitationLink, let url = URL(string: link) {
                    ShareLink(item: url) {
                        HStack { Image(systemName: "square.and.arrow.up"); Text(SRStrings.localized("Share private invitation", "비공개 초대 공유")); Spacer(); Image(systemName: "arrow.up.right") }
                            .font(SRTokens.font(.bodyEmphasis))
                            .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                            .padding(.horizontal, SRTokens.spacing(.four))
                            .frame(minHeight: SRTokens.size(.buttonRegular))
                            .background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
                    }
                    .accessibilityIdentifier("room.share-invitation")
                }
            }
        }
    }

    private var signInCard: some View {
        SRCard(variant: .warning, isTappable: false, accessibilityLabel: SRStrings.localized("Sign in required", "로그인 필요")) {
            Label(SRStrings.localized("Sign in is required for private room social actions.", "비공개 룸 소셜 작업에는 로그인이 필요합니다."), systemImage: "person.crop.circle.badge.exclamationmark")
                .font(SRTokens.font(.callout))
        }
    }

    private var confirmationCard: some View {
        SRCard(variant: .warning, isTappable: false, accessibilityLabel: confirmationTitle) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Text(confirmationTitle).font(SRTokens.font(.title3))
                Text(SRStrings.localized("This safety action targets this exact member and is stored locally first.", "이 안전 작업은 선택한 멤버에게만 적용되며 먼저 로컬에 저장됩니다."))
                    .font(SRTokens.font(.callout))
                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                HStack(spacing: SRTokens.spacing(.two)) {
                    SRButton(title: SRStrings.text("cancel"), style: .tertiary) { model.confirmation = nil }
                    SRButton(title: SRStrings.localized("Confirm", "확인"), systemImage: "exclamationmark.shield.fill", style: .destructive) { Task { await model.confirm() } }
                }
            }
        }
        .accessibilityIdentifier("room.confirmation")
    }

    @ViewBuilder private var content: some View {
        switch model.fixture {
        case .empty:
            roomStateCard(icon: "person.2.slash", title: SRStrings.text("rooms.empty"), message: SRStrings.localized("Create a circle or enter an invitation to start leaving routes together.", "서클을 만들거나 초대를 입력해 함께 경로를 남겨보세요."))
        case .offline:
            roomStateCard(icon: "wifi.slash", title: SRStrings.text("rooms.offline"), message: SRStrings.localized("Your local room cache is safe. Retry when the connection returns.", "로컬 룸 캐시는 안전합니다. 연결이 돌아오면 다시 시도하세요."), retry: true)
        case .iCloudUnavailable:
            roomStateCard(icon: "icloud.slash", title: SRStrings.text("rooms.icloud"), message: SRStrings.localized("Sign in to iCloud to receive CKShare invitations. Local private rooms remain available.", "CKShare 초대를 받으려면 iCloud에 로그인하세요. 로컬 비공개 룸은 계속 사용할 수 있습니다."))
        case .content:
            if model.rooms.isEmpty {
                roomStateCard(icon: "sparkles", title: SRStrings.text("rooms.empty"), message: SRStrings.localized("This account starts clean. Create a private room when you are ready.", "이 계정은 빈 상태로 시작합니다. 준비되면 비공개 룸을 만들어보세요."))
            } else {
                ForEach(model.rooms) { room in roomCard(room) }
            }
        }
    }

    private func roomCard(_ room: RoomDisplayModel) -> some View {
        let roomLogs = model.logs[room.id] ?? []
        return SRCard(variant: .standard, isTappable: false, accessibilityLabel: room.title) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                        Text(room.title).font(SRTokens.font(.title2))
                        Text(SRStrings.localized("\(room.memberCount) runners · private", "러너 \(room.memberCount)명 · 비공개"))
                            .font(SRTokens.font(.caption))
                            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                    }
                    Spacer()
                    SRBadge(kind: room.guestPass == .granted ? .pro : .status, title: room.guestPass == .granted ? "GUEST PASS" : "ACTIVE", accessibilityLabel: room.guestPass == .granted ? SRStrings.text("rooms.guest") : "Active room")
                }
                .accessibilityIdentifier("room.mission")
                SRChallengeCard(model: try! SRChallengeCardModel(title: room.activeMission, shapeSummary: SRStrings.localized("Shared normalized route", "공유된 정규화 경로"), timeWindow: room.repeatCadence == .weekly ? SRStrings.localized("Repeats weekly", "매주 반복") : SRStrings.localized("This weekend", "이번 주말"), stateLabel: room.guestPass == .granted ? "Guest Pass" : SRStrings.localized("Eligible", "참여 가능"), primaryActionLabel: SRStrings.localized("Follow route", "코스 따라가기")), accessibilityLabel: room.activeMission) {
                    if let capsule = room.routeCapsule { onFollowRoute(capsule) } else { model.openMission(room) }
                }
                .accessibilityIdentifier("room.mission.title")
                RoomCanvasRecap(logs: roomLogs, advanced: model.isPro)
                    .accessibilityIdentifier("room.canvas-recap")
                actionRail(room)
                logStack(room: room, logs: roomLogs)
                memberRail(room)
            }
        }
    }

    private func actionRail(_ room: RoomDisplayModel) -> some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text(SRStrings.localized("ROOM CONTROLS", "룸 컨트롤")).font(SRTokens.font(.badge)).tracking(1.2)
                .foregroundStyle(SRTokens.color(.textTertiary, scheme: colorScheme))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: SRTokens.spacing(.two)) {
                    SRChip(role: .action, title: SRStrings.localized("Schedule", "미션 예약"), systemImage: "calendar.badge.plus", isSelected: false, isDisabled: room.routeCapsule == nil, accessibilityHint: "Schedule room mission") { Task { await model.scheduleMission(room, repeats: false, grantsGuestPass: false) } }
                    if model.isPro {
                        SRChip(role: .action, title: SRStrings.localized("Weekly + pass", "주간 + 패스"), systemImage: "repeat", isSelected: false, isDisabled: room.routeCapsule == nil || model.guestPassesRemaining == 0, accessibilityHint: "Schedule recurring Guest Pass mission") { Task { await model.scheduleMission(room, repeats: true, grantsGuestPass: true) } }
                    } else {
                        SRBadge(kind: .pro, title: SRStrings.localized("REPEAT · PRO", "반복 · PRO"), accessibilityLabel: SRStrings.localized("Recurring missions require Pro", "반복 미션은 Pro 필요"))
                    }
                    SRChip(role: .action, title: SRStrings.localized("Remind me", "알림 예약"), systemImage: "bell.badge", isSelected: false, isDisabled: false, accessibilityHint: "Request notifications after this action") { Task { await model.schedule(room) } }
                        .accessibilityIdentifier("room.reminder")
                    SRChip(role: .action, title: SRStrings.localized("Cancel reminder", "알림 취소"), systemImage: "bell.slash", isSelected: false, isDisabled: false, accessibilityHint: "Cancel room notification") { Task { await model.cancelReminder(room) } }
                        .accessibilityIdentifier("room.reminder.cancel")
                }
            }
        }
    }

    private func logStack(room: RoomDisplayModel, logs: [RoomLogDisplayModel]) -> some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            HStack { Text(SRStrings.localized("RECENT LAYERS", "최근 레이어")).font(SRTokens.font(.badge)).tracking(1.2); Spacer(); Text("\(logs.count)").font(SRTokens.font(.metricSecondary)) }
            if logs.isEmpty {
                Text(SRStrings.localized("The first finished route will become this room's first layer.", "첫 완주 경로가 이 룸의 첫 레이어가 됩니다."))
                    .font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            }
            ForEach(logs) { log in
                HStack(spacing: SRTokens.spacing(.three)) {
                    Text(log.author)
                        .font(SRTokens.font(.badge))
                        .frame(width: 42, height: 42)
                        .foregroundStyle(SRTokens.color(.textInverse, scheme: colorScheme))
                        .background(SRTokens.color(.inkRoute, scheme: colorScheme), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(log.summary).font(SRTokens.font(.callout)).accessibilityIdentifier("room.log")
                        Text(SRStrings.localized("normalized path only", "정규화 경로만 공유됨")).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textTertiary, scheme: colorScheme))
                    }
                    Spacer()
                    Button { Task { await model.react(to: log, in: room) } } label: {
                        Text("♥ \(log.reactions["❤️", default: 0])")
                            .font(SRTokens.font(.bodyEmphasis))
                            .foregroundStyle(SRTokens.color(.inkRouteVisited, scheme: colorScheme))
                            .padding(.horizontal, SRTokens.spacing(.three))
                            .frame(minHeight: 44)
                            .background(SRTokens.color(.inkRouteVisited, scheme: colorScheme).opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(SRPressScaleButtonStyle())
                    .accessibilityIdentifier("room.reaction")
                }
                .padding(.vertical, SRTokens.spacing(.one))
            }
        }
    }

    private func memberRail(_ room: RoomDisplayModel) -> some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text(SRStrings.localized("MEMBERS & SAFETY", "멤버 및 안전")).font(SRTokens.font(.badge)).tracking(1.2)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: SRTokens.spacing(.two)) {
                    ForEach(room.members) { member in
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                            Text(member.initials).font(SRTokens.font(.title3))
                            HStack(spacing: SRTokens.spacing(.one)) {
                                SRChip(role: .action, title: SRStrings.text("rooms.report"), systemImage: "exclamationmark.bubble", isSelected: false, isDisabled: false, accessibilityHint: "Review report confirmation") { model.confirmation = .report(roomID: room.id, memberID: member.id) }
                                    .accessibilityIdentifier("room.report.\(member.id.uuidString)")
                                SRChip(role: .action, title: SRStrings.text("rooms.block"), systemImage: "hand.raised.fill", isSelected: false, isDisabled: false, accessibilityHint: "Review block confirmation") { model.confirmation = .block(roomID: room.id, memberID: member.id) }
                                    .accessibilityIdentifier("room.block.\(member.id.uuidString)")
                            }
                        }
                        .padding(SRTokens.spacing(.three))
                        .background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
                    }
                }
            }
        }
    }

    private func roomStateCard(icon: String, title: String, message: String, retry: Bool = false) -> some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: title) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Image(systemName: icon).font(.title.weight(.semibold)).foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                Text(title).font(SRTokens.font(.title3))
                Text(message).font(SRTokens.font(.callout)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                if retry {
                    SRButton(title: SRStrings.text("retry"), systemImage: "arrow.clockwise", style: .secondary) { Task { await model.load(); model.fixture = .content } }
                        .accessibilityIdentifier("retry")
                }
            }
        }
    }

    private func statusCard(_ message: String) -> some View {
        HStack(spacing: SRTokens.spacing(.two)) { Image(systemName: "waveform.path.ecg"); Text(message).font(SRTokens.font(.caption)) }
            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            .padding(SRTokens.spacing(.three))
            .background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
    }

    private var confirmationTitle: String { switch model.confirmation { case .report: SRStrings.text("rooms.confirmReport"); case .block: SRStrings.text("rooms.confirmBlock"); case nil: "" } }
}

private struct RoomCanvasRecap: View {
    let logs: [RoomLogDisplayModel]
    let advanced: Bool
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text(advanced ? SRStrings.localized("Advanced group canvas", "고급 그룹 캔버스") : SRStrings.localized("Group canvas", "그룹 캔버스")).font(SRTokens.font(.title3)); Spacer(); Text(SRStrings.localized("\(logs.count) layers", "레이어 \(logs.count)개")).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
            Canvas { context, size in
                for (index, log) in logs.enumerated() {
                    guard let normalized = log.normalizedPath else { continue }
                    for stroke in normalized.strokes where stroke.points.count >= 2 {
                        var path = Path(); path.move(to: CGPoint(x: stroke.points[0].x * size.width, y: stroke.points[0].y * size.height))
                        for point in stroke.points.dropFirst() { path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height)) }
                        let tokens: [SRColorToken] = [.inkRoute, .inkRouteVisited, .inkRouteSecondary, .semanticInfo, .semanticWarning]
                        context.stroke(path, with: .color(SRTokens.color(tokens[index % tokens.count], scheme: colorScheme).opacity(advanced ? 0.9 : 0.72)), lineWidth: advanced ? 6 : 4)
                    }
                }
            }
            .frame(height: 150)
            .background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
            .overlay(alignment: .center) {
                if logs.isEmpty { Text(SRStrings.localized("Your finished shapes will layer here", "완주한 모양이 이곳에 겹쳐집니다")).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textTertiary, scheme: colorScheme)) }
            }
            if advanced { Text(SRStrings.localized("Layer comparison · reactions \(logs.reduce(0) { $0 + $1.reactions.values.reduce(0, +) }) · normalized geometry only", "레이어 비교 · 반응 \(logs.reduce(0) { $0 + $1.reactions.values.reduce(0, +) })개 · 정규화 모양만 사용")).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
        }
    }
}
