import Foundation
import Domain
import RoomData
import PublishedResultKit
#if canImport(CloudKit)
import CloudKit
#endif

public enum CloudDatabaseScope: String, Codable, CaseIterable, Equatable, Hashable, Sendable { case privateDatabase, sharedDatabase }
public enum CloudAvailability: String, Codable, Equatable, Hashable, Sendable { case available, unavailable }
public enum CloudRoomSyncStatus: Equatable, Sendable { case localOnly, synchronized, pending(Int), unavailable }
public enum CloudDataError: Error, Equatable, Sendable { case invalidConfiguration, invalidEnvelope, unavailable, conflict(CloudRecordVersion), retryable, migrationRequired, unsupportedSchema, shareUnavailable, publicationNotApproved }

/// This configuration names an iCloud container only. It never contains a token,
/// GPS data, or a fallback endpoint; Room content is restricted to private/shared DBs.
public struct CloudDataConfiguration: Codable, Equatable, Hashable, Sendable {
    public let containerLabel: String
    public let enabledScopes: Set<CloudDatabaseScope>
    public var containerIdentifier: String { containerLabel }
    public init(containerLabel: String, enabledScopes: Set<CloudDatabaseScope>) throws {
        let trimmed = containerLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("iCloud."), !trimmed.lowercased().contains("key"), enabledScopes == Set(CloudDatabaseScope.allCases) else { throw CloudDataError.invalidConfiguration }
        self.containerLabel = trimmed; self.enabledScopes = enabledScopes
    }
    public init(containerIdentifier: String) throws { try self.init(containerLabel: containerIdentifier, enabledScopes: Set(CloudDatabaseScope.allCases)) }
}

public struct CloudRecordVersion: Codable, Equatable, Hashable, Sendable {
    public let opaqueValue: String
    public init(opaqueValue: String) throws { guard !opaqueValue.isEmpty else { throw CloudDataError.invalidEnvelope }; self.opaqueValue = opaqueValue }
}

public struct CloudShareReference: Codable, Equatable, Hashable, Sendable {
    public let opaqueHandle: String
    public let scope: CloudDatabaseScope
    public let shareURL: String?
    public init(opaqueHandle: String, scope: CloudDatabaseScope, shareURL: String? = nil) throws { guard !opaqueHandle.isEmpty, shareURL.flatMap(URL.init(string:)) != nil || shareURL == nil else { throw CloudDataError.invalidEnvelope }; self.opaqueHandle = opaqueHandle; self.scope = scope; self.shareURL = shareURL }
}
/// Supplied only after the participant has accepted a CKShare. The CloudKit
/// adapter uses this exact zone ID; shared-default-zone writes are prohibited.
public struct AcceptedShareZoneReference: Codable, Equatable, Hashable, Sendable {
    public let zoneName: String; public let ownerName: String
    public init(zoneName: String, ownerName: String) throws {
        guard !zoneName.isEmpty, !ownerName.isEmpty else { throw CloudDataError.shareUnavailable }
        self.zoneName = zoneName; self.ownerName = ownerName
    }
}

public enum CloudRecordEnvelope: Codable, Equatable, Hashable, Sendable {
    case room(PrivateRoom), challenge(RoomChallenge), publishedResult(PublishedShapeResult)
    case reaction(RoomReaction), recap(RoomRecap), quota(RoomQuota)
}

public struct CloudMutationRequest: Codable, Equatable, Hashable, Sendable {
    public let schemaVersion: Int
    public let scope: CloudDatabaseScope
    public let acceptedShareZone: AcceptedShareZoneReference?
    public let envelope: CloudRecordEnvelope
    public init(schemaVersion: Int = 1, scope: CloudDatabaseScope, acceptedShareZone: AcceptedShareZoneReference? = nil, envelope: CloudRecordEnvelope) throws {
        guard schemaVersion == 1 else { throw CloudDataError.unsupportedSchema }
        guard scope != .sharedDatabase || acceptedShareZone != nil else { throw CloudDataError.shareUnavailable }
        // Local recaps can contain exact local completion times. A remote recap is
        // reconstructed from approved artwork, never serialized as this type.
        if case .recap = envelope { throw CloudDataError.invalidEnvelope }
        if case .reaction(let reaction) = envelope, reaction.roomID == nil { throw CloudDataError.invalidEnvelope }
        self.schemaVersion = schemaVersion; self.scope = scope; self.acceptedShareZone = acceptedShareZone; self.envelope = envelope
    }
}

