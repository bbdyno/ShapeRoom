import Foundation
import Domain

public struct RoomMemberID: Codable, Equatable, Hashable, Sendable { public let rawValue: UUID; public init(rawValue: UUID = UUID()) { self.rawValue = rawValue } }
public struct ChallengeID: Codable, Equatable, Hashable, Sendable { public let rawValue: UUID; public init(rawValue: UUID = UUID()) { self.rawValue = rawValue } }
public struct ReactionID: Codable, Equatable, Hashable, Sendable { public let rawValue: UUID; public init(rawValue: UUID = UUID()) { self.rawValue = rawValue } }
public struct RoomRevision: Codable, Equatable, Hashable, Sendable { public let value: Int; public init(_ value: Int = 0) { self.value = value } }

public enum RoomMembershipRole: String, Codable, Equatable, Hashable, Sendable { case host, member }
public enum RoomVisibility: String, Codable, Equatable, Hashable, Sendable { case invitationOnly }
public enum RoomChallengeState: String, Codable, Equatable, Hashable, Sendable { case upcoming, active, joined, completed, closed }
public enum BlindRevealState: String, Codable, Equatable, Hashable, Sendable { case concealed, eligible, revealed }
public enum GuestRoutePass: String, Codable, Equatable, Hashable, Sendable { case notNeeded, granted }
public enum RoomReactionEmoji: String, Codable, CaseIterable, Equatable, Hashable, Sendable { case clap = "👏", heart = "❤️", sparkles = "✨", fire = "🔥" }

public enum RoomDataError: Error, Equatable, Sendable {
    case invalidRoom, invalidMember, invalidChallenge, invalidCompletion, invalidReaction
    case invitationExpired, roomFull, memberBlocked, invitationCorrupted, quotaExceeded
    case duplicateCompletion, blindRevealUnavailable, conflict(RoomRevision)
    case offline, iCloudUnavailable, retryable, migrationRequired, unsupportedSchema, shareUnavailable, cancelled
}

public struct RoomMember: Codable, Equatable, Hashable, Sendable {
    public let id: RoomMemberID; public let role: RoomMembershipRole; public let initials: String
    public init(id: RoomMemberID, role: RoomMembershipRole, initials: String) throws {
        guard !initials.isEmpty, initials.count <= 8 else { throw RoomDataError.invalidMember }
        self.id = id; self.role = role; self.initials = initials
    }
}

public struct PrivateRoom: Codable, Equatable, Hashable, Sendable {
    public let id: RoomID; public let title: String; public let visibility: RoomVisibility; public let hostID: RoomMemberID
    public let members: [RoomMember]; public let revision: RoomRevision
    public init(id: RoomID, title: String, visibility: RoomVisibility = .invitationOnly, hostID: RoomMemberID, members: [RoomMember], revision: RoomRevision = RoomRevision()) throws {
        guard !title.isEmpty, (1...12).contains(members.count), members.contains(where: { $0.id == hostID && $0.role == .host }), Set(members.map(\.id)).count == members.count else { throw RoomDataError.invalidRoom }
        self.id = id; self.title = title; self.visibility = visibility; self.hostID = hostID; self.members = members; self.revision = revision
    }
    public func updating(members: [RoomMember]? = nil, revision: RoomRevision) throws -> PrivateRoom { try PrivateRoom(id: id, title: title, visibility: visibility, hostID: hostID, members: members ?? self.members, revision: revision) }
}

public struct RoomChallenge: Codable, Equatable, Hashable, Sendable {
    public let id: ChallengeID; public let roomID: RoomID; public let capsule: RouteCapsule
    public let state: RoomChallengeState; public let revealState: BlindRevealState; public let guestRoutePass: GuestRoutePass
    public let startsAt: Date; public let endsAt: Date
    public init(id: ChallengeID, roomID: RoomID, capsule: RouteCapsule, state: RoomChallengeState, revealState: BlindRevealState, guestRoutePass: GuestRoutePass, startsAt: Date, endsAt: Date) throws {
        guard startsAt < endsAt else { throw RoomDataError.invalidChallenge }
        self.id = id; self.roomID = roomID; self.capsule = capsule; self.state = state; self.revealState = revealState; self.guestRoutePass = guestRoutePass; self.startsAt = startsAt; self.endsAt = endsAt
    }
}

