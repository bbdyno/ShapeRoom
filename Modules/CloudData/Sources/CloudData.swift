import Foundation
import Domain
import RoomData

public enum CloudDatabaseScope: String, Codable, CaseIterable, Equatable, Hashable, Sendable { case privateDatabase, sharedDatabase }
public enum CloudAvailability: String, Codable, Equatable, Hashable, Sendable { case available, unavailable }
public enum CloudDataError: Error, Equatable, Sendable { case invalidConfiguration, invalidEnvelope, unavailable, conflict(CloudRecordVersion), retryable, migrationRequired, unsupportedSchema, shareUnavailable }

public struct CloudDataConfiguration: Codable, Equatable, Hashable, Sendable {
    public let containerLabel: String
    public let enabledScopes: Set<CloudDatabaseScope>
    public init(containerLabel: String, enabledScopes: Set<CloudDatabaseScope>) throws {
        let trimmed = containerLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.lowercased().contains("key"), enabledScopes == Set(CloudDatabaseScope.allCases) else { throw CloudDataError.invalidConfiguration }
        self.containerLabel = trimmed; self.enabledScopes = enabledScopes
    }
}

public struct CloudRecordVersion: Codable, Equatable, Hashable, Sendable {
    public let opaqueValue: String
    public init(opaqueValue: String) throws { guard !opaqueValue.isEmpty else { throw CloudDataError.invalidEnvelope }; self.opaqueValue = opaqueValue }
}

public struct CloudShareReference: Codable, Equatable, Hashable, Sendable {
    public let opaqueHandle: String
    public let scope: CloudDatabaseScope
    public init(opaqueHandle: String, scope: CloudDatabaseScope) throws { guard !opaqueHandle.isEmpty else { throw CloudDataError.invalidEnvelope }; self.opaqueHandle = opaqueHandle; self.scope = scope }
}

public enum CloudRecordEnvelope: Codable, Equatable, Hashable, Sendable {
    case room(PrivateRoom), challenge(RoomChallenge), completion(NormalizedCompletion)
    case reaction(RoomReaction), recap(RoomRecap), quota(RoomQuota)
}

public struct CloudMutationRequest: Codable, Equatable, Hashable, Sendable {
    public let schemaVersion: Int
    public let scope: CloudDatabaseScope
    public let envelope: CloudRecordEnvelope
    public init(schemaVersion: Int = 1, scope: CloudDatabaseScope, envelope: CloudRecordEnvelope) throws {
        guard schemaVersion == 1 else { throw CloudDataError.unsupportedSchema }
        self.schemaVersion = schemaVersion; self.scope = scope; self.envelope = envelope
    }
}

public protocol CloudKitClient: Sendable {
    func accountAvailability() async throws -> CloudAvailability
    func fetch(scope: CloudDatabaseScope, record: CloudRecordVersion?) async throws -> [CloudMutationRequest]
    func save(scope: CloudDatabaseScope, mutation: CloudMutationRequest, expected: CloudRecordVersion?) async throws -> CloudRecordVersion
    func makeShare(for roomID: RoomID) async throws -> CloudShareReference
}

public protocol CloudRecordMapping: Sendable {
    func encode(_ mutation: RoomMutation, scope: CloudDatabaseScope) throws -> CloudMutationRequest
    func decode(_ request: CloudMutationRequest) throws -> RoomMutation
}

public struct DefaultCloudRecordMapping: CloudRecordMapping {
    public init() {}
    public func encode(_ mutation: RoomMutation, scope: CloudDatabaseScope) throws -> CloudMutationRequest {
        switch mutation { case .completion(let value): return try CloudMutationRequest(scope: scope, envelope: .completion(value)); case .reaction(let value): return try CloudMutationRequest(scope: scope, envelope: .reaction(value)) }
    }
    public func decode(_ request: CloudMutationRequest) throws -> RoomMutation {
        guard request.schemaVersion == 1 else { throw CloudDataError.unsupportedSchema }
        switch request.envelope { case .completion(let value): return .completion(value); case .reaction(let value): return .reaction(value); default: throw CloudDataError.invalidEnvelope }
    }
}

public actor MockCloudKitClient: CloudKitClient {
    private var stored: [CloudMutationRequest]
    private var available: CloudAvailability
    public init(available: CloudAvailability = .available, stored: [CloudMutationRequest] = []) { self.available = available; self.stored = stored }
    public func accountAvailability() async throws -> CloudAvailability { available }
    public func fetch(scope: CloudDatabaseScope, record: CloudRecordVersion?) async throws -> [CloudMutationRequest] { guard available == .available else { throw CloudDataError.unavailable }; return stored.filter { $0.scope == scope } }
    public func save(scope: CloudDatabaseScope, mutation: CloudMutationRequest, expected: CloudRecordVersion?) async throws -> CloudRecordVersion { guard available == .available else { throw CloudDataError.unavailable }; guard mutation.scope == scope else { throw CloudDataError.invalidEnvelope }; stored.append(mutation); return try CloudRecordVersion(opaqueValue: "v\(stored.count)") }
    public func makeShare(for roomID: RoomID) async throws -> CloudShareReference { guard available == .available else { throw CloudDataError.shareUnavailable }; return try CloudShareReference(opaqueHandle: roomID.rawValue.uuidString, scope: .sharedDatabase) }
    public func setAvailability(_ value: CloudAvailability) { available = value }
}

/// Credential-free adapter: callers inject the client. It creates no container,
/// performs no access at initialization, and has no network fallback.
public struct CloudKitRoomRepository: RoomRepository {
    private let local: any RoomRepository
    private let client: any CloudKitClient
    public init(local: any RoomRepository, client: any CloudKitClient) { self.local = local; self.client = client }
    public func rooms() async throws -> [PrivateRoom] { try await requireAvailability(); return try await local.rooms() }
    public func invitation(_ invitation: RoomInvitation) async throws -> PrivateRoom { try await requireAvailability(); return try await local.invitation(invitation) }
    public func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom { try await requireAvailability(); return try await local.create(room, quota: quota) }
    public func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom { try await requireAvailability(); return try await local.join(roomID: roomID, member: member) }
    public func saveChallenge(_ challenge: RoomChallenge, expected: RoomRevision) async throws -> PrivateRoom { try await requireAvailability(); return try await local.saveChallenge(challenge, expected: expected) }
    public func submit(_ completion: NormalizedCompletion, expected: RoomRevision) async throws -> RoomSyncResult { try await requireAvailability(); return try await local.submit(completion, expected: expected) }
    public func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomSyncResult { try await requireAvailability(); return try await local.react(reaction, expected: expected) }
    public func recap(roomID: RoomID) async throws -> RoomRecap { try await requireAvailability(); return try await local.recap(roomID: roomID) }
    public func report(memberID: RoomMemberID, roomID: RoomID) async throws { try await requireAvailability(); try await local.report(memberID: memberID, roomID: roomID) }
    public func block(memberID: RoomMemberID) async throws { try await requireAvailability(); try await local.block(memberID: memberID) }
    private func requireAvailability() async throws { guard try await client.accountAvailability() == .available else { throw RoomDataError.iCloudUnavailable } }
}
