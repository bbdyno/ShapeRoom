import Foundation
import Domain
import RoomData
import PublishedResultKit
#if canImport(CloudKit)
@preconcurrency import CloudKit
#endif

public enum CloudDatabaseScope: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case privateCustomZone
    case sharedAcceptedZone
    case publicDatabase
}

public enum CloudAccountState: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case ready
    case noICloudAccount
    case unavailable
    case permissionDenied
}

public enum CloudRoomSyncStatus: Equatable, Sendable {
    case synchronized
    case pending(Int)
    case unavailable(RoomAccessState)
}

/// A remote challenge save that is acknowledged by CloudKit but has not yet
/// committed to the room cache. Call `recoverPendingChallengeSave(roomID:)`
/// before attempting another Cloud-backed challenge mutation for that room.
public enum CloudRoomTransactionRecovery: Equatable, Sendable {
    case remoteChallengeSaveAwaitingLocalCommit(ChallengeID)
}

/// A result save acknowledged remotely for one account-scoped publish context,
/// whose sanitized local result has not yet committed.
public enum CloudResultPublishRecovery: Equatable, Sendable {
    case remoteResultAwaitingLocalCommit(PublishedResultID)
}

public enum CloudDataError: Error, Equatable, Sendable {
    case invalidConfiguration
    case invalidRecord
    case invalidReference
    case unsupportedSchema
    case budgetExceeded
    case accountUnavailable(RoomAccessState)
    case acceptedZoneRequired
    case writerDenied
    case reportIntakeNotPermitted
    case conflict(CloudRecordVersion)
    case retryable
    case queueCapacityExceeded
    case cancellation
    case migrationRequired
    case publicationNotApproved
    case resultContextMismatch
}

private enum CloudValidation {
    static func opaque(_ value: String, maximum: Int = 128) throws -> String {
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        guard !result.isEmpty, result.count <= maximum,
              result.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { throw CloudDataError.invalidReference }
        return result
    }

    static func title(_ value: String) throws -> String {
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty, result.count <= 80, !result.contains("\n") else { throw CloudDataError.invalidRecord }
        return result
    }
}

/// Names the configured iCloud container only. Construction performs no account
/// lookup, default-container lookup, or transport call.
public struct CloudDataConfiguration: Codable, Equatable, Hashable, Sendable {
    public let containerLabel: String
    public let publicMetadataEnabled: Bool

    public init(containerLabel: String, publicMetadataEnabled: Bool = true) throws {
        let value = containerLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.hasPrefix("iCloud."), value.count <= 160, !value.lowercased().contains("key") else {
            throw CloudDataError.invalidConfiguration
        }
        self.containerLabel = value
        self.publicMetadataEnabled = publicMetadataEnabled
    }

    public init(containerIdentifier: String) throws { try self.init(containerLabel: containerIdentifier) }

    private enum CodingKeys: String, CodingKey { case containerLabel, publicMetadataEnabled }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            containerLabel: values.decode(String.self, forKey: .containerLabel),
            publicMetadataEnabled: values.decode(Bool.self, forKey: .publicMetadataEnabled)
        )
    }
}

public struct CloudRecordVersion: Codable, Equatable, Hashable, Sendable {
    public let opaqueValue: String
    public init(opaqueValue: String) throws { self.opaqueValue = try CloudValidation.opaque(opaqueValue) }
    private enum CodingKeys: String, CodingKey { case opaqueValue }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(opaqueValue: values.decode(String.self, forKey: .opaqueValue))
    }
}

public struct CloudAccountScope: Codable, Equatable, Hashable, Sendable {
    public let opaqueValue: String
    public init(opaqueValue: String) throws { self.opaqueValue = try CloudValidation.opaque(opaqueValue) }
    private enum CodingKeys: String, CodingKey { case opaqueValue }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(opaqueValue: values.decode(String.self, forKey: .opaqueValue))
    }
}

public struct RoomLocalProfileScope: Codable, Equatable, Hashable, Sendable {
    public let opaqueValue: String
    public init(opaqueValue: String) throws { self.opaqueValue = try CloudValidation.opaque(opaqueValue) }
    private enum CodingKeys: String, CodingKey { case opaqueValue }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(opaqueValue: values.decode(String.self, forKey: .opaqueValue))
    }
}

public struct CloudShareReference: Codable, Equatable, Hashable, Sendable {
    public let opaqueHandle: String
    public init(opaqueHandle: String) throws { self.opaqueHandle = try CloudValidation.opaque(opaqueHandle) }
    private enum CodingKeys: String, CodingKey { case opaqueHandle }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(opaqueHandle: values.decode(String.self, forKey: .opaqueHandle))
    }
}

/// A locally scoped opaque reference to precisely the custom zone accepted for a
/// share. No record, participant, or link identifier is exposed here.
public struct AcceptedShareZoneReference: Codable, Equatable, Hashable, Sendable {
    public let opaqueHandle: String
    public init(opaqueHandle: String) throws { self.opaqueHandle = try CloudValidation.opaque(opaqueHandle) }
    private enum CodingKeys: String, CodingKey { case opaqueHandle }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(opaqueHandle: values.decode(String.self, forKey: .opaqueHandle))
    }
}

/// A room/zone pair rediscovered from the user's private and accepted CloudKit databases after
/// process launch. The app persists no raw participant or share identifiers.
public struct DiscoveredRoomZone: Equatable, Hashable, Sendable {
    public let roomID: RoomID
    public let zone: AcceptedShareZoneReference

    public init(roomID: RoomID, zone: AcceptedShareZoneReference) {
        self.roomID = roomID
        self.zone = zone
    }
}

public struct CreatedRoomShare: Equatable, Hashable, Sendable {
    public let share: CloudShareReference
    public let hostZone: AcceptedShareZoneReference
    public let invitationURL: URL?
    public init(share: CloudShareReference, hostZone: AcceptedShareZoneReference, invitationURL: URL? = nil) {
        self.share = share
        self.hostZone = hostZone
        self.invitationURL = invitationURL
    }
}

public enum CloudRecordType: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case room = "SRRoom"
    case roomMember = "SRRoomMember"
    case challenge = "SRChallenge"
    case shapeStroke = "SRShapeStroke"
    case shapePoint = "SRShapePoint"
    case routeShareMetadata = "SRRouteShareMetadata"
    case publishedResult = "SRPublishedResult"
    case resultStroke = "SRResultStroke"
    case resultPoint = "SRResultPoint"
    case reaction = "SRReaction"
    case recap = "SRRecap"
    case quotaCycle = "SRQuotaCycle"
    case quotaEvent = "SRQuotaEvent"
    case blockEntry = "SRBlockEntry"
    case templateMetadata = "SRTemplateMetadata"
    case featureFlag = "SRFeatureFlag"
    case appNotice = "SRAppNotice"
    case reportIntake = "SRReportIntake"
}

public enum CloudRecordParent: Codable, Equatable, Hashable, Sendable {
    case none
    case room(RoomID)
    case challenge(ChallengeID)
    case result(String)
}

public struct SRRoomRecord: Codable, Equatable, Hashable, Sendable {
    public let roomID: RoomID
    public let title: String
    public let invitationOnly: Bool
    public let hostMemberID: RoomMemberID
    public let revision: RoomRevision
    public let archived: Bool

    public init(roomID: RoomID, title: String, invitationOnly: Bool, hostMemberID: RoomMemberID, revision: RoomRevision, archived: Bool) throws {
        guard invitationOnly else { throw CloudDataError.invalidRecord }
        self.roomID = roomID
        self.title = try CloudValidation.title(title)
        self.invitationOnly = invitationOnly
        self.hostMemberID = hostMemberID
        self.revision = revision
        self.archived = archived
    }

    private enum CodingKeys: String, CodingKey { case roomID, title, invitationOnly, hostMemberID, revision, archived }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(roomID: values.decode(RoomID.self, forKey: .roomID), title: values.decode(String.self, forKey: .title), invitationOnly: values.decode(Bool.self, forKey: .invitationOnly), hostMemberID: values.decode(RoomMemberID.self, forKey: .hostMemberID), revision: values.decode(RoomRevision.self, forKey: .revision), archived: values.decode(Bool.self, forKey: .archived))
    }
}

public struct SRRoomMemberRecord: Codable, Equatable, Hashable, Sendable {
    public let roomID: RoomID
    public let member: RoomMember
    public init(roomID: RoomID, member: RoomMember) { self.roomID = roomID; self.member = member }
    private enum CodingKeys: String, CodingKey { case roomID, member }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); self.init(roomID: try values.decode(RoomID.self, forKey: .roomID), member: try values.decode(RoomMember.self, forKey: .member)) }
}

public struct SRChallengeRecord: Codable, Equatable, Hashable, Sendable {
    public let roomID: RoomID
    public let challengeID: ChallengeID
    public let shapeID: ShapeID
    public let state: RoomChallengeState
    public let revealMode: RoomRevealMode
    public let guestRoutePass: GuestRoutePass
    public let repeatCadence: RoomRepeatCadence
    public let scheduleBand: RoomScheduleBand
    public let revision: RoomRevision

    public init(roomID: RoomID, challengeID: ChallengeID, shapeID: ShapeID, state: RoomChallengeState, revealMode: RoomRevealMode, guestRoutePass: GuestRoutePass, repeatCadence: RoomRepeatCadence, scheduleBand: RoomScheduleBand, revision: RoomRevision) {
        self.roomID = roomID; self.challengeID = challengeID; self.shapeID = shapeID; self.state = state; self.revealMode = revealMode; self.guestRoutePass = guestRoutePass; self.repeatCadence = repeatCadence; self.scheduleBand = scheduleBand; self.revision = revision
    }

    private enum CodingKeys: String, CodingKey { case roomID, challengeID, shapeID, state, revealMode, guestRoutePass, repeatCadence, scheduleBand, revision }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); self.init(roomID: try values.decode(RoomID.self, forKey: .roomID), challengeID: try values.decode(ChallengeID.self, forKey: .challengeID), shapeID: try values.decode(ShapeID.self, forKey: .shapeID), state: try values.decode(RoomChallengeState.self, forKey: .state), revealMode: try values.decode(RoomRevealMode.self, forKey: .revealMode), guestRoutePass: try values.decode(GuestRoutePass.self, forKey: .guestRoutePass), repeatCadence: try values.decode(RoomRepeatCadence.self, forKey: .repeatCadence), scheduleBand: try values.decode(RoomScheduleBand.self, forKey: .scheduleBand), revision: try values.decode(RoomRevision.self, forKey: .revision)) }
}

public struct SRShapeStrokeRecord: Codable, Equatable, Hashable, Sendable {
    public let challengeID: ChallengeID
    public let ordinal: Int
    public init(challengeID: ChallengeID, ordinal: Int) throws { guard (0..<16).contains(ordinal) else { throw CloudDataError.invalidRecord }; self.challengeID = challengeID; self.ordinal = ordinal }
    private enum CodingKeys: String, CodingKey { case challengeID, ordinal }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(challengeID: values.decode(ChallengeID.self, forKey: .challengeID), ordinal: values.decode(Int.self, forKey: .ordinal)) }
}

public struct SRShapePointRecord: Codable, Equatable, Hashable, Sendable {
    public let challengeID: ChallengeID
    public let strokeOrdinal: Int
    public let ordinal: Int
    public let x: Double
    public let y: Double
    public init(challengeID: ChallengeID, strokeOrdinal: Int, ordinal: Int, x: Double, y: Double) throws {
        guard (0..<16).contains(strokeOrdinal), (0..<256).contains(ordinal) else { throw CloudDataError.invalidRecord }
        let point = try NormalizedPoint(x: x, y: y)
        self.challengeID = challengeID; self.strokeOrdinal = strokeOrdinal; self.ordinal = ordinal; self.x = point.x; self.y = point.y
    }
    private enum CodingKeys: String, CodingKey { case challengeID, strokeOrdinal, ordinal, x, y }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(challengeID: values.decode(ChallengeID.self, forKey: .challengeID), strokeOrdinal: values.decode(Int.self, forKey: .strokeOrdinal), ordinal: values.decode(Int.self, forKey: .ordinal), x: values.decode(Double.self, forKey: .x), y: values.decode(Double.self, forKey: .y)) }
}

public struct SRRouteShareMetadataRecord: Codable, Equatable, Hashable, Sendable {
    public let challengeID: ChallengeID
    public let capsuleVersion: Int
    public let distanceBand: RoomDistanceBand
    public let followEnabled: Bool
    public let privacyPolicyVersion: Int
    public init(challengeID: ChallengeID, capsuleVersion: Int, distanceBand: RoomDistanceBand, followEnabled: Bool, privacyPolicyVersion: Int) throws {
        guard capsuleVersion >= 1, privacyPolicyVersion >= 1 else { throw CloudDataError.invalidRecord }
        self.challengeID = challengeID; self.capsuleVersion = capsuleVersion; self.distanceBand = distanceBand; self.followEnabled = followEnabled; self.privacyPolicyVersion = privacyPolicyVersion
    }
    private enum CodingKeys: String, CodingKey { case challengeID, capsuleVersion, distanceBand, followEnabled, privacyPolicyVersion }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(challengeID: values.decode(ChallengeID.self, forKey: .challengeID), capsuleVersion: values.decode(Int.self, forKey: .capsuleVersion), distanceBand: values.decode(RoomDistanceBand.self, forKey: .distanceBand), followEnabled: values.decode(Bool.self, forKey: .followEnabled), privacyPolicyVersion: values.decode(Int.self, forKey: .privacyPolicyVersion)) }
}

public struct SRPublishedResultRecord: Codable, Equatable, Hashable, Sendable {
    public let opaqueResultID: String
    public let roomID: RoomID
    public let challengeID: ChallengeID
    public let memberID: RoomMemberID
    public let completionBand: RoomCompletionBand
    public let visibility: RoomResultVisibility
    public let message: String?
    public let revision: RoomRevision
    public init(opaqueResultID: String, roomID: RoomID, challengeID: ChallengeID, memberID: RoomMemberID, completionBand: RoomCompletionBand, visibility: RoomResultVisibility, message: String?, revision: RoomRevision) throws {
        let line = message?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.map({ $0.count <= 140 && !$0.contains("\n") }) ?? true else { throw CloudDataError.invalidRecord }
        self.opaqueResultID = try CloudValidation.opaque(opaqueResultID); self.roomID = roomID; self.challengeID = challengeID; self.memberID = memberID; self.completionBand = completionBand; self.visibility = visibility; self.message = line?.isEmpty == true ? nil : line; self.revision = revision
    }
    private enum CodingKeys: String, CodingKey { case opaqueResultID, roomID, challengeID, memberID, completionBand, visibility, message, revision }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(opaqueResultID: values.decode(String.self, forKey: .opaqueResultID), roomID: values.decode(RoomID.self, forKey: .roomID), challengeID: values.decode(ChallengeID.self, forKey: .challengeID), memberID: values.decode(RoomMemberID.self, forKey: .memberID), completionBand: values.decode(RoomCompletionBand.self, forKey: .completionBand), visibility: values.decode(RoomResultVisibility.self, forKey: .visibility), message: values.decodeIfPresent(String.self, forKey: .message), revision: values.decode(RoomRevision.self, forKey: .revision)) }
}

public struct SRResultStrokeRecord: Codable, Equatable, Hashable, Sendable {
    public let opaqueResultID: String
    public let ordinal: Int
    public init(opaqueResultID: String, ordinal: Int) throws { guard (0..<16).contains(ordinal) else { throw CloudDataError.invalidRecord }; self.opaqueResultID = try CloudValidation.opaque(opaqueResultID); self.ordinal = ordinal }
    private enum CodingKeys: String, CodingKey { case opaqueResultID, ordinal }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(opaqueResultID: values.decode(String.self, forKey: .opaqueResultID), ordinal: values.decode(Int.self, forKey: .ordinal)) }
}

