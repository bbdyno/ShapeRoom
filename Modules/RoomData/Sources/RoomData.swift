import Foundation
import Domain

public struct RoomMemberID: Codable, Equatable, Hashable, Sendable { public let rawValue: UUID; public init(rawValue: UUID = UUID()) { self.rawValue = rawValue } }
public struct ChallengeID: Codable, Equatable, Hashable, Sendable { public let rawValue: UUID; public init(rawValue: UUID = UUID()) { self.rawValue = rawValue } }
public struct ReactionID: Codable, Equatable, Hashable, Sendable { public let rawValue: UUID; public init(rawValue: UUID = UUID()) { self.rawValue = rawValue } }
public struct RoomRevision: Codable, Equatable, Hashable, Sendable { public let value: Int; public init(_ value: Int = 0) { self.value = value } }

/// Stable profile identity supplied by a future FeatureAccount/MemberData module.
/// RoomData deliberately owns no authentication SDK or account persistence.
public struct RoomMemberSessionIdentity: Equatable, Hashable, Sendable {
    public let memberID: RoomMemberID
    /// Authentication-provider subject. This is local-only account metadata and
    /// must never be copied into a room, reaction, or CloudKit record.
    public let providerSubject: String?
    /// Public, app-scoped social identifier which may be shared with room members.
    public let socialProfileID: String
    /// Compatibility spelling for callers that predate the explicit boundary.
    public var profileID: String { socialProfileID }
    public let initials: String
    public init(memberID: RoomMemberID, profileID: String, initials: String) throws {
        try self.init(memberID: memberID, providerSubject: nil, socialProfileID: profileID, initials: initials)
    }
    public init(memberID: RoomMemberID, providerSubject: String?, socialProfileID: String, initials: String) throws {
        let subject = providerSubject?.trimmingCharacters(in: .whitespacesAndNewlines)
        let profile = socialProfileID.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = initials.trimmingCharacters(in: .whitespacesAndNewlines)
        guard subject.map({ !$0.isEmpty && $0.count <= 256 }) ?? true,
              !profile.isEmpty, profile.count <= 128, !label.isEmpty, label.count <= 8 else { throw RoomDataError.invalidMember }
        self.memberID = memberID; self.providerSubject = subject; self.socialProfileID = profile; self.initials = label
    }
}

/// Adapter boundary for FeatureAccount or MemberData. `nil` means signed out;
/// the legacy installation ID is never treated as an authenticated social identity.
public protocol RoomMemberSessionProviding: Sendable {
    func currentIdentity() async -> RoomMemberSessionIdentity?
}
public struct SignedOutRoomMemberSession: RoomMemberSessionProviding { public init() {} ; public func currentIdentity() async -> RoomMemberSessionIdentity? { nil } }
public struct StaticRoomMemberSession: RoomMemberSessionProviding {
    private let identity: RoomMemberSessionIdentity?
    public init(identity: RoomMemberSessionIdentity?) { self.identity = identity }
    public func currentIdentity() async -> RoomMemberSessionIdentity? { identity }
}
public enum RoomSensitiveStateEvent: Sendable { case logout, accountDeleted }
public protocol RoomSensitiveStateClearing: Sendable { func clearSensitiveState(for event: RoomSensitiveStateEvent) async throws }

public enum RoomMemberIdentityStore: Sendable {
    private static let key = "shaperoom.privateMemberID.v1"
    public static func current(defaults: UserDefaults = .standard) -> RoomMemberID {
        let rawID = defaults.string(forKey: key).flatMap(UUID.init(uuidString:)) ?? UUID()
        defaults.set(rawID.uuidString, forKey: key)
        return RoomMemberID(rawValue: rawID)
    }
}

