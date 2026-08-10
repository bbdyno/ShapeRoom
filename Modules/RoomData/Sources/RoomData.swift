import Foundation
import Domain

public struct RoomMemberID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}

public struct ChallengeID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}

public struct ReactionID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}

public struct RoomRevision: Codable, Equatable, Hashable, Sendable, Comparable {
    public let value: Int
    public static let zero = try! RoomRevision()

    public init(_ value: Int = 0) throws {
        guard value >= 0 else { throw RoomDataError.invalidRevision }
        self.value = value
    }

    public static func < (lhs: RoomRevision, rhs: RoomRevision) -> Bool { lhs.value < rhs.value }
    public func next() throws -> RoomRevision { try RoomRevision(value + 1) }

    private enum CodingKeys: String, CodingKey { case value }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(values.decode(Int.self, forKey: .value))
    }
}

public enum RoomMembershipRole: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case host
    case member
}

public enum RoomMembershipState: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case active
    case left
}

public enum RoomAvatarStyle: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case orbit
    case wave
    case spark
    case leaf
}

public enum RoomVisibility: String, Codable, Equatable, Hashable, Sendable {
    case invitationOnly
}

public enum RoomChallengeState: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case scheduled
    case active
    case completed
    case revealed
    case archived
}

public enum RoomRevealMode: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case blind
    case immediate
}

public enum RoomResultVisibility: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case concealed
    case visible
}

public enum GuestRoutePass: String, Codable, Equatable, Hashable, Sendable {
    case notGranted
    case granted
}

public enum RoomRepeatCadence: String, Codable, Equatable, Hashable, Sendable {
    case none
    case weekly
}

public enum RoomScheduleBand: String, Codable, Equatable, Hashable, Sendable {
    case scheduledWindow
    case activeWindow
    case endedWindow
}

public enum RoomReactionEmoji: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case clap = "👏"
    case heart = "❤️"
    case sparkles = "✨"
    case fire = "🔥"
}

public enum RoomCompletionBand: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case completed
    case completedRecently
}

public enum RoomDistanceBand: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case short
    case medium
    case long
}

public enum RoomReportReason: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case safety
    case harassment
    case inappropriateResult
}

public enum RoomReportStatus: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case pending
    case sent
    case failed
}

public enum RoomProfanityDecision: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case allowed
    case flagged
    case unavailable
}

public enum RoomDataError: Error, Equatable, Sendable {
    case invalidRoom
    case invalidMember
    case invalidChallenge
    case invalidResult
    case invalidReaction
    case invalidInvitation
    case invalidRevision
    case invitationExpired
    case invitationRevoked
    case invitationMalformed
    case invitationAlreadyJoined
    case roomFull
    case memberBlocked
    case quotaExceeded
    case hostOnly
    case memberWriteDenied
    case invalidTransition
    case revealUnavailable
    case resultNotVisible
    case duplicateResult
    case duplicateReaction
    case moderationFlagged
    case moderationUnavailable
    case conflict(RoomRevision)
    case iCloudNoAccount
    case iCloudUnavailable
    case iCloudPermissionDenied
    case offline
    case retryable
    case cancellation
    case migrationRequired
    case budgetExceeded
    case roomMutationReserved
}

private enum RoomValidation {
    static func trimmed(_ value: String, maximum: Int) throws -> String {
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty, result.count <= maximum, !result.contains("\n") else { throw RoomDataError.invalidMember }
        return result
    }

    static func optionalLine(_ value: String?, maximum: Int, failure: RoomDataError) throws -> String? {
        guard let value else { return nil }
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard result.count <= maximum, !result.contains("\n") else { throw failure }
        return result.isEmpty ? nil : result
    }

    static func opaque(_ value: String, maximum: Int = 128) throws -> String {
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        guard !result.isEmpty, result.count <= maximum,
              result.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { throw RoomDataError.invalidMember }
        return result
    }
}

/// A local-profile-scoped room snapshot. It contains no account-provider or
/// searchable identity information.
public struct RoomProfileProjection: Codable, Equatable, Hashable, Sendable {
    public let opaqueProfileID: String
    public let nickname: String
    public let avatarStyle: RoomAvatarStyle
    public let language: String

    public init(opaqueProfileID: String, nickname: String, avatarStyle: RoomAvatarStyle, language: String) throws {
        self.opaqueProfileID = try RoomValidation.opaque(opaqueProfileID)
        self.nickname = try RoomValidation.trimmed(nickname, maximum: 32)
        self.avatarStyle = avatarStyle
        self.language = try RoomValidation.trimmed(language, maximum: 16)
    }

    private enum CodingKeys: String, CodingKey { case opaqueProfileID, nickname, avatarStyle, language }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            opaqueProfileID: values.decode(String.self, forKey: .opaqueProfileID),
            nickname: values.decode(String.self, forKey: .nickname),
            avatarStyle: values.decode(RoomAvatarStyle.self, forKey: .avatarStyle),
            language: values.decode(String.self, forKey: .language)
        )
    }
}

public struct RoomMember: Codable, Equatable, Hashable, Sendable {
    public let id: RoomMemberID
    public let projection: RoomProfileProjection
    public let role: RoomMembershipRole
    public let state: RoomMembershipState

    public init(id: RoomMemberID, projection: RoomProfileProjection, role: RoomMembershipRole, state: RoomMembershipState = .active) {
        self.id = id
        self.projection = projection
        self.role = role
        self.state = state
    }

    private enum CodingKeys: String, CodingKey { case id, projection, role, state }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try values.decode(RoomMemberID.self, forKey: .id),
            projection: try values.decode(RoomProfileProjection.self, forKey: .projection),
            role: try values.decode(RoomMembershipRole.self, forKey: .role),
            state: try values.decode(RoomMembershipState.self, forKey: .state)
        )
    }
}

public struct PrivateRoom: Codable, Equatable, Hashable, Sendable {
    public let id: RoomID
    public let title: String
    public let visibility: RoomVisibility
    public let hostID: RoomMemberID
    public let members: [RoomMember]
    public let revision: RoomRevision
    public let archived: Bool

    public init(
        id: RoomID,
        title: String,
        visibility: RoomVisibility = .invitationOnly,
        hostID: RoomMemberID,
        members: [RoomMember],
        revision: RoomRevision = .zero,
        archived: Bool = false
    ) throws {
        let result = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty, result.count <= 80,
              (1...12).contains(members.count),
              Set(members.map(\.id)).count == members.count,
              members.filter({ $0.role == .host && $0.state == .active }).count == 1,
              members.contains(where: { $0.id == hostID && $0.role == .host && $0.state == .active }) else {
            throw RoomDataError.invalidRoom
        }
        self.id = id
        self.title = result
        self.visibility = visibility
        self.hostID = hostID
        self.members = members
        self.revision = revision
        self.archived = archived
    }

    public func updating(members: [RoomMember]? = nil, revision: RoomRevision, archived: Bool? = nil) throws -> PrivateRoom {
        try PrivateRoom(
            id: id,
            title: title,
            visibility: visibility,
            hostID: hostID,
            members: members ?? self.members,
            revision: revision,
            archived: archived ?? self.archived
        )
    }