public struct SRResultPointRecord: Codable, Equatable, Hashable, Sendable {
    public let opaqueResultID: String
    public let strokeOrdinal: Int
    public let ordinal: Int
    public let x: Double
    public let y: Double
    public init(opaqueResultID: String, strokeOrdinal: Int, ordinal: Int, x: Double, y: Double) throws { guard (0..<16).contains(strokeOrdinal), (0..<256).contains(ordinal) else { throw CloudDataError.invalidRecord }; let point = try NormalizedPoint(x: x, y: y); self.opaqueResultID = try CloudValidation.opaque(opaqueResultID); self.strokeOrdinal = strokeOrdinal; self.ordinal = ordinal; self.x = point.x; self.y = point.y }
    private enum CodingKeys: String, CodingKey { case opaqueResultID, strokeOrdinal, ordinal, x, y }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(opaqueResultID: values.decode(String.self, forKey: .opaqueResultID), strokeOrdinal: values.decode(Int.self, forKey: .strokeOrdinal), ordinal: values.decode(Int.self, forKey: .ordinal), x: values.decode(Double.self, forKey: .x), y: values.decode(Double.self, forKey: .y)) }
}

public struct SRReactionRecord: Codable, Equatable, Hashable, Sendable {
    public let reaction: RoomReaction
    public init(reaction: RoomReaction) { self.reaction = reaction }
    private enum CodingKeys: String, CodingKey { case reaction }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); self.init(reaction: try values.decode(RoomReaction.self, forKey: .reaction)) }
}

public struct SRRecapRecord: Codable, Equatable, Hashable, Sendable {
    public let recap: RoomRecap
    public init(recap: RoomRecap) { self.recap = recap }
    private enum CodingKeys: String, CodingKey { case recap }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); self.init(recap: try values.decode(RoomRecap.self, forKey: .recap)) }
}

public struct SRQuotaCycleRecord: Codable, Equatable, Hashable, Sendable {
    public let cycleKey: String
    public let capabilityClass: String
    public init(cycleKey: String, capabilityClass: String) throws { self.cycleKey = try CloudValidation.opaque(cycleKey); self.capabilityClass = try CloudValidation.opaque(capabilityClass) }
    private enum CodingKeys: String, CodingKey { case cycleKey, capabilityClass }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(cycleKey: values.decode(String.self, forKey: .cycleKey), capabilityClass: values.decode(String.self, forKey: .capabilityClass)) }
}

public struct SRQuotaEventRecord: Codable, Equatable, Hashable, Sendable {
    public let opaqueEventID: String
    public let resourceID: String
    public let countDelta: Int
    public init(opaqueEventID: String, resourceID: String, countDelta: Int) throws { guard (-10...10).contains(countDelta) else { throw CloudDataError.invalidRecord }; self.opaqueEventID = try CloudValidation.opaque(opaqueEventID); self.resourceID = try CloudValidation.opaque(resourceID); self.countDelta = countDelta }
    private enum CodingKeys: String, CodingKey { case opaqueEventID, resourceID, countDelta }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(opaqueEventID: values.decode(String.self, forKey: .opaqueEventID), resourceID: values.decode(String.self, forKey: .resourceID), countDelta: values.decode(Int.self, forKey: .countDelta)) }
}

public struct SRBlockEntryRecord: Codable, Equatable, Hashable, Sendable {
    public let memberID: RoomMemberID
    public let account: CloudAccountScope
    public init(memberID: RoomMemberID, account: CloudAccountScope) { self.memberID = memberID; self.account = account }
    private enum CodingKeys: String, CodingKey { case memberID, account }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); self.init(memberID: try values.decode(RoomMemberID.self, forKey: .memberID), account: try values.decode(CloudAccountScope.self, forKey: .account)) }
}

public enum CloudPublicRecord: Codable, Equatable, Hashable, Sendable {
    case templateMetadata(version: Int)
    case featureFlag(version: Int, enabled: Bool)
    case appNotice(version: Int, code: String)

    public var recordType: CloudRecordType {
        switch self { case .templateMetadata: .templateMetadata; case .featureFlag: .featureFlag; case .appNotice: .appNotice }
    }
}

public struct SRReportIntakeRecord: Codable, Equatable, Hashable, Sendable {
    public let opaqueReportID: String
    public let roomID: RoomID
    public let memberID: RoomMemberID
    public let reason: RoomReportReason
    public let coarseDay: Int
    public let appVersion: String
    public init(opaqueReportID: String, roomID: RoomID, memberID: RoomMemberID, reason: RoomReportReason, coarseDay: Int, appVersion: String) throws {
        guard coarseDay >= 0 else { throw CloudDataError.invalidRecord }
        self.opaqueReportID = try CloudValidation.opaque(opaqueReportID); self.roomID = roomID; self.memberID = memberID; self.reason = reason; self.coarseDay = coarseDay; self.appVersion = try CloudValidation.opaque(appVersion, maximum: 32)
    }
    private enum CodingKeys: String, CodingKey { case opaqueReportID, roomID, memberID, reason, coarseDay, appVersion }
    public init(from decoder: Decoder) throws { let values = try decoder.container(keyedBy: CodingKeys.self); try self.init(opaqueReportID: values.decode(String.self, forKey: .opaqueReportID), roomID: values.decode(RoomID.self, forKey: .roomID), memberID: values.decode(RoomMemberID.self, forKey: .memberID), reason: values.decode(RoomReportReason.self, forKey: .reason), coarseDay: values.decode(Int.self, forKey: .coarseDay), appVersion: values.decode(String.self, forKey: .appVersion)) }
}

public enum CloudTypedRecord: Codable, Equatable, Hashable, Sendable {
    case room(SRRoomRecord)
    case roomMember(SRRoomMemberRecord)
    case challenge(SRChallengeRecord)
    case shapeStroke(SRShapeStrokeRecord)
    case shapePoint(SRShapePointRecord)
    case routeShareMetadata(SRRouteShareMetadataRecord)
    case publishedResult(SRPublishedResultRecord)
    case resultStroke(SRResultStrokeRecord)
    case resultPoint(SRResultPointRecord)
    case reaction(SRReactionRecord)
    case recap(SRRecapRecord)
    case quotaCycle(SRQuotaCycleRecord)
    case quotaEvent(SRQuotaEventRecord)
    case blockEntry(SRBlockEntryRecord)
    case reportIntake(SRReportIntakeRecord)

    public var recordType: CloudRecordType {
        switch self {
        case .room: .room; case .roomMember: .roomMember; case .challenge: .challenge; case .shapeStroke: .shapeStroke; case .shapePoint: .shapePoint; case .routeShareMetadata: .routeShareMetadata; case .publishedResult: .publishedResult; case .resultStroke: .resultStroke; case .resultPoint: .resultPoint; case .reaction: .reaction; case .recap: .recap; case .quotaCycle: .quotaCycle; case .quotaEvent: .quotaEvent; case .blockEntry: .blockEntry; case .reportIntake: .reportIntake
        }
    }

    public var scope: CloudDatabaseScope {
        switch self {
        case .room, .quotaCycle, .quotaEvent, .blockEntry: .privateCustomZone
        case .reportIntake: .publicDatabase
        default: .sharedAcceptedZone
        }
    }

    public var parent: CloudRecordParent {
        switch self {
        case .room, .quotaCycle, .quotaEvent, .blockEntry, .reportIntake: .none
        case .roomMember(let value): .room(value.roomID)
        case .challenge(let value): .room(value.roomID)
        case .shapeStroke(let value): .challenge(value.challengeID)
        case .shapePoint(let value): .challenge(value.challengeID)
        case .routeShareMetadata(let value): .challenge(value.challengeID)
        case .publishedResult(let value): .room(value.roomID)
        case .resultStroke(let value): .result(value.opaqueResultID)
        case .resultPoint(let value): .result(value.opaqueResultID)
        case .reaction(let value): .room(value.reaction.roomID)
        case .recap(let value): .room(value.recap.roomID)
        }
    }
}

public struct CloudRecordDescriptor: Equatable, Hashable, Sendable {
    public let recordTypeName: String
    public let schemaVersion: Int
    public let fieldNames: [String]
    public let scope: CloudDatabaseScope
    public let parent: CloudRecordParent
    public let record: CloudTypedRecord

    public init(recordTypeName: String, schemaVersion: Int, fieldNames: [String], scope: CloudDatabaseScope, parent: CloudRecordParent, record: CloudTypedRecord) {
        self.recordTypeName = recordTypeName; self.schemaVersion = schemaVersion; self.fieldNames = fieldNames; self.scope = scope; self.parent = parent; self.record = record
    }
}

public enum CloudRecordSchema {
    public static let schemaVersion = 2

    public static func fieldNames(for type: CloudRecordType) -> [String] {
        switch type {
        case .room: ["schemaVersion", "roomID", "title", "invitationOnly", "hostMemberID", "revision", "archived"]
        case .roomMember: ["schemaVersion", "roomID", "memberID", "role", "nickname", "avatarStyle", "language", "membershipState"]
        case .challenge: ["schemaVersion", "roomID", "challengeID", "shapeID", "state", "revealMode", "guestRoutePass", "repeatCadence", "scheduleBand", "revision"]
        case .shapeStroke: ["schemaVersion", "challengeID", "ordinal"]
        case .shapePoint: ["schemaVersion", "challengeID", "strokeOrdinal", "ordinal", "x", "y"]
        case .routeShareMetadata: ["schemaVersion", "challengeID", "capsuleVersion", "distanceBand", "followEnabled", "privacyPolicyVersion"]
        case .publishedResult: ["schemaVersion", "resultID", "roomID", "challengeID", "memberID", "completionBand", "visibility", "message", "revision"]
        case .resultStroke: ["schemaVersion", "resultID", "ordinal"]
        case .resultPoint: ["schemaVersion", "resultID", "strokeOrdinal", "ordinal", "x", "y"]
        case .reaction: ["schemaVersion", "reactionID", "roomID", "challengeID", "resultID", "memberID", "emoji", "message", "revision"]
        case .recap: ["schemaVersion", "roomID", "challengeID", "revealed", "memberCount", "submittedCount", "resultIDs", "distanceBands", "themeVersion"]
        case .quotaCycle: ["schemaVersion", "cycleKey", "capabilityClass"]
        case .quotaEvent: ["schemaVersion", "eventID", "resourceID", "countDelta"]
        case .blockEntry: ["schemaVersion", "memberID", "accountScope"]
        case .templateMetadata: ["schemaVersion", "version"]
        case .featureFlag: ["schemaVersion", "version", "enabled"]
        case .appNotice: ["schemaVersion", "version", "code"]
        case .reportIntake: ["schemaVersion", "reportID", "roomID", "memberID", "reason", "coarseDay", "appVersion"]
        }
    }
}

public enum CloudRecordBudgeting {
    public static func maximumBytes(for type: CloudRecordType) -> Int {
        switch type {
        case .room: 1_536; case .roomMember: 768; case .challenge: 3_072; case .shapeStroke, .resultStroke: 512; case .shapePoint, .resultPoint: 64; case .routeShareMetadata, .quotaCycle, .templateMetadata, .featureFlag, .appNotice, .reportIntake: 1_024; case .publishedResult: 1_536; case .reaction, .quotaEvent, .blockEntry: 512; case .recap: 4_096
        }
    }

    public static func maximumCount(for type: CloudRecordType) -> Int {
        switch type {
        case .room, .challenge, .routeShareMetadata, .recap, .quotaCycle: 1
        case .roomMember, .publishedResult, .reaction: 12
        case .shapeStroke, .resultStroke: 16
        case .shapePoint, .resultPoint: 256
        case .quotaEvent, .blockEntry: 64
        case .templateMetadata, .featureFlag, .appNotice, .reportIntake: 1
        }
    }

    public static func validate(typedByteCount: Int, for type: CloudRecordType) throws {
        guard typedByteCount >= 0, typedByteCount <= maximumBytes(for: type) else { throw CloudDataError.budgetExceeded }
    }

    public static func validateCount(_ count: Int, for type: CloudRecordType) throws {
        guard (0...maximumCount(for: type)).contains(count) else { throw CloudDataError.budgetExceeded }
    }

    public static func validateActiveRoomAggregate(_ typedByteCount: Int) throws {
        guard (0...458_752).contains(typedByteCount) else { throw CloudDataError.budgetExceeded }
    }

    public static func typedByteCount(of record: CloudTypedRecord) -> Int {
        func text(_ value: String) -> Int { value.lengthOfBytes(using: .utf8) }
        return switch record {
        case .room(let value): 16 + text(value.title) + 1 + 16 + 8 + 1
        case .roomMember(let value): 16 + 16 + text(value.member.projection.opaqueProfileID) + text(value.member.projection.nickname) + text(value.member.projection.language) + 3
        case .challenge: 16 * 3 + 6 + 8
        case .shapeStroke: 16 + 8
        case .shapePoint: 16 + 8 + 8 + 8 + 8
        case .routeShareMetadata: 16 + 8 + 16
        case .publishedResult(let value): text(value.opaqueResultID) + 16 * 3 + text(value.message ?? "") + 16
        case .resultStroke(let value): text(value.opaqueResultID) + 8
        case .resultPoint: 16 + 8 + 8 + 8 + 8
        case .reaction(let value): 16 * 3 + text(value.reaction.opaqueResultID) + text(value.reaction.message ?? "") + 16
        case .recap(let value): 16 * 2 + value.recap.resultIDs.reduce(0) { $0 + text($1) } + value.recap.distanceBands.count * 8 + 32
        case .quotaCycle(let value): text(value.cycleKey) + text(value.capabilityClass)
        case .quotaEvent(let value): text(value.opaqueEventID) + text(value.resourceID) + 8
        case .blockEntry(let value): 16 + text(value.account.opaqueValue)
        case .reportIntake(let value): text(value.opaqueReportID) + 16 * 2 + text(value.appVersion) + 16
        }
    }

    public static func validate(_ records: [CloudTypedRecord]) throws {
        var aggregate = 0
        for type in CloudRecordType.allCases {
            try validateCount(records.filter { $0.recordType == type }.count, for: type)
        }
        for record in records {
            let count = typedByteCount(of: record)
            try validate(typedByteCount: count, for: record.recordType)
            aggregate += count
        }
        try validateActiveRoomAggregate(aggregate)
    }
}

public struct CloudRecordMapper: Sendable {
    public init() {}

    public func descriptor(for record: CloudTypedRecord) -> CloudRecordDescriptor {
        CloudRecordDescriptor(recordTypeName: record.recordType.rawValue, schemaVersion: CloudRecordSchema.schemaVersion, fieldNames: CloudRecordSchema.fieldNames(for: record.recordType), scope: record.scope, parent: record.parent, record: record)
    }

    public func validate(_ descriptor: CloudRecordDescriptor) throws -> CloudTypedRecord {
        guard descriptor.schemaVersion == CloudRecordSchema.schemaVersion else { throw CloudDataError.unsupportedSchema }
        guard descriptor.recordTypeName == descriptor.record.recordType.rawValue,
              descriptor.scope == descriptor.record.scope,
              descriptor.parent == descriptor.record.parent,
              descriptor.fieldNames == CloudRecordSchema.fieldNames(for: descriptor.record.recordType) else {
            throw CloudDataError.invalidRecord
        }
        try CloudRecordBudgeting.validate([descriptor.record])
        return descriptor.record
    }

    public func records(for room: PrivateRoom) throws -> [CloudTypedRecord] {
        let root = try SRRoomRecord(roomID: room.id, title: room.title, invitationOnly: room.visibility == .invitationOnly, hostMemberID: room.hostID, revision: room.revision, archived: room.archived)
        let records: [CloudTypedRecord] = [.room(root)] + room.members.map { .roomMember(SRRoomMemberRecord(roomID: room.id, member: $0)) }
        try CloudRecordBudgeting.validate(records)
        return records
    }

    public func records(for challenge: RoomChallenge) throws -> [CloudTypedRecord] {
        let challengeRecord = SRChallengeRecord(roomID: challenge.roomID, challengeID: challenge.id, shapeID: challenge.shapeSpec.id, state: challenge.state, revealMode: challenge.revealMode, guestRoutePass: challenge.guestRoutePass, repeatCadence: challenge.repeatCadence, scheduleBand: challenge.scheduleBand, revision: challenge.revision)
        let geometry = try resample(challenge.shapeSpec.normalizedPath)
        var records: [CloudTypedRecord] = [.challenge(challengeRecord)]
        for (strokeIndex, stroke) in geometry.strokes.enumerated() {
            records.append(.shapeStroke(try SRShapeStrokeRecord(challengeID: challenge.id, ordinal: strokeIndex)))
            for (pointIndex, point) in stroke.points.enumerated() {
                records.append(.shapePoint(try SRShapePointRecord(challengeID: challenge.id, strokeOrdinal: strokeIndex, ordinal: pointIndex, x: point.x, y: point.y)))
            }
        }
        records.append(.routeShareMetadata(try SRRouteShareMetadataRecord(challengeID: challenge.id, capsuleVersion: 2, distanceBand: .medium, followEnabled: challenge.guestRoutePass == .granted, privacyPolicyVersion: 1)))
        try CloudRecordBudgeting.validate(records)
        return records
    }