/// `scope` is the record's owner/write scope. A private-owner record legitimately
/// arrives through an accepted participant shared zone after CKShare propagation.
public enum CloudScopeTranslation: Sendable {
    public static func accepts(payloadScope: CloudDatabaseScope, fetchedFrom databaseScope: CloudDatabaseScope) -> Bool {
        payloadScope == databaseScope
            || (payloadScope == .privateDatabase && databaseScope == .sharedDatabase)
            || (payloadScope == .sharedDatabase && databaseScope == .privateDatabase)
    }
}

/// Stable, testable description of the CKRecord hierarchy. Room is the CKShare
/// root; missions and approved artwork are its children in either owner or accepted
/// participant zone. No local completion record participates in this graph.
public struct CloudRecordGraph: Equatable, Sendable {
    public let recordName: String
    public let parentRecordName: String?
    public init(recordName: String, parentRecordName: String?) { self.recordName = recordName; self.parentRecordName = parentRecordName }
    public static func graph(for envelope: CloudRecordEnvelope) -> CloudRecordGraph {
        switch envelope {
        case .room(let room): return CloudRecordGraph(recordName: "room-\(room.id.rawValue.uuidString.lowercased())", parentRecordName: nil)
        case .challenge(let challenge): return CloudRecordGraph(recordName: "challenge-\(challenge.id.rawValue.uuidString.lowercased())", parentRecordName: "room-\(challenge.roomID.rawValue.uuidString.lowercased())")
        case .publishedResult(let result): return CloudRecordGraph(recordName: "published-result-\(result.id.opaqueValue)", parentRecordName: "room-\(result.roomID.rawValue.uuidString.lowercased())")
        case .reaction(let reaction): return CloudRecordGraph(recordName: "reaction-\(reaction.id.rawValue.uuidString.lowercased())", parentRecordName: reaction.roomID.map { "room-\($0.rawValue.uuidString.lowercased())" })
        case .recap(let recap): return CloudRecordGraph(recordName: "recap-\(recap.roomID.rawValue.uuidString.lowercased())", parentRecordName: "room-\(recap.roomID.rawValue.uuidString.lowercased())")
        case .quota: return CloudRecordGraph(recordName: "quota-current-user", parentRecordName: nil)
        }
    }
}

public struct AcceptedShareSnapshot: Equatable, Sendable {
    public let rooms: [PrivateRoom]
    public let challenges: [RoomChallenge]
    public let publishedResults: [PublishedShapeResult]
    public let reactions: [RoomReaction]
    public init(rooms: [PrivateRoom], challenges: [RoomChallenge], publishedResults: [PublishedShapeResult], reactions: [RoomReaction]) { self.rooms = rooms; self.challenges = challenges; self.publishedResults = publishedResults; self.reactions = reactions }
}

public protocol CloudKitClient: Sendable {
    func accountAvailability() async throws -> CloudAvailability
    func fetch(scope: CloudDatabaseScope, record: CloudRecordVersion?, acceptedShareZone: AcceptedShareZoneReference?) async throws -> [CloudMutationRequest]
    func save(scope: CloudDatabaseScope, mutation: CloudMutationRequest, expected: CloudRecordVersion?, approval: PublicationApprovalCapability?) async throws -> CloudRecordVersion
    func makeShare(for roomID: RoomID) async throws -> CloudShareReference
}

/// Installation boundary only. Push delivery/processing belongs to the app
/// lifecycle and is intentionally not claimed by this data module.
public protocol CloudKitChangeSubscribing: Sendable {
    func installSharedRoomChangeSubscription() async throws -> String
}

public protocol CloudRecordMapping: Sendable {
    func encode(_ mutation: RoomMutation, scope: CloudDatabaseScope) throws -> CloudMutationRequest
    func decode(_ request: CloudMutationRequest) throws -> RoomMutation
}

public struct DefaultCloudRecordMapping: CloudRecordMapping {
    public init() {}
    public func encode(_ mutation: RoomMutation, scope: CloudDatabaseScope) throws -> CloudMutationRequest {
        // A local RoomMutation can carry an exact completion date, so it must never
        // be promoted to a Cloud record without the PublishedResultPolicy gate.
        throw CloudDataError.publicationNotApproved
    }
    public func decode(_ request: CloudMutationRequest) throws -> RoomMutation {
        guard request.schemaVersion == 1 else { throw CloudDataError.unsupportedSchema }
        switch request.envelope { case .reaction(let value): return .reaction(value); default: throw CloudDataError.invalidEnvelope }
    }
}