    private enum CodingKeys: String, CodingKey { case id, title, visibility, hostID, members, revision, archived }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: values.decode(RoomID.self, forKey: .id),
            title: values.decode(String.self, forKey: .title),
            visibility: values.decode(RoomVisibility.self, forKey: .visibility),
            hostID: values.decode(RoomMemberID.self, forKey: .hostID),
            members: values.decode([RoomMember].self, forKey: .members),
            revision: values.decode(RoomRevision.self, forKey: .revision),
            archived: values.decode(Bool.self, forKey: .archived)
        )
    }
}

public struct RoomChallenge: Codable, Equatable, Hashable, Sendable {
    public let id: ChallengeID
    public let roomID: RoomID
    public let shapeSpec: ShapeSpec
    public let state: RoomChallengeState
    public let revealMode: RoomRevealMode
    public let guestRoutePass: GuestRoutePass
    public let repeatCadence: RoomRepeatCadence
    public let scheduleBand: RoomScheduleBand
    public let revision: RoomRevision

    public init(
        id: ChallengeID,
        roomID: RoomID,
        shapeSpec: ShapeSpec,
        state: RoomChallengeState = .scheduled,
        revealMode: RoomRevealMode,
        guestRoutePass: GuestRoutePass,
        repeatCadence: RoomRepeatCadence = .none,
        scheduleBand: RoomScheduleBand = .scheduledWindow,
        revision: RoomRevision = .zero
    ) throws {
        guard !(state == .scheduled && scheduleBand == .endedWindow) else { throw RoomDataError.invalidChallenge }
        self.id = id
        self.roomID = roomID
        self.shapeSpec = shapeSpec
        self.state = state
        self.revealMode = revealMode
        self.guestRoutePass = guestRoutePass
        self.repeatCadence = repeatCadence
        self.scheduleBand = scheduleBand
        self.revision = revision
    }

    public func transitioning(to next: RoomChallengeState) throws -> RoomChallenge {
        let permitted: Bool
        switch (state, next) {
        case (_, _) where state == next: permitted = true
        case (.scheduled, .active), (.active, .completed), (.completed, .revealed), (.revealed, .archived): permitted = true
        default: permitted = false
        }
        guard permitted else { throw RoomDataError.invalidTransition }
        return try RoomChallenge(
            id: id,
            roomID: roomID,
            shapeSpec: shapeSpec,
            state: next,
            revealMode: revealMode,
            guestRoutePass: guestRoutePass,
            repeatCadence: repeatCadence,
            scheduleBand: next == .active ? .activeWindow : (next == .scheduled ? .scheduledWindow : .endedWindow),
            revision: revision.next()
        )
    }

    private enum CodingKeys: String, CodingKey { case id, roomID, shapeSpec, state, revealMode, guestRoutePass, repeatCadence, scheduleBand, revision }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: values.decode(ChallengeID.self, forKey: .id),
            roomID: values.decode(RoomID.self, forKey: .roomID),
            shapeSpec: values.decode(ShapeSpec.self, forKey: .shapeSpec),
            state: values.decode(RoomChallengeState.self, forKey: .state),
            revealMode: values.decode(RoomRevealMode.self, forKey: .revealMode),
            guestRoutePass: values.decode(GuestRoutePass.self, forKey: .guestRoutePass),
            repeatCadence: values.decode(RoomRepeatCadence.self, forKey: .repeatCadence),
            scheduleBand: values.decode(RoomScheduleBand.self, forKey: .scheduleBand),
            revision: values.decode(RoomRevision.self, forKey: .revision)
        )
    }
}

public struct RoomPublishedResultView: Codable, Equatable, Hashable, Sendable {
    public let opaqueResultID: String
    public let roomID: RoomID
    public let challengeID: ChallengeID
    public let memberID: RoomMemberID
    public let normalizedArtwork: NormalizedPath
    public let completionBand: RoomCompletionBand
    public let visibility: RoomResultVisibility
    public let message: String?
    public let revision: RoomRevision

    public init(
        opaqueResultID: String,
        roomID: RoomID,
        challengeID: ChallengeID,
        memberID: RoomMemberID,
        normalizedArtwork: NormalizedPath,
        completionBand: RoomCompletionBand,
        visibility: RoomResultVisibility,
        message: String?,
        revision: RoomRevision = .zero
    ) throws {
        self.opaqueResultID = try RoomValidation.opaque(opaqueResultID)
        self.roomID = roomID
        self.challengeID = challengeID
        self.memberID = memberID
        self.normalizedArtwork = normalizedArtwork
        self.completionBand = completionBand
        self.visibility = visibility
        self.message = try RoomValidation.optionalLine(message, maximum: 140, failure: .invalidResult)
        self.revision = revision
    }

    public func changingVisibility(to value: RoomResultVisibility) throws -> RoomPublishedResultView {
        try RoomPublishedResultView(
            opaqueResultID: opaqueResultID,
            roomID: roomID,
            challengeID: challengeID,
            memberID: memberID,
            normalizedArtwork: normalizedArtwork,
            completionBand: completionBand,
            visibility: value,
            message: message,
            revision: revision.next()
        )
    }

    private enum CodingKeys: String, CodingKey { case opaqueResultID, roomID, challengeID, memberID, normalizedArtwork, completionBand, visibility, message, revision }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            opaqueResultID: values.decode(String.self, forKey: .opaqueResultID),
            roomID: values.decode(RoomID.self, forKey: .roomID),
            challengeID: values.decode(ChallengeID.self, forKey: .challengeID),
            memberID: values.decode(RoomMemberID.self, forKey: .memberID),
            normalizedArtwork: values.decode(NormalizedPath.self, forKey: .normalizedArtwork),
            completionBand: values.decode(RoomCompletionBand.self, forKey: .completionBand),
            visibility: values.decode(RoomResultVisibility.self, forKey: .visibility),
            message: values.decodeIfPresent(String.self, forKey: .message),
            revision: values.decode(RoomRevision.self, forKey: .revision)
        )
    }
}

public struct RoomReaction: Codable, Equatable, Hashable, Sendable {
    public let id: ReactionID
    public let roomID: RoomID
    public let challengeID: ChallengeID
    public let opaqueResultID: String
    public let memberID: RoomMemberID
    public let emoji: RoomReactionEmoji
    public let message: String?
    public let revision: RoomRevision

    public init(
        id: ReactionID,
        roomID: RoomID,
        challengeID: ChallengeID,
        opaqueResultID: String,
        memberID: RoomMemberID,
        emoji: RoomReactionEmoji,
        message: String? = nil,
        revision: RoomRevision = .zero
    ) throws {
        self.id = id
        self.roomID = roomID
        self.challengeID = challengeID
        self.opaqueResultID = try RoomValidation.opaque(opaqueResultID)
        self.memberID = memberID
        self.emoji = emoji
        self.message = try RoomValidation.optionalLine(message, maximum: 140, failure: .invalidReaction)
        self.revision = revision
    }

    private enum CodingKeys: String, CodingKey { case id, roomID, challengeID, opaqueResultID, memberID, emoji, message, revision }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: values.decode(ReactionID.self, forKey: .id),
            roomID: values.decode(RoomID.self, forKey: .roomID),
            challengeID: values.decode(ChallengeID.self, forKey: .challengeID),
            opaqueResultID: values.decode(String.self, forKey: .opaqueResultID),
            memberID: values.decode(RoomMemberID.self, forKey: .memberID),
            emoji: values.decode(RoomReactionEmoji.self, forKey: .emoji),
            message: values.decodeIfPresent(String.self, forKey: .message),
            revision: values.decode(RoomRevision.self, forKey: .revision)
        )
    }
}