    public func records(for result: RoomPublishedResultView) throws -> [CloudTypedRecord] {
        let root = try SRPublishedResultRecord(opaqueResultID: result.opaqueResultID, roomID: result.roomID, challengeID: result.challengeID, memberID: result.memberID, completionBand: result.completionBand, visibility: result.visibility, message: result.message, revision: result.revision)
        let geometry = try resample(result.normalizedArtwork)
        var records: [CloudTypedRecord] = [.publishedResult(root)]
        for (strokeIndex, stroke) in geometry.strokes.enumerated() {
            records.append(.resultStroke(try SRResultStrokeRecord(opaqueResultID: result.opaqueResultID, ordinal: strokeIndex)))
            for (pointIndex, point) in stroke.points.enumerated() {
                records.append(.resultPoint(try SRResultPointRecord(opaqueResultID: result.opaqueResultID, strokeOrdinal: strokeIndex, ordinal: pointIndex, x: point.x, y: point.y)))
            }
        }
        try CloudRecordBudgeting.validate(records)
        return records
    }

    public func records(for reaction: RoomReaction) throws -> [CloudTypedRecord] {
        let records: [CloudTypedRecord] = [.reaction(SRReactionRecord(reaction: reaction))]
        try CloudRecordBudgeting.validate(records)
        return records
    }

    public func records(for recap: RoomRecap) throws -> [CloudTypedRecord] {
        let records: [CloudTypedRecord] = [.recap(SRRecapRecord(recap: recap))]
        try CloudRecordBudgeting.validate(records)
        return records
    }

    private func resample(_ path: NormalizedPath) throws -> NormalizedPath {
        let selected = Array(path.strokes.prefix(16))
        let minima = selected.map { min(2, $0.points.count) }
        guard !selected.isEmpty, minima.reduce(0, +) <= 256 else { throw CloudDataError.budgetExceeded }
        let available = selected.map { max(0, $0.points.count - 2) }
        let availableTotal = available.reduce(0, +)
        var allocations = minima
        var remaining = 256 - minima.reduce(0, +)
        if availableTotal > 0 {
            for index in allocations.indices {
                let share = Int((Double(remaining) * Double(available[index]) / Double(availableTotal)).rounded(.down))
                allocations[index] += min(available[index], share)
            }
        }
        remaining = 256 - allocations.reduce(0, +)
        for index in allocations.indices where remaining > 0 {
            if allocations[index] < selected[index].points.count { allocations[index] += 1; remaining -= 1 }
        }
        let strokes = try zip(selected, allocations).map { stroke, allocation in
            let points = sample(stroke.points, count: allocation)
            return try NormalizedStroke(id: stroke.id, points: points)
        }
        return try NormalizedPath(strokes: strokes)
    }

    private func sample(_ points: [NormalizedPoint], count: Int) -> [NormalizedPoint] {
        guard count < points.count else { return points }
        return (0..<count).map { index in
            let source = Int((Double(index) * Double(points.count - 1) / Double(count - 1)).rounded(.down))
            return points[source]
        }
    }
}

public protocol CloudKitTransport: Sendable {
    func accountState() async -> CloudAccountState
    func discoverRoomZones() async throws -> [DiscoveredRoomZone]
    func fetchedChallengeVersion(in acceptedZone: AcceptedShareZoneReference, challengeID: ChallengeID) async -> CloudRecordVersion?
    func createRoomAndShare(_ root: SRRoomRecord, hostMembers: [SRRoomMemberRecord]) async throws -> CreatedRoomShare
    func saveShared(_ records: [CloudTypedRecord], in acceptedZone: AcceptedShareZoneReference, expected: CloudRecordVersion?) async throws -> CloudRecordVersion
    func fetchShared(in acceptedZone: AcceptedShareZoneReference) async throws -> [CloudRecordDescriptor]
    func savePrivateBlock(_ block: SRBlockEntryRecord) async throws
    func readPublic(_ type: CloudRecordType) async throws -> [CloudPublicRecord]
    func publicReportIntakePermitted() async -> Bool
    func writePublicReport(_ report: SRReportIntakeRecord) async throws -> CloudRecordVersion
}

public extension CloudKitTransport {
    func discoverRoomZones() async throws -> [DiscoveredRoomZone] { [] }
    func fetchedChallengeVersion(in acceptedZone: AcceptedShareZoneReference, challengeID: ChallengeID) async -> CloudRecordVersion? {
        _ = acceptedZone
        _ = challengeID
        return nil
    }
}

/// Explicit unavailable implementation for environments where live CloudKit
/// configuration evidence has not been supplied. It never falls back to a server.
public actor UnavailableCloudKitTransport: CloudKitTransport {
    public init(configuration: CloudDataConfiguration) { _ = configuration }
    public func accountState() -> CloudAccountState { .unavailable }
    public func createRoomAndShare(_ root: SRRoomRecord, hostMembers: [SRRoomMemberRecord]) throws -> CreatedRoomShare { _ = root; _ = hostMembers; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func saveShared(_ records: [CloudTypedRecord], in acceptedZone: AcceptedShareZoneReference, expected: CloudRecordVersion?) throws -> CloudRecordVersion { _ = records; _ = acceptedZone; _ = expected; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func fetchShared(in acceptedZone: AcceptedShareZoneReference) throws -> [CloudRecordDescriptor] { _ = acceptedZone; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func savePrivateBlock(_ block: SRBlockEntryRecord) throws { _ = block; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func readPublic(_ type: CloudRecordType) throws -> [CloudPublicRecord] { _ = type; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func publicReportIntakePermitted() -> Bool { false }
    public func writePublicReport(_ report: SRReportIntakeRecord) throws -> CloudRecordVersion { _ = report; throw CloudDataError.reportIntakeNotPermitted }
}

#if canImport(CloudKit)
/// A change-tag acknowledgement returned by the gateway after a successful
/// server mutation. The tag is never exposed outside the opaque version token.
public struct AppleCloudKitSavedRecord: Equatable, Sendable {
    public let identifier: String
    public let changeTag: String
    public let shareURL: URL?
    public init(identifier: String, changeTag: String, shareURL: URL? = nil) {
        self.identifier = identifier
        self.changeTag = changeTag
        self.shareURL = shareURL
    }
}

/// Injectable CloudKit operation seam. `AppleCloudKitTransport` owns all typed
/// mapping; this seam receives only already-mapped CK records and zones.
public protocol AppleCloudKitOperationGateway: Sendable {
    func accountStatus(in container: CKContainer) async throws -> CKAccountStatus
    func allRecordZones(in database: CKDatabase) async throws -> [CKRecordZone]
    func save(zone: CKRecordZone, in database: CKDatabase) async throws
    func atomicallySave(_ records: [CKRecord], expectedChangeTags: [String: String], in database: CKDatabase) async throws -> [AppleCloudKitSavedRecord]
    func save(_ records: [CKRecord], in database: CKDatabase) async throws
    func fetch(recordTypes: [String], in zone: CKRecordZone.ID?, database: CKDatabase) async throws -> [CKRecord]
}

public extension AppleCloudKitOperationGateway {
    func allRecordZones(in database: CKDatabase) async throws -> [CKRecordZone] {
        _ = database
        return []
    }
}

/// Callback bridge used only by the concrete Apple transport. Every bridge has
/// one operation completion and resumes its continuation exactly once.
public struct SystemAppleCloudKitOperationGateway: AppleCloudKitOperationGateway {
    public init() {}

    public func accountStatus(in container: CKContainer) async throws -> CKAccountStatus {
        try await withCheckedThrowingContinuation { continuation in
            container.accountStatus { status, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: status) }
            }
        }
    }

    public func allRecordZones(in database: CKDatabase) async throws -> [CKRecordZone] {
        try await database.allRecordZones()
    }

    public func save(zone: CKRecordZone, in database: CKDatabase) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let operation = CKModifyRecordZonesOperation(recordZonesToSave: [zone], recordZoneIDsToDelete: nil)
            operation.modifyRecordZonesResultBlock = { result in
                switch result {
                case .success: continuation.resume()
                case .failure(let error): continuation.resume(throwing: error)
                }
            }
            database.add(operation)
        }
    }

    public func atomicallySave(_ records: [CKRecord], expectedChangeTags: [String: String], in database: CKDatabase) async throws -> [AppleCloudKitSavedRecord] {
        let saveRecords = try await recordsForAtomicSave(records, expectedChangeTags: expectedChangeTags, database: database)
        let saved = try await save(saveRecords, in: database, atomically: true)
        return try saved.map { record in
            guard let changeTag = record.recordChangeTag, !changeTag.isEmpty else { throw CloudDataError.retryable }
            return AppleCloudKitSavedRecord(
                identifier: appleCloudKitRecordIdentifier(record.recordID),
                changeTag: changeTag,
                shareURL: (record as? CKShare)?.url
            )
        }
    }

    public func save(_ records: [CKRecord], in database: CKDatabase) async throws {
        _ = try await save(records, in: database, atomically: false)
    }

    public func fetch(recordTypes: [String], in zone: CKRecordZone.ID?, database: CKDatabase) async throws -> [CKRecord] {
        var values: [CKRecord] = []
        for recordType in recordTypes {
            let fetched: [CKRecord] = try await withCheckedThrowingContinuation { continuation in
                var records: [CKRecord] = []
                let query = CKQuery(recordType: recordType, predicate: NSPredicate(value: true))
                let operation = CKQueryOperation(query: query)
                operation.zoneID = zone
                var recordError: Error?
                operation.recordMatchedBlock = { _, result in
                    switch result {
                    case .success(let record): records.append(record)
                    case .failure(let error): recordError = error
                    }
                }
                operation.queryResultBlock = { result in
                    if let recordError { continuation.resume(throwing: recordError); return }
                    switch result {
                    case .success: continuation.resume(returning: records)
                    case .failure(let error): continuation.resume(throwing: error)
                    }
                }
                database.add(operation)
            }
            values += fetched
        }
        return values
    }

    private func save(_ records: [CKRecord], in database: CKDatabase, atomically: Bool) async throws -> [CKRecord] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[CKRecord], Error>) in
            let operation = CKModifyRecordsOperation(recordsToSave: records, recordIDsToDelete: nil)
            operation.savePolicy = .ifServerRecordUnchanged
            operation.isAtomic = atomically
            var saved: [CKRecord.ID: CKRecord] = [:]
            var perRecordError: Error?
            operation.perRecordSaveBlock = { recordID, result in
                switch result {
                case .success(let record): saved[recordID] = record
                case .failure(let error): perRecordError = error
                }
            }
            operation.modifyRecordsResultBlock = { result in
                if let perRecordError { continuation.resume(throwing: perRecordError); return }
                switch result {
                case .success:
                    let values = records.compactMap { saved[$0.recordID] }
                    guard values.count == records.count else { continuation.resume(throwing: CloudDataError.retryable); return }
                    continuation.resume(returning: values)
                case .failure(let error): continuation.resume(throwing: error)
                }
            }
            database.add(operation)
        }
    }

    private func recordsForAtomicSave(_ drafts: [CKRecord], expectedChangeTags: [String: String], database: CKDatabase) async throws -> [CKRecord] {
        guard !expectedChangeTags.isEmpty else { return drafts }
        var records: [CKRecord] = []
        for draft in drafts {
            let identifier = appleCloudKitRecordIdentifier(draft.recordID)
            guard let expectedChangeTag = expectedChangeTags[identifier] else { throw CloudDataError.conflict(try CloudRecordVersion(opaqueValue: "server-current")) }
            let current = try await fetchRecord(draft.recordID, in: database)
            guard current.recordChangeTag == expectedChangeTag else { throw CKError(.serverRecordChanged) }
            let draftKeys = Set(draft.allKeys())
            for key in current.allKeys() where !draftKeys.contains(key) { current[key] = nil }
            for key in draftKeys { current[key] = draft[key] }
            current.parent = draft.parent
            records.append(current)
        }
        return records
    }

    private func fetchRecord(_ recordID: CKRecord.ID, in database: CKDatabase) async throws -> CKRecord {
        try await withCheckedThrowingContinuation { continuation in
            database.fetch(withRecordID: recordID) { record, error in
                if let error { continuation.resume(throwing: error) }
                else if let record { continuation.resume(returning: record) }
                else { continuation.resume(throwing: CloudDataError.retryable) }
            }
        }
    }
}

private func appleCloudKitRecordIdentifier(_ recordID: CKRecord.ID) -> String {
    "\(recordID.zoneID.ownerName).\(recordID.zoneID.zoneName).\(recordID.recordName)"
}

/// In-memory registration is a composition seam after CKShare acceptance. Only
/// the opaque reference persists through CloudData; a raw zone object is never
/// returned by a repository result or written to the local queue.
public actor AppleCloudKitAcceptedZoneRegistry {
    private enum DatabasePlacement: Equatable {
        case privateOwner
        case shared
    }

    private struct Entry {
        let reference: AcceptedShareZoneReference
        let zoneID: CKRecordZone.ID
        let placement: DatabasePlacement
    }
    private var entries: [Entry] = []
    public init() {}

    public func register(_ zoneID: CKRecordZone.ID, for reference: AcceptedShareZoneReference) {
        register(zoneID, for: reference, placement: .shared)
    }

    fileprivate func registerPrivateOwnerZone(_ zoneID: CKRecordZone.ID, for reference: AcceptedShareZoneReference) {
        register(zoneID, for: reference, placement: .privateOwner)
    }

    private func register(_ zoneID: CKRecordZone.ID, for reference: AcceptedShareZoneReference, placement: DatabasePlacement) {
        entries.removeAll { $0.reference == reference }
        entries.append(Entry(reference: reference, zoneID: zoneID, placement: placement))
    }

    fileprivate func zone(for reference: AcceptedShareZoneReference) -> (zoneID: CKRecordZone.ID, usesPrivateDatabase: Bool)? {
        guard let entry = entries.first(where: { $0.reference == reference }) else { return nil }
        return (entry.zoneID, entry.placement == .privateOwner)
    }

    public func clear(_ reference: AcceptedShareZoneReference) {
        entries.removeAll { $0.reference == reference }
    }
}

