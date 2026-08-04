import Foundation
import CryptoKit
import CloudData
import Domain
import FeatureAccount
import FeatureRooms
import MemberData
import PublishedResultKit
import RoomData

enum AppPublicationRoutingError: Error { case noCloudRepository, noAcceptedShare }

actor AcceptedShareZoneStore {
    private struct Entry: Codable { let roomID: UUID; let zone: AcceptedShareZoneReference }
    private let key = "shaperoom.acceptedShareZone.v1"
    private let defaults: UserDefaults
    private var zones: [UUID: AcceptedShareZoneReference]
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let entries = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
        zones = Dictionary(uniqueKeysWithValues: entries.map { ($0.roomID, $0.zone) })
    }
    func remember(_ value: AcceptedShareZoneReference, roomID: UUID) {
        zones[roomID] = value
        let entries = zones.map { Entry(roomID: $0.key, zone: $0.value) }
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: key) }
    }
    func zone(for roomID: UUID) -> AcceptedShareZoneReference? { zones[roomID] }
    func allZones() -> [AcceptedShareZoneReference] { Array(Set(zones.values)) }
    func clear() {
        zones.removeAll()
        defaults.removeObject(forKey: key)
    }
}

struct AcceptedRoomShareContext {
    let roomID: UUID
    let zone: AcceptedShareZoneReference
}

/// Converts a private authentication subject into a separate, opaque social identity.
/// The Apple credential subject never enters RoomData or CloudData payloads.
struct AppRoomMemberSession: RoomMemberSessionProviding {
    let sessions: MemberSessionService

    func currentIdentity() async -> RoomMemberSessionIdentity? {
        guard let profile = try? await sessions.restore() else { return nil }
        if profile.signInMethod == .demo {
            let fixtureHost = UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000001")!
            return try? RoomMemberSessionIdentity(
                memberID: RoomMemberID(rawValue: fixtureHost),
                profileID: fixtureHost.uuidString.lowercased(),
                initials: "DR"
            )
        }
        let digest = SHA256.hash(data: Data("io.shaperoom.social.v1|\(profile.id.rawValue)".utf8))
        var bytes = Array(digest.prefix(16))
        bytes[6] = (bytes[6] & 0x0f) | 0x40
        bytes[8] = (bytes[8] & 0x3f) | 0x80
        let uuid = UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7], bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
        let initials = profile.displayName
            .split(separator: " ")
            .prefix(2)
            .compactMap(\.first)
            .map(String.init)
            .joined()
            .uppercased()
        return try? RoomMemberSessionIdentity(
            memberID: RoomMemberID(rawValue: uuid),
            profileID: uuid.uuidString.lowercased(),
            initials: initials.isEmpty ? "SR" : initials
        )
    }
}