public struct RoomRecap: Codable, Equatable, Hashable, Sendable {
    public let roomID: RoomID
    public let challengeID: ChallengeID
    public let revealed: Bool
    public let memberCount: Int
    public let submittedCount: Int
    public let resultIDs: [String]
    public let distanceBands: [RoomDistanceBand]
    public let themeVersion: Int

    public init(
        roomID: RoomID,
        challengeID: ChallengeID,
        revealed: Bool,
        memberCount: Int,
        submittedCount: Int,
        resultIDs: [String],
        distanceBands: [RoomDistanceBand],
        themeVersion: Int
    ) throws {
        guard (0...12).contains(memberCount), (0...12).contains(submittedCount),
              resultIDs.count == submittedCount, resultIDs.count <= 12,
              distanceBands.count <= 12, themeVersion >= 1 else { throw RoomDataError.invalidRoom }
        self.roomID = roomID
        self.challengeID = challengeID
        self.revealed = revealed
        self.memberCount = memberCount
        self.submittedCount = submittedCount
        self.resultIDs = try resultIDs.map { try RoomValidation.opaque($0) }
        self.distanceBands = distanceBands
        self.themeVersion = themeVersion
    }

    private enum CodingKeys: String, CodingKey { case roomID, challengeID, revealed, memberCount, submittedCount, resultIDs, distanceBands, themeVersion }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            roomID: values.decode(RoomID.self, forKey: .roomID),
            challengeID: values.decode(ChallengeID.self, forKey: .challengeID),
            revealed: values.decode(Bool.self, forKey: .revealed),
            memberCount: values.decode(Int.self, forKey: .memberCount),
            submittedCount: values.decode(Int.self, forKey: .submittedCount),
            resultIDs: values.decode([String].self, forKey: .resultIDs),
            distanceBands: values.decode([RoomDistanceBand].self, forKey: .distanceBands),
            themeVersion: values.decode(Int.self, forKey: .themeVersion)
        )
    }
}

public struct RoomQuota: Codable, Equatable, Hashable, Sendable {
    public let isPro: Bool
    public let activeRooms: Int

    public init(isPro: Bool, activeRooms: Int) throws {
        guard activeRooms >= 0 else { throw RoomDataError.invalidRoom }
        self.isPro = isPro
        self.activeRooms = activeRooms
    }

    public var maximumActiveRooms: Int { isPro ? 10 : 1 }
    public var canCreate: Bool { activeRooms < maximumActiveRooms }
}

public struct RoomInvitation: Codable, Equatable, Hashable, Sendable {
    public let opaqueInvitationID: String
    public let roomID: RoomID
    public let hostMemberID: RoomMemberID
    public let title: String
    public let expiresAtTick: Int
    public let revoked: Bool

    public init(opaqueInvitationID: String, roomID: RoomID, hostMemberID: RoomMemberID, title: String, expiresAtTick: Int, revoked: Bool = false) throws {
        guard expiresAtTick >= 0 else { throw RoomDataError.invalidInvitation }
        self.opaqueInvitationID = try RoomValidation.opaque(opaqueInvitationID)
        self.roomID = roomID
        self.hostMemberID = hostMemberID
        let result = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty, result.count <= 80 else { throw RoomDataError.invalidInvitation }
        self.title = result
        self.expiresAtTick = expiresAtTick
        self.revoked = revoked
    }

    private enum CodingKeys: String, CodingKey { case opaqueInvitationID, roomID, hostMemberID, title, expiresAtTick, revoked }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            opaqueInvitationID: values.decode(String.self, forKey: .opaqueInvitationID),
            roomID: values.decode(RoomID.self, forKey: .roomID),
            hostMemberID: values.decode(RoomMemberID.self, forKey: .hostMemberID),
            title: values.decode(String.self, forKey: .title),
            expiresAtTick: values.decode(Int.self, forKey: .expiresAtTick),
            revoked: values.decode(Bool.self, forKey: .revoked)
        )
    }
}

public enum RoomAccessOperation: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case create
    case invitePreview
    case acceptInvite
    case join
    case refresh
    case publish
    case react
    case report
}

public enum RoomAccessGuidance: String, Codable, Equatable, Hashable, Sendable {
    case retry
    case openSettings
    case signInToICloud
}

public enum RoomAccessState: Codable, Equatable, Hashable, Sendable {
    case ready
    case noICloudAccount(RoomAccessGuidance)
    case iCloudUnavailable(RoomAccessGuidance)
    case permissionDenied(RoomAccessGuidance)

    public var error: RoomDataError? {
        switch self {
        case .ready: nil
        case .noICloudAccount: .iCloudNoAccount
        case .iCloudUnavailable: .iCloudUnavailable
        case .permissionDenied: .iCloudPermissionDenied
        }
    }
}

public protocol RoomAccessGating: Sendable {
    func state(for operation: RoomAccessOperation) async -> RoomAccessState
}

public struct StaticRoomAccessGate: RoomAccessGating {
    private let value: RoomAccessState
    public init(_ value: RoomAccessState = .ready) { self.value = value }
    public func state(for operation: RoomAccessOperation) async -> RoomAccessState { value }
}

public protocol RoomClock: Sendable {
    func currentTick() async -> Int
}

public struct FixedRoomClock: RoomClock {
    private let tick: Int
    public init(tick: Int) { self.tick = max(0, tick) }
    public func currentTick() async -> Int { tick }
}

public protocol RoomProfanityFiltering: Sendable {
    func evaluate(_ message: String) async -> RoomProfanityDecision
}

public struct AllowAllRoomProfanityFilter: RoomProfanityFiltering {
    public init() {}
    public func evaluate(_ message: String) async -> RoomProfanityDecision { .allowed }
}

public protocol RoomIDSource: Sendable {
    func nextMemberID() async -> RoomMemberID
    func nextChallengeID() async -> ChallengeID
    func nextReactionID() async -> ReactionID
}

public actor FixedRoomIDSource: RoomIDSource {
    private var members: [RoomMemberID]
    private var challenges: [ChallengeID]
    private var reactions: [ReactionID]
    private let fallbackMember: RoomMemberID
    private let fallbackChallenge: ChallengeID
    private let fallbackReaction: ReactionID

    public init(
        members: [RoomMemberID] = [RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!)],
        challenges: [ChallengeID] = [ChallengeID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!)],
        reactions: [ReactionID] = [ReactionID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!)]
    ) {
        self.members = members
        self.challenges = challenges
        self.reactions = reactions
        self.fallbackMember = members.last ?? RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!)
        self.fallbackChallenge = challenges.last ?? ChallengeID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!)
        self.fallbackReaction = reactions.last ?? ReactionID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!)
    }

    public func nextMemberID() -> RoomMemberID { members.isEmpty ? fallbackMember : members.removeFirst() }
    public func nextChallengeID() -> ChallengeID { challenges.isEmpty ? fallbackChallenge : challenges.removeFirst() }
    public func nextReactionID() -> ReactionID { reactions.isEmpty ? fallbackReaction : reactions.removeFirst() }
}

public enum RoomPendingOperationKind: String, Codable, Equatable, Hashable, Sendable {
    case reaction
    case report
    case refresh
}

public struct RoomPendingOperation: Codable, Equatable, Hashable, Sendable {
    public let opaqueOperationID: String
    public let roomID: RoomID
    public let kind: RoomPendingOperationKind
    public let sequence: Int

