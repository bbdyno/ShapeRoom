import CloudData
import Domain
import FeatureCreate
import FeatureResult
import FeatureRooms
import Foundation
import MemberData
import PurchaseKit
import RoomData
import RouteCore

/// App-only bridge between the local profile model and CloudData's typed, opaque room projection.
/// CloudData never imports MemberData.
struct CloudUserProfileRepositoryAdapter: CloudUserProfileRepository {
    let store: CloudProfileProjectionStore
    let account: CloudAccountScope

    func saveProjection(_ projection: CloudProfileProjection) async throws {
        let roomProjection = try RoomProfileProjection(
            opaqueProfileID: projection.opaqueProfileID,
            nickname: projection.nickname,
            avatarStyle: roomAvatar(for: projection.avatarStyle),
            language: projection.language
        )
        let scope = try RoomLocalProfileScope(opaqueValue: projection.opaqueProfileID)
        await store.save(roomProjection, for: scope, account: account)
    }

    func clearProjection(opaqueProfileID: String) async throws {
        let scope = try RoomLocalProfileScope(opaqueValue: opaqueProfileID)
        await store.clear(profile: scope, account: account)
    }

    private func roomAvatar(for avatar: LocalAvatarStyle) -> RoomAvatarStyle {
        switch avatar {
        case .heart, .star: .spark
        case .dog, .cat: .leaf
        case .fish: .wave
        case .initials: .orbit
        }
    }
}

/// FeatureRooms sees only this narrow protocol. It cannot substitute a local social repository
/// when iCloud is unavailable because every mutation reaches the CloudData repository first.
actor AppRoomExperience: RoomExperienceProviding {
    private let repository: CloudKitRoomRepository
    private let accessGate: CloudRoomAccessGate
    private let profiles: LocalProfileService
    private let projections: any CloudUserProfileRepository
    private let routeProjects: any RouteProjectRepository

    init(
        repository: CloudKitRoomRepository,
        accessGate: CloudRoomAccessGate,
        profiles: LocalProfileService,
        projections: any CloudUserProfileRepository,
        routeProjects: any RouteProjectRepository
    ) {
        self.repository = repository
        self.accessGate = accessGate
        self.profiles = profiles
        self.projections = projections
        self.routeProjects = routeProjects
    }

    func accessState() async -> RoomAccessState {
        await accessGate.state(for: .refresh)
    }

    func rooms() async throws -> [RoomSummary] {
        var summaries: [RoomSummary] = []
        for room in try await repository.rooms() {
            let challenge = try? await repository.challenge(roomID: room.id)
            summaries.append(
                RoomSummary(
                    id: room.id,
                    title: room.title,
                    memberCount: room.members.count,
                    challengeState: challenge?.state
                )
            )
        }
        return summaries
    }

    func createRoom(title: String) async throws -> RoomSummary {
        guard await accessState() == .ready else { throw RoomDataError.iCloudUnavailable }
        guard let profile = try await profiles.load(), profile.onboardingCompleted else { throw RoomDataError.invalidMember }
        try await projections.saveProjection(CloudProfileProjection(profile: profile))
        let projection = try RoomProfileProjection(
            opaqueProfileID: profile.id.rawValue.uuidString.lowercased(),
            nickname: profile.nickname,
            avatarStyle: profile.avatarStyle == .fish ? .wave : .orbit,
            language: profile.preferredLanguage.roomLanguageCode
        )
        let memberID = RoomMemberID(rawValue: profile.id.rawValue)
        let member = RoomMember(id: memberID, projection: projection, role: .host)
        let existing = try await repository.rooms()
        let room = try PrivateRoom(id: RoomID(), title: title, hostID: memberID, members: [member])
        let saved = try await repository.create(room, quota: RoomQuota(isPro: false, activeRooms: existing.count))
        return RoomSummary(id: saved.id, title: saved.title, memberCount: saved.members.count, challengeState: nil)
    }

    func shareableRoutes() async throws -> [RoomShareableRoute] {
        try await routeProjects.projects().map { project in
            RoomShareableRoute(
                id: project.id,
                shapeName: project.shapeSpec.template?.rawValue.capitalized ?? "Custom shape",
                distanceMeters: project.selectedCandidate.estimatedDistanceMeters
            )
        }
    }

    func shareRoute(_ routeID: RouteProjectID, to roomID: RoomID) async throws {
        guard await accessState() == .ready else { throw RoomDataError.iCloudUnavailable }
        guard let profile = try await profiles.load(), profile.onboardingCompleted else { throw RoomDataError.invalidMember }
        guard let project = try await routeProjects.projects().first(where: { $0.id == routeID }) else {
            throw DomainError.invalidProject
        }
        guard let room = try await repository.rooms().first(where: { $0.id == roomID }) else {
            throw RoomDataError.invalidRoom
        }
        let existing = try await repository.challenge(roomID: roomID)
        guard existing == nil || existing?.state == .archived else { throw RoomDataError.invalidChallenge }
        let challenge = try RoomChallenge(
            id: ChallengeID(),
            roomID: roomID,
            shapeSpec: project.shapeSpec,
            revealMode: .blind,
            guestRoutePass: .notGranted
        )
        _ = try await repository.saveChallenge(
            challenge,
            by: RoomMemberID(rawValue: profile.id.rawValue),
            expected: room.revision
        )
    }

    func refresh() async throws {
        guard await accessState() == .ready else { throw RoomDataError.iCloudUnavailable }
        _ = try await repository.rooms()
    }

    func clearLocalSensitiveState() async {
        await repository.clearRoomSensitiveData()
    }
}