/// Production CloudKit adapter. Its initializer receives a configured container
/// and performs no account, zone, fetch, or save operation until an explicit
/// protocol method is invoked.
public actor AppleCloudKitTransport: CloudKitTransport {
    private struct FetchedChallengeKey: Hashable {
        let zone: AcceptedShareZoneReference
        let challengeID: ChallengeID
    }

    private struct AuthoritativeRecordState: Sendable {
        let identifier: String
        let changeTag: String
    }

    private let container: CKContainer
    private let privateDatabase: CKDatabase
    private let sharedDatabase: CKDatabase
    private let publicDatabase: CKDatabase
    private let privateZoneID: CKRecordZone.ID
    private let gateway: any AppleCloudKitOperationGateway
    private let acceptedZones: AppleCloudKitAcceptedZoneRegistry
    private let reportPermission: Bool
    private var versionStates: [CloudRecordVersion: [AuthoritativeRecordState]] = [:]
    private var versionOrder: [CloudRecordVersion] = []
    private var nextVersionHandle = 0
    private var fetchedChallengeVersions: [FetchedChallengeKey: CloudRecordVersion] = [:]

    /// Production composition entry point. It accepts only CloudData-owned
    /// value configuration so application targets do not need to import
    /// CloudKit or construct a CKContainer. Construction is inert: it creates
    /// the container, default operation gateway, and empty accepted-zone
    /// registry, but performs no account, network, zone, fetch, or save work.
    public init(configuration: CloudDataConfiguration, reportPermission: Bool = false) {
        self.init(
            configuration: configuration,
            container: CKContainer(identifier: configuration.containerLabel),
            acceptedZones: AppleCloudKitAcceptedZoneRegistry(),
            gateway: SystemAppleCloudKitOperationGateway(),
            reportPermission: reportPermission
        )
    }

    /// Injectable composition seam for CloudData tests and controlled
    /// integrations. Application targets should use init(configuration:).
    public init(
        configuration: CloudDataConfiguration,
        container: CKContainer,
        acceptedZones: AppleCloudKitAcceptedZoneRegistry = AppleCloudKitAcceptedZoneRegistry(),
        gateway: any AppleCloudKitOperationGateway = SystemAppleCloudKitOperationGateway(),
        reportPermission: Bool = false
    ) {
        self.container = container
        self.privateDatabase = container.privateCloudDatabase
        self.sharedDatabase = container.sharedCloudDatabase
        self.publicDatabase = container.publicCloudDatabase
        self.privateZoneID = CKRecordZone.ID(zoneName: "ShapeRoomV2", ownerName: CKCurrentUserDefaultName)
        self.gateway = gateway
        self.acceptedZones = acceptedZones
        self.reportPermission = reportPermission && configuration.publicMetadataEnabled
    }

    public func registerAcceptedZone(_ zoneID: CKRecordZone.ID, for reference: AcceptedShareZoneReference) async {
        await acceptedZones.register(zoneID, for: reference)
    }

    public func fetchedChallengeVersion(in acceptedZone: AcceptedShareZoneReference, challengeID: ChallengeID) -> CloudRecordVersion? {
        fetchedChallengeVersions[FetchedChallengeKey(zone: acceptedZone, challengeID: challengeID)]
    }

    /// Rebuilds the opaque room-to-zone registry from CloudKit itself. This is required because an
    /// accepted CKShare remains in the shared database after the app process and its in-memory
    /// repositories have been recreated.
    public func discoverRoomZones() async throws -> [DiscoveredRoomZone] {
        try await requireReady()
        var discoveries: [DiscoveredRoomZone] = []

        let privateZones = try await gateway.allRecordZones(in: privateDatabase)
        if privateZones.contains(where: { $0.zoneID == privateZoneID }) {
            let records = try await gateway.fetch(
                recordTypes: [CloudRecordType.room.rawValue],
                in: privateZoneID,
                database: privateDatabase
            )
            for roomID in try roomIDs(in: records, zoneID: privateZoneID) {
                let reference = try AcceptedShareZoneReference(
                    opaqueHandle: "host-zone-\(roomID.rawValue.uuidString.lowercased())"
                )
                await acceptedZones.registerPrivateOwnerZone(privateZoneID, for: reference)
                discoveries.append(DiscoveredRoomZone(roomID: roomID, zone: reference))
            }
        }

        for zone in try await gateway.allRecordZones(in: sharedDatabase) {
            let records = try await gateway.fetch(
                recordTypes: [CloudRecordType.room.rawValue],
                in: zone.zoneID,
                database: sharedDatabase
            )
            for roomID in try roomIDs(in: records, zoneID: zone.zoneID) {
                let reference = try AcceptedShareZoneReference(
                    opaqueHandle: "accepted-zone-\(roomID.rawValue.uuidString.lowercased())"
                )
                await acceptedZones.register(zone.zoneID, for: reference)
                discoveries.append(DiscoveredRoomZone(roomID: roomID, zone: reference))
            }
        }

        return discoveries.reduce(into: []) { values, discovered in
            if !values.contains(discovered) { values.append(discovered) }
        }
    }

    public func acceptRoomShare(_ metadata: CKShare.Metadata) async throws -> (RoomID, AcceptedShareZoneReference) {
        guard let rootRecordID = metadata.hierarchicalRootRecordID else {
            throw CloudDataError.invalidReference
        }
        let recordName = rootRecordID.recordName
        guard recordName.hasPrefix("room-"),
              let uuid = UUID(uuidString: String(recordName.dropFirst("room-".count))) else {
            throw CloudDataError.invalidReference
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let operation = CKAcceptSharesOperation(shareMetadatas: [metadata])
            operation.acceptSharesResultBlock = { result in
                switch result {
                case .success: continuation.resume()
                case .failure(let error): continuation.resume(throwing: error)
                }
            }
            container.add(operation)
        }
        let roomID = RoomID(rawValue: uuid)
        let reference = try AcceptedShareZoneReference(
            opaqueHandle: "accepted-zone-\(uuid.uuidString.lowercased())"
        )
        await acceptedZones.register(rootRecordID.zoneID, for: reference)
        return (roomID, reference)
    }

    private func roomIDs(in records: [CKRecord], zoneID: CKRecordZone.ID) throws -> [RoomID] {
        try records.compactMap { record in
            let descriptor = try AppleCloudKitRecordCodec.descriptor(
                from: record,
                expectedScope: .sharedAcceptedZone,
                expectedZone: zoneID
            )
            guard case .room(let room) = descriptor.record else { return nil }
            return room.roomID
        }
    }

    public func accountState() async -> CloudAccountState {
        do {
            switch try await gateway.accountStatus(in: container) {
            case .available: return .ready
            case .noAccount: return .noICloudAccount
            case .restricted: return .permissionDenied
            case .couldNotDetermine: return .unavailable
            case .temporarilyUnavailable: return .unavailable
            @unknown default: return .unavailable
            }
        } catch {
            if case .accountUnavailable(let access) = map(error) {
                switch access {
                case .ready: return .ready
                case .noICloudAccount: return .noICloudAccount
                case .iCloudUnavailable: return .unavailable
                case .permissionDenied: return .permissionDenied
                }
            }
            return .unavailable
        }
    }

    public func createRoomAndShare(_ root: SRRoomRecord, hostMembers: [SRRoomMemberRecord]) async throws -> CreatedRoomShare {
        try await requireReady()
        guard hostMembers.count == 1, hostMembers[0].roomID == root.roomID, hostMembers[0].member.id == root.hostMemberID else {
            throw CloudDataError.writerDenied
        }
        do {
            try await gateway.save(zone: CKRecordZone(zoneID: privateZoneID), in: privateDatabase)
            let room = try AppleCloudKitRecordCodec.record(for: .room(root), zoneID: privateZoneID)
            let share = CKShare(rootRecord: room)
            share[CKShare.SystemFieldKey.title] = root.title as CKRecordValue
            share.publicPermission = .readWrite
            let members = try hostMembers.map { try AppleCloudKitRecordCodec.record(for: .roomMember($0), zoneID: privateZoneID) }
            let saved = try await gateway.atomicallySave([room, share] + members, expectedChangeTags: [:], in: privateDatabase)
            let key = root.roomID.rawValue.uuidString.lowercased()
            let hostZone = try AcceptedShareZoneReference(opaqueHandle: "host-zone-\(key)")
            await acceptedZones.registerPrivateOwnerZone(privateZoneID, for: hostZone)
            return CreatedRoomShare(
                share: try CloudShareReference(opaqueHandle: "share-\(key)"),
                hostZone: hostZone,
                invitationURL: saved.compactMap(\.shareURL).first
            )
        } catch let error as CloudDataError {
            throw error
        } catch {
            throw map(error)
        }
    }

    public func saveShared(_ records: [CloudTypedRecord], in acceptedZone: AcceptedShareZoneReference, expected: CloudRecordVersion?) async throws -> CloudRecordVersion {
        try await requireReady()
        guard !records.isEmpty, records.allSatisfy({ $0.scope == .sharedAcceptedZone }) else { throw CloudDataError.writerDenied }
        try CloudRecordBudgeting.validate(records)
        guard let accepted = await acceptedZones.zone(for: acceptedZone) else { throw CloudDataError.acceptedZoneRequired }
        do {
            let mapped = try records.map { try AppleCloudKitRecordCodec.record(for: $0, zoneID: accepted.zoneID) }
            let expectedChangeTags = try expectedChangeTags(for: expected, records: mapped)
            let destination = accepted.usesPrivateDatabase ? privateDatabase : sharedDatabase
            let saved = try await gateway.atomicallySave(mapped, expectedChangeTags: expectedChangeTags, in: destination)
            return try bindAuthoritativeVersion(to: saved, expectedRecordIDs: mapped.map(\.recordID))
        } catch let error as CloudDataError {
            throw error
        } catch {
            throw map(error)
        }
    }

    public func fetchShared(in acceptedZone: AcceptedShareZoneReference) async throws -> [CloudRecordDescriptor] {
        try await requireReady()
        guard let accepted = await acceptedZones.zone(for: acceptedZone) else { throw CloudDataError.acceptedZoneRequired }
        do {
            let source = accepted.usesPrivateDatabase ? privateDatabase : sharedDatabase
            let records = try await gateway.fetch(recordTypes: AppleCloudKitRecordCodec.sharedRecordTypes, in: accepted.zoneID, database: source)
            let descriptors = try records.map {
                try AppleCloudKitRecordCodec.descriptor(
                    from: $0,
                    expectedScope: .sharedAcceptedZone,
                    expectedZone: accepted.zoneID
                )
            }
            try cacheFetchedChallengeVersions(
                records: records,
                descriptors: descriptors,
                acceptedZone: acceptedZone
            )
            return descriptors
        } catch let error as CloudDataError {
            throw error
        } catch {
            throw map(error)
        }
    }

    public func savePrivateBlock(_ block: SRBlockEntryRecord) async throws {
        try await requireReady()
        do {
            try await gateway.save(zone: CKRecordZone(zoneID: privateZoneID), in: privateDatabase)
            let record = try AppleCloudKitRecordCodec.record(for: .blockEntry(block), zoneID: privateZoneID)
            try await gateway.save([record], in: privateDatabase)
        } catch let error as CloudDataError {
            throw error
        } catch {
            throw map(error)
        }
    }

    public func readPublic(_ type: CloudRecordType) async throws -> [CloudPublicRecord] {
        guard type == .templateMetadata || type == .featureFlag || type == .appNotice else { throw CloudDataError.writerDenied }
        try await requireReady()
        do {
            let records = try await gateway.fetch(recordTypes: [type.rawValue], in: nil, database: publicDatabase)
            return try records.map { try AppleCloudKitRecordCodec.publicRecord(from: $0) }
        } catch let error as CloudDataError {
            throw error
        } catch {
            throw map(error)
        }
    }

    public func publicReportIntakePermitted() -> Bool { reportPermission }

    public func writePublicReport(_ report: SRReportIntakeRecord) async throws -> CloudRecordVersion {
        try await requireReady()
        guard reportPermission else { throw CloudDataError.reportIntakeNotPermitted }
        do {
            let record = try AppleCloudKitRecordCodec.record(for: .reportIntake(report), zoneID: nil)
            try await gateway.save([record], in: publicDatabase)
            return try CloudRecordVersion(opaqueValue: "report-\(report.opaqueReportID)")
        } catch let error as CloudDataError {
            throw error
        } catch {
            throw map(error)
        }
    }

    private func requireReady() async throws {
        let state = await accountState().accessState
        guard state == .ready else { throw CloudDataError.accountUnavailable(state) }
    }

    private func map(_ error: Error) -> CloudDataError {
        guard let cloudError = error as? CKError else { return .retryable }
        switch cloudError.code {
        case .notAuthenticated: return .accountUnavailable(.noICloudAccount(.signInToICloud))
        case .permissionFailure: return .accountUnavailable(.permissionDenied(.openSettings))
        case .serverRecordChanged: return .conflict(try! CloudRecordVersion(opaqueValue: "server-current"))
        case .operationCancelled: return .cancellation
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy: return .retryable
        default: return .retryable
        }
    }

    private func expectedChangeTags(for expected: CloudRecordVersion?, records: [CKRecord]) throws -> [String: String] {
        guard let expected else { return [:] }
        guard let states = versionStates[expected], states.count == records.count else {
            throw CloudDataError.conflict(try CloudRecordVersion(opaqueValue: "server-current"))
        }
        let tags = Dictionary(uniqueKeysWithValues: states.map { ($0.identifier, $0.changeTag) })
        for record in records {
            guard let changeTag = tags[recordIdentifier(record.recordID)] else {
                throw CloudDataError.conflict(try CloudRecordVersion(opaqueValue: "server-current"))
            }
            _ = changeTag
        }
        return tags
    }

    private func cacheFetchedChallengeVersions(
        records: [CKRecord],
        descriptors: [CloudRecordDescriptor],
        acceptedZone: AcceptedShareZoneReference
    ) throws {
        var grouped: [ChallengeID: [CKRecord]] = [:]
        for (record, descriptor) in zip(records, descriptors) {
            let challengeID: ChallengeID? = switch descriptor.record {
            case .challenge(let value): value.challengeID
            case .shapeStroke(let value): value.challengeID
            case .shapePoint(let value): value.challengeID
            case .routeShareMetadata(let value): value.challengeID
            default: nil
            }
            if let challengeID { grouped[challengeID, default: []].append(record) }
        }
        for (challengeID, challengeRecords) in grouped {
            let saved = try challengeRecords.map { record -> AppleCloudKitSavedRecord in
                guard let changeTag = record.recordChangeTag, !changeTag.isEmpty else {
                    throw CloudDataError.retryable
                }
                return AppleCloudKitSavedRecord(
                    identifier: recordIdentifier(record.recordID),
                    changeTag: changeTag
                )
            }
            let version = try bindAuthoritativeVersion(
                to: saved,
                expectedRecordIDs: challengeRecords.map(\.recordID)
            )
            fetchedChallengeVersions[
                FetchedChallengeKey(zone: acceptedZone, challengeID: challengeID)
            ] = version
        }
    }

    private func bindAuthoritativeVersion(to saved: [AppleCloudKitSavedRecord], expectedRecordIDs: [CKRecord.ID]) throws -> CloudRecordVersion {
        guard saved.count == expectedRecordIDs.count else { throw CloudDataError.retryable }
        let expectedIdentifiers = Set(expectedRecordIDs.map(recordIdentifier))
        let states = try saved.map { record -> AuthoritativeRecordState in
            guard expectedIdentifiers.contains(record.identifier), !record.changeTag.isEmpty else {
                throw CloudDataError.retryable
            }
            return AuthoritativeRecordState(identifier: record.identifier, changeTag: record.changeTag)
        }
        guard Set(states.map(\.identifier)) == expectedIdentifiers else { throw CloudDataError.retryable }
        nextVersionHandle += 1
        let token = try CloudRecordVersion(opaqueValue: "ckv-\(nextVersionHandle)")
        versionStates[token] = states
        versionOrder.append(token)
        if versionOrder.count > 128, let expired = versionOrder.first {
            versionOrder.removeFirst()
            versionStates.removeValue(forKey: expired)
        }
        return token
    }

    private func recordIdentifier(_ recordID: CKRecord.ID) -> String {
        appleCloudKitRecordIdentifier(recordID)
    }
}

private enum AppleCloudKitRecordCodec {
    static let sharedRecordTypes = [
        CloudRecordType.room.rawValue,
        CloudRecordType.roomMember.rawValue,
        CloudRecordType.challenge.rawValue,
        CloudRecordType.shapeStroke.rawValue,
        CloudRecordType.shapePoint.rawValue,
        CloudRecordType.routeShareMetadata.rawValue,
        CloudRecordType.publishedResult.rawValue,
        CloudRecordType.resultStroke.rawValue,
        CloudRecordType.resultPoint.rawValue,
        CloudRecordType.reaction.rawValue,
        CloudRecordType.recap.rawValue
    ]