/// Durable implementations may persist this queue beside RoomData's local store.
/// Queued values were already explicitly user-approved; they are still not sent
/// until a later successful CloudKit save.
public protocol PublishedResultMutationQueue: Sendable {
    func enqueue(_ result: ApprovedPublishedShapeResult, zone: AcceptedShareZoneReference?) async
    func pending() async -> [(ApprovedPublishedShapeResult, AcceptedShareZoneReference?)]
    func pendingResults() async -> [(PublishedShapeResult, AcceptedShareZoneReference?)]
    func remove(_ result: ApprovedPublishedShapeResult) async
}
public actor InMemoryPublishedResultMutationQueue: PublishedResultMutationQueue {
    private var values: [(ApprovedPublishedShapeResult, AcceptedShareZoneReference?)] = []
    public init() {}
    public func enqueue(_ result: ApprovedPublishedShapeResult, zone: AcceptedShareZoneReference?) { guard !values.contains(where: { $0.0.result == result.result }) else { return }; values.append((result, zone)) }
    public func pending() -> [(ApprovedPublishedShapeResult, AcceptedShareZoneReference?)] { values }
    public func pendingResults() -> [(PublishedShapeResult, AcceptedShareZoneReference?)] { values.map { ($0.0.result, $0.1) } }
    public func remove(_ result: ApprovedPublishedShapeResult) { values.removeAll { $0.0.result == result.result } }
}

/// Persists the already-reviewed payload and target zone without serializing the approval
/// capability. In-process retries can flush automatically; after relaunch the UI must obtain
/// a fresh explicit confirmation before the persisted intent can be uploaded.
public actor FilePublishedResultMutationQueue: PublishedResultMutationQueue {
    private struct Entry: Codable, Equatable { let result: PublishedShapeResult; let zone: AcceptedShareZoneReference? }
    private let fileURL: URL
    private var entries: [Entry]
    private var approvals: [String: ApprovedPublishedShapeResult] = [:]
    public init(fileURL: URL) {
        self.fileURL = fileURL
        entries = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: fileURL))) ?? []
    }
    public func enqueue(_ approved: ApprovedPublishedShapeResult, zone: AcceptedShareZoneReference?) {
        let entry = Entry(result: approved.result, zone: zone)
        if !entries.contains(entry) { entries.append(entry) }
        approvals[approved.result.id.opaqueValue] = approved
        persist()
    }
    public func pending() -> [(ApprovedPublishedShapeResult, AcceptedShareZoneReference?)] {
        entries.compactMap { entry in approvals[entry.result.id.opaqueValue].map { ($0, entry.zone) } }
    }
    public func pendingResults() -> [(PublishedShapeResult, AcceptedShareZoneReference?)] { entries.map { ($0.result, $0.zone) } }
    public func remove(_ approved: ApprovedPublishedShapeResult) {
        entries.removeAll { $0.result == approved.result }
        approvals.removeValue(forKey: approved.result.id.opaqueValue)
        persist()
    }
    private func persist() {
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(entries).write(to: fileURL, options: .atomic)
    }
}

/// Queue for Cloud-safe room metadata only. CloudMutationRequest construction
/// rejects raw local recaps and unapproved published results.
public protocol CloudRecordMutationQueue: Sendable {
    func enqueue(_ request: CloudMutationRequest) async
    func pending() async -> [CloudMutationRequest]
    func remove(_ request: CloudMutationRequest) async
}
public actor InMemoryCloudRecordMutationQueue: CloudRecordMutationQueue {
    private var values: [CloudMutationRequest] = []
    public init() {}
    public func enqueue(_ request: CloudMutationRequest) { guard !values.contains(request) else { return }; values.append(request) }
    public func pending() -> [CloudMutationRequest] { values }
    public func remove(_ request: CloudMutationRequest) { values.removeAll { $0 == request } }
}

/// Durable queue for Cloud-safe room/challenge metadata. Published results stay behind the
/// separate non-Codable approval-capability queue and are never reconstructed silently.
public actor FileCloudRecordMutationQueue: CloudRecordMutationQueue {
    private let fileURL: URL
    private var values: [CloudMutationRequest]
    public init(fileURL: URL) {
        self.fileURL = fileURL
        values = (try? JSONDecoder().decode([CloudMutationRequest].self, from: Data(contentsOf: fileURL))) ?? []
    }
    public func enqueue(_ request: CloudMutationRequest) {
        guard !values.contains(request) else { return }
        values.append(request)
        persist()
    }
    public func pending() -> [CloudMutationRequest] { values }
    public func remove(_ request: CloudMutationRequest) { values.removeAll { $0 == request }; persist() }
    private func persist() {
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(values).write(to: fileURL, options: .atomic)
    }
}