public enum RoomMembershipRole: String, Codable, Equatable, Hashable, Sendable { case host, member }
public enum RoomVisibility: String, Codable, Equatable, Hashable, Sendable { case invitationOnly }
public enum RoomChallengeState: String, Codable, Equatable, Hashable, Sendable { case upcoming, active, joined, completed, closed }
public enum BlindRevealState: String, Codable, Equatable, Hashable, Sendable { case concealed, eligible, revealed }
public enum GuestRoutePass: String, Codable, Equatable, Hashable, Sendable { case notNeeded, granted }
public enum RoomRepeatCadence: String, Codable, Equatable, Hashable, Sendable { case weekly }
public enum RoomReactionEmoji: String, Codable, CaseIterable, Equatable, Hashable, Sendable { case clap = "👏", heart = "❤️", sparkles = "✨", fire = "🔥" }

public enum RoomDataError: Error, Equatable, Sendable {
    case invalidRoom, invalidMember, invalidChallenge, invalidCompletion, invalidReaction
    case invitationExpired, roomFull, memberBlocked, invitationCorrupted, quotaExceeded
    case duplicateCompletion, blindRevealUnavailable, conflict(RoomRevision)
    case offline, iCloudUnavailable, retryable, migrationRequired, unsupportedSchema, shareUnavailable, cancelled, persistenceFailed, authenticationRequired
}

/// A room member is intentionally represented by an opaque ID and a short local label.
/// Contact data and discoverability are deliberately outside RoomData.
public struct RoomMember: Codable, Equatable, Hashable, Sendable {
    public let id: RoomMemberID; public let role: RoomMembershipRole; public let initials: String; public let socialProfileID: String?
    /// Compatibility spelling for existing local snapshots and feature callers.
    public var profileID: String? { socialProfileID }
    public init(id: RoomMemberID, role: RoomMembershipRole, initials: String, socialProfileID: String? = nil) throws {
        let trimmed = initials.trimmingCharacters(in: .whitespacesAndNewlines)
        let profile = socialProfileID?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 8, profile.map({ !$0.isEmpty && $0.count <= 128 }) ?? true else { throw RoomDataError.invalidMember }
        self.id = id; self.role = role; self.initials = trimmed; self.socialProfileID = profile
    }
    public init(id: RoomMemberID, role: RoomMembershipRole, initials: String, profileID: String?) throws { try self.init(id: id, role: role, initials: initials, socialProfileID: profileID) }
    private enum CodingKeys: String, CodingKey { case id, role, initials, socialProfileID, profileID }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(id: values.decode(RoomMemberID.self, forKey: .id), role: values.decode(RoomMembershipRole.self, forKey: .role), initials: values.decode(String.self, forKey: .initials), socialProfileID: try values.decodeIfPresent(String.self, forKey: .socialProfileID) ?? values.decodeIfPresent(String.self, forKey: .profileID))
    }
    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id); try values.encode(role, forKey: .role); try values.encode(initials, forKey: .initials); try values.encodeIfPresent(socialProfileID, forKey: .socialProfileID)
    }
}

public struct PrivateRoom: Codable, Equatable, Hashable, Sendable {
    public let id: RoomID; public let title: String; public let visibility: RoomVisibility; public let hostID: RoomMemberID
    public let members: [RoomMember]; public let revision: RoomRevision
    public init(id: RoomID, title: String, visibility: RoomVisibility = .invitationOnly, hostID: RoomMemberID, members: [RoomMember], revision: RoomRevision = RoomRevision()) throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 80, (1...12).contains(members.count),
              members.contains(where: { $0.id == hostID && $0.role == .host }),
              Set(members.map(\.id)).count == members.count else { throw RoomDataError.invalidRoom }
        self.id = id; self.title = trimmed; self.visibility = visibility; self.hostID = hostID; self.members = members; self.revision = revision
    }
    public func updating(members: [RoomMember]? = nil, revision: RoomRevision) throws -> PrivateRoom {
        try PrivateRoom(id: id, title: title, visibility: visibility, hostID: hostID, members: members ?? self.members, revision: revision)
    }
}

