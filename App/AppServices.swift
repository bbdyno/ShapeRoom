import CloudData
import CloudKit
import Domain
import FeatureCreate
import FeatureResult
import FeatureRooms
import Foundation
import MemberData
import PurchaseKit
import PublishedResultKit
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

actor AppCloudShareAcceptor {
    private let transport: AppleCloudKitTransport
    private let rooms: CloudKitRoomRepository

    init(transport: AppleCloudKitTransport, rooms: CloudKitRoomRepository) {
        self.transport = transport
        self.rooms = rooms
    }

    func accept(_ metadata: CKShare.Metadata) async throws {
        let (roomID, zone) = try await transport.acceptRoomShare(metadata)
        try await rooms.registerAcceptedShare(roomID: roomID, zone: zone)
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
    private let localResults: any LocalResultTimelineRepository
    private let resultPublisher: CloudResultPublishingRepository
    private let acceptedZones: AcceptedShareZoneStore
    private let account: CloudAccountScope
    private let purchaseProvider: any PurchaseProviding

    init(
        repository: CloudKitRoomRepository,
        accessGate: CloudRoomAccessGate,
        profiles: LocalProfileService,
        projections: any CloudUserProfileRepository,
        routeProjects: any RouteProjectRepository,
        localResults: any LocalResultTimelineRepository,
        resultPublisher: CloudResultPublishingRepository,
        acceptedZones: AcceptedShareZoneStore,
        account: CloudAccountScope,
        purchaseProvider: any PurchaseProviding
    ) {
        self.repository = repository
        self.accessGate = accessGate
        self.profiles = profiles
        self.projections = projections
        self.routeProjects = routeProjects
        self.localResults = localResults
        self.resultPublisher = resultPublisher
        self.acceptedZones = acceptedZones
        self.account = account
        self.purchaseProvider = purchaseProvider
    }

    func accessState() async -> RoomAccessState {
        await accessGate.state(for: .refresh)
    }

    func rooms() async throws -> [RoomSummary] {
        var summaries: [RoomSummary] = []
        for storedRoom in try await repository.rooms() {
            let room = try await ensureCurrentMembership(in: storedRoom)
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

    func roomDetail(_ roomID: RoomID) async throws -> RoomDetailSnapshot {
        guard let storedRoom = try await repository.rooms().first(where: { $0.id == roomID }) else {
            throw RoomDataError.invalidRoom
        }
        let room = try await ensureCurrentMembership(in: storedRoom)
        let challenge = try await repository.challenge(roomID: roomID)
        let profile = try await profiles.load()
        let currentMemberID = profile.map { RoomMemberID(rawValue: $0.id.rawValue) }
        let visibleResults: [RoomPublishedResultView]
        if let currentMemberID, challenge != nil {
            visibleResults = (try? await repository.visibleResults(roomID: roomID, for: currentMemberID)) ?? []
        } else {
            visibleResults = []
        }
        let names = Dictionary(uniqueKeysWithValues: room.members.map { ($0.id, $0.projection.nickname) })
        let recap: RoomRecap?
        if challenge?.state == .revealed || challenge?.state == .archived {
            recap = try? await repository.recap(roomID: roomID)
        } else {
            recap = nil
        }
        return RoomDetailSnapshot(
            id: room.id,
            title: room.title,
            members: room.members
                .filter { $0.state == .active }
                .map {
                    RoomMemberSummary(
                        id: $0.id,
                        nickname: $0.projection.nickname,
                        role: $0.role
                    )
                },
            challenge: challenge.map {
                RoomChallengeSummary(
                    state: $0.state,
                    shapeName: $0.shapeSpec.template?.rawValue.capitalized ?? "Custom shape",
                    normalizedPath: $0.shapeSpec.normalizedPath
                )
            },
            results: visibleResults.map {
                RoomResultSummary(
                    id: $0.opaqueResultID,
                    memberID: $0.memberID,
                    memberName: names[$0.memberID] ?? "Room member",
                    normalizedArtwork: $0.normalizedArtwork,
                    completionBand: $0.completionBand,
                    message: $0.message
                )
            },
            recap: recap.map { RoomRecapSummary(memberCount: $0.memberCount, submittedCount: $0.submittedCount) },
            currentMemberID: currentMemberID,
            canManageChallenge: currentMemberID == room.hostID,
            invitationURL: await repository.invitationURL(for: roomID)
        )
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
        let purchaseState = await purchaseProvider.state()
        let saved = try await repository.create(room, quota: RoomQuota(isPro: purchaseState == .pro, activeRooms: existing.count))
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

    func shareableResults() async throws -> [RoomShareableResult] {
        try await localResults.entries().compactMap { entry in
            guard !entry.isManual, entry.normalizedArtwork != nil else { return nil }
            return RoomShareableResult(
                id: entry.id,
                distanceMeters: entry.distanceMeters,
                completionLabel: entry.completionBand?.rawValue == "matched" ? "matched" : "completed"
            )
        }
    }

    func publishResult(_ resultID: UUID, to roomID: RoomID) async throws {
        guard let entry = try await localResults.entries().first(where: { $0.id == resultID }),
              !entry.isManual,
              let artwork = entry.normalizedArtwork,
              let profile = try await profiles.load(),
              let challenge = try await repository.challenge(roomID: roomID),
              challenge.state == .active || challenge.state == .completed,
              let zone = await acceptedZones.zone(roomID: roomID, account: account) else {
            throw RoomDataError.invalidResult
        }
        let published = try PublishedShapeResult(
            id: try PublishedResultID(opaqueValue: entry.id.uuidString),
            roomID: roomID,
            normalizedArtwork: artwork,
            completionBand: entry.completionBand?.rawValue == "matched" ? .completed : .completedRecently,
            revealState: challenge.revealMode == .blind ? .concealed : .revealed,
            message: nil
        )
        let approved = try PublishedResultPolicy().approve(published, userExplicitlyApproved: true)
        let profileScope = try RoomLocalProfileScope(opaqueValue: profile.id.rawValue.uuidString.lowercased())
        let context = ResultPublishContext(
            account: account,
            localProfile: profileScope,
            roomID: roomID,
            acceptedZone: zone,
            challengeID: challenge.id,
            memberID: RoomMemberID(rawValue: profile.id.rawValue)
        )
        _ = try await resultPublisher.publish(approved, context: context, expected: nil)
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
        for room in try await repository.rooms() {
            try await repository.refresh(roomID: room.id)
        }
    }

    func advanceChallenge(_ roomID: RoomID) async throws {
        guard let profile = try await profiles.load() else { throw RoomDataError.invalidMember }
        let actor = RoomMemberID(rawValue: profile.id.rawValue)
        guard let challenge = try await repository.challenge(roomID: roomID) else {
            throw RoomDataError.invalidChallenge
        }
        switch challenge.state {
        case .scheduled:
            _ = try await repository.transitionChallenge(roomID: roomID, to: .active, by: actor)
        case .active:
            _ = try await repository.transitionChallenge(roomID: roomID, to: .completed, by: actor)
        case .completed:
            _ = try await repository.transitionChallenge(roomID: roomID, to: .revealed, by: actor)
        case .revealed:
            _ = try await repository.transitionChallenge(roomID: roomID, to: .archived, by: actor)
        case .archived:
            break
        }
    }

    func react(to resultID: String, in roomID: RoomID, emoji: RoomReactionEmoji) async throws {
        guard let profile = try await profiles.load() else { throw RoomDataError.invalidMember }
        guard let room = try await repository.rooms().first(where: { $0.id == roomID }),
              let challenge = try await repository.challenge(roomID: roomID) else {
            throw RoomDataError.invalidRoom
        }
        let reaction = try RoomReaction(
            id: ReactionID(),
            roomID: roomID,
            challengeID: challenge.id,
            opaqueResultID: resultID,
            memberID: RoomMemberID(rawValue: profile.id.rawValue),
            emoji: emoji
        )
        _ = try await repository.react(reaction, expected: room.revision)
    }

    func report(memberID: RoomMemberID, in roomID: RoomID, reason: RoomReportReason) async throws {
        _ = try await repository.report(memberID: memberID, roomID: roomID, reason: reason)
    }

    func block(memberID: RoomMemberID) async throws {
        try await repository.block(memberID: memberID)
    }

    func clearLocalSensitiveState() async {
        await repository.clearRoomSensitiveData()
    }

    private func ensureCurrentMembership(in room: PrivateRoom) async throws -> PrivateRoom {
        guard let profile = try await profiles.load(), profile.onboardingCompleted else { return room }
        let memberID = RoomMemberID(rawValue: profile.id.rawValue)
        guard !room.members.contains(where: { $0.id == memberID && $0.state == .active }) else {
            return room
        }
        let projection = try RoomProfileProjection(
            opaqueProfileID: profile.id.rawValue.uuidString.lowercased(),
            nickname: profile.nickname,
            avatarStyle: profile.avatarStyle == .fish ? .wave : .orbit,
            language: profile.preferredLanguage.roomLanguageCode
        )
        return try await repository.join(
            roomID: room.id,
            member: RoomMember(id: memberID, projection: projection, role: .member)
        )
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
    let initialPurchaseState: PurchaseState
    private let roomExperience: AppRoomExperience
    private let cloudShareAcceptor: AppCloudShareAcceptor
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
        let transport = AppleCloudKitTransport(configuration: configuration, reportPermission: true)
        let accessGate = CloudRoomAccessGate(transport: transport)
        let localRooms = LocalRoomRepository(accessGate: accessGate)
        let acceptedZones = AcceptedShareZoneStore()
        let invitationURLs = CloudInvitationURLStore(
            storageURL: directory.appendingPathComponent("room-invitations.json")
        )
        let cloudRooms = CloudKitRoomRepository(
            local: localRooms,
            transport: transport,
            account: account,
            zones: acceptedZones,
            invitationURLs: invitationURLs
        )
        let resultPublisher = CloudResultPublishingRepository(local: localRooms, transport: transport)
        let projectionAdapter = CloudUserProfileRepositoryAdapter(store: CloudProfileProjectionStore(), account: account)
        let storeKitPurchaseProvider = StoreKitPurchaseProvider()
#if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let debugProEnabled: Bool
        if arguments.contains("-ShapeRoomDebugProModeOff") {
            debugProEnabled = false
        } else if arguments.contains("-ShapeRoomDebugProMode")
                    || ProcessInfo.processInfo.environment["SHAPEROOM_DEBUG_PRO"] == "1" {
            debugProEnabled = true
        } else {
            debugProEnabled = defaults.bool(forKey: "io.shaperoom.debug.pro-mode")
        }
        let debugPurchaseProvider = DebugPurchaseProvider(
            wrapping: storeKitPurchaseProvider,
            proOverrideEnabled: debugProEnabled
        )
        let purchaseProvider: any PurchaseProviding = debugPurchaseProvider
        let initialPurchaseState: PurchaseState = debugProEnabled ? .pro : .free
#else
        let purchaseProvider: any PurchaseProviding = storeKitPurchaseProvider
        let initialPurchaseState: PurchaseState = .free
#endif
        let roomExperience = AppRoomExperience(
            repository: cloudRooms,
            accessGate: accessGate,
            profiles: profileService,
            projections: projectionAdapter,
            routeProjects: routeProjects,
            localResults: resultRepository,
            resultPublisher: resultPublisher,
            acceptedZones: acceptedZones,
            account: account,
            purchaseProvider: purchaseProvider
        )
        return AppServices(
            profileService: profileService,
            routeProjects: routeProjects,
            quotaLedger: ProjectQuotaLedger(
                namespace: "shaperoom-\(installationID.uuidString.lowercased())",
                storageDirectory: directory.appendingPathComponent("quota", isDirectory: true)
            ),
            rooms: roomExperience,
            results: resultModel,
            purchaseProvider: purchaseProvider,
            initialPurchaseState: initialPurchaseState,
            roomExperience: roomExperience,
            cloudShareAcceptor: AppCloudShareAcceptor(
                transport: transport,
                rooms: cloudRooms
            ),
            localDataDirectory: directory
        )
    }

    func resetLocalData() async {
        try? await profileService.reset()
        await roomExperience.clearLocalSensitiveState()
        await quotaLedger.clearLocalData()
        try? FileManager.default.removeItem(at: localDataDirectory)
    }

    func acceptCloudShare(_ metadata: CKShare.Metadata) async -> Bool {
        do {
            try await cloudShareAcceptor.accept(metadata)
            return true
        } catch {
            return false
        }
    }

#if DEBUG
    func isDebugProModeEnabled() async -> Bool {
        guard let provider = purchaseProvider as? DebugPurchaseProvider else { return false }
        return await provider.isProOverrideEnabled()
    }

    func setDebugProModeEnabled(_ enabled: Bool) async {
        guard let provider = purchaseProvider as? DebugPurchaseProvider else { return }
        await provider.setProOverrideEnabled(enabled)
        UserDefaults.standard.set(enabled, forKey: "io.shaperoom.debug.pro-mode")
    }
#endif
}