@MainActor
struct AppServices {
    let profileService: LocalProfileService
    let routeProjects: any RouteProjectRepository
    let quotaLedger: ProjectQuotaLedger
    let rooms: any RoomExperienceProviding
    let results: ResultTimelineViewModel
    let purchaseProvider: any PurchaseProviding
    private let roomExperience: AppRoomExperience
    private let localDataDirectory: URL

    static func live() -> AppServices {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appendingPathComponent("ShapeRoom", isDirectory: true)
        let defaults = UserDefaults.standard
        let installationID: UUID
        if let stored = defaults.string(forKey: "io.shaperoom.local-installation"), let uuid = UUID(uuidString: stored) {
            installationID = uuid
        } else {
            let uuid = UUID()
            defaults.set(uuid.uuidString.lowercased(), forKey: "io.shaperoom.local-installation")
            installationID = uuid
        }

        let profileRepository = FileLocalProfileRepository(fileURL: directory.appendingPathComponent("local-profile.json"))
        let profileService = LocalProfileService(repository: profileRepository)
        let routeProjects = LocalRouteProjectRepository(
            profileScope: RouteProjectProfileScope(rawValue: installationID),
            storageDirectory: directory
        )
        let resultRepository = FileLocalResultTimelineRepository(fileURL: directory.appendingPathComponent("local-results.json"))
        let resultModel = ResultTimelineViewModel(repository: resultRepository)
        let configuration = try! CloudDataConfiguration(containerIdentifier: "iCloud.io.shaperoom.app")
        let account = try! CloudAccountScope(opaqueValue: "local-\(installationID.uuidString.lowercased())")
        let transport = AppleCloudKitTransport(configuration: configuration)
        let accessGate = CloudRoomAccessGate(transport: transport)
        let localRooms = LocalRoomRepository(accessGate: accessGate)
        let cloudRooms = CloudKitRoomRepository(local: localRooms, transport: transport, account: account)
        let projectionAdapter = CloudUserProfileRepositoryAdapter(store: CloudProfileProjectionStore(), account: account)
        let roomExperience = AppRoomExperience(
            repository: cloudRooms,
            accessGate: accessGate,
            profiles: profileService,
            projections: projectionAdapter,
            routeProjects: routeProjects
        )
        return AppServices(
            profileService: profileService,
            routeProjects: routeProjects,
            quotaLedger: ProjectQuotaLedger(namespace: "shaperoom.\(installationID.uuidString.lowercased())"),
            rooms: roomExperience,
            results: resultModel,
            purchaseProvider: UnavailablePurchaseProvider(),
            roomExperience: roomExperience,
            localDataDirectory: directory
        )
    }

    func resetLocalData() async {
        try? await profileService.reset()
        await roomExperience.clearLocalSensitiveState()
        try? FileManager.default.removeItem(at: localDataDirectory)
    }
}