public struct RoomChallenge: Codable, Equatable, Hashable, Sendable {
    public let id: ChallengeID; public let roomID: RoomID; public let capsule: RouteCapsule
    public let state: RoomChallengeState; public let revealState: BlindRevealState; public let guestRoutePass: GuestRoutePass
    public let repeatCadence: RoomRepeatCadence?
    public let startsAt: Date; public let endsAt: Date
    public init(id: ChallengeID, roomID: RoomID, capsule: RouteCapsule, state: RoomChallengeState, revealState: BlindRevealState, guestRoutePass: GuestRoutePass, startsAt: Date, endsAt: Date, repeatCadence: RoomRepeatCadence? = nil) throws {
        guard startsAt < endsAt else { throw RoomDataError.invalidChallenge }
        self.id = id; self.roomID = roomID; self.capsule = capsule; self.state = state; self.revealState = revealState; self.guestRoutePass = guestRoutePass; self.startsAt = startsAt; self.endsAt = endsAt; self.repeatCadence = repeatCadence
    }
}

/// A shareable route log contains normalized shape geometry only. It has no location,
/// elapsed GPS samples, route course, or live-presence fields.
public struct NormalizedCompletion: Codable, Equatable, Hashable, Sendable {
    public let id: CompletionID; public let roomID: RoomID; public let memberID: RoomMemberID?
    public let normalizedPath: NormalizedPath; public let completedAt: Date; public let message: String?
    public init(id: CompletionID, roomID: RoomID, memberID: RoomMemberID? = nil, normalizedPath: NormalizedPath, completedAt: Date, message: String?) throws {
        let trimmed = message?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.map({ $0.count <= 140 }) ?? true else { throw RoomDataError.invalidCompletion }
        self.id = id; self.roomID = roomID; self.memberID = memberID; self.normalizedPath = normalizedPath; self.completedAt = completedAt; self.message = trimmed?.isEmpty == true ? nil : trimmed
    }
}

public typealias NormalizedRouteLog = NormalizedCompletion

public struct RoomReaction: Codable, Equatable, Hashable, Sendable {
    public let id: ReactionID; public let completionID: CompletionID; public let emoji: RoomReactionEmoji
    public let memberID: RoomMemberID?; public let roomID: RoomID?; public let authorSocialProfileID: String?
    public var authorProfileID: String? { authorSocialProfileID }
    public init(id: ReactionID, completionID: CompletionID, emoji: RoomReactionEmoji, memberID: RoomMemberID? = nil, roomID: RoomID? = nil, authorSocialProfileID: String? = nil) {
        self.id = id; self.completionID = completionID; self.emoji = emoji; self.memberID = memberID; self.roomID = roomID; self.authorSocialProfileID = authorSocialProfileID?.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    public init(id: ReactionID, completionID: CompletionID, emoji: RoomReactionEmoji, memberID: RoomMemberID? = nil, roomID: RoomID? = nil, authorProfileID: String?) { self.init(id: id, completionID: completionID, emoji: emoji, memberID: memberID, roomID: roomID, authorSocialProfileID: authorProfileID) }
    private enum CodingKeys: String, CodingKey { case id, completionID, emoji, memberID, roomID, authorSocialProfileID, authorProfileID }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try values.decode(ReactionID.self, forKey: .id), completionID: try values.decode(CompletionID.self, forKey: .completionID), emoji: try values.decode(RoomReactionEmoji.self, forKey: .emoji), memberID: try values.decodeIfPresent(RoomMemberID.self, forKey: .memberID), roomID: try values.decodeIfPresent(RoomID.self, forKey: .roomID), authorSocialProfileID: try values.decodeIfPresent(String.self, forKey: .authorSocialProfileID) ?? values.decodeIfPresent(String.self, forKey: .authorProfileID))
    }
    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id); try values.encode(completionID, forKey: .completionID); try values.encode(emoji, forKey: .emoji); try values.encodeIfPresent(memberID, forKey: .memberID); try values.encodeIfPresent(roomID, forKey: .roomID); try values.encodeIfPresent(authorSocialProfileID, forKey: .authorSocialProfileID)
    }
}