/// Keeps private-room cache files isolated by the opaque social profile ID. Production
/// accounts start empty; deterministic seeded content is available only in explicit Demo.
actor MemberScopedRoomRepository: RoomRepository, RoomSensitiveStateClearing {
    private let session: any RoomMemberSessionProviding
    private let directory: URL
    private let usesDemoFixture: Bool
    private var repositories: [String: LocalRoomRepository] = [:]

    init(session: any RoomMemberSessionProviding, directory: URL, usesDemoFixture: Bool) {
        self.session = session
        self.directory = directory
        self.usesDemoFixture = usesDemoFixture
    }

    func rooms() async throws -> [PrivateRoom] { try await current().rooms() }
    func invitation(_ invitation: RoomInvitation) async throws -> PrivateRoom { try await current().invitation(invitation) }
    func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom { try await current().create(room, quota: quota) }
    func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom { try await current().join(roomID: roomID, member: member) }
    func saveChallenge(_ challenge: RoomChallenge, expected: RoomRevision) async throws -> PrivateRoom { try await current().saveChallenge(challenge, expected: expected) }
    func challenge(roomID: RoomID) async throws -> RoomChallenge? { try await current().challenge(roomID: roomID) }
    func submit(_ completion: NormalizedCompletion, expected: RoomRevision) async throws -> RoomSyncResult { try await current().submit(completion, expected: expected) }
    func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomSyncResult { try await current().react(reaction, expected: expected) }
    func recap(roomID: RoomID) async throws -> RoomRecap { try await current().recap(roomID: roomID) }
    func report(memberID: RoomMemberID, roomID: RoomID) async throws { try await current().report(memberID: memberID, roomID: roomID) }
    func block(memberID: RoomMemberID) async throws { try await current().block(memberID: memberID) }
    func mergeRemoteRooms(_ rooms: [PrivateRoom]) async throws { try await current().mergeRemoteRooms(rooms) }
    func mergeRemoteChallenges(_ challenges: [RoomChallenge]) async throws { try await current().mergeRemoteChallenges(challenges) }
    func mergeRemoteCompletions(_ completions: [NormalizedCompletion]) async throws { try await current().mergeRemoteCompletions(completions) }
    func mergeRemoteReactions(_ reactions: [RoomReaction]) async throws { try await current().mergeRemoteReactions(reactions) }

    func clearSensitiveState(for event: RoomSensitiveStateEvent) async throws {
        for repository in repositories.values { try await repository.clearSensitiveState(for: event) }
        repositories.removeAll()
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    private func current() async throws -> LocalRoomRepository {
        guard let identity = await session.currentIdentity() else { throw RoomDataError.authenticationRequired }
        let key = identity.profileID
        if let cached = repositories[key] { return cached }
        let fileURL = try RoomRepositoryFactory.accountFileURL(forSocialProfileID: key, baseDirectory: directory)
        let repository = usesDemoFixture
            ? RoomRepositoryFactory.localSeeded(fileURL: fileURL)
            : LocalRoomRepository(fileURL: fileURL)
        repositories[key] = repository
        return repository
    }
}

@MainActor
struct AppServices {
    let roomRepository: any RoomRepository
    let roomExperience: RepositoryRoomExperience
    let cloudRepository: CloudKitRoomRepository?
    let acceptedShareZoneStore: AcceptedShareZoneStore
    let accountModel: AccountViewModel
    let memberSession: AppRoomMemberSession
    private let localRoomRepository: MemberScopedRoomRepository
    private let sensitiveFileURLs: [URL]

    static func live() -> AppServices {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let memberFileURL = base.appendingPathComponent("ShapeRoom/member.json")
        let privateRoomsDirectory = base.appendingPathComponent("ShapeRoom/PrivateRooms", isDirectory: true)
        if ProcessInfo.processInfo.arguments.contains("-SRResetMemberState") {
            try? FileManager.default.removeItem(at: memberFileURL)
            try? FileManager.default.removeItem(at: privateRoomsDirectory)
        }
        let memberStore = LocalMemberRepository(fileURL: memberFileURL)
        let memberService = MemberSessionService(sessions: memberStore, profiles: memberStore)
        let demoEnabled = ProcessInfo.processInfo.arguments.contains("-SRDemoAccount")
        let accountModel = AccountViewModel(
            service: memberService,
            apple: AppleSignInAuthenticator(),
            demo: ExplicitDemoAccountAuthenticator(enabled: demoEnabled)
        )
        let memberSession = AppRoomMemberSession(sessions: memberService)
        let local = MemberScopedRoomRepository(
            session: memberSession,
            directory: privateRoomsDirectory,
            usesDemoFixture: demoEnabled && ProcessInfo.processInfo.arguments.contains("-SRDemoFixture")
        )
        let acceptedShareZoneStore = AcceptedShareZoneStore()
        let cloudQueueURL = base.appendingPathComponent("ShapeRoom/cloud-record-queue.json")
        let publicationQueueURL = base.appendingPathComponent("ShapeRoom/cloud-publication-intents.json")
        if ProcessInfo.processInfo.arguments.contains("-SRDisableExternalServices") {
            let experience = RepositoryRoomExperience(repository: local, memberSession: memberSession)
            return AppServices(roomRepository: local, roomExperience: experience, cloudRepository: nil, acceptedShareZoneStore: acceptedShareZoneStore, accountModel: accountModel, memberSession: memberSession, localRoomRepository: local, sensitiveFileURLs: [cloudQueueURL, publicationQueueURL])
        }
        guard let configuration = try? CloudDataConfiguration(containerIdentifier: "iCloud.io.shaperoom.app") else {
            let experience = RepositoryRoomExperience(repository: local, memberSession: memberSession)
            return AppServices(roomRepository: local, roomExperience: experience, cloudRepository: nil, acceptedShareZoneStore: acceptedShareZoneStore, accountModel: accountModel, memberSession: memberSession, localRoomRepository: local, sensitiveFileURLs: [cloudQueueURL, publicationQueueURL])
        }
        let cloudQueue = FileCloudRecordMutationQueue(fileURL: cloudQueueURL)
        let publicationQueue = FilePublishedResultMutationQueue(fileURL: publicationQueueURL)
        let repository = CloudKitRoomRepository(local: local, client: AppleCloudKitClient(configuration: configuration), publicationQueue: publicationQueue, recordQueue: cloudQueue, acceptedShareZone: { roomID in
            await acceptedShareZoneStore.zone(for: roomID.rawValue)
        })
        let experience = RepositoryRoomExperience(repository: repository, createShare: { roomID in
            let reference = try await repository.makeShare(for: roomID)
            return reference.shareURL ?? reference.opaqueHandle
        }, memberSession: memberSession)
        return AppServices(roomRepository: repository, roomExperience: experience, cloudRepository: repository, acceptedShareZoneStore: acceptedShareZoneStore, accountModel: accountModel, memberSession: memberSession, localRoomRepository: local, sensitiveFileURLs: [cloudQueueURL, publicationQueueURL])
    }

    func refreshRooms() async {
        try? await cloudRepository?.refreshLocalFromCloud()
        for zone in await acceptedShareZoneStore.allZones() {
            _ = try? await cloudRepository?.refreshLocalFromAcceptedShare(zone)
        }
    }
    func rememberAcceptedShare(_ context: AcceptedRoomShareContext) async {
        await acceptedShareZoneStore.remember(context.zone, roomID: context.roomID)
        _ = try? await cloudRepository?.refreshLocalFromAcceptedShare(context.zone)
    }
    func handleSessionEnd(_ event: RoomSensitiveStateEvent) async {
        try? await localRoomRepository.clearSensitiveState(for: event)
        await acceptedShareZoneStore.clear()
        for fileURL in sensitiveFileURLs { try? FileManager.default.removeItem(at: fileURL) }
    }
    func publish(_ approved: ApprovedPublishedShapeResult) async throws {
        guard let cloudRepository else { throw AppPublicationRoutingError.noCloudRepository }
        if let zone = await acceptedShareZoneStore.zone(for: approved.result.roomID.rawValue) {
            _ = try await cloudRepository.publish(approved, to: zone)
        } else {
            _ = try await cloudRepository.publishAsOwner(approved)
        }
    }
}