public struct NormalizedCompletion: Codable, Equatable, Hashable, Sendable {
    public let id: CompletionID; public let roomID: RoomID; public let normalizedPath: NormalizedPath; public let completedAt: Date; public let message: String?
    public init(id: CompletionID, roomID: RoomID, normalizedPath: NormalizedPath, completedAt: Date, message: String?) throws {
        guard message.map({ $0.count <= 140 }) ?? true else { throw RoomDataError.invalidCompletion }
        self.id = id; self.roomID = roomID; self.normalizedPath = normalizedPath; self.completedAt = completedAt; self.message = message
    }
}

public struct RoomReaction: Codable, Equatable, Hashable, Sendable {
    public let id: ReactionID; public let completionID: CompletionID; public let emoji: RoomReactionEmoji
    public init(id: ReactionID, completionID: CompletionID, emoji: RoomReactionEmoji) { self.id = id; self.completionID = completionID; self.emoji = emoji }
}

public struct RoomRecap: Codable, Equatable, Hashable, Sendable {
    public let roomID: RoomID; public let revealState: BlindRevealState; public let completionIDs: [CompletionID]
    public init(roomID: RoomID, revealState: BlindRevealState, completionIDs: [CompletionID]) { self.roomID = roomID; self.revealState = revealState; self.completionIDs = completionIDs }
}

public struct RoomQuota: Codable, Equatable, Hashable, Sendable {
    public let isPro: Bool; public let activeRooms: Int
    public var maxActiveRooms: Int { isPro ? 10 : 1 }
    public init(isPro: Bool, activeRooms: Int) throws { guard activeRooms >= 0 else { throw RoomDataError.invalidRoom }; self.isPro = isPro; self.activeRooms = activeRooms }
    public var canCreate: Bool { activeRooms < maxActiveRooms }
}

public struct RoomInvitation: Codable, Equatable, Hashable, Sendable {
    public let room: PrivateRoom; public let expiresAt: Date; public let isCorrupted: Bool
    public init(room: PrivateRoom, expiresAt: Date, isCorrupted: Bool = false) { self.room = room; self.expiresAt = expiresAt; self.isCorrupted = isCorrupted }
}

public enum RoomMutation: Codable, Equatable, Hashable, Sendable { case completion(NormalizedCompletion), reaction(RoomReaction) }
public enum RoomSyncResult: Codable, Equatable, Hashable, Sendable { case confirmed(CompletionID, RoomRevision), pending(CompletionID), conflict(RoomRevision) }

public protocol RoomRepository: Sendable {
    func rooms() async throws -> [PrivateRoom]
    func invitation(_ invitation: RoomInvitation) async throws -> PrivateRoom
    func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom
    func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom
    func saveChallenge(_ challenge: RoomChallenge, expected: RoomRevision) async throws -> PrivateRoom
    func submit(_ completion: NormalizedCompletion, expected: RoomRevision) async throws -> RoomSyncResult
    func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomSyncResult
    func recap(roomID: RoomID) async throws -> RoomRecap
    func report(memberID: RoomMemberID, roomID: RoomID) async throws
    func block(memberID: RoomMemberID) async throws
}

public protocol RoomMutationQueue: Sendable { func enqueue(_ mutation: RoomMutation) async; func pending() async -> [RoomMutation] }
public actor InMemoryRoomMutationQueue: RoomMutationQueue {
    private var values: [RoomMutation] = []
    public init() {}
    public func enqueue(_ mutation: RoomMutation) { values.append(mutation) }
    public func pending() -> [RoomMutation] { values }
    public func drain() -> [RoomMutation] { defer { values.removeAll() }; return values }
}