    static func record(for typed: CloudTypedRecord, zoneID: CKRecordZone.ID?) throws -> CKRecord {
        let recordID: CKRecord.ID
        if let zoneID { recordID = CKRecord.ID(recordName: name(for: typed), zoneID: zoneID) }
        else { recordID = CKRecord.ID(recordName: name(for: typed)) }
        let record = CKRecord(recordType: typed.recordType.rawValue, recordID: recordID)
        record["schemaVersion"] = CloudRecordSchema.schemaVersion as NSNumber
        switch typed {
        case .room(let value):
            record["roomID"] = value.roomID.rawValue.uuidString as NSString; record["title"] = value.title as NSString; record["invitationOnly"] = value.invitationOnly as NSNumber; record["hostMemberID"] = value.hostMemberID.rawValue.uuidString as NSString; record["revision"] = value.revision.value as NSNumber; record["archived"] = value.archived as NSNumber
        case .roomMember(let value):
            record["roomID"] = value.roomID.rawValue.uuidString as NSString; record["memberID"] = value.member.id.rawValue.uuidString as NSString; record["role"] = value.member.role.rawValue as NSString; record["nickname"] = value.member.projection.nickname as NSString; record["avatarStyle"] = value.member.projection.avatarStyle.rawValue as NSString; record["language"] = value.member.projection.language as NSString; record["membershipState"] = value.member.state.rawValue as NSString
        case .challenge(let value):
            record["roomID"] = value.roomID.rawValue.uuidString as NSString; record["challengeID"] = value.challengeID.rawValue.uuidString as NSString; record["shapeID"] = value.shapeID.rawValue.uuidString as NSString; record["state"] = value.state.rawValue as NSString; record["revealMode"] = value.revealMode.rawValue as NSString; record["guestRoutePass"] = value.guestRoutePass.rawValue as NSString; record["repeatCadence"] = value.repeatCadence.rawValue as NSString; record["scheduleBand"] = value.scheduleBand.rawValue as NSString; record["revision"] = value.revision.value as NSNumber
        case .shapeStroke(let value): record["challengeID"] = value.challengeID.rawValue.uuidString as NSString; record["ordinal"] = value.ordinal as NSNumber
        case .shapePoint(let value): record["challengeID"] = value.challengeID.rawValue.uuidString as NSString; record["strokeOrdinal"] = value.strokeOrdinal as NSNumber; record["ordinal"] = value.ordinal as NSNumber; record["x"] = value.x as NSNumber; record["y"] = value.y as NSNumber
        case .routeShareMetadata(let value): record["challengeID"] = value.challengeID.rawValue.uuidString as NSString; record["capsuleVersion"] = value.capsuleVersion as NSNumber; record["distanceBand"] = value.distanceBand.rawValue as NSString; record["followEnabled"] = value.followEnabled as NSNumber; record["privacyPolicyVersion"] = value.privacyPolicyVersion as NSNumber
        case .publishedResult(let value): record["resultID"] = value.opaqueResultID as NSString; record["roomID"] = value.roomID.rawValue.uuidString as NSString; record["challengeID"] = value.challengeID.rawValue.uuidString as NSString; record["memberID"] = value.memberID.rawValue.uuidString as NSString; record["completionBand"] = value.completionBand.rawValue as NSString; record["visibility"] = value.visibility.rawValue as NSString; record["message"] = (value.message ?? "") as NSString; record["revision"] = value.revision.value as NSNumber
        case .resultStroke(let value): record["resultID"] = value.opaqueResultID as NSString; record["ordinal"] = value.ordinal as NSNumber
        case .resultPoint(let value): record["resultID"] = value.opaqueResultID as NSString; record["strokeOrdinal"] = value.strokeOrdinal as NSNumber; record["ordinal"] = value.ordinal as NSNumber; record["x"] = value.x as NSNumber; record["y"] = value.y as NSNumber
        case .reaction(let value): let reaction = value.reaction; record["reactionID"] = reaction.id.rawValue.uuidString as NSString; record["roomID"] = reaction.roomID.rawValue.uuidString as NSString; record["challengeID"] = reaction.challengeID.rawValue.uuidString as NSString; record["resultID"] = reaction.opaqueResultID as NSString; record["memberID"] = reaction.memberID.rawValue.uuidString as NSString; record["emoji"] = reaction.emoji.rawValue as NSString; record["message"] = (reaction.message ?? "") as NSString; record["revision"] = reaction.revision.value as NSNumber
        case .recap(let value): let recap = value.recap; record["roomID"] = recap.roomID.rawValue.uuidString as NSString; record["challengeID"] = recap.challengeID.rawValue.uuidString as NSString; record["revealed"] = recap.revealed as NSNumber; record["memberCount"] = recap.memberCount as NSNumber; record["submittedCount"] = recap.submittedCount as NSNumber; record["resultIDs"] = recap.resultIDs as NSArray; record["distanceBands"] = recap.distanceBands.map(\.rawValue) as NSArray; record["themeVersion"] = recap.themeVersion as NSNumber
        case .quotaCycle(let value): record["cycleKey"] = value.cycleKey as NSString; record["capabilityClass"] = value.capabilityClass as NSString
        case .quotaEvent(let value): record["eventID"] = value.opaqueEventID as NSString; record["resourceID"] = value.resourceID as NSString; record["countDelta"] = value.countDelta as NSNumber
        case .blockEntry(let value): record["memberID"] = value.memberID.rawValue.uuidString as NSString; record["accountScope"] = value.account.opaqueValue as NSString
        case .reportIntake(let value): record["reportID"] = value.opaqueReportID as NSString; record["roomID"] = value.roomID.rawValue.uuidString as NSString; record["memberID"] = value.memberID.rawValue.uuidString as NSString; record["reason"] = value.reason.rawValue as NSString; record["coarseDay"] = value.coarseDay as NSNumber; record["appVersion"] = value.appVersion as NSString
        }
        if typed.parent != .none, let zoneID {
            record.parent = CKRecord.Reference(recordID: CKRecord.ID(recordName: name(for: typed.parent), zoneID: zoneID), action: .none)
        }
        return record
    }

    static func descriptor(from record: CKRecord, expectedScope: CloudDatabaseScope, expectedZone: CKRecordZone.ID?) throws -> CloudRecordDescriptor {
        guard let type = CloudRecordType(rawValue: record.recordType),
              (record["schemaVersion"] as? NSNumber)?.intValue == CloudRecordSchema.schemaVersion,
              Set(record.allKeys()) == Set(CloudRecordSchema.fieldNames(for: type)) else { throw CloudDataError.invalidRecord }
        if let expectedZone, record.recordID.zoneID != expectedZone { throw CloudDataError.acceptedZoneRequired }
        let typed = try typedRecord(from: record, type: type)
        let rootInSharedZone = expectedScope == .sharedAcceptedZone && type == .room && typed.scope == .privateCustomZone
        guard typed.scope == expectedScope || rootInSharedZone else { throw CloudDataError.invalidReference }
        guard typed.parent == .none || record.parent?.recordID.recordName == name(for: typed.parent) else { throw CloudDataError.invalidReference }
        return CloudRecordDescriptor(recordTypeName: type.rawValue, schemaVersion: CloudRecordSchema.schemaVersion, fieldNames: CloudRecordSchema.fieldNames(for: type), scope: typed.scope, parent: typed.parent, record: typed)
    }

    static func publicRecord(from record: CKRecord) throws -> CloudPublicRecord {
        guard let type = CloudRecordType(rawValue: record.recordType),
              (record["schemaVersion"] as? NSNumber)?.intValue == CloudRecordSchema.schemaVersion,
              Set(record.allKeys()) == Set(CloudRecordSchema.fieldNames(for: type)) else { throw CloudDataError.invalidRecord }
        switch type {
        case .templateMetadata: return .templateMetadata(version: try integer(record, "version"))
        case .featureFlag: return .featureFlag(version: try integer(record, "version"), enabled: try bool(record, "enabled"))
        case .appNotice: return .appNotice(version: try integer(record, "version"), code: try text(record, "code"))
        default: throw CloudDataError.writerDenied
        }
    }

    private static func typedRecord(from record: CKRecord, type: CloudRecordType) throws -> CloudTypedRecord {
        switch type {
        case .room: return .room(try SRRoomRecord(roomID: roomID(record, "roomID"), title: text(record, "title"), invitationOnly: bool(record, "invitationOnly"), hostMemberID: memberID(record, "hostMemberID"), revision: try RoomRevision(integer(record, "revision")), archived: bool(record, "archived")))
        case .roomMember:
            let member = RoomMember(id: try memberID(record, "memberID"), projection: try RoomProfileProjection(opaqueProfileID: "remote-\(try text(record, "memberID"))", nickname: text(record, "nickname"), avatarStyle: try RoomAvatarStyle(rawValue: text(record, "avatarStyle")).unwrap(), language: text(record, "language")), role: try RoomMembershipRole(rawValue: text(record, "role")).unwrap(), state: try RoomMembershipState(rawValue: text(record, "membershipState")).unwrap())
            return .roomMember(SRRoomMemberRecord(roomID: try roomID(record, "roomID"), member: member))
        case .challenge: return .challenge(SRChallengeRecord(roomID: try roomID(record, "roomID"), challengeID: try challengeID(record, "challengeID"), shapeID: try shapeID(record, "shapeID"), state: try RoomChallengeState(rawValue: text(record, "state")).unwrap(), revealMode: try RoomRevealMode(rawValue: text(record, "revealMode")).unwrap(), guestRoutePass: try GuestRoutePass(rawValue: text(record, "guestRoutePass")).unwrap(), repeatCadence: try RoomRepeatCadence(rawValue: text(record, "repeatCadence")).unwrap(), scheduleBand: try RoomScheduleBand(rawValue: text(record, "scheduleBand")).unwrap(), revision: try RoomRevision(integer(record, "revision"))))
        case .shapeStroke: return .shapeStroke(try SRShapeStrokeRecord(challengeID: challengeID(record, "challengeID"), ordinal: integer(record, "ordinal")))
        case .shapePoint: return .shapePoint(try SRShapePointRecord(challengeID: challengeID(record, "challengeID"), strokeOrdinal: integer(record, "strokeOrdinal"), ordinal: integer(record, "ordinal"), x: double(record, "x"), y: double(record, "y")))
        case .routeShareMetadata: return .routeShareMetadata(try SRRouteShareMetadataRecord(challengeID: challengeID(record, "challengeID"), capsuleVersion: integer(record, "capsuleVersion"), distanceBand: try RoomDistanceBand(rawValue: text(record, "distanceBand")).unwrap(), followEnabled: bool(record, "followEnabled"), privacyPolicyVersion: integer(record, "privacyPolicyVersion")))
        case .publishedResult: return .publishedResult(try SRPublishedResultRecord(opaqueResultID: text(record, "resultID"), roomID: roomID(record, "roomID"), challengeID: challengeID(record, "challengeID"), memberID: memberID(record, "memberID"), completionBand: try RoomCompletionBand(rawValue: text(record, "completionBand")).unwrap(), visibility: try RoomResultVisibility(rawValue: text(record, "visibility")).unwrap(), message: optionalText(record, "message"), revision: try RoomRevision(integer(record, "revision"))))
        case .resultStroke: return .resultStroke(try SRResultStrokeRecord(opaqueResultID: text(record, "resultID"), ordinal: integer(record, "ordinal")))
        case .resultPoint: return .resultPoint(try SRResultPointRecord(opaqueResultID: text(record, "resultID"), strokeOrdinal: integer(record, "strokeOrdinal"), ordinal: integer(record, "ordinal"), x: double(record, "x"), y: double(record, "y")))
        case .reaction: return .reaction(SRReactionRecord(reaction: try RoomReaction(id: ReactionID(rawValue: uuid(record, "reactionID")), roomID: roomID(record, "roomID"), challengeID: challengeID(record, "challengeID"), opaqueResultID: text(record, "resultID"), memberID: memberID(record, "memberID"), emoji: try RoomReactionEmoji(rawValue: text(record, "emoji")).unwrap(), message: optionalText(record, "message"), revision: try RoomRevision(integer(record, "revision")))))
        case .recap:
            let identifiers = (record["resultIDs"] as? [String]) ?? []
            let bands = try ((record["distanceBands"] as? [String]) ?? []).map { try RoomDistanceBand(rawValue: $0).unwrap() }
            return .recap(SRRecapRecord(recap: try RoomRecap(roomID: roomID(record, "roomID"), challengeID: challengeID(record, "challengeID"), revealed: bool(record, "revealed"), memberCount: integer(record, "memberCount"), submittedCount: integer(record, "submittedCount"), resultIDs: identifiers, distanceBands: bands, themeVersion: integer(record, "themeVersion"))))
        case .quotaCycle: return .quotaCycle(try SRQuotaCycleRecord(cycleKey: text(record, "cycleKey"), capabilityClass: text(record, "capabilityClass")))
        case .quotaEvent: return .quotaEvent(try SRQuotaEventRecord(opaqueEventID: text(record, "eventID"), resourceID: text(record, "resourceID"), countDelta: integer(record, "countDelta")))
        case .blockEntry: return .blockEntry(SRBlockEntryRecord(memberID: try memberID(record, "memberID"), account: try CloudAccountScope(opaqueValue: text(record, "accountScope"))))
        case .reportIntake: return .reportIntake(try SRReportIntakeRecord(opaqueReportID: text(record, "reportID"), roomID: roomID(record, "roomID"), memberID: memberID(record, "memberID"), reason: try RoomReportReason(rawValue: text(record, "reason")).unwrap(), coarseDay: integer(record, "coarseDay"), appVersion: text(record, "appVersion")))
        case .templateMetadata, .featureFlag, .appNotice: throw CloudDataError.invalidRecord
        }
    }

    private static func name(for record: CloudTypedRecord) -> String {
        switch record {
        case .room(let value): "room-\(value.roomID.rawValue.uuidString.lowercased())"
        case .roomMember(let value): "member-\(value.roomID.rawValue.uuidString.lowercased())-\(value.member.id.rawValue.uuidString.lowercased())"
        case .challenge(let value): "challenge-\(value.challengeID.rawValue.uuidString.lowercased())"
        case .shapeStroke(let value): "shape-stroke-\(value.challengeID.rawValue.uuidString.lowercased())-\(value.ordinal)"
        case .shapePoint(let value): "shape-point-\(value.challengeID.rawValue.uuidString.lowercased())-\(value.strokeOrdinal)-\(value.ordinal)"
        case .routeShareMetadata(let value): "route-metadata-\(value.challengeID.rawValue.uuidString.lowercased())"
        case .publishedResult(let value): "result-\(value.opaqueResultID)"
        case .resultStroke(let value): "result-stroke-\(value.opaqueResultID)-\(value.ordinal)"
        case .resultPoint(let value): "result-point-\(value.opaqueResultID)-\(value.strokeOrdinal)-\(value.ordinal)"
        case .reaction(let value): "reaction-\(value.reaction.id.rawValue.uuidString.lowercased())"
        case .recap(let value): "recap-\(value.recap.challengeID.rawValue.uuidString.lowercased())"
        case .quotaCycle(let value): "quota-cycle-\(value.cycleKey)"
        case .quotaEvent(let value): "quota-event-\(value.opaqueEventID)"
        case .blockEntry(let value): "block-\(value.memberID.rawValue.uuidString.lowercased())"
        case .reportIntake(let value): "report-\(value.opaqueReportID)"
        }
    }

    private static func name(for parent: CloudRecordParent) -> String {
        switch parent {
        case .none: ""
        case .room(let value): "room-\(value.rawValue.uuidString.lowercased())"
        case .challenge(let value): "challenge-\(value.rawValue.uuidString.lowercased())"
        case .result(let value): "result-\(value)"
        }
    }

    private static func text(_ record: CKRecord, _ key: String) throws -> String { guard let value = record[key] as? String else { throw CloudDataError.invalidRecord }; return value }
    private static func optionalText(_ record: CKRecord, _ key: String) -> String? { let value = record[key] as? String; return value?.isEmpty == true ? nil : value }
    private static func integer(_ record: CKRecord, _ key: String) throws -> Int { guard let value = record[key] as? NSNumber else { throw CloudDataError.invalidRecord }; return value.intValue }
    private static func double(_ record: CKRecord, _ key: String) throws -> Double { guard let value = record[key] as? NSNumber else { throw CloudDataError.invalidRecord }; return value.doubleValue }
    private static func bool(_ record: CKRecord, _ key: String) throws -> Bool { guard let value = record[key] as? NSNumber else { throw CloudDataError.invalidRecord }; return value.boolValue }
    private static func uuid(_ record: CKRecord, _ key: String) throws -> UUID { guard let value = UUID(uuidString: try text(record, key)) else { throw CloudDataError.invalidRecord }; return value }
    private static func roomID(_ record: CKRecord, _ key: String) throws -> RoomID { RoomID(rawValue: try uuid(record, key)) }
    private static func memberID(_ record: CKRecord, _ key: String) throws -> RoomMemberID { RoomMemberID(rawValue: try uuid(record, key)) }
    private static func challengeID(_ record: CKRecord, _ key: String) throws -> ChallengeID { ChallengeID(rawValue: try uuid(record, key)) }
    private static func shapeID(_ record: CKRecord, _ key: String) throws -> ShapeID { ShapeID(rawValue: try uuid(record, key)) }
}