    public init(opaqueOperationID: String, roomID: RoomID, kind: RoomPendingOperationKind, sequence: Int) throws {
        guard sequence >= 0 else { throw RoomDataError.invalidRoom }
        self.opaqueOperationID = try RoomValidation.opaque(opaqueOperationID)
        self.roomID = roomID
        self.kind = kind
        self.sequence = sequence
    }
}

public protocol RoomRepository: Sendable {
    func rooms() async throws -> [PrivateRoom]
    func validateCreate(_ room: PrivateRoom, quota: RoomQuota) async throws
    func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom
    func previewInvite(_ invitation: RoomInvitation) async throws -> RoomInvitation
    func previewInvitationAcceptance(_ invitation: RoomInvitation, member: RoomMember) async throws -> PrivateRoom
    func acceptInvite(_ invitation: RoomInvitation, member: RoomMember) async throws -> PrivateRoom
    func previewJoin(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom
    func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom
    func rollbackMembership(from current: PrivateRoom, to previous: PrivateRoom) async throws
    func validateChallengeSave(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision) async throws
    func saveChallenge(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision) async throws -> PrivateRoom
    func previewChallengeTransition(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID) async throws -> RoomChallenge
    func transitionChallenge(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID) async throws -> RoomChallenge
    func rollbackChallengeTransition(from current: RoomChallenge, to previous: RoomChallenge) async throws
    func challenge(roomID: RoomID) async throws -> RoomChallenge?
    func applyPublishedResult(_ result: RoomPublishedResultView) async throws -> RoomPublishedResultView
    func visibleResults(roomID: RoomID, for member: RoomMemberID) async throws -> [RoomPublishedResultView]
    func reveal(roomID: RoomID, by actor: RoomMemberID) async throws -> RoomChallenge
    func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomRevision
    func recap(roomID: RoomID) async throws -> RoomRecap
    func report(memberID: RoomMemberID, roomID: RoomID, reason: RoomReportReason) async throws -> RoomReportStatus
    func block(memberID: RoomMemberID) async throws
    func archive(roomID: RoomID, by actor: RoomMemberID) async throws -> PrivateRoom
    func pendingOperations() async -> [RoomPendingOperation]
    func mergeRemoteRooms(_ rooms: [PrivateRoom]) async throws
    func mergeRemoteChallenges(_ challenges: [RoomChallenge]) async throws
    func mergeRemoteResults(_ results: [RoomPublishedResultView]) async throws
    func mergeRemoteReactions(_ reactions: [RoomReaction]) async throws
    func clearRoomSensitiveData() async
}

/// An opaque, actor-issued authorization to mutate exactly one room while a
/// cross-actor CloudKit transaction is suspended. Callers cannot use a lease
/// for another room, and release is idempotent so every transaction exit can
/// deterministically clear its reservation.
public struct RoomMutationLease: Equatable, Hashable, Sendable {
    public let roomID: RoomID
    public let opaqueLeaseID: String