/// The recap is a bounded group canvas, never a chat or an activity feed.
public struct RoomRecap: Codable, Equatable, Hashable, Sendable {
    public let roomID: RoomID; public let revealState: BlindRevealState
    public let completionIDs: [CompletionID]; public let routeLogs: [NormalizedRouteLog]; public let reactions: [RoomReaction]
    public init(roomID: RoomID, revealState: BlindRevealState, completionIDs: [CompletionID], routeLogs: [NormalizedRouteLog] = [], reactions: [RoomReaction] = []) {
        self.roomID = roomID; self.revealState = revealState; self.completionIDs = completionIDs; self.routeLogs = routeLogs; self.reactions = reactions
    }
}

public typealias GroupCanvasRecap = RoomRecap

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
    func challenge(roomID: RoomID) async throws -> RoomChallenge?
    func submit(_ completion: NormalizedCompletion, expected: RoomRevision) async throws -> RoomSyncResult
    func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomSyncResult
    func recap(roomID: RoomID) async throws -> RoomRecap
    func report(memberID: RoomMemberID, roomID: RoomID) async throws
    func block(memberID: RoomMemberID) async throws
    func mergeRemoteRooms(_ rooms: [PrivateRoom]) async throws
    func mergeRemoteChallenges(_ challenges: [RoomChallenge]) async throws
    func mergeRemoteCompletions(_ completions: [NormalizedCompletion]) async throws
    func mergeRemoteReactions(_ reactions: [RoomReaction]) async throws
}
public extension RoomRepository { func mergeRemoteRooms(_: [PrivateRoom]) async throws {}; func mergeRemoteChallenges(_: [RoomChallenge]) async throws {}; func mergeRemoteCompletions(_: [NormalizedCompletion]) async throws {}; func mergeRemoteReactions(_: [RoomReaction]) async throws {}; func challenge(roomID: RoomID) async throws -> RoomChallenge? { nil } }

public protocol RoomMutationQueue: Sendable { func enqueue(_ mutation: RoomMutation) async; func pending() async -> [RoomMutation] }
public actor InMemoryRoomMutationQueue: RoomMutationQueue {
    private var values: [RoomMutation] = []
    public init() {}
    public func enqueue(_ mutation: RoomMutation) { guard !values.contains(mutation) else { return }; values.append(mutation) }
    public func pending() -> [RoomMutation] { values }
    public func drain() -> [RoomMutation] { defer { values.removeAll() }; return values }
}