private extension Optional where Wrapped: RawRepresentable, Wrapped.RawValue == String {
    func unwrap() throws -> Wrapped { guard let self else { throw CloudDataError.invalidRecord }; return self }
}
#else
/// A non-CloudKit platform has an explicit unavailable implementation rather
/// than an HTTP or custom-server fallback.
public actor AppleCloudKitTransport: CloudKitTransport {
    public init(configuration: CloudDataConfiguration) { _ = configuration }
    public func accountState() -> CloudAccountState { .unavailable }
    public func createRoomAndShare(_ root: SRRoomRecord, hostMembers: [SRRoomMemberRecord]) throws -> CreatedRoomShare { _ = root; _ = hostMembers; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func saveShared(_ records: [CloudTypedRecord], in acceptedZone: AcceptedShareZoneReference, expected: CloudRecordVersion?) throws -> CloudRecordVersion { _ = records; _ = acceptedZone; _ = expected; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func fetchShared(in acceptedZone: AcceptedShareZoneReference) throws -> [CloudRecordDescriptor] { _ = acceptedZone; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func savePrivateBlock(_ block: SRBlockEntryRecord) throws { _ = block; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func readPublic(_ type: CloudRecordType) throws -> [CloudPublicRecord] { _ = type; throw CloudDataError.accountUnavailable(.iCloudUnavailable(.retry)) }
    public func publicReportIntakePermitted() -> Bool { false }
    public func writePublicReport(_ report: SRReportIntakeRecord) throws -> CloudRecordVersion { _ = report; throw CloudDataError.reportIntakeNotPermitted }
}
#endif

/// Deterministic injected transport for unit tests and explicit Demo composition.
public actor MockCloudKitTransport: CloudKitTransport {
    private var state: CloudAccountState
    private var descriptors: [CloudRecordDescriptor]
    private var sharedSaves: [(AcceptedShareZoneReference, [CloudTypedRecord])]
    private var privateBlocks: [SRBlockEntryRecord]
    private var reportPermission: Bool
    private let invitationURL: URL?
    private var discoveredRooms: [DiscoveredRoomZone]
    private var restoredChallengeVersions: [ChallengeID: CloudRecordVersion]
    private var nextError: CloudDataError?

    public init(state: CloudAccountState = .ready, descriptors: [CloudRecordDescriptor] = [], reportPermission: Bool = false, invitationURL: URL? = nil, discoveredRooms: [DiscoveredRoomZone] = [], restoredChallengeVersions: [ChallengeID: CloudRecordVersion] = [:]) {
        self.state = state; self.descriptors = descriptors; self.sharedSaves = []; self.privateBlocks = []; self.reportPermission = reportPermission; self.invitationURL = invitationURL; self.discoveredRooms = discoveredRooms; self.restoredChallengeVersions = restoredChallengeVersions; self.nextError = nil
    }

    public func accountState() -> CloudAccountState { state }
    public func discoverRoomZones() throws -> [DiscoveredRoomZone] {
        try takeNextError()
        guard state == .ready else { throw CloudDataError.accountUnavailable(state.accessState) }
        return discoveredRooms
    }
    public func fetchedChallengeVersion(in acceptedZone: AcceptedShareZoneReference, challengeID: ChallengeID) -> CloudRecordVersion? {
        _ = acceptedZone
        return restoredChallengeVersions[challengeID]
    }
    public func setAccountState(_ value: CloudAccountState) { state = value }
    public func failNext(_ error: CloudDataError?) { nextError = error }
    public func createRoomAndShare(_ root: SRRoomRecord, hostMembers: [SRRoomMemberRecord]) throws -> CreatedRoomShare {
        try takeNextError()
        guard state == .ready else { throw CloudDataError.accountUnavailable(state.accessState) }
        let rootRecord = CloudTypedRecord.room(root)
        descriptors.append(CloudRecordMapper().descriptor(for: rootRecord))
        descriptors += hostMembers.map { CloudRecordMapper().descriptor(for: .roomMember($0)) }
        let key = root.roomID.rawValue.uuidString.lowercased()
        return CreatedRoomShare(share: try CloudShareReference(opaqueHandle: "share-\(key)"), hostZone: try AcceptedShareZoneReference(opaqueHandle: "zone-\(key)"), invitationURL: invitationURL)
    }
    public func saveShared(_ records: [CloudTypedRecord], in acceptedZone: AcceptedShareZoneReference, expected: CloudRecordVersion?) throws -> CloudRecordVersion {
        try takeNextError()
        guard state == .ready else { throw CloudDataError.accountUnavailable(state.accessState) }
        guard records.allSatisfy({ $0.scope == .sharedAcceptedZone }) else { throw CloudDataError.writerDenied }
        try CloudRecordBudgeting.validate(records)
        sharedSaves.append((acceptedZone, records))
        descriptors += records.map { CloudRecordMapper().descriptor(for: $0) }
        _ = expected
        return try CloudRecordVersion(opaqueValue: "v-\(sharedSaves.count)")
    }
    public func fetchShared(in acceptedZone: AcceptedShareZoneReference) throws -> [CloudRecordDescriptor] {
        try takeNextError()
        guard state == .ready else { throw CloudDataError.accountUnavailable(state.accessState) }
        _ = acceptedZone
        return descriptors
    }
    public func savePrivateBlock(_ block: SRBlockEntryRecord) throws {
        try takeNextError(); guard state == .ready else { throw CloudDataError.accountUnavailable(state.accessState) }; descriptors.append(CloudRecordMapper().descriptor(for: .blockEntry(block))); privateBlocks.append(block)
    }
    public func readPublic(_ type: CloudRecordType) throws -> [CloudPublicRecord] {
        try takeNextError()
        guard type == .templateMetadata || type == .featureFlag || type == .appNotice else { throw CloudDataError.writerDenied }
        return []
    }
    public func publicReportIntakePermitted() -> Bool { reportPermission }
    public func writePublicReport(_ report: SRReportIntakeRecord) throws -> CloudRecordVersion {
        try takeNextError(); guard reportPermission else { throw CloudDataError.reportIntakeNotPermitted }; descriptors.append(CloudRecordMapper().descriptor(for: .reportIntake(report))); return try CloudRecordVersion(opaqueValue: "report-\(descriptors.count)")
    }
    public func savedShared() -> [(AcceptedShareZoneReference, [CloudTypedRecord])] { sharedSaves }
    public func savedBlocks() -> [SRBlockEntryRecord] { privateBlocks }
    private func takeNextError() throws { if let nextError { self.nextError = nil; throw nextError } }
}

public actor CloudRoomAccessGate: RoomAccessGating {
    private let transport: any CloudKitTransport
    public init(transport: any CloudKitTransport) { self.transport = transport }
    public func state(for operation: RoomAccessOperation) async -> RoomAccessState {
        _ = operation
        return await transport.accountState().accessState
    }
}

private extension CloudAccountState {
    var accessState: RoomAccessState {
        switch self {
        case .ready: .ready
        case .noICloudAccount: .noICloudAccount(.signInToICloud)
        case .unavailable: .iCloudUnavailable(.retry)
        case .permissionDenied: .permissionDenied(.openSettings)
        }
    }
}

public actor CloudProfileProjectionStore {
    private struct Entry: Equatable, Sendable {
        let account: CloudAccountScope
        let profile: RoomLocalProfileScope
        let projection: RoomProfileProjection
    }
    private var entries: [Entry] = []
    public init() {}
    public func save(_ projection: RoomProfileProjection, for profile: RoomLocalProfileScope, account: CloudAccountScope) {
        entries.removeAll { $0.account == account && $0.profile == profile }
        entries.append(Entry(account: account, profile: profile, projection: projection))
    }
    public func projection(for profile: RoomLocalProfileScope, account: CloudAccountScope) -> RoomProfileProjection? {
        entries.first { $0.account == account && $0.profile == profile }?.projection
    }
    public func clear(profile: RoomLocalProfileScope, account: CloudAccountScope) { entries.removeAll { $0.account == account && $0.profile == profile } }
    public func clear(account: CloudAccountScope) { entries.removeAll { $0.account == account } }
}

public actor AcceptedShareZoneStore {
    private struct Entry: Equatable, Sendable { let account: CloudAccountScope; let roomID: RoomID; let zone: AcceptedShareZoneReference }
    private var entries: [Entry] = []
    public init() {}
    public func save(_ zone: AcceptedShareZoneReference, roomID: RoomID, account: CloudAccountScope) {
        entries.removeAll { $0.account == account && $0.roomID == roomID }
        entries.append(Entry(account: account, roomID: roomID, zone: zone))
    }
    public func zone(roomID: RoomID, account: CloudAccountScope) -> AcceptedShareZoneReference? { entries.first { $0.account == account && $0.roomID == roomID }?.zone }
    public func clear(account: CloudAccountScope) { entries.removeAll { $0.account == account } }
}

/// Keeps the host's CKShare URL across app relaunches. A production composition supplies an
/// app-support URL; tests use the default memory-only form. The file contains no route geometry,
/// participant list, or raw CloudKit zone identifier.
public actor CloudInvitationURLStore {
    private struct Entry: Codable, Equatable, Sendable {
        let account: CloudAccountScope
        let roomID: RoomID
        let url: URL
    }

    private let storageURL: URL?
    private var entries: [Entry] = []
    private var didLoad = false

    public init(storageURL: URL? = nil) {
        self.storageURL = storageURL
    }

    public func save(_ url: URL?, roomID: RoomID, account: CloudAccountScope) {
        loadIfNeeded()
        entries.removeAll { $0.account == account && $0.roomID == roomID }
        if let url { entries.append(Entry(account: account, roomID: roomID, url: url)) }
        persist()
    }

    public func url(roomID: RoomID, account: CloudAccountScope) -> URL? {
        loadIfNeeded()
        return entries.first { $0.account == account && $0.roomID == roomID }?.url
    }

    public func clear(account: CloudAccountScope) {
        loadIfNeeded()
        entries.removeAll { $0.account == account }
        persist()
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        guard let storageURL,
              let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([Entry].self, from: data) else { return }
        entries = decoded
    }

    private func persist() {
        guard let storageURL else { return }
        do {
            try FileManager.default.createDirectory(
                at: storageURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(entries)
            try data.write(to: storageURL, options: [.atomic, .completeFileProtection])
        } catch {
            // The successfully created CloudKit share remains authoritative. Keep the URL in this
            // process and allow a later successful write to repair local persistence.
        }
    }
}

/// Names the complete scope of one shared challenge record set. The associated
/// version is an opaque acknowledgement owned by the transport, never a local
/// revision-derived substitute.
public struct CloudChallengeVersionKey: Codable, Equatable, Hashable, Sendable {
    public let account: CloudAccountScope
    public let zone: AcceptedShareZoneReference
    public let roomID: RoomID
    public let challengeID: ChallengeID

    public init(account: CloudAccountScope, zone: AcceptedShareZoneReference, roomID: RoomID, challengeID: ChallengeID) {
        self.account = account
        self.zone = zone
        self.roomID = roomID
        self.challengeID = challengeID
    }
}

/// Composition boundary for authoritative shared-record acknowledgements. A
/// production host may retain this cache with its approved local profile store;
/// the default actor is intentionally inert until a successful CloudKit save
/// provides an opaque token.
public protocol CloudChallengeVersionStoring: Sendable {
    func version(for key: CloudChallengeVersionKey) async -> CloudRecordVersion?
    func save(_ version: CloudRecordVersion, for key: CloudChallengeVersionKey) async
    func remove(_ key: CloudChallengeVersionKey) async
    func clear(account: CloudAccountScope) async
}

public actor CloudChallengeVersionStore: CloudChallengeVersionStoring {
    private var values: [CloudChallengeVersionKey: CloudRecordVersion] = [:]

    public init() {}

    public func version(for key: CloudChallengeVersionKey) -> CloudRecordVersion? { values[key] }
    public func save(_ version: CloudRecordVersion, for key: CloudChallengeVersionKey) { values[key] = version }
    public func remove(_ key: CloudChallengeVersionKey) { values.removeValue(forKey: key) }
    public func clear(account: CloudAccountScope) { values = values.filter { $0.key.account != account } }
}

public enum CloudQueuedOperation: Equatable, Sendable {
    case shared(records: [CloudTypedRecord], zone: AcceptedShareZoneReference, account: CloudAccountScope, expected: CloudRecordVersion?)
    case report(SRReportIntakeRecord, account: CloudAccountScope)
}

public actor CloudOutboundQueue {
    private var values: [CloudQueuedOperation] = []
    public init() {}
    public func enqueue(_ value: CloudQueuedOperation) throws {
        guard !values.contains(value) else { return }
        guard values.count < 64 else { throw CloudDataError.queueCapacityExceeded }
        values.append(value)
    }
    public func pending(account: CloudAccountScope) -> [CloudQueuedOperation] {
        values.filter {
            switch $0 {
            case .shared(_, _, let storedAccount, _), .report(_, let storedAccount): storedAccount == account
            }
        }
    }
    /// Returns only shared operations whose one typed challenge record matches
    /// this exact account, accepted zone, room, and challenge. No opaque blob
    /// decoding is used to derive the index.
    public func pendingSharedChallengeOperations(account: CloudAccountScope, zone: AcceptedShareZoneReference, roomID: RoomID, challengeID: ChallengeID) -> [CloudQueuedOperation] {
        pendingSharedChallengeOperations(account: account, zone: zone, roomID: roomID).filter { operation in
            guard case .shared(let records, _, _, _) = operation,
                  let reference = challengeReference(in: records) else {
                return false
            }
            return reference.challengeID == challengeID
        }
    }
    /// Room-wide form used to fail closed before a new challenge can replace
    /// a queued write for the same accepted share zone.
    public func pendingSharedChallengeOperations(account: CloudAccountScope, zone: AcceptedShareZoneReference, roomID: RoomID) -> [CloudQueuedOperation] {
        values.filter { operation in
            guard case .shared(let records, let storedZone, let storedAccount, _) = operation,
                  storedAccount == account,
                  storedZone == zone,
                  let reference = challengeReference(in: records) else {
                return false
            }
            return reference.roomID == roomID
        }
    }
    @discardableResult
    public func removeExactly(_ value: CloudQueuedOperation) -> Bool {
        guard let index = values.firstIndex(of: value) else { return false }
        values.remove(at: index)
        return true
    }
    public func remove(_ value: CloudQueuedOperation) { _ = removeExactly(value) }
    public func clear(account: CloudAccountScope) {
        values.removeAll {
            switch $0 {
            case .shared(_, _, let storedAccount, _), .report(_, let storedAccount): storedAccount == account
            }
        }
    }

    private func challengeReference(in records: [CloudTypedRecord]) -> (roomID: RoomID, challengeID: ChallengeID)? {
        let challenges = records.compactMap { record -> SRChallengeRecord? in
            guard case .challenge(let challenge) = record else { return nil }
            return challenge
        }
        guard challenges.count == 1, let challenge = challenges.first else { return nil }
        return (challenge.roomID, challenge.challengeID)
    }
}

public struct ResultPublishContext: Equatable, Hashable, Sendable {
    public let account: CloudAccountScope
    public let localProfile: RoomLocalProfileScope
    public let roomID: RoomID
    public let acceptedZone: AcceptedShareZoneReference
    public let challengeID: ChallengeID
    public let memberID: RoomMemberID
    public init(account: CloudAccountScope, localProfile: RoomLocalProfileScope, roomID: RoomID, acceptedZone: AcceptedShareZoneReference, challengeID: ChallengeID, memberID: RoomMemberID) {
        self.account = account; self.localProfile = localProfile; self.roomID = roomID; self.acceptedZone = acceptedZone; self.challengeID = challengeID; self.memberID = memberID
    }
}

public protocol ResultPublishingRepository: Sendable {
    func publish(_ approved: ApprovedPublishedShapeResult, context: ResultPublishContext, expected: CloudRecordVersion?) async throws -> RoomPublishedResultView
    func resume(_ approved: ApprovedPublishedShapeResult, context: ResultPublishContext) async throws -> RoomPublishedResultView
}

public actor CloudResultPublishingRepository: ResultPublishingRepository {
    private struct PendingIntent: Equatable, Sendable { let result: PublishedShapeResult; let context: ResultPublishContext }
    /// Scope is intentionally broader than an individual result: once one
    /// acknowledged result cannot commit locally, that account/profile/room
    /// cannot begin a second remote result write until recovery completes.
    private struct PendingLocalCommitScope: Hashable, Sendable {
        let account: CloudAccountScope
        let localProfile: RoomLocalProfileScope
        let roomID: RoomID
    }
    private struct PendingLocalCommit: Sendable {
        let resultID: PublishedResultID
        let view: RoomPublishedResultView
    }
    private let local: any RoomRepository
    private let mutationLeases: (any RoomMutationLeasing)?
    private let transport: any CloudKitTransport
    private let mapper: CloudRecordMapper
    private var pending: [PendingIntent] = []
    private var pendingLocalCommits: [PendingLocalCommitScope: PendingLocalCommit] = [:]

    public init(local: any RoomRepository, transport: any CloudKitTransport, mapper: CloudRecordMapper = CloudRecordMapper(), mutationLeases: (any RoomMutationLeasing)? = nil) {
        self.local = local; self.mutationLeases = mutationLeases ?? (local as? any RoomMutationLeasing); self.transport = transport; self.mapper = mapper
    }

    public func publish(_ approved: ApprovedPublishedShapeResult, context: ResultPublishContext, expected: CloudRecordVersion? = nil) async throws -> RoomPublishedResultView {
        guard approved.isAuthorized() else { throw CloudDataError.publicationNotApproved }
        return try await publishApproved(approved.result, context: context, expected: expected, retainOnTransientFailure: true)
    }

    public func resume(_ approved: ApprovedPublishedShapeResult, context: ResultPublishContext) async throws -> RoomPublishedResultView {
        guard approved.isAuthorized() else { throw CloudDataError.publicationNotApproved }
        let scope = try pendingLocalCommitScope(for: approved.result, context: context)
        if let pending = pendingLocalCommits[scope] {
            guard pending.resultID == approved.result.id else { throw CloudDataError.migrationRequired }
            return try await recoverPendingLocalCommit(resultID: approved.result.id, context: context)
        }
        guard let index = pending.firstIndex(where: { $0.result.id == approved.result.id && $0.context == context }) else { throw CloudDataError.publicationNotApproved }
        let view = try await publishApproved(approved.result, context: context, expected: nil, retainOnTransientFailure: false)
        pending.remove(at: index)
        return view
    }

    public func pendingResults() -> [PublishedShapeResult] { pending.map(\.result) }

    public func transactionRecovery(resultID: PublishedResultID, context: ResultPublishContext) -> CloudResultPublishRecovery? {
        let scope = PendingLocalCommitScope(account: context.account, localProfile: context.localProfile, roomID: context.roomID)
        guard pendingLocalCommits[scope]?.resultID == resultID else { return nil }
        return .remoteResultAwaitingLocalCommit(resultID)
    }

    /// Finishes an account-scoped local result commit after CloudKit already
    /// acknowledged the matching publish. This performs no second remote save.
    public func recoverPendingLocalCommit(resultID: PublishedResultID, context: ResultPublishContext) async throws -> RoomPublishedResultView {
        let scope = PendingLocalCommitScope(account: context.account, localProfile: context.localProfile, roomID: context.roomID)
        guard let pending = pendingLocalCommits[scope], pending.resultID == resultID else { throw CloudDataError.migrationRequired }
        let (mutations, lease) = try await reserveRoomMutation(pending.view.roomID)
        do {
            let stored = try await mutations.applyPublishedResult(pending.view, lease: lease)
            pendingLocalCommits.removeValue(forKey: scope)
            await releaseRoomMutation(lease, using: mutations)
            return stored
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    private func publishApproved(_ result: PublishedShapeResult, context: ResultPublishContext, expected: CloudRecordVersion?, retainOnTransientFailure: Bool) async throws -> RoomPublishedResultView {
        let scope = try pendingLocalCommitScope(for: result, context: context)
        let completionBand: RoomCompletionBand = result.completionBand == .completed ? .completed : .completedRecently
        let visibility: RoomResultVisibility = result.revealState == .revealed ? .visible : .concealed
        let view = try RoomPublishedResultView(opaqueResultID: result.id.opaqueValue, roomID: result.roomID, challengeID: context.challengeID, memberID: context.memberID, normalizedArtwork: result.normalizedArtwork, completionBand: completionBand, visibility: visibility, message: result.message)
        let records = try mapper.records(for: view)
        let (mutations, lease) = try await reserveRoomMutation(result.roomID)
        do {
            try ensureNoPendingLocalCommit(scope)
            let access = await transport.accountState().accessState
            guard access == .ready else { throw CloudDataError.accountUnavailable(access) }
            _ = try await transport.saveShared(records, in: context.acceptedZone, expected: expected)
            do {
                let stored = try await mutations.applyPublishedResult(view, lease: lease)
                await releaseRoomMutation(lease, using: mutations)
                return stored
            } catch {
                pendingLocalCommits[scope] = PendingLocalCommit(resultID: result.id, view: view)
                throw error
            }
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            if let cloudError = error as? CloudDataError,
               pendingLocalCommits[scope] == nil,
               retainOnTransientFailure && (cloudError == .retryable || isUnavailable(cloudError)) {
                if !pending.contains(where: { $0.result.id == result.id && $0.context == context }) { pending.append(PendingIntent(result: result, context: context)) }
            }
            throw error
        }
    }

    private func reserveRoomMutation(_ roomID: RoomID) async throws -> (any RoomMutationLeasing, RoomMutationLease) {
        guard let mutationLeases else { throw CloudDataError.migrationRequired }
        let lease = try await mutationLeases.reserveRoomMutation(roomID: roomID)
        return (mutationLeases, lease)
    }

    private func releaseRoomMutation(_ lease: RoomMutationLease, using mutations: any RoomMutationLeasing) async {
        await mutations.releaseRoomMutation(lease)
    }

    private func pendingLocalCommitScope(for result: PublishedShapeResult, context: ResultPublishContext) throws -> PendingLocalCommitScope {
        guard result.roomID == context.roomID else { throw CloudDataError.resultContextMismatch }
        return PendingLocalCommitScope(account: context.account, localProfile: context.localProfile, roomID: context.roomID)
    }

    private func ensureNoPendingLocalCommit(_ scope: PendingLocalCommitScope) throws {
        guard pendingLocalCommits[scope] == nil else { throw CloudDataError.migrationRequired }
    }

    private func isUnavailable(_ error: CloudDataError) -> Bool {
        if case .accountUnavailable = error { return true }
        return false
    }
}

/// Decorates the local repository with typed CloudKit-only synchronization.
/// Initialization is inert; all transport work is performed by explicit calls.
public actor CloudKitRoomRepository: RoomRepository {
    private let local: any RoomRepository
    private let mutationLeases: (any RoomMutationLeasing)?
    private let transport: any CloudKitTransport
    private let mapper: CloudRecordMapper
    private let zones: AcceptedShareZoneStore
    private let invitationURLs: CloudInvitationURLStore
    private let outbound: CloudOutboundQueue
    private let challengeVersions: any CloudChallengeVersionStoring
    private let account: CloudAccountScope
    private var pendingChallengeSaves: [RoomID: PendingChallengeSaveCommit]
    private var activeMutationRooms: Set<RoomID>
    private var didRestoreCloudRooms: Bool

    private struct PendingChallengeSaveCommit: Sendable {
        let challenge: RoomChallenge
        let actor: RoomMemberID
        let expected: RoomRevision
        let acknowledgement: CloudRecordVersion
        let key: CloudChallengeVersionKey
    }

    public init(local: any RoomRepository, transport: any CloudKitTransport, account: CloudAccountScope, zones: AcceptedShareZoneStore = AcceptedShareZoneStore(), invitationURLs: CloudInvitationURLStore = CloudInvitationURLStore(), outbound: CloudOutboundQueue = CloudOutboundQueue(), challengeVersions: any CloudChallengeVersionStoring = CloudChallengeVersionStore(), mapper: CloudRecordMapper = CloudRecordMapper(), mutationLeases: (any RoomMutationLeasing)? = nil) {
        self.local = local; self.mutationLeases = mutationLeases ?? (local as? any RoomMutationLeasing); self.transport = transport; self.account = account; self.zones = zones; self.invitationURLs = invitationURLs; self.outbound = outbound; self.challengeVersions = challengeVersions; self.mapper = mapper; self.pendingChallengeSaves = [:]; self.activeMutationRooms = []; self.didRestoreCloudRooms = false
    }

    public func rooms() async throws -> [PrivateRoom] {
        try await restoreCloudRoomsIfNeeded()
        return try await local.rooms()
    }

    public func validateCreate(_ room: PrivateRoom, quota: RoomQuota) async throws {
        try await local.validateCreate(room, quota: quota)
    }

    public func syncStatus() async -> CloudRoomSyncStatus {
        let access = await transport.accountState().accessState
        guard access == .ready else { return .unavailable(access) }
        return .pending(await outbound.pending(account: account).count)
    }

    public func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom {
        try await requireAccess(.create)
        let (mutations, lease) = try await reserveRoomMutation(room.id)
        do {
            try await local.validateCreate(room, quota: quota)
            let mapped = try mapper.records(for: room)
            guard let root = mapped.compactMap({ if case .room(let value) = $0 { value } else { nil } }).first else { throw CloudDataError.invalidRecord }
            let hostMembers = mapped.compactMap { if case .roomMember(let value) = $0 { value } else { nil } }
            let share = try await transport.createRoomAndShare(root, hostMembers: hostMembers)
            await zones.save(share.hostZone, roomID: room.id, account: account)
            await invitationURLs.save(share.invitationURL, roomID: room.id, account: account)
            let created = try await mutations.create(room, quota: quota, lease: lease)
            await releaseRoomMutation(lease, using: mutations)
            return created
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    public func invitationURL(for roomID: RoomID) async -> URL? {
        await invitationURLs.url(roomID: roomID, account: account)
    }

    public func registerAcceptedShare(roomID: RoomID, zone: AcceptedShareZoneReference) async throws {
        await zones.save(zone, roomID: roomID, account: account)
        try await refresh(roomID: roomID)
    }

    public func previewInvite(_ invitation: RoomInvitation) async throws -> RoomInvitation {
        try await requireAccess(.invitePreview)
        return try await local.previewInvite(invitation)
    }

    public func previewInvitationAcceptance(_ invitation: RoomInvitation, member: RoomMember) async throws -> PrivateRoom {
        try await local.previewInvitationAcceptance(invitation, member: member)
    }

    public func acceptInvite(_ invitation: RoomInvitation, member: RoomMember) async throws -> PrivateRoom {
        guard let zone = await zones.zone(roomID: invitation.roomID, account: account) else { throw CloudDataError.acceptedZoneRequired }
        return try await acceptInvitation(invitation, member: member, acceptedZone: zone)
    }

    public func acceptInvitation(_ invitation: RoomInvitation, member: RoomMember, acceptedZone: AcceptedShareZoneReference) async throws -> PrivateRoom {
        try await requireAccess(.acceptInvite)
        let (mutations, lease) = try await reserveRoomMutation(invitation.roomID)
        do {
            await zones.save(acceptedZone, roomID: invitation.roomID, account: account)
            guard let previous = try await room(roomID: invitation.roomID) else { throw RoomDataError.invitationMalformed }
            let prospective = try await local.previewInvitationAcceptance(invitation, member: member)
            let records: [CloudTypedRecord] = [.roomMember(SRRoomMemberRecord(roomID: prospective.id, member: member))]
            let committed = try await mutations.acceptInvite(invitation, member: member, lease: lease)
            do {
                _ = try await transport.saveShared(records, in: acceptedZone, expected: nil)
            } catch {
                do {
                    try await mutations.rollbackMembership(from: committed, to: previous, lease: lease)
                } catch {
                    await releaseRoomMutation(lease, using: mutations)
                    throw error
                }
                throw error
            }
            await releaseRoomMutation(lease, using: mutations)
            return committed
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    public func previewJoin(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom {
        try await local.previewJoin(roomID: roomID, member: member)
    }

    public func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom {
        try await requireAccess(.join)
        let (mutations, lease) = try await reserveRoomMutation(roomID)
        do {
            guard let zone = await zones.zone(roomID: roomID, account: account) else { throw CloudDataError.acceptedZoneRequired }
            guard let previous = try await room(roomID: roomID) else { throw RoomDataError.invalidRoom }
            let prospective = try await local.previewJoin(roomID: roomID, member: member)
            let records: [CloudTypedRecord] = [.roomMember(SRRoomMemberRecord(roomID: prospective.id, member: member))]
            let committed = try await mutations.join(roomID: roomID, member: member, lease: lease)
            do {
                _ = try await transport.saveShared(records, in: zone, expected: nil)
            } catch {
                do {
                    try await mutations.rollbackMembership(from: committed, to: previous, lease: lease)
                } catch {
                    await releaseRoomMutation(lease, using: mutations)
                    throw error
                }
                throw error
            }
            await releaseRoomMutation(lease, using: mutations)
            return committed
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    public func rollbackMembership(from current: PrivateRoom, to previous: PrivateRoom) async throws {
        try await local.rollbackMembership(from: current, to: previous)
    }

    public func validateChallengeSave(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision) async throws {
        try await local.validateChallengeSave(challenge, by: actor, expected: expected)
    }

    public func saveChallenge(_ challenge: RoomChallenge, by actor: RoomMemberID, expected: RoomRevision) async throws -> PrivateRoom {
        try await requireAccess(.publish)
        let (mutations, lease) = try await reserveRoomMutation(challenge.roomID)
        do {
            guard let zone = await zones.zone(roomID: challenge.roomID, account: account) else { throw CloudDataError.acceptedZoneRequired }
            let key = challengeVersionKey(for: challenge, zone: zone)
            try await ensureChallengeMutationAllowed(for: key)
            try await local.validateChallengeSave(challenge, by: actor, expected: expected)
            let existing = try await local.challenge(roomID: challenge.roomID)
            let authoritativeExpected: CloudRecordVersion?
            if let existing {
                guard existing.id == challenge.id, let version = await challengeVersions.version(for: key) else {
                    throw CloudDataError.conflict(try CloudRecordVersion(opaqueValue: "server-current"))
                }
                authoritativeExpected = version
            } else {
                // Nil is first-write only: a locally absent challenge must not
                // overwrite a remembered authoritative record with a blind save.
                guard await challengeVersions.version(for: key) == nil else {
                    throw CloudDataError.conflict(try CloudRecordVersion(opaqueValue: "server-current"))
                }
                authoritativeExpected = nil
            }
            let records = try mapper.records(for: challenge)
            let acknowledgement = try await transport.saveShared(records, in: zone, expected: authoritativeExpected)
            do {
                let saved = try await mutations.saveChallenge(challenge, by: actor, expected: expected, lease: lease)
                await challengeVersions.save(acknowledgement, for: key)
                await releaseRoomMutation(lease, using: mutations)
                return saved
            } catch {
                pendingChallengeSaves[challenge.roomID] = PendingChallengeSaveCommit(
                    challenge: challenge,
                    actor: actor,
                    expected: expected,
                    acknowledgement: acknowledgement,
                    key: key
                )
                throw error
            }
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    public func previewChallengeTransition(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID) async throws -> RoomChallenge {
        try await local.previewChallengeTransition(roomID: roomID, to: state, by: actor)
    }

    public func transitionChallenge(roomID: RoomID, to state: RoomChallengeState, by actor: RoomMemberID) async throws -> RoomChallenge {
        try await requireAccess(.publish)
        let (mutations, lease) = try await reserveRoomMutation(roomID)
        do {
            guard let zone = await zones.zone(roomID: roomID, account: account) else { throw CloudDataError.acceptedZoneRequired }
            guard let previous = try await local.challenge(roomID: roomID) else { throw RoomDataError.invalidChallenge }
            let key = challengeVersionKey(for: previous, zone: zone)
            try await ensureChallengeMutationAllowed(for: key)
            let prospective = try await local.previewChallengeTransition(roomID: roomID, to: state, by: actor)
            let records = try mapper.records(for: prospective)
            guard let expected = await challengeVersions.version(for: key) else {
                throw CloudDataError.conflict(try CloudRecordVersion(opaqueValue: "server-current"))
            }
            let changed = try await mutations.transitionChallenge(roomID: roomID, to: state, by: actor, lease: lease)
            do {
                let acknowledgement = try await transport.saveShared(records, in: zone, expected: expected)
                await challengeVersions.save(acknowledgement, for: key)
                await releaseRoomMutation(lease, using: mutations)
                return changed
            } catch let error as CloudDataError where shouldQueueTransition(error) {
                do {
                    try await outbound.enqueue(.shared(records: records, zone: zone, account: account, expected: expected))
                } catch {
                    do {
                        try await mutations.rollbackChallengeTransition(from: changed, to: previous, lease: lease)
                    } catch {
                        await releaseRoomMutation(lease, using: mutations)
                        throw error
                    }
                    throw error
                }
                await releaseRoomMutation(lease, using: mutations)
                return changed
            } catch {
                do {
                    try await mutations.rollbackChallengeTransition(from: changed, to: previous, lease: lease)
                } catch {
                    await releaseRoomMutation(lease, using: mutations)
                    throw error
                }
                throw error
            }
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    public func rollbackChallengeTransition(from current: RoomChallenge, to previous: RoomChallenge) async throws {
        if let zone = await zones.zone(roomID: current.roomID, account: account) {
            try await ensureNoQueuedChallengeOperation(for: challengeVersionKey(for: current, zone: zone))
        }
        try await local.rollbackChallengeTransition(from: current, to: previous)
    }

    public func challenge(roomID: RoomID) async throws -> RoomChallenge? { try await local.challenge(roomID: roomID) }
    public func applyPublishedResult(_ result: RoomPublishedResultView) async throws -> RoomPublishedResultView { try await local.applyPublishedResult(result) }
    public func visibleResults(roomID: RoomID, for member: RoomMemberID) async throws -> [RoomPublishedResultView] { try await local.visibleResults(roomID: roomID, for: member) }
    public func reveal(roomID: RoomID, by actor: RoomMemberID) async throws -> RoomChallenge { try await local.reveal(roomID: roomID, by: actor) }

    public func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomRevision {
        let (mutations, lease) = try await reserveRoomMutation(reaction.roomID)
        do {
            let revision = try await mutations.react(reaction, expected: expected, lease: lease)
            guard let zone = await zones.zone(roomID: reaction.roomID, account: account) else { throw CloudDataError.acceptedZoneRequired }
            let records = try mapper.records(for: reaction)
            do {
                try await requireAccess(.react)
                _ = try await transport.saveShared(records, in: zone, expected: nil)
            } catch let error as CloudDataError where error == .retryable || isUnavailable(error) {
                try await outbound.enqueue(.shared(records: records, zone: zone, account: account, expected: nil))
            }
            await releaseRoomMutation(lease, using: mutations)
            return revision
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    public func recap(roomID: RoomID) async throws -> RoomRecap { try await local.recap(roomID: roomID) }

    public func report(memberID: RoomMemberID, roomID: RoomID, reason: RoomReportReason) async throws -> RoomReportStatus {
        let (mutations, lease) = try await reserveRoomMutation(roomID)
        do {
            let localStatus = try await mutations.report(memberID: memberID, roomID: roomID, reason: reason, lease: lease)
            try await requireAccess(.report)
            guard await transport.publicReportIntakePermitted() else { throw CloudDataError.reportIntakeNotPermitted }
            let report = try SRReportIntakeRecord(opaqueReportID: "report-\(roomID.rawValue.uuidString.lowercased())-\(memberID.rawValue.uuidString.lowercased())", roomID: roomID, memberID: memberID, reason: reason, coarseDay: 0, appVersion: "v2")
            do {
                _ = try await transport.writePublicReport(report)
                await releaseRoomMutation(lease, using: mutations)
                return .sent
            } catch let error as CloudDataError where error == .retryable || isUnavailable(error) {
                try await outbound.enqueue(.report(report, account: account))
                await releaseRoomMutation(lease, using: mutations)
                return localStatus
            }
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    public func block(memberID: RoomMemberID) async throws {
        try await transport.savePrivateBlock(SRBlockEntryRecord(memberID: memberID, account: account))
        try await local.block(memberID: memberID)
    }

    public func archive(roomID: RoomID, by actor: RoomMemberID) async throws -> PrivateRoom { try await local.archive(roomID: roomID, by: actor) }
    public func pendingOperations() async -> [RoomPendingOperation] { await local.pendingOperations() }
    public func mergeRemoteRooms(_ rooms: [PrivateRoom]) async throws { try await local.mergeRemoteRooms(rooms) }
    public func mergeRemoteChallenges(_ challenges: [RoomChallenge]) async throws {
        for challenge in challenges {
            if let zone = await zones.zone(roomID: challenge.roomID, account: account) {
                try await ensureChallengeMutationAllowed(for: challengeVersionKey(for: challenge, zone: zone))
            }
        }
        try await local.mergeRemoteChallenges(challenges)
    }
    public func mergeRemoteResults(_ results: [RoomPublishedResultView]) async throws { try await local.mergeRemoteResults(results) }
    public func mergeRemoteReactions(_ reactions: [RoomReaction]) async throws { try await local.mergeRemoteReactions(reactions) }

    public func refresh(roomID: RoomID) async throws {
        try await requireAccess(.refresh)
        let (mutations, lease) = try await reserveRoomMutation(roomID)
        do {
            guard let zone = await zones.zone(roomID: roomID, account: account) else { throw CloudDataError.acceptedZoneRequired }
            let fetched = try await transport.fetchShared(in: zone)
            let records = try fetched.map(mapper.validate)
            try await merge(records: records, expectedRoomID: roomID, zone: zone, mutations: mutations, lease: lease)
            await releaseRoomMutation(lease, using: mutations)
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    public func flush(account providedAccount: CloudAccountScope) async throws {
        guard providedAccount == account else { throw CloudDataError.accountUnavailable(.iCloudUnavailable(.signInToICloud)) }
        try await requireAccess(.refresh)
        for operation in await outbound.pending(account: account) {
            switch operation {
            case .shared(let records, let zone, _, let expected):
                if let key = challengeVersionKey(for: records, zone: zone) {
                    let (mutations, lease) = try await reserveRoomMutation(key.roomID)
                    do {
                        try ensureNoPendingChallengeRecovery(roomID: key.roomID)
                        let acknowledgement = try await transport.saveShared(records, in: zone, expected: expected)
                        guard await outbound.removeExactly(operation) else { throw CloudDataError.migrationRequired }
                        await challengeVersions.save(acknowledgement, for: key)
                        await releaseRoomMutation(lease, using: mutations)
                    } catch {
                        await releaseRoomMutation(lease, using: mutations)
                        throw error
                    }
                } else {
                    _ = try await transport.saveShared(records, in: zone, expected: expected)
                    guard await outbound.removeExactly(operation) else { throw CloudDataError.migrationRequired }
                }
            case .report(let report, _):
                _ = try await transport.writePublicReport(report)
                guard await outbound.removeExactly(operation) else { throw CloudDataError.migrationRequired }
            }
        }
    }

    public func clearRoomSensitiveData() async {
        guard activeMutationRooms.isEmpty else { return }
        await local.clearRoomSensitiveData()
        await zones.clear(account: account)
        await invitationURLs.clear(account: account)
        await outbound.clear(account: account)
        await challengeVersions.clear(account: account)
        pendingChallengeSaves.removeAll()
        didRestoreCloudRooms = false
    }

    public func transactionRecovery(roomID: RoomID) -> CloudRoomTransactionRecovery? {
        guard let pending = pendingChallengeSaves[roomID] else { return nil }
        return .remoteChallengeSaveAwaitingLocalCommit(pending.challenge.id)
    }

    /// Completes the local half of a previously acknowledged challenge save.
    /// The version token becomes visible only after this local commit succeeds.
    public func recoverPendingChallengeSave(roomID: RoomID) async throws -> PrivateRoom {
        guard let pending = pendingChallengeSaves[roomID] else { throw CloudDataError.migrationRequired }
        let (mutations, lease) = try await reserveRoomMutation(roomID)
        do {
            try await ensureNoQueuedChallengeOperation(for: pending.key)
            let saved = try await mutations.saveChallenge(
                pending.challenge,
                by: pending.actor,
                expected: pending.expected,
                lease: lease
            )
            await challengeVersions.save(pending.acknowledgement, for: pending.key)
            pendingChallengeSaves.removeValue(forKey: roomID)
            await releaseRoomMutation(lease, using: mutations)
            return saved
        } catch {
            await releaseRoomMutation(lease, using: mutations)
            throw error
        }
    }

    private func requireAccess(_ operation: RoomAccessOperation) async throws {
        let state = await transport.accountState().accessState
        guard state == .ready else { throw CloudDataError.accountUnavailable(state) }
        _ = operation
    }

    private func restoreCloudRoomsIfNeeded() async throws {
        guard !didRestoreCloudRooms else { return }
        let discovered = try await transport.discoverRoomZones()
        for item in discovered {
            await zones.save(item.zone, roomID: item.roomID, account: account)
            try await refresh(roomID: item.roomID)
        }
        didRestoreCloudRooms = true
    }

    private func isUnavailable(_ error: CloudDataError) -> Bool {
        if case .accountUnavailable = error { return true }
        return false
    }

    private func shouldQueueTransition(_ error: CloudDataError) -> Bool {
        error == .retryable || isUnavailable(error)
    }

    private func reserveRoomMutation(_ roomID: RoomID) async throws -> (any RoomMutationLeasing, RoomMutationLease) {
        guard let mutationLeases else { throw CloudDataError.migrationRequired }
        let lease = try await mutationLeases.reserveRoomMutation(roomID: roomID)
        activeMutationRooms.insert(roomID)
        return (mutationLeases, lease)
    }

    private func releaseRoomMutation(_ lease: RoomMutationLease, using mutations: any RoomMutationLeasing) async {
        await mutations.releaseRoomMutation(lease)
        activeMutationRooms.remove(lease.roomID)
    }

    private func ensureNoPendingChallengeRecovery(roomID: RoomID) throws {
        guard pendingChallengeSaves[roomID] == nil else { throw CloudDataError.migrationRequired }
    }

    /// A queued challenge write owns the cached expected token until replay
    /// succeeds. New writes must not duplicate or reuse that token.
    private func ensureChallengeMutationAllowed(for key: CloudChallengeVersionKey) async throws {
        try ensureNoPendingChallengeRecovery(roomID: key.roomID)
        try await ensureNoQueuedChallengeOperation(for: key)
    }

    private func ensureNoQueuedChallengeOperation(for key: CloudChallengeVersionKey) async throws {
        let queued = await outbound.pendingSharedChallengeOperations(
            account: key.account,
            zone: key.zone,
            roomID: key.roomID
        )
        guard queued.isEmpty else { throw CloudDataError.migrationRequired }
    }

    private func challengeVersionKey(for challenge: RoomChallenge, zone: AcceptedShareZoneReference) -> CloudChallengeVersionKey {
        CloudChallengeVersionKey(account: account, zone: zone, roomID: challenge.roomID, challengeID: challenge.id)
    }

    private func challengeVersionKey(for records: [CloudTypedRecord], zone: AcceptedShareZoneReference) -> CloudChallengeVersionKey? {
        guard let challenge = records.compactMap({ record -> SRChallengeRecord? in
            if case .challenge(let value) = record { return value }
            return nil
        }).first else { return nil }
        return CloudChallengeVersionKey(account: account, zone: zone, roomID: challenge.roomID, challengeID: challenge.challengeID)
    }

    private func room(roomID: RoomID) async throws -> PrivateRoom? {
        try await local.rooms().first { $0.id == roomID }
    }

    private func merge(records: [CloudTypedRecord], expectedRoomID: RoomID, zone: AcceptedShareZoneReference, mutations: any RoomMutationLeasing, lease: RoomMutationLease) async throws {
        let memberRecords = records.compactMap { if case .roomMember(let value) = $0 { value } else { nil } }
        let rooms = try records.compactMap { record -> PrivateRoom? in
            guard case .room(let root) = record else { return nil }
            let members = memberRecords.filter { $0.roomID == root.roomID }.map(\.member)
            return try PrivateRoom(id: root.roomID, title: root.title, hostID: root.hostMemberID, members: members, revision: root.revision, archived: root.archived)
        }
        let strokeRecords = records.compactMap { if case .shapeStroke(let value) = $0 { value } else { nil } }
        let pointRecords = records.compactMap { if case .shapePoint(let value) = $0 { value } else { nil } }
        let fetchedChallenges = try records.compactMap { record -> RoomChallenge? in
            guard case .challenge(let value) = record else { return nil }
            let strokes = try strokeRecords.filter { $0.challengeID == value.challengeID }.sorted { $0.ordinal < $1.ordinal }.map { stroke in
                let points = try pointRecords.filter { $0.challengeID == value.challengeID && $0.strokeOrdinal == stroke.ordinal }.sorted { $0.ordinal < $1.ordinal }.map { try NormalizedPoint(x: $0.x, y: $0.y) }
                return try NormalizedStroke(points: points)
            }
            let shape = try ShapeSpec(id: value.shapeID, template: nil, origin: .sketch, normalizedPath: NormalizedPath(strokes: strokes))
            return try RoomChallenge(id: value.challengeID, roomID: value.roomID, shapeSpec: shape, state: value.state, revealMode: value.revealMode, guestRoutePass: value.guestRoutePass, repeatCadence: value.repeatCadence, scheduleBand: value.scheduleBand, revision: value.revision)
        }
        // A room has one current challenge. Archived CloudKit graphs may remain for history, so a
        // refresh must never let fetch ordering replace a newer active graph with an old archive.
        let currentPool = fetchedChallenges.filter { $0.state != .archived }
        let selectedChallenge = (currentPool.isEmpty ? fetchedChallenges : currentPool).max { lhs, rhs in
            if lhs.revision != rhs.revision { return lhs.revision.value < rhs.revision.value }
            return lhs.id.rawValue.uuidString < rhs.id.rawValue.uuidString
        }
        let challenges = selectedChallenge.map { [$0] } ?? []
        let resultStrokes = records.compactMap { if case .resultStroke(let value) = $0 { value } else { nil } }
        let resultPoints = records.compactMap { if case .resultPoint(let value) = $0 { value } else { nil } }
        let selectedChallengeID = selectedChallenge?.id
        let results = try records.compactMap { record -> RoomPublishedResultView? in
            guard case .publishedResult(let value) = record else { return nil }
            guard selectedChallengeID == nil || value.challengeID == selectedChallengeID else { return nil }
            let strokes = try resultStrokes.filter { $0.opaqueResultID == value.opaqueResultID }.sorted { $0.ordinal < $1.ordinal }.map { stroke in
                let points = try resultPoints.filter { $0.opaqueResultID == value.opaqueResultID && $0.strokeOrdinal == stroke.ordinal }.sorted { $0.ordinal < $1.ordinal }.map { try NormalizedPoint(x: $0.x, y: $0.y) }
                return try NormalizedStroke(points: points)
            }
            return try RoomPublishedResultView(opaqueResultID: value.opaqueResultID, roomID: value.roomID, challengeID: value.challengeID, memberID: value.memberID, normalizedArtwork: NormalizedPath(strokes: strokes), completionBand: value.completionBand, visibility: value.visibility, message: value.message, revision: value.revision)
        }
        let reactions = records.compactMap {
            if case .reaction(let value) = $0,
               selectedChallengeID == nil || value.reaction.challengeID == selectedChallengeID {
                return value.reaction
            }
            return nil
        }
        guard rooms.allSatisfy({ $0.id == expectedRoomID }),
              challenges.allSatisfy({ $0.roomID == expectedRoomID }),
              results.allSatisfy({ $0.roomID == expectedRoomID }),
              reactions.allSatisfy({ $0.roomID == expectedRoomID }) else {
            throw CloudDataError.invalidReference
        }
        for challenge in challenges {
            try await ensureChallengeMutationAllowed(for: challengeVersionKey(for: challenge, zone: zone))
        }
        try await mutations.mergeRemoteRooms(rooms, lease: lease)
        try await mutations.mergeRemoteChallenges(challenges, lease: lease)
        try await mutations.mergeRemoteResults(results, lease: lease)
        try await mutations.mergeRemoteReactions(reactions, lease: lease)
        for challenge in challenges {
            if let version = await transport.fetchedChallengeVersion(
                in: zone,
                challengeID: challenge.id
            ) {
                await challengeVersions.save(
                    version,
                    for: challengeVersionKey(for: challenge, zone: zone)
                )
            }
        }
    }
}