    init(roomID: RoomID, opaqueLeaseID: String) throws {
        self.roomID = roomID
        self.opaqueLeaseID = try RoomValidation.opaque(opaqueLeaseID)
    }
}

/// RoomData transaction boundary used by CloudData. While a lease is active,
/// ordinary same-room mutations reject; only the lease-authorized commit or
/// compensation methods below can alter that room.
public protocol RoomMutationLeasing: Sendable {
    func reserveRoomMutation(roomID: RoomID) async throws -> RoomMutationLease
    func releaseRoomMutation(_ lease: RoomMutationLease) async
    func create(_ room: PrivateRoom, quota: RoomQuota, lease: RoomMutationLease) async throws -> PrivateRoom
    func acceptInvite(_ invitation: RoomInvitation, member: RoomMember, lease: RoomMutationLease) async throws -> PrivateRoom
    func join(roomID: RoomID, member: RoomMember, lease: RoomMutationLease) async throws -> PrivateRoom
    func rollbackMembership(from current: PrivateRoom, to previous: PrivateRoom, lease: RoomMutationLease) async throws
    func saveChallenge(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision, lease: RoomMutationLease) async throws -> PrivateRoom
    func transitionChallenge(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID, lease: RoomMutationLease) async throws -> RoomChallenge
    func rollbackChallengeTransition(from current: RoomChallenge, to previous: RoomChallenge, lease: RoomMutationLease) async throws
    func applyPublishedResult(_ result: RoomPublishedResultView, lease: RoomMutationLease) async throws -> RoomPublishedResultView
    func react(_ reaction: RoomReaction, expected: RoomRevision, lease: RoomMutationLease) async throws -> RoomRevision
    func report(memberID: RoomMemberID, roomID: RoomID, reason: RoomReportReason, lease: RoomMutationLease) async throws -> RoomReportStatus
    func mergeRemoteRooms(_ rooms: [PrivateRoom], lease: RoomMutationLease) async throws
    func mergeRemoteChallenges(_ challenges: [RoomChallenge], lease: RoomMutationLease) async throws
    func mergeRemoteResults(_ results: [RoomPublishedResultView], lease: RoomMutationLease) async throws
    func mergeRemoteReactions(_ reactions: [RoomReaction], lease: RoomMutationLease) async throws
}

public extension RoomRepository {
    func mergeRemoteRooms(_: [PrivateRoom]) async throws {}
    func mergeRemoteChallenges(_: [RoomChallenge]) async throws {}
    func mergeRemoteResults(_: [RoomPublishedResultView]) async throws {}
    func mergeRemoteReactions(_: [RoomReaction]) async throws {}
}

/// Isolated local/cache implementation. It never performs transport I/O and it
/// never turns a local action into a claim of remote synchronization.
public actor LocalRoomRepository: RoomRepository, RoomMutationLeasing {
    private var storedRooms: [RoomID: PrivateRoom]
    private var challenges: [RoomID: RoomChallenge]
    private var results: [String: RoomPublishedResultView]
    private var reactions: [ReactionID: RoomReaction]
    private var blocked: Set<RoomMemberID>
    private var reports: [RoomMemberID: RoomReportStatus]
    private var pending: [RoomPendingOperation]
    private let accessGate: any RoomAccessGating
    private let clock: any RoomClock
    private let profanityFilter: any RoomProfanityFiltering
    private var nextSequence: Int
    private var roomMutationLeases: [RoomID: RoomMutationLease]
    private var nextLeaseSequence: Int

    public init(
        rooms: [PrivateRoom] = [],
        challenges: [RoomChallenge] = [],
        results: [RoomPublishedResultView] = [],
        reactions: [RoomReaction] = [],
        accessGate: any RoomAccessGating = StaticRoomAccessGate(),
        clock: any RoomClock = FixedRoomClock(tick: 0),
        profanityFilter: any RoomProfanityFiltering = AllowAllRoomProfanityFilter()
    ) {
        self.storedRooms = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) })
        self.challenges = Dictionary(uniqueKeysWithValues: challenges.map { ($0.roomID, $0) })
        self.results = Dictionary(uniqueKeysWithValues: results.map { ($0.opaqueResultID, $0) })
        self.reactions = Dictionary(uniqueKeysWithValues: reactions.map { ($0.id, $0) })
        self.blocked = []
        self.reports = [:]
        self.pending = []
        self.accessGate = accessGate
        self.clock = clock
        self.profanityFilter = profanityFilter
        self.nextSequence = 0
        self.roomMutationLeases = [:]
        self.nextLeaseSequence = 0
    }

    public func rooms() -> [PrivateRoom] {
        storedRooms.values.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    public func validateCreate(_ room: PrivateRoom, quota: RoomQuota) async throws {
        try await requireAccess(.create)
        guard quota.canCreate else { throw RoomDataError.quotaExceeded }
        guard storedRooms[room.id] == nil else { throw RoomDataError.conflict(storedRooms[room.id]!.revision) }
    }

    public func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom {
        try requireUnreserved(room.id)
        try await validateCreate(room, quota: quota)
        guard storedRooms[room.id] == nil else { return room }
        storedRooms[room.id] = room
        return room
    }

    public func create(_ room: PrivateRoom, quota: RoomQuota, lease: RoomMutationLease) async throws -> PrivateRoom {
        try requireLease(lease, for: room.id)
        try await validateCreate(room, quota: quota)
        guard storedRooms[room.id] == nil else { return room }
        storedRooms[room.id] = room
        return room
    }

    public func previewInvite(_ invitation: RoomInvitation) async throws -> RoomInvitation {
        try await requireAccess(.invitePreview)
        guard !invitation.revoked else { throw RoomDataError.invitationRevoked }
        let currentTick = await clock.currentTick()
        guard invitation.expiresAtTick > currentTick else { throw RoomDataError.invitationExpired }
        guard storedRooms[invitation.roomID] != nil else { throw RoomDataError.invitationMalformed }
        return invitation
    }

    public func previewInvitationAcceptance(_ invitation: RoomInvitation, member: RoomMember) async throws -> PrivateRoom {
        try await requireAccess(.acceptInvite)
        _ = try await previewInviteWithoutGate(invitation)
        guard !blocked.contains(member.id), !blocked.contains(invitation.hostMemberID) else { throw RoomDataError.memberBlocked }
        guard let room = storedRooms[invitation.roomID] else { throw RoomDataError.invitationMalformed }
        if room.members.contains(where: { $0.id == member.id }) { return room }
        return try appending(member: member, to: room)
    }

    public func acceptInvite(_ invitation: RoomInvitation, member: RoomMember) async throws -> PrivateRoom {
        let changed = try await previewInvitationAcceptance(invitation, member: member)
        try requireUnreserved(changed.id)
        storedRooms[changed.id] = changed
        return changed
    }

    public func acceptInvite(_ invitation: RoomInvitation, member: RoomMember, lease: RoomMutationLease) async throws -> PrivateRoom {
        try requireLease(lease, for: invitation.roomID)
        let changed = try await previewInvitationAcceptance(invitation, member: member)
        try requireLease(lease, for: changed.id)
        storedRooms[changed.id] = changed
        return changed
    }

    public func previewJoin(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom {
        try await requireAccess(.join)
        guard !blocked.contains(member.id), let room = storedRooms[roomID] else {
            throw blocked.contains(member.id) ? RoomDataError.memberBlocked : RoomDataError.invalidRoom
        }
        if room.members.contains(where: { $0.id == member.id }) { return room }
        return try appending(member: member, to: room)
    }

    public func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom {
        let changed = try await previewJoin(roomID: roomID, member: member)
        try requireUnreserved(changed.id)
        storedRooms[changed.id] = changed
        return changed
    }

    public func join(roomID: RoomID, member: RoomMember, lease: RoomMutationLease) async throws -> PrivateRoom {
        try requireLease(lease, for: roomID)
        let changed = try await previewJoin(roomID: roomID, member: member)
        try requireLease(lease, for: changed.id)
        storedRooms[changed.id] = changed
        return changed
    }

    public func rollbackMembership(from current: PrivateRoom, to previous: PrivateRoom) throws {
        try requireUnreserved(current.id)
        try applyMembershipRollback(from: current, to: previous)
    }

    public func rollbackMembership(from current: PrivateRoom, to previous: PrivateRoom, lease: RoomMutationLease) throws {
        try requireLease(lease, for: current.id)
        try applyMembershipRollback(from: current, to: previous)
    }

    private func applyMembershipRollback(from current: PrivateRoom, to previous: PrivateRoom) throws {
        guard current.id == previous.id else {
            throw RoomDataError.conflict(storedRooms[current.id]?.revision ?? current.revision)
        }
        if storedRooms[current.id] == previous { return }
        guard storedRooms[current.id] == current else {
            throw RoomDataError.conflict(storedRooms[current.id]?.revision ?? current.revision)
        }
        storedRooms[current.id] = previous
    }

    public func validateChallengeSave(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision) throws {
        guard let room = storedRooms[challenge.roomID] else { throw RoomDataError.invalidRoom }
        guard room.hostID == actor else { throw RoomDataError.hostOnly }
        guard room.revision == expected else { throw RoomDataError.conflict(room.revision) }
        if let current = challenges[challenge.roomID], current.id != challenge.id, current.state != .archived {
            throw RoomDataError.invalidChallenge
        }
    }

    public func saveChallenge(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision) async throws -> PrivateRoom {
        try requireUnreserved(challenge.roomID)
        try validateChallengeSave(challenge, by: actor, expected: expected)
        guard let room = storedRooms[challenge.roomID] else { throw RoomDataError.invalidRoom }
        challenges[challenge.roomID] = challenge
        let changed = try room.updating(revision: room.revision.next())
        storedRooms[room.id] = changed
        return changed
    }

    public func saveChallenge(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision, lease: RoomMutationLease) async throws -> PrivateRoom {
        try requireLease(lease, for: challenge.roomID)
        try validateChallengeSave(challenge, by: actor, expected: expected)
        guard let room = storedRooms[challenge.roomID] else { throw RoomDataError.invalidRoom }
        challenges[challenge.roomID] = challenge
        let changed = try room.updating(revision: room.revision.next())
        storedRooms[room.id] = changed
        return changed
    }

    public func previewChallengeTransition(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID) throws -> RoomChallenge {
        guard let room = storedRooms[roomID], room.hostID == actor else { throw RoomDataError.hostOnly }
        guard let current = challenges[roomID] else { throw RoomDataError.invalidChallenge }
        return try current.transitioning(to: state)
    }

    public func transitionChallenge(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID) async throws -> RoomChallenge {
        try requireUnreserved(roomID)
        let changed = try previewChallengeTransition(roomID: roomID, to: state, by: actor)
        challenges[roomID] = changed
        return changed
    }

    public func transitionChallenge(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID, lease: RoomMutationLease) async throws -> RoomChallenge {
        try requireLease(lease, for: roomID)
        let changed = try previewChallengeTransition(roomID: roomID, to: state, by: actor)
        challenges[roomID] = changed
        return changed
    }

    public func rollbackChallengeTransition(from current: RoomChallenge, to previous: RoomChallenge) throws {
        try requireUnreserved(current.roomID)
        try applyChallengeTransitionRollback(from: current, to: previous)
    }

    public func rollbackChallengeTransition(from current: RoomChallenge, to previous: RoomChallenge, lease: RoomMutationLease) throws {
        try requireLease(lease, for: current.roomID)
        try applyChallengeTransitionRollback(from: current, to: previous)
    }

    private func applyChallengeTransitionRollback(from current: RoomChallenge, to previous: RoomChallenge) throws {
        guard current.roomID == previous.roomID, current.id == previous.id else {
            throw RoomDataError.conflict(challenges[current.roomID]?.revision ?? current.revision)
        }
        if challenges[current.roomID] == previous { return }
        guard challenges[current.roomID] == current else {
            throw RoomDataError.conflict(challenges[current.roomID]?.revision ?? current.revision)
        }
        challenges[current.roomID] = previous
    }

    public func challenge(roomID: RoomID) -> RoomChallenge? { challenges[roomID] }

    public func applyPublishedResult(_ result: RoomPublishedResultView) throws -> RoomPublishedResultView {
        try requireUnreserved(result.roomID)
        return try storePublishedResult(result)
    }

    public func applyPublishedResult(_ result: RoomPublishedResultView, lease: RoomMutationLease) throws -> RoomPublishedResultView {
        try requireLease(lease, for: result.roomID)
        return try storePublishedResult(result)
    }

    private func storePublishedResult(_ result: RoomPublishedResultView) throws -> RoomPublishedResultView {
        guard let room = storedRooms[result.roomID],
              room.members.contains(where: { $0.id == result.memberID && $0.state == .active }),
              let challenge = challenges[result.roomID], challenge.id == result.challengeID,
              challenge.state == .active || challenge.state == .completed || challenge.state == .revealed else {
            throw RoomDataError.invalidResult
        }
        if let existing = results[result.opaqueResultID] {
            guard existing == result else { throw RoomDataError.duplicateResult }
            return existing
        }
        let memberCount = results.values.filter { $0.challengeID == result.challengeID }.count
        guard memberCount < 12 else { throw RoomDataError.budgetExceeded }
        let correctedVisibility: RoomResultVisibility = challenge.revealMode == .blind && challenge.state != .revealed ? .concealed : .visible
        let stored = try result.changingVisibility(to: correctedVisibility)
        results[stored.opaqueResultID] = stored
        return stored
    }

    public func visibleResults(roomID: RoomID, for member: RoomMemberID) throws -> [RoomPublishedResultView] {
        guard let challenge = challenges[roomID] else { throw RoomDataError.invalidChallenge }
        let revealComplete = challenge.state == .revealed || challenge.state == .archived
        return try results.values
            .filter {
                $0.roomID == roomID
                    && $0.challengeID == challenge.id
                    && !blocked.contains($0.memberID)
            }
            .filter { value in
                challenge.revealMode == .blind && !revealComplete
                    ? value.memberID == member
                    : true
            }
            .sorted { $0.opaqueResultID < $1.opaqueResultID }
            .map { value in
                revealComplete && value.visibility != .visible
                    ? try value.changingVisibility(to: .visible)
                    : value
            }
    }

    public func reveal(roomID: RoomID, by actor: RoomMemberID) async throws -> RoomChallenge {
        try requireUnreserved(roomID)
        guard let room = storedRooms[roomID], room.hostID == actor else { throw RoomDataError.hostOnly }
        guard let current = challenges[roomID], current.state == .completed else { throw RoomDataError.revealUnavailable }
        let changed = try current.transitioning(to: .revealed)
        challenges[roomID] = changed
        for value in results.values where value.roomID == roomID {
            results[value.opaqueResultID] = try value.changingVisibility(to: .visible)
        }
        return changed
    }

    public func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomRevision {
        try await requireAccess(.react)
        try requireUnreserved(reaction.roomID)
        guard let room = storedRooms[reaction.roomID], room.revision == expected else {
            if let room = storedRooms[reaction.roomID] { throw RoomDataError.conflict(room.revision) }
            throw RoomDataError.invalidRoom
        }
        guard room.members.contains(where: { $0.id == reaction.memberID && $0.state == .active }), !blocked.contains(reaction.memberID) else {
            throw RoomDataError.memberWriteDenied
        }
        guard let result = results[reaction.opaqueResultID], result.challengeID == reaction.challengeID,
              let challenge = challenges[reaction.roomID],
              result.visibility == .visible || challenge.state == .revealed || challenge.state == .archived,
              !blocked.contains(result.memberID) else { throw RoomDataError.resultNotVisible }
        if let message = reaction.message {
            switch await profanityFilter.evaluate(message) {
            case .allowed: break
            case .flagged: throw RoomDataError.moderationFlagged
            case .unavailable: throw RoomDataError.moderationUnavailable
            }
        }
        if let existing = reactions[reaction.id] {
            guard existing == reaction else { throw RoomDataError.duplicateReaction }
            return room.revision
        }
        guard reactions.values.filter({ $0.opaqueResultID == reaction.opaqueResultID }).count < 12 else { throw RoomDataError.budgetExceeded }
        try requireUnreserved(reaction.roomID)
        reactions[reaction.id] = reaction
        let changed = try room.updating(revision: room.revision.next())
        storedRooms[room.id] = changed
        return changed.revision
    }

    public func react(_ reaction: RoomReaction, expected: RoomRevision, lease: RoomMutationLease) async throws -> RoomRevision {
        try requireLease(lease, for: reaction.roomID)
        try await requireAccess(.react)
        guard let room = storedRooms[reaction.roomID], room.revision == expected else {
            if let room = storedRooms[reaction.roomID] { throw RoomDataError.conflict(room.revision) }
            throw RoomDataError.invalidRoom
        }
        guard room.members.contains(where: { $0.id == reaction.memberID && $0.state == .active }), !blocked.contains(reaction.memberID) else {
            throw RoomDataError.memberWriteDenied
        }
        guard let result = results[reaction.opaqueResultID], result.challengeID == reaction.challengeID,
              let challenge = challenges[reaction.roomID],
              result.visibility == .visible || challenge.state == .revealed || challenge.state == .archived,
              !blocked.contains(result.memberID) else { throw RoomDataError.resultNotVisible }
        if let message = reaction.message {
            switch await profanityFilter.evaluate(message) {
            case .allowed: break
            case .flagged: throw RoomDataError.moderationFlagged
            case .unavailable: throw RoomDataError.moderationUnavailable
            }
        }
        if let existing = reactions[reaction.id] {
            guard existing == reaction else { throw RoomDataError.duplicateReaction }
            return room.revision
        }
        guard reactions.values.filter({ $0.opaqueResultID == reaction.opaqueResultID }).count < 12 else { throw RoomDataError.budgetExceeded }
        try requireLease(lease, for: reaction.roomID)
        reactions[reaction.id] = reaction
        let changed = try room.updating(revision: room.revision.next())
        storedRooms[room.id] = changed
        return changed.revision
    }

    public func recap(roomID: RoomID) throws -> RoomRecap {
        guard let room = storedRooms[roomID], let challenge = challenges[roomID] else { throw RoomDataError.invalidRoom }
        guard challenge.state == .revealed || challenge.state == .archived else { throw RoomDataError.revealUnavailable }
        let visible = results.values
            .filter {
                $0.roomID == roomID
                    && $0.challengeID == challenge.id
                    && !blocked.contains($0.memberID)
            }
            .sorted { $0.opaqueResultID < $1.opaqueResultID }
        return try RoomRecap(
            roomID: roomID,
            challengeID: challenge.id,
            revealed: true,
            memberCount: room.members.filter({ $0.state == .active }).count,
            submittedCount: visible.count,
            resultIDs: visible.map(\.opaqueResultID),
            distanceBands: Array(repeating: .medium, count: visible.count),
            themeVersion: 1
        )
    }

    public func report(memberID: RoomMemberID, roomID: RoomID, reason: RoomReportReason) async throws -> RoomReportStatus {
        try await requireAccess(.report)
        try requireUnreserved(roomID)
        guard storedRooms[roomID] != nil else { throw RoomDataError.invalidRoom }
        reports[memberID] = .pending
        try enqueue(roomID: roomID, kind: .report)
        _ = reason
        return .pending
    }

    public func report(memberID: RoomMemberID, roomID: RoomID, reason: RoomReportReason, lease: RoomMutationLease) async throws -> RoomReportStatus {
        try requireLease(lease, for: roomID)
        try await requireAccess(.report)
        guard storedRooms[roomID] != nil else { throw RoomDataError.invalidRoom }
        reports[memberID] = .pending
        try enqueue(roomID: roomID, kind: .report)
        _ = reason
        return .pending
    }

    public func block(memberID: RoomMemberID) {
        blocked.insert(memberID)
    }

    public func archive(roomID: RoomID, by actor: RoomMemberID) throws -> PrivateRoom {
        try requireUnreserved(roomID)
        guard let room = storedRooms[roomID], room.hostID == actor else { throw RoomDataError.hostOnly }
        let changed = try room.updating(revision: room.revision.next(), archived: true)
        storedRooms[roomID] = changed
        return changed
    }

    public func pendingOperations() -> [RoomPendingOperation] { pending.sorted { $0.sequence < $1.sequence } }

    public func mergeRemoteRooms(_ values: [PrivateRoom]) throws {
        try values.forEach { try requireUnreserved($0.id) }
        for value in values {
            if let current = storedRooms[value.id], current.revision > value.revision { continue }
            storedRooms[value.id] = value
        }
    }

    public func mergeRemoteChallenges(_ values: [RoomChallenge]) throws {
        try values.forEach { try requireUnreserved($0.roomID) }
        for value in values where storedRooms[value.roomID] != nil {
            if let current = challenges[value.roomID], current.revision > value.revision { continue }
            challenges[value.roomID] = value
        }
    }

    public func mergeRemoteResults(_ values: [RoomPublishedResultView]) throws {
        try values.forEach { try requireUnreserved($0.roomID) }
        for value in values { _ = try applyPublishedResult(value) }
    }

    public func mergeRemoteReactions(_ values: [RoomReaction]) throws {
        try values.forEach { try requireUnreserved($0.roomID) }
        for value in values where results[value.opaqueResultID]?.visibility == .visible {
            reactions[value.id] = value
        }
    }

    public func mergeRemoteRooms(_ values: [PrivateRoom], lease: RoomMutationLease) throws {
        try values.forEach { try requireLease(lease, for: $0.id) }
        for value in values {
            if let current = storedRooms[value.id], current.revision > value.revision { continue }
            storedRooms[value.id] = value
        }
    }

    public func mergeRemoteChallenges(_ values: [RoomChallenge], lease: RoomMutationLease) throws {
        try values.forEach { try requireLease(lease, for: $0.roomID) }
        for value in values where storedRooms[value.roomID] != nil {
            if let current = challenges[value.roomID], current.revision > value.revision { continue }
            challenges[value.roomID] = value
        }
    }

    public func mergeRemoteResults(_ values: [RoomPublishedResultView], lease: RoomMutationLease) throws {
        try values.forEach { try requireLease(lease, for: $0.roomID) }
        for value in values { _ = try applyPublishedResult(value, lease: lease) }
    }

    public func mergeRemoteReactions(_ values: [RoomReaction], lease: RoomMutationLease) throws {
        try values.forEach { try requireLease(lease, for: $0.roomID) }
        for value in values where results[value.opaqueResultID]?.visibility == .visible {
            reactions[value.id] = value
        }
    }

    public func clearRoomSensitiveData() {
        guard roomMutationLeases.isEmpty else { return }
        storedRooms.removeAll()
        challenges.removeAll()
        results.removeAll()
        reactions.removeAll()
        blocked.removeAll()
        reports.removeAll()
        pending.removeAll()
        nextSequence = 0
    }

    public func reserveRoomMutation(roomID: RoomID) throws -> RoomMutationLease {
        guard roomMutationLeases[roomID] == nil else { throw RoomDataError.roomMutationReserved }
        let lease = try RoomMutationLease(roomID: roomID, opaqueLeaseID: "room-lease-\(nextLeaseSequence)")
        nextLeaseSequence += 1
        roomMutationLeases[roomID] = lease
        return lease
    }

    public func releaseRoomMutation(_ lease: RoomMutationLease) {
        guard roomMutationLeases[lease.roomID] == lease else { return }
        roomMutationLeases.removeValue(forKey: lease.roomID)
    }

    private func appending(member: RoomMember, to room: PrivateRoom) throws -> PrivateRoom {
        guard room.members.count < 12 else { throw RoomDataError.roomFull }
        return try room.updating(members: room.members + [member], revision: room.revision.next())
    }

    private func previewInviteWithoutGate(_ invitation: RoomInvitation) async throws -> RoomInvitation {
        guard !invitation.revoked else { throw RoomDataError.invitationRevoked }
        let currentTick = await clock.currentTick()
        guard invitation.expiresAtTick > currentTick else { throw RoomDataError.invitationExpired }
        return invitation
    }

    private func requireAccess(_ operation: RoomAccessOperation) async throws {
        if let error = await accessGate.state(for: operation).error { throw error }
    }

    private func requireUnreserved(_ roomID: RoomID) throws {
        guard roomMutationLeases[roomID] == nil else { throw RoomDataError.roomMutationReserved }
    }

    private func requireLease(_ lease: RoomMutationLease, for roomID: RoomID) throws {
        guard lease.roomID == roomID, roomMutationLeases[roomID] == lease else {
            throw RoomDataError.roomMutationReserved
        }
    }

    private func enqueue(roomID: RoomID, kind: RoomPendingOperationKind) throws {
        let operation = try RoomPendingOperation(
            opaqueOperationID: "local-\(nextSequence)",
            roomID: roomID,
            kind: kind,
            sequence: nextSequence
        )
        nextSequence += 1
        guard pending.count < 64 else { throw RoomDataError.budgetExceeded }
        pending.append(operation)
    }
}

/// Deterministic test/preview implementation. Its collaborators are injected;
/// it performs no transport, filesystem, wall-clock, or random-timing work.
public actor MockRoomRepository: RoomRepository, RoomMutationLeasing {
    private let storage: LocalRoomRepository
    public let idSource: any RoomIDSource
    private var nextLeasedChallengeSaveError: RoomDataError?
    private var nextLeasedPublishedResultError: RoomDataError?

    public init(
        rooms: [PrivateRoom] = [],
        challenges: [RoomChallenge] = [],
        results: [RoomPublishedResultView] = [],
        reactions: [RoomReaction] = [],
        accessState: RoomAccessState = .ready,
        tick: Int = 1,
        profanityFilter: any RoomProfanityFiltering = AllowAllRoomProfanityFilter(),
        idSource: any RoomIDSource = FixedRoomIDSource()
    ) {
        self.storage = LocalRoomRepository(
            rooms: rooms,
            challenges: challenges,
            results: results,
            reactions: reactions,
            accessGate: StaticRoomAccessGate(accessState),
            clock: FixedRoomClock(tick: tick),
            profanityFilter: profanityFilter
        )
        self.idSource = idSource
        self.nextLeasedChallengeSaveError = nil
        self.nextLeasedPublishedResultError = nil
    }

    public func rooms() async throws -> [PrivateRoom] { await storage.rooms() }
    public func validateCreate(_ room: PrivateRoom, quota: RoomQuota) async throws { try await storage.validateCreate(room, quota: quota) }
    public func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom { try await storage.create(room, quota: quota) }
    public func create(_ room: PrivateRoom, quota: RoomQuota, lease: RoomMutationLease) async throws -> PrivateRoom { try await storage.create(room, quota: quota, lease: lease) }
    public func previewInvite(_ invitation: RoomInvitation) async throws -> RoomInvitation { try await storage.previewInvite(invitation) }
    public func previewInvitationAcceptance(_ invitation: RoomInvitation, member: RoomMember) async throws -> PrivateRoom { try await storage.previewInvitationAcceptance(invitation, member: member) }
    public func acceptInvite(_ invitation: RoomInvitation, member: RoomMember) async throws -> PrivateRoom { try await storage.acceptInvite(invitation, member: member) }
    public func acceptInvite(_ invitation: RoomInvitation, member: RoomMember, lease: RoomMutationLease) async throws -> PrivateRoom { try await storage.acceptInvite(invitation, member: member, lease: lease) }
    public func previewJoin(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom { try await storage.previewJoin(roomID: roomID, member: member) }
    public func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom { try await storage.join(roomID: roomID, member: member) }
    public func join(roomID: RoomID, member: RoomMember, lease: RoomMutationLease) async throws -> PrivateRoom { try await storage.join(roomID: roomID, member: member, lease: lease) }
    public func rollbackMembership(from current: PrivateRoom, to previous: PrivateRoom) async throws { try await storage.rollbackMembership(from: current, to: previous) }
    public func rollbackMembership(from current: PrivateRoom, to previous: PrivateRoom, lease: RoomMutationLease) async throws { try await storage.rollbackMembership(from: current, to: previous, lease: lease) }
    public func validateChallengeSave(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision) async throws { try await storage.validateChallengeSave(challenge, by: actor, expected: expected) }
    public func saveChallenge(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision) async throws -> PrivateRoom { try await storage.saveChallenge(challenge, by: actor, expected: expected) }
    public func saveChallenge(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision, lease: RoomMutationLease) async throws -> PrivateRoom {
        if let error = nextLeasedChallengeSaveError {
            nextLeasedChallengeSaveError = nil
            throw error
        }
        return try await storage.saveChallenge(challenge, by: actor, expected: expected, lease: lease)
    }
    public func previewChallengeTransition(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID) async throws -> RoomChallenge { try await storage.previewChallengeTransition(roomID: roomID, to: state, by: actor) }
    public func transitionChallenge(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID) async throws -> RoomChallenge { try await storage.transitionChallenge(roomID: roomID, to: state, by: actor) }
    public func transitionChallenge(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID, lease: RoomMutationLease) async throws -> RoomChallenge { try await storage.transitionChallenge(roomID: roomID, to: state, by: actor, lease: lease) }
    public func rollbackChallengeTransition(from current: RoomChallenge, to previous: RoomChallenge) async throws { try await storage.rollbackChallengeTransition(from: current, to: previous) }
    public func rollbackChallengeTransition(from current: RoomChallenge, to previous: RoomChallenge, lease: RoomMutationLease) async throws { try await storage.rollbackChallengeTransition(from: current, to: previous, lease: lease) }
    public func challenge(roomID: RoomID) async throws -> RoomChallenge? { await storage.challenge(roomID: roomID) }
    public func applyPublishedResult(_ result: RoomPublishedResultView) async throws -> RoomPublishedResultView { try await storage.applyPublishedResult(result) }
    public func applyPublishedResult(_ result: RoomPublishedResultView, lease: RoomMutationLease) async throws -> RoomPublishedResultView {
        if let error = nextLeasedPublishedResultError {
            nextLeasedPublishedResultError = nil
            throw error
        }
        return try await storage.applyPublishedResult(result, lease: lease)
    }
    public func visibleResults(roomID: RoomID, for member: RoomMemberID) async throws -> [RoomPublishedResultView] { try await storage.visibleResults(roomID: roomID, for: member) }
    public func reveal(roomID: RoomID, by actor: RoomMemberID) async throws -> RoomChallenge { try await storage.reveal(roomID: roomID, by: actor) }
    public func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomRevision { try await storage.react(reaction, expected: expected) }
    public func react(_ reaction: RoomReaction, expected: RoomRevision, lease: RoomMutationLease) async throws -> RoomRevision { try await storage.react(reaction, expected: expected, lease: lease) }
    public func recap(roomID: RoomID) async throws -> RoomRecap { try await storage.recap(roomID: roomID) }
    public func report(memberID: RoomMemberID, roomID: RoomID, reason: RoomReportReason) async throws -> RoomReportStatus { try await storage.report(memberID: memberID, roomID: roomID, reason: reason) }
    public func report(memberID: RoomMemberID, roomID: RoomID, reason: RoomReportReason, lease: RoomMutationLease) async throws -> RoomReportStatus { try await storage.report(memberID: memberID, roomID: roomID, reason: reason, lease: lease) }
    public func block(memberID: RoomMemberID) async throws { await storage.block(memberID: memberID) }
    public func archive(roomID: RoomID, by actor: RoomMemberID) async throws -> PrivateRoom { try await storage.archive(roomID: roomID, by: actor) }
    public func pendingOperations() async -> [RoomPendingOperation] { await storage.pendingOperations() }
    public func mergeRemoteRooms(_ rooms: [PrivateRoom]) async throws { try await storage.mergeRemoteRooms(rooms) }
    public func mergeRemoteRooms(_ rooms: [PrivateRoom], lease: RoomMutationLease) async throws { try await storage.mergeRemoteRooms(rooms, lease: lease) }
    public func mergeRemoteChallenges(_ challenges: [RoomChallenge]) async throws { try await storage.mergeRemoteChallenges(challenges) }
    public func mergeRemoteChallenges(_ challenges: [RoomChallenge], lease: RoomMutationLease) async throws { try await storage.mergeRemoteChallenges(challenges, lease: lease) }
    public func mergeRemoteResults(_ results: [RoomPublishedResultView]) async throws { try await storage.mergeRemoteResults(results) }
    public func mergeRemoteResults(_ results: [RoomPublishedResultView], lease: RoomMutationLease) async throws { try await storage.mergeRemoteResults(results, lease: lease) }
    public func mergeRemoteReactions(_ reactions: [RoomReaction]) async throws { try await storage.mergeRemoteReactions(reactions) }
    public func mergeRemoteReactions(_ reactions: [RoomReaction], lease: RoomMutationLease) async throws { try await storage.mergeRemoteReactions(reactions, lease: lease) }
    public func clearRoomSensitiveData() async { await storage.clearRoomSensitiveData() }
    public func reserveRoomMutation(roomID: RoomID) async throws -> RoomMutationLease { try await storage.reserveRoomMutation(roomID: roomID) }
    public func releaseRoomMutation(_ lease: RoomMutationLease) async { await storage.releaseRoomMutation(lease) }
    public func failNextLeasedChallengeSave(_ error: RoomDataError?) { nextLeasedChallengeSaveError = error }
    public func failNextLeasedPublishedResult(_ error: RoomDataError?) { nextLeasedPublishedResultError = error }
}

public enum RoomRepositoryFactory {
    public static func empty(accessGate: any RoomAccessGating = StaticRoomAccessGate()) -> LocalRoomRepository {
        LocalRoomRepository(accessGate: accessGate)
    }

    public static func demo() -> MockRoomRepository { MockRoomRepository() }
}