/// File-backed local storage used by runtime and tests. A nil URL is an isolated,
/// in-memory store; supplying a URL makes every successful mutation durable.
public actor LocalRoomRepository: RoomRepository, RoomSensitiveStateClearing {
    private struct Snapshot: Codable {
        var rooms: [PrivateRoom]; var challenges: [RoomChallenge]; var completions: [NormalizedCompletion]
        var reactions: [RoomReaction]; var pending: [RoomMutation]; var blocked: [RoomMemberID]; var reported: [RoomMemberID]
    }

    private var storedRooms: [RoomID: PrivateRoom]
    private var challenges: [RoomID: RoomChallenge]
    private var completions: [CompletionID: NormalizedCompletion]
    private var reactions: [ReactionID: RoomReaction]
    private var pending: [RoomMutation]
    private var blocked: Set<RoomMemberID>
    private var reported: Set<RoomMemberID>
    private let fileURL: URL?
    private var online: Bool
    private let now: @Sendable () -> Date

    public init(rooms: [PrivateRoom] = [], challenges initialChallenges: [RoomChallenge] = [], completions initialCompletions: [NormalizedCompletion] = [], reactions initialReactions: [RoomReaction] = [], fileURL: URL? = nil, online: Bool = true, now: @escaping @Sendable () -> Date = { Date() }) {
        self.fileURL = fileURL; self.online = online; self.now = now
        if let fileURL, let data = try? Data(contentsOf: fileURL), let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) {
            self.storedRooms = Dictionary(uniqueKeysWithValues: snapshot.rooms.map { ($0.id, $0) })
            self.challenges = Dictionary(uniqueKeysWithValues: snapshot.challenges.map { ($0.roomID, $0) })
            self.completions = Dictionary(uniqueKeysWithValues: snapshot.completions.map { ($0.id, $0) })
            self.reactions = Dictionary(uniqueKeysWithValues: snapshot.reactions.map { ($0.id, $0) })
            self.pending = snapshot.pending; self.blocked = Set(snapshot.blocked); self.reported = Set(snapshot.reported)
        } else {
            self.storedRooms = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) }); self.challenges = Dictionary(uniqueKeysWithValues: initialChallenges.map { ($0.roomID, $0) }); self.completions = Dictionary(uniqueKeysWithValues: initialCompletions.map { ($0.id, $0) }); self.reactions = Dictionary(uniqueKeysWithValues: initialReactions.map { ($0.id, $0) }); self.pending = []; self.blocked = []; self.reported = []
        }
    }
    /// Compatibility initializer for deterministic tests that model an offline iCloud boundary.
    public init(rooms: [PrivateRoom] = [], offline: Bool, iCloudAvailable: Bool = true, fileURL: URL? = nil, now: @escaping @Sendable () -> Date = { Date() }) {
        self.init(rooms: rooms, fileURL: fileURL, online: !offline && iCloudAvailable, now: now)
    }

    public func setOnline(_ value: Bool) { online = value }
    public func clearSensitiveState(for event: RoomSensitiveStateEvent) throws {
        // A logout/account deletion must not leave private room membership, local
        // completion artwork, safety actions, or queued mutations on this device.
        storedRooms.removeAll(); challenges.removeAll(); completions.removeAll(); reactions.removeAll(); pending.removeAll(); blocked.removeAll(); reported.removeAll()
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
    }
    public func mergeRemoteRooms(_ rooms: [PrivateRoom]) async throws {
        for room in rooms { storedRooms[room.id] = room }
        try persist()
    }
    public func mergeRemoteChallenges(_ values: [RoomChallenge]) async throws {
        for challenge in values where storedRooms[challenge.roomID] != nil { challenges[challenge.roomID] = challenge }
        try persist()
    }
    public func mergeRemoteCompletions(_ values: [NormalizedCompletion]) async throws {
        for completion in values where storedRooms[completion.roomID] != nil { completions[completion.id] = completion }
        try persist()
    }
    public func mergeRemoteReactions(_ values: [RoomReaction]) async throws {
        for reaction in values {
            guard let completion = completions[reaction.completionID], reaction.roomID == nil || reaction.roomID == completion.roomID else { continue }
            reactions[reaction.id] = reaction
        }
        try persist()
    }
    public func rooms() -> [PrivateRoom] { storedRooms.values.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending } }
    public func invitation(_ invitation: RoomInvitation) throws -> PrivateRoom {
        if invitation.isCorrupted { throw RoomDataError.invitationCorrupted }
        if invitation.expiresAt <= now() { throw RoomDataError.invitationExpired }
        return invitation.room
    }
    public func create(_ room: PrivateRoom, quota: RoomQuota) throws -> PrivateRoom {
        guard quota.canCreate else { throw RoomDataError.quotaExceeded }; storedRooms[room.id] = room; try persist(); return room
    }
    public func join(roomID: RoomID, member: RoomMember) throws -> PrivateRoom {
        guard !blocked.contains(member.id) else { throw RoomDataError.memberBlocked }
        guard let room = storedRooms[roomID] else { throw RoomDataError.invalidRoom }
        guard !room.members.contains(where: { $0.id == member.id }) else { return room }
        guard room.members.count < 12 else { throw RoomDataError.roomFull }
        let updated = try room.updating(members: room.members + [member], revision: RoomRevision(room.revision.value + 1)); storedRooms[roomID] = updated; try persist(); return updated
    }
    public func saveChallenge(_ challenge: RoomChallenge, expected: RoomRevision) throws -> PrivateRoom {
        guard let room = storedRooms[challenge.roomID] else { throw RoomDataError.invalidRoom }
        guard room.revision == expected else { throw RoomDataError.conflict(room.revision) }
        challenges[challenge.roomID] = challenge
        let updated = try room.updating(revision: RoomRevision(room.revision.value + 1)); storedRooms[room.id] = updated; try persist(); return updated
    }
    public func challenge(roomID: RoomID) async throws -> RoomChallenge? { challenges[roomID] }
    public func submit(_ completion: NormalizedCompletion, expected: RoomRevision) throws -> RoomSyncResult {
        if completions[completion.id] != nil { return pending.contains(.completion(completion)) ? .pending(completion.id) : .confirmed(completion.id, storedRooms[completion.roomID]?.revision ?? expected) }
        guard let room = storedRooms[completion.roomID] else { throw RoomDataError.invalidRoom }
        guard room.revision == expected else { return .conflict(room.revision) }
        completions[completion.id] = completion
        if !online { pending.append(.completion(completion)); try persist(); return .pending(completion.id) }
        let revision = RoomRevision(room.revision.value + 1); storedRooms[room.id] = try room.updating(revision: revision); try persist(); return .confirmed(completion.id, revision)
    }
    public func react(_ reaction: RoomReaction, expected: RoomRevision) throws -> RoomSyncResult {
        if reactions[reaction.id] != nil, let completion = completions[reaction.completionID] { return pending.contains(.reaction(reaction)) ? .pending(completion.id) : .confirmed(completion.id, storedRooms[completion.roomID]?.revision ?? expected) }
        guard let completion = completions[reaction.completionID], let room = storedRooms[completion.roomID] else { throw RoomDataError.invalidReaction }
        guard reaction.roomID == nil || reaction.roomID == completion.roomID else { throw RoomDataError.invalidReaction }
        if let memberID = reaction.memberID {
            guard let member = room.members.first(where: { $0.id == memberID }), reaction.authorProfileID == nil || reaction.authorProfileID == member.profileID else { throw RoomDataError.invalidReaction }
        }
        guard room.revision == expected else { return .conflict(room.revision) }
        reactions[reaction.id] = reaction
        if !online { pending.append(.reaction(reaction)); try persist(); return .pending(completion.id) }
        let revision = RoomRevision(room.revision.value + 1); storedRooms[room.id] = try room.updating(revision: revision); try persist(); return .confirmed(completion.id, revision)
    }
    public func recap(roomID: RoomID) throws -> RoomRecap {
        guard storedRooms[roomID] != nil, let challenge = challenges[roomID] else { throw RoomDataError.blindRevealUnavailable }
        guard challenge.revealState != .concealed else { return RoomRecap(roomID: roomID, revealState: .concealed, completionIDs: []) }
        let logs = completions.values.filter { $0.roomID == roomID }.sorted { $0.completedAt < $1.completedAt }
        let ids = logs.map(\.id); let idsSet = Set(ids)
        return RoomRecap(roomID: roomID, revealState: challenge.revealState, completionIDs: ids, routeLogs: logs, reactions: reactions.values.filter { idsSet.contains($0.completionID) })
    }
    public func report(memberID: RoomMemberID, roomID: RoomID) throws { guard storedRooms[roomID] != nil else { throw RoomDataError.invalidRoom }; reported.insert(memberID); try persist() }
    public func block(memberID: RoomMemberID) throws { blocked.insert(memberID); try persist() }
    public func isReported(_ memberID: RoomMemberID) -> Bool { reported.contains(memberID) }
    public func isBlocked(_ memberID: RoomMemberID) -> Bool { blocked.contains(memberID) }
    public func pendingMutations() -> [RoomMutation] { pending }
    public func syncPending() throws -> [RoomMutation] {
        guard online else { throw RoomDataError.offline }
        let values = pending; pending.removeAll(); try persist(); return values
    }
    public func reloadFromDisk() throws {
        guard let fileURL else { return }
        do {
            let snapshot = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: fileURL))
            storedRooms = Dictionary(uniqueKeysWithValues: snapshot.rooms.map { ($0.id, $0) }); challenges = Dictionary(uniqueKeysWithValues: snapshot.challenges.map { ($0.roomID, $0) }); completions = Dictionary(uniqueKeysWithValues: snapshot.completions.map { ($0.id, $0) }); reactions = Dictionary(uniqueKeysWithValues: snapshot.reactions.map { ($0.id, $0) }); pending = snapshot.pending; blocked = Set(snapshot.blocked); reported = Set(snapshot.reported)
        } catch { throw RoomDataError.persistenceFailed }
    }
    private func persist() throws {
        guard let fileURL else { return }
        let snapshot = Snapshot(rooms: Array(storedRooms.values), challenges: Array(challenges.values), completions: Array(completions.values), reactions: Array(reactions.values), pending: pending, blocked: Array(blocked), reported: Array(reported))
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(snapshot).write(to: fileURL, options: .atomic)
        } catch { throw RoomDataError.persistenceFailed }
    }
}