/// In-memory protocol double. It is explicit and inspectable: production never
/// reaches this client unless the application deliberately injects it.
public actor MockCloudKitClient: CloudKitClient {
    private var stored: [CloudMutationRequest]
    private var available: CloudAvailability
    public init(available: CloudAvailability = .available, stored: [CloudMutationRequest] = []) { self.available = available; self.stored = stored }
    public func accountAvailability() -> CloudAvailability { available }
    public func fetch(scope: CloudDatabaseScope, record: CloudRecordVersion?, acceptedShareZone: AcceptedShareZoneReference?) throws -> [CloudMutationRequest] {
        guard available == .available else { throw CloudDataError.unavailable }
        guard scope != .sharedDatabase || acceptedShareZone != nil else { throw CloudDataError.shareUnavailable }
        return stored.filter { CloudScopeTranslation.accepts(payloadScope: $0.scope, fetchedFrom: scope) }
    }
    public func save(scope: CloudDatabaseScope, mutation: CloudMutationRequest, expected: CloudRecordVersion?, approval: PublicationApprovalCapability?) throws -> CloudRecordVersion {
        guard available == .available else { throw CloudDataError.unavailable }
        guard mutation.scope == scope else { throw CloudDataError.invalidEnvelope }
        if case .publishedResult(let result) = mutation.envelope, approval?.authorizes(result) != true { throw CloudDataError.publicationNotApproved }
        if let expected, expected.opaqueValue != "v\(stored.count)" { throw CloudDataError.conflict(try CloudRecordVersion(opaqueValue: "v\(stored.count)")) }
        stored.append(mutation); return try CloudRecordVersion(opaqueValue: "v\(stored.count)")
    }
    public func makeShare(for roomID: RoomID) throws -> CloudShareReference { guard available == .available else { throw CloudDataError.shareUnavailable }; return try CloudShareReference(opaqueHandle: roomID.rawValue.uuidString, scope: .sharedDatabase) }
    public func setAvailability(_ value: CloudAvailability) { available = value }
    public func savedMutations() -> [CloudMutationRequest] { stored }
}