public actor MockRoomRepository: RoomRepository {
    private var storedRooms: [RoomID: PrivateRoom]
    private var completions: [CompletionID: RoomSyncResult]
    private var challenges: [RoomID: RoomChallenge]
    private var blocked: Set<RoomMemberID>
    private var reported: Set<RoomMemberID>
    private let queue: InMemoryRoomMutationQueue
    private let now: Date
    public var offline: Bool
    public var iCloudAvailable: Bool

    public init(rooms: [PrivateRoom] = [], now: Date = Date(timeIntervalSince1970: 0), offline: Bool = false, iCloudAvailable: Bool = true, queue: InMemoryRoomMutationQueue = InMemoryRoomMutationQueue()) {
        self.storedRooms = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) }); self.completions = [:]; self.challenges = [:]; self.blocked = []; self.reported = []; self.queue = queue; self.now = now; self.offline = offline; self.iCloudAvailable = iCloudAvailable
    }
    public func rooms() async throws -> [PrivateRoom] { try availability(); return storedRooms.values.sorted { $0.title < $1.title } }
    public func invitation(_ invitation: RoomInvitation) async throws -> PrivateRoom {
        try availability(); if invitation.isCorrupted { throw RoomDataError.invitationCorrupted }; if invitation.expiresAt <= now { throw RoomDataError.invitationExpired }; return invitation.room
    }
    public func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom {
        try availability(); guard quota.canCreate else { throw RoomDataError.quotaExceeded }; storedRooms[room.id] = room; return room
    }
    public func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom {
        try availability(); guard !blocked.contains(member.id) else { throw RoomDataError.memberBlocked }; guard let room = storedRooms[roomID] else { throw RoomDataError.invalidRoom }; guard !room.members.contains(where: { $0.id == member.id }) else { return room }; guard room.members.count < 12 else { throw RoomDataError.roomFull }; let updated = try room.updating(members: room.members + [member], revision: RoomRevision(room.revision.value + 1)); storedRooms[roomID] = updated; return updated
    }
    public func saveChallenge(_ challenge: RoomChallenge, expected: RoomRevision) async throws -> PrivateRoom {
        try availability(); guard let room = storedRooms[challenge.roomID] else { throw RoomDataError.invalidRoom }; guard room.revision == expected else { throw RoomDataError.conflict(room.revision) }; challenges[challenge.roomID] = challenge; let updated = try room.updating(revision: RoomRevision(room.revision.value + 1)); storedRooms[room.id] = updated; return updated
    }
    public func submit(_ completion: NormalizedCompletion, expected: RoomRevision) async throws -> RoomSyncResult {
        if let prior = completions[completion.id] { return prior }
        guard let room = storedRooms[completion.roomID] else { throw RoomDataError.invalidRoom }; guard room.revision == expected else { return .conflict(room.revision) }
        if offline || !iCloudAvailable { await queue.enqueue(.completion(completion)); let pending: RoomSyncResult = .pending(completion.id); completions[completion.id] = pending; return pending }
        let revision = RoomRevision(room.revision.value + 1); let result: RoomSyncResult = .confirmed(completion.id, revision); completions[completion.id] = result; storedRooms[room.id] = try room.updating(revision: revision); return result
    }
    public func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomSyncResult {
        guard let room = storedRooms.values.first(where: { _ in completions[reaction.completionID] != nil }) else { throw RoomDataError.invalidReaction }; guard room.revision == expected else { return .conflict(room.revision) }; if offline || !iCloudAvailable { await queue.enqueue(.reaction(reaction)); return .pending(reaction.completionID) }; let revision = RoomRevision(room.revision.value + 1); storedRooms[room.id] = try room.updating(revision: revision); return .confirmed(reaction.completionID, revision)
    }
    public func recap(roomID: RoomID) async throws -> RoomRecap { try availability(); guard let challenge = challenges[roomID] else { throw RoomDataError.blindRevealUnavailable }; let ids = completions.compactMap { key, value in if case .confirmed = value { return key }; return nil }; return RoomRecap(roomID: roomID, revealState: challenge.revealState, completionIDs: challenge.revealState == .concealed ? [] : ids) }
    public func report(memberID: RoomMemberID, roomID: RoomID) async throws { try availability(); guard storedRooms[roomID] != nil else { throw RoomDataError.invalidRoom }; reported.insert(memberID) }
    public func block(memberID: RoomMemberID) async throws { try availability(); blocked.insert(memberID) }
    public func syncPending() async throws -> [RoomMutation] { try availability(); return await queue.drain() }
    private func availability() throws { if !iCloudAvailable { throw RoomDataError.iCloudUnavailable }; if offline { throw RoomDataError.offline } }
}