public typealias MockRoomRepository = LocalRoomRepository

/// Factory for runtime-local stores and explicit demo fixtures.
public enum RoomRepositoryFactory {
    /// The operational default is intentionally empty. Demo fixtures must be
    /// requested explicitly through `localSeeded` or `DemoRoomRepository`.
    public static func local(fileURL: URL? = nil) -> LocalRoomRepository { LocalRoomRepository(fileURL: fileURL) }

    /// Stable per-public-profile local store location. The profile value is
    /// never placed in a filename, so filesystem metadata cannot reveal it.
    public static func local(forSocialProfileID socialProfileID: String, baseDirectory: URL) throws -> LocalRoomRepository {
        LocalRoomRepository(fileURL: try accountFileURL(forSocialProfileID: socialProfileID, baseDirectory: baseDirectory))
    }

    public static func accountFileURL(forSocialProfileID socialProfileID: String, baseDirectory: URL) throws -> URL {
        let profile = socialProfileID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !profile.isEmpty, profile.count <= 128 else { throw RoomDataError.invalidMember }
        return baseDirectory.appendingPathComponent("accounts", isDirectory: true).appendingPathComponent("rooms-\(fnv1a64(profile)).json")
    }

    private static func fnv1a64(_ value: String) -> String {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in value.utf8 { hash ^= UInt64(byte); hash &*= 1_099_511_628_211 }
        return String(hash, radix: 16)
    }