#if canImport(CloudKit)
/// Real CloudKit adapter. Values are serialized into typed CKRecords in the named
/// container; no endpoint, public database, or raw GPS upload is present here.
public actor AppleCloudKitClient: CloudKitClient, CloudKitChangeSubscribing {
    private static let recordTypes = ["ShapeRoomRoom", "ShapeRoomChallenge", "ShapeRoomPublishedResult", "ShapeRoomReaction", "ShapeRoomRecap", "ShapeRoomQuota"]
    private let container: CKContainer
    private let privateRoomZoneID = CKRecordZone.ID(zoneName: "ShapeRoomRooms", ownerName: CKCurrentUserDefaultName)

    public init(configuration: CloudDataConfiguration) { container = CKContainer(identifier: configuration.containerIdentifier) }

    public func accountAvailability() async throws -> CloudAvailability {
        do { return try await container.accountStatus() == .available ? .available : .unavailable }
        catch { throw Self.map(error) }
    }
    public func fetch(scope: CloudDatabaseScope, record: CloudRecordVersion?, acceptedShareZone: AcceptedShareZoneReference?) async throws -> [CloudMutationRequest] {
        let database = database(for: scope)
        guard scope != .sharedDatabase || acceptedShareZone != nil else { throw CloudDataError.shareUnavailable }
        if let record {
            guard let targetZone = zoneID(for: scope, acceptedShareZone: acceptedShareZone) else { throw CloudDataError.shareUnavailable }
            let recordID = CKRecord.ID(recordName: Self.recordName(from: record.opaqueValue), zoneID: targetZone)
            do { return [try decode(try await database.record(for: recordID), expectedScope: scope)] }
            catch { throw Self.map(error) }
        }
        do {
            var requests: [CloudMutationRequest] = []
            for recordType in Self.recordTypes {
                let query = CKQuery(recordType: recordType, predicate: NSPredicate(value: true))
                var page = try await database.records(matching: query, inZoneWith: zoneID(for: scope, acceptedShareZone: acceptedShareZone))
                while true {
                    for (_, result) in page.matchResults { requests.append(try decode(result.get(), expectedScope: scope)) }
                    guard let cursor = page.queryCursor else { break }
                    page = try await database.records(continuingMatchFrom: cursor)
                }
            }
            return requests
        } catch let error as CloudDataError { throw error }
        catch { throw Self.map(error) }
    }
    public func save(scope: CloudDatabaseScope, mutation: CloudMutationRequest, expected: CloudRecordVersion?, approval: PublicationApprovalCapability?) async throws -> CloudRecordVersion {
        guard mutation.scope == scope else { throw CloudDataError.invalidEnvelope }
        if case .publishedResult(let result) = mutation.envelope, approval?.authorizes(result) != true { throw CloudDataError.publicationNotApproved }
        let database = database(for: scope)
        do {
            if scope == .privateDatabase { try await ensurePrivateRoomZone() }
            let recordID = recordID(for: mutation, scope: scope)
            let existing: CKRecord?
            if let expected {
                let fetched = try await database.record(for: recordID)
                let actual = try CloudRecordVersion(opaqueValue: "\(fetched.recordID.recordName)|\(fetched.recordChangeTag ?? "")")
                guard actual == expected else { throw CloudDataError.conflict(actual) }
                existing = fetched
            } else { existing = nil }
            let saved = try await database.save(try makeRecord(mutation, existing: existing, recordID: recordID))
            return try CloudRecordVersion(opaqueValue: "\(saved.recordID.recordName)|\(saved.recordChangeTag ?? "")")
        } catch let error as CloudDataError { throw error }
        catch { throw Self.map(error) }
    }
    public func makeShare(for roomID: RoomID) async throws -> CloudShareReference {
        let database = container.privateCloudDatabase
        let recordID = CKRecord.ID(recordName: "room-\(roomID.rawValue.uuidString.lowercased())", zoneID: privateRoomZoneID)
        do {
            let root = try await database.record(for: recordID)
            let share = CKShare(rootRecord: root)
            share[CKShare.SystemFieldKey.title] = "ShapeRoom" as NSString
            let results = try await database.modifyRecords(saving: [root, share], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: true)
            guard let savedRecord = try results.saveResults[share.recordID]?.get(), let saved = savedRecord as? CKShare else { throw CloudDataError.shareUnavailable }
            return try CloudShareReference(opaqueHandle: saved.recordID.recordName, scope: .sharedDatabase, shareURL: saved.url?.absoluteString)
        } catch { throw Self.map(error, share: true) }
    }
    public func installSharedRoomChangeSubscription() async throws -> String {
        let subscriptionID = "io.shaperoom.shared-room-changes.v1"
        let subscription = CKDatabaseSubscription(subscriptionID: subscriptionID)
        let notification = CKSubscription.NotificationInfo()
        notification.shouldSendContentAvailable = true
        subscription.notificationInfo = notification
        do { _ = try await container.sharedCloudDatabase.save(subscription); return subscriptionID }
        catch { throw Self.map(error) }
    }
    public func acceptShare(_ metadata: CKShare.Metadata) async throws -> AcceptedShareZoneReference {
        do {
            let results = try await container.accept([metadata])
            guard let result = results[metadata] else { throw CloudDataError.shareUnavailable }
            let share = try result.get()
            return try AcceptedShareZoneReference(zoneName: share.recordID.zoneID.zoneName, ownerName: share.recordID.zoneID.ownerName)
        } catch let error as CloudDataError { throw error }
        catch { throw Self.map(error, share: true) }
    }
    private func database(for scope: CloudDatabaseScope) -> CKDatabase { scope == .privateDatabase ? container.privateCloudDatabase : container.sharedCloudDatabase }
    private func ensurePrivateRoomZone() async throws { _ = try await container.privateCloudDatabase.save(CKRecordZone(zoneID: privateRoomZoneID)) }
    private func zoneID(for scope: CloudDatabaseScope, acceptedShareZone: AcceptedShareZoneReference?) -> CKRecordZone.ID? {
        if scope == .privateDatabase { return privateRoomZoneID }
        guard let acceptedShareZone else { return nil }
        return CKRecordZone.ID(zoneName: acceptedShareZone.zoneName, ownerName: acceptedShareZone.ownerName)
    }
    private func recordID(for request: CloudMutationRequest, scope: CloudDatabaseScope) -> CKRecord.ID {
        guard let zoneID = zoneID(for: scope, acceptedShareZone: request.acceptedShareZone) else { preconditionFailure("shared writes require accepted share zone") }
        return CKRecord.ID(recordName: Self.recordName(for: request.envelope), zoneID: zoneID)
    }
    private func makeRecord(_ request: CloudMutationRequest, existing: CKRecord?, recordID: CKRecord.ID) throws -> CKRecord {
        let record = existing ?? CKRecord(recordType: Self.recordType(for: request.envelope), recordID: recordID)
        if let parentRecordName = CloudRecordGraph.graph(for: request.envelope).parentRecordName {
            record.parent = CKRecord.Reference(recordID: CKRecord.ID(recordName: parentRecordName, zoneID: recordID.zoneID), action: .none)
        }
        record["schemaVersion"] = request.schemaVersion as NSNumber
        record["scope"] = request.scope.rawValue as NSString
        record["payload"] = try JSONEncoder().encode(request) as NSData
        return record
    }
    private func decode(_ record: CKRecord, expectedScope: CloudDatabaseScope) throws -> CloudMutationRequest {
        guard let data = record["payload"] as? Data else { throw CloudDataError.invalidEnvelope }
        let request = try JSONDecoder().decode(CloudMutationRequest.self, from: data)
        guard request.schemaVersion == 1, CloudScopeTranslation.accepts(payloadScope: request.scope, fetchedFrom: expectedScope) else { throw CloudDataError.invalidEnvelope }
        return request
    }
    private static func recordType(for envelope: CloudRecordEnvelope) -> String {
        switch envelope { case .room: return "ShapeRoomRoom"; case .challenge: return "ShapeRoomChallenge"; case .publishedResult: return "ShapeRoomPublishedResult"; case .reaction: return "ShapeRoomReaction"; case .recap: return "ShapeRoomRecap"; case .quota: return "ShapeRoomQuota" }
    }
    private static func recordName(for envelope: CloudRecordEnvelope) -> String {
        switch envelope {
        case .room(let value): return "room-\(value.id.rawValue.uuidString.lowercased())"
        case .challenge(let value): return "challenge-\(value.id.rawValue.uuidString.lowercased())"
        case .publishedResult(let value): return "published-result-\(value.id.opaqueValue)"
        case .reaction(let value): return "reaction-\(value.id.rawValue.uuidString.lowercased())"
        case .recap(let value): return "recap-\(value.roomID.rawValue.uuidString.lowercased())"
        case .quota: return "quota-current-user"
        }
    }
    private static func recordName(from opaqueValue: String) -> String { opaqueValue.split(separator: "|", maxSplits: 1).first.map(String.init) ?? opaqueValue }
    private static func map(_ error: Error, share: Bool = false) -> CloudDataError {
        guard let error = error as? CKError else { return .retryable }
        switch error.code { case .notAuthenticated, .permissionFailure: return share ? .shareUnavailable : .unavailable; case .serverRecordChanged: return .conflict(try! CloudRecordVersion(opaqueValue: "server")); default: return .retryable }
    }
}
#else
/// Platforms without CloudKit have an explicit fail-closed client rather than a fallback transport.
public actor AppleCloudKitClient: CloudKitClient, CloudKitChangeSubscribing {
    public init(configuration: CloudDataConfiguration) {}
    public func accountAvailability() -> CloudAvailability { .unavailable }
    public func fetch(scope: CloudDatabaseScope, record: CloudRecordVersion?, acceptedShareZone: AcceptedShareZoneReference?) throws -> [CloudMutationRequest] { throw CloudDataError.unavailable }
    public func save(scope: CloudDatabaseScope, mutation: CloudMutationRequest, expected: CloudRecordVersion?, approval: PublicationApprovalCapability?) throws -> CloudRecordVersion { throw CloudDataError.unavailable }
    public func makeShare(for roomID: RoomID) throws -> CloudShareReference { throw CloudDataError.shareUnavailable }
    public func installSharedRoomChangeSubscription() throws -> String { throw CloudDataError.unavailable }
}
#endif