    /// Deterministic fixture used only by tests, previews, and explicit demo mode.
    public static func localSeeded(fileURL: URL? = nil, now: Date = Date(timeIntervalSince1970: 1_725_000_000)) -> LocalRoomRepository {
        let hostID = RoomMemberID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000001")!)
        let friendID = RoomMemberID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000002")!)
        let thirdID = RoomMemberID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000003")!)
        let secondHostID = RoomMemberID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000004")!)
        let fifthID = RoomMemberID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000005")!)
        let sixthID = RoomMemberID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000006")!)
        let roomID = RoomID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000010")!)
        let upcomingRoomID = RoomID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000011")!)
        let members = [
            try! RoomMember(id: hostID, role: .host, initials: "MJ"),
            try! RoomMember(id: friendID, role: .member, initials: "AR"),
            try! RoomMember(id: thirdID, role: .member, initials: "LN")
        ]
        let upcomingMembers = [
            try! RoomMember(id: secondHostID, role: .host, initials: "SK"),
            try! RoomMember(id: fifthID, role: .member, initials: "HT"),
            try! RoomMember(id: sixthID, role: .member, initials: "JC")
        ]
        let rooms = [
            try! PrivateRoom(id: roomID, title: "Weekend Heart", hostID: hostID, members: members, revision: RoomRevision(4)),
            try! PrivateRoom(id: upcomingRoomID, title: "Sunrise Star", hostID: secondHostID, members: upcomingMembers, revision: RoomRevision(1))
        ]
        let path = try! NormalizedPath(strokes: [try! NormalizedStroke(
            id: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000020")!,
            points: [
                try! NormalizedPoint(x: 0.2, y: 0.7),
                try! NormalizedPoint(x: 0.5, y: 0.25),
                try! NormalizedPoint(x: 0.8, y: 0.7)
            ]
        )])
        let capsule = try! RouteCapsule(
            shapeID: ShapeID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000030")!),
            routeID: RouteID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000040")!),
            normalizedPath: path,
            estimatedDistanceMeters: 4_200
        )
        let challenges = [
            try! RoomChallenge(id: ChallengeID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000050")!), roomID: roomID, capsule: capsule, state: .active, revealState: .revealed, guestRoutePass: .granted, startsAt: now.addingTimeInterval(-86_400), endsAt: now.addingTimeInterval(172_800)),
            try! RoomChallenge(id: ChallengeID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000051")!), roomID: upcomingRoomID, capsule: capsule, state: .upcoming, revealState: .concealed, guestRoutePass: .notNeeded, startsAt: now.addingTimeInterval(86_400), endsAt: now.addingTimeInterval(259_200))
        ]
        let completion = try! NormalizedCompletion(
            id: CompletionID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000060")!),
            roomID: roomID,
            memberID: friendID,
            normalizedPath: path,
            completedAt: now.addingTimeInterval(-1_800),
            message: "A bright finish"
        )
        let reaction = RoomReaction(
            id: ReactionID(rawValue: UUID(uuidString: "8DBD3D59-4BB7-49A1-B8C1-000000000070")!),
            completionID: completion.id,
            emoji: .sparkles,
            memberID: hostID,
            roomID: roomID
        )
        return LocalRoomRepository(
            rooms: rooms,
            challenges: challenges,
            completions: [completion],
            reactions: [reaction],
            fileURL: fileURL,
            online: true,
            now: { now }
        )
    }
}

/// Rich deterministic content for previews, UI tests, and offline demo mode.
public actor DemoRoomRepository: RoomRepository {
    private let storage: LocalRoomRepository
    public init(now: Date = Date(timeIntervalSince1970: 1_725_000_000)) {
        storage = RoomRepositoryFactory.localSeeded(now: now)
    }
    public func rooms() async throws -> [PrivateRoom] { await storage.rooms() }
    public func invitation(_ invitation: RoomInvitation) async throws -> PrivateRoom { try await storage.invitation(invitation) }
    public func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom { try await storage.create(room, quota: quota) }
    public func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom { try await storage.join(roomID: roomID, member: member) }
    public func saveChallenge(_ challenge: RoomChallenge, expected: RoomRevision) async throws -> PrivateRoom { try await storage.saveChallenge(challenge, expected: expected) }
    public func submit(_ completion: NormalizedCompletion, expected: RoomRevision) async throws -> RoomSyncResult { try await storage.submit(completion, expected: expected) }
    public func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomSyncResult { try await storage.react(reaction, expected: expected) }
    public func recap(roomID: RoomID) async throws -> RoomRecap { try await storage.recap(roomID: roomID) }
    public func report(memberID: RoomMemberID, roomID: RoomID) async throws { try await storage.report(memberID: memberID, roomID: roomID) }
    public func block(memberID: RoomMemberID) async throws { try await storage.block(memberID: memberID) }
    public func mergeRemoteRooms(_ rooms: [PrivateRoom]) async throws { try await storage.mergeRemoteRooms(rooms) }
}