/// Remote-first RoomRepository. It performs CloudKit reads/writes through the injected
/// client. Local normalized completions are never uploaded by these protocol methods:
/// callers must pass an approved PublishedShapeResult to publish(_:expected:).
public struct CloudKitRoomRepository: RoomRepository {
    private let local: any RoomRepository
    private let client: any CloudKitClient
    private let queue: any RoomMutationQueue
    private let publicationQueue: any PublishedResultMutationQueue
    private let recordQueue: any CloudRecordMutationQueue
    private let acceptedShareZone: @Sendable (RoomID) async -> AcceptedShareZoneReference?
    public init(local: any RoomRepository, client: any CloudKitClient, queue: any RoomMutationQueue = InMemoryRoomMutationQueue(), publicationQueue: any PublishedResultMutationQueue = InMemoryPublishedResultMutationQueue(), recordQueue: any CloudRecordMutationQueue = InMemoryCloudRecordMutationQueue(), acceptedShareZone: @escaping @Sendable (RoomID) async -> AcceptedShareZoneReference? = { _ in nil }) { self.local = local; self.client = client; self.queue = queue; self.publicationQueue = publicationQueue; self.recordQueue = recordQueue; self.acceptedShareZone = acceptedShareZone }

    public func rooms() async throws -> [PrivateRoom] {
        try await local.rooms()
    }
    public func syncStatus() async -> CloudRoomSyncStatus {
        let pending = await recordQueue.pending().count + publicationQueue.pending().count
        do {
            guard try await client.accountAvailability() == .available else { return .unavailable }
            return pending == 0 ? .synchronized : .pending(pending)
        } catch { return pending == 0 ? .localOnly : .pending(pending) }
    }
    public func fetchRemoteRooms() async throws -> [PrivateRoom] {
        try await requireAvailability()
        return try await remoteRecords().compactMap { if case .room(let room) = $0.envelope { return room }; return nil }.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }
    public func refreshLocalFromCloud() async throws {
        try await requireAvailability()
        let records = try await remoteRecords()
        let rooms = records.compactMap { if case .room(let room) = $0.envelope { return room }; return nil }
        let challenges = records.compactMap { if case .challenge(let challenge) = $0.envelope { return challenge }; return nil }
        let publishedResults = records.compactMap { if case .publishedResult(let result) = $0.envelope { return result }; return nil }
        let reactions = records.compactMap { if case .reaction(let reaction) = $0.envelope { return reaction }; return nil }
        try await local.mergeRemoteRooms(rooms)
        try await local.mergeRemoteChallenges(challenges)
        try await local.mergeRemoteCompletions(try publishedResults.map(remoteCompletion))
        try await local.mergeRemoteReactions(reactions)
    }
    /// Fetches the root, child mission, and approved-result records from the exact
    /// zone created by CKShare acceptance; shared default is never queried.
    public func refreshLocalFromAcceptedShare(_ acceptedShareZone: AcceptedShareZoneReference) async throws -> AcceptedShareSnapshot {
        try await requireAvailability()
        let records = try await client.fetch(scope: .sharedDatabase, record: nil, acceptedShareZone: acceptedShareZone)
        let rooms = records.compactMap { if case .room(let room) = $0.envelope { return room }; return nil }
        let challenges = records.compactMap { if case .challenge(let challenge) = $0.envelope { return challenge }; return nil }
        let publishedResults = records.compactMap { if case .publishedResult(let result) = $0.envelope { return result }; return nil }
        let reactions = records.compactMap { if case .reaction(let reaction) = $0.envelope { return reaction }; return nil }
        try await local.mergeRemoteRooms(rooms)
        try await local.mergeRemoteChallenges(challenges)
        try await local.mergeRemoteCompletions(try publishedResults.map(remoteCompletion))
        try await local.mergeRemoteReactions(reactions)
        return AcceptedShareSnapshot(rooms: rooms, challenges: challenges, publishedResults: publishedResults, reactions: reactions)
    }
    public func invitation(_ invitation: RoomInvitation) async throws -> PrivateRoom { try await local.invitation(invitation) }
    public func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom {
        let localRoom = try await local.create(room, quota: quota)
        await synchronizeOrQueue(try CloudMutationRequest(scope: .privateDatabase, envelope: .room(localRoom)))
        return localRoom
    }
    public func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom {
        let localRoom = try await local.join(roomID: roomID, member: member)
        // A participant cannot be routed safely until the app supplies an accepted
        // CKShare zone. Keep this local rather than writing the shared default zone.
        return localRoom
    }
    /// Call only after CKShare acceptance has supplied the participant's shared zone.
    /// This is the explicit participant write path; it cannot target shared default.
    public func syncParticipantRoom(roomID: RoomID, to acceptedShareZone: AcceptedShareZoneReference) async throws {
        guard let room = try await local.rooms().first(where: { $0.id == roomID }) else { throw RoomDataError.invalidRoom }
        await synchronizeOrQueue(try CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: acceptedShareZone, envelope: .room(room)))
    }
    public func syncParticipantChallenge(roomID: RoomID, to acceptedShareZone: AcceptedShareZoneReference) async throws {
        guard let challenge = try await local.challenge(roomID: roomID) else { throw RoomDataError.invalidChallenge }
        await synchronizeOrQueue(try CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: acceptedShareZone, envelope: .challenge(challenge)))
    }
    public func saveChallenge(_ challenge: RoomChallenge, expected: RoomRevision) async throws -> PrivateRoom {
        let localRoom = try await local.saveChallenge(challenge, expected: expected)
        await synchronizeOrQueue(try CloudMutationRequest(scope: .privateDatabase, envelope: .challenge(challenge)))
        return localRoom
    }
    public func challenge(roomID: RoomID) async throws -> RoomChallenge? { try await local.challenge(roomID: roomID) }
    public func submit(_ completion: NormalizedCompletion, expected: RoomRevision) async throws -> RoomSyncResult {
        try await local.submit(completion, expected: expected)
    }
    public func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomSyncResult {
        let result = try await local.react(reaction, expected: expected)
        guard case .confirmed = result, let roomID = reaction.roomID else { return result }
        if let zone = await acceptedShareZone(roomID) {
            await synchronizeOrQueue(try CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: zone, envelope: .reaction(reaction)))
        } else {
            await synchronizeOrQueue(try CloudMutationRequest(scope: .privateDatabase, envelope: .reaction(reaction)))
        }
        return result
    }
    public func recap(roomID: RoomID) async throws -> RoomRecap {
        try await local.recap(roomID: roomID)
    }
    public func report(memberID: RoomMemberID, roomID: RoomID) async throws { try await local.report(memberID: memberID, roomID: roomID) }
    public func block(memberID: RoomMemberID) async throws { try await local.block(memberID: memberID) }
    public func makeShare(for roomID: RoomID) async throws -> CloudShareReference { try await requireAvailability(); return try await client.makeShare(for: roomID) }
    public func publish(_ approved: ApprovedPublishedShapeResult, to acceptedShareZone: AcceptedShareZoneReference, expected: CloudRecordVersion? = nil) async throws -> CloudRecordVersion {
        do {
            try await requireAvailability()
            return try await client.save(scope: .sharedDatabase, mutation: CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: acceptedShareZone, envelope: .publishedResult(approved.result)), expected: expected, approval: approved.capability)
        } catch let error as RoomDataError where error == .iCloudUnavailable {
            await publicationQueue.enqueue(approved, zone: acceptedShareZone); throw CloudDataError.unavailable
        } catch let error as CloudDataError where error == .unavailable || error == .retryable {
            await publicationQueue.enqueue(approved, zone: acceptedShareZone); throw error
        }
    }
    /// The room owner writes approved artwork into the private CKShare root zone.
    /// CloudKit propagates this child record to participants through the share graph.
    public func publishAsOwner(_ approved: ApprovedPublishedShapeResult, expected: CloudRecordVersion? = nil) async throws -> CloudRecordVersion {
        do {
            try await requireAvailability()
            return try await client.save(scope: .privateDatabase, mutation: CloudMutationRequest(scope: .privateDatabase, envelope: .publishedResult(approved.result)), expected: expected, approval: approved.capability)
        } catch let error as RoomDataError where error == .iCloudUnavailable {
            await publicationQueue.enqueue(approved, zone: nil); throw CloudDataError.unavailable
        } catch let error as CloudDataError where error == .unavailable || error == .retryable {
            await publicationQueue.enqueue(approved, zone: nil); throw error
        }
    }
    public func pendingMutations() async -> [RoomMutation] { await queue.pending() }
    public func pendingCloudRecords() async -> [CloudMutationRequest] { await recordQueue.pending() }
    public func pendingPublications() async -> [PublishedShapeResult] { await publicationQueue.pendingResults().map(\.0) }
    public func flushApprovedPublications() async throws -> [CloudRecordVersion] {
        try await requireAvailability()
        var versions: [CloudRecordVersion] = []
        for (approved, zone) in await publicationQueue.pending() {
            let scope: CloudDatabaseScope = zone == nil ? .privateDatabase : .sharedDatabase
            let version = try await client.save(scope: scope, mutation: CloudMutationRequest(scope: scope, acceptedShareZone: zone, envelope: .publishedResult(approved.result)), expected: nil, approval: approved.capability)
            await publicationQueue.remove(approved); versions.append(version)
        }
        return versions
    }
    public func flushPending() async throws -> [RoomMutation] {
        try await requireAvailability()
        _ = await queue.pending()
        // Pending local completion mutations require a fresh explicit publication
        // decision. Do not flush them implicitly after connectivity returns.
        return []
    }
    public func flushCloudRecords() async throws -> [CloudRecordVersion] {
        try await requireAvailability()
        var versions: [CloudRecordVersion] = []
        for request in await recordQueue.pending() {
            let version = try await client.save(scope: request.scope, mutation: request, expected: nil, approval: nil)
            await recordQueue.remove(request); versions.append(version)
        }
        return versions
    }
    private func synchronizeOrQueue(_ request: CloudMutationRequest) async {
        do {
            guard try await client.accountAvailability() == .available else { await recordQueue.enqueue(request); return }
            _ = try await client.save(scope: request.scope, mutation: request, expected: nil, approval: nil)
        } catch { await recordQueue.enqueue(request) }
    }
    private func remoteRecords() async throws -> [CloudMutationRequest] { try await client.fetch(scope: .privateDatabase, record: nil, acceptedShareZone: nil) }
    private func remoteCompletion(_ result: PublishedShapeResult) throws -> NormalizedCompletion {
        guard let rawID = UUID(uuidString: result.id.opaqueValue) else { throw CloudDataError.invalidEnvelope }
        // The published payload intentionally carries no exact completion timestamp.
        return try NormalizedCompletion(id: CompletionID(rawValue: rawID), roomID: result.roomID, normalizedPath: result.normalizedArtwork, completedAt: .distantPast, message: result.message)
    }
    private func requireAvailability() async throws { guard try await client.accountAvailability() == .available else { throw RoomDataError.iCloudUnavailable } }
}
