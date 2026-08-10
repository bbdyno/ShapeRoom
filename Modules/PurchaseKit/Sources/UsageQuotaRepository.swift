import Foundation

// MARK: - Opaque quota identifiers

public struct QuotaProfileScope: Hashable, Codable, Sendable {
    let value: String

    public init?(_ opaqueValue: String) {
        let trimmed = opaqueValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 128,
              trimmed.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else { return nil }
        value = trimmed
    }

    public init() { value = UUID().uuidString.lowercased() }
}

public struct QuotaCycleID: Hashable, Codable, Equatable, Sendable {
    fileprivate let value: String

    public init?(year: Int, month: Int) {
        guard (1...9999).contains(year), (1...12).contains(month) else { return nil }
        value = String(format: "%04d-%02d", year, month)
    }

    fileprivate init(unchecked value: String) { self.value = value }
    public static let bootstrap = QuotaCycleID(unchecked: "bootstrap")
}

public struct QuotaEventID: Hashable, Codable, Sendable {
    fileprivate let value: String
    public init() { value = UUID().uuidString.lowercased() }
    fileprivate init(derived value: String) { self.value = value }
}

public struct PersistedProjectID: Hashable, Codable, Sendable {
    fileprivate let value: String
    public init() { value = UUID().uuidString.lowercased() }
    public init?(_ opaqueValue: String) {
        let trimmed = opaqueValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 128 else { return nil }
        value = trimmed
    }
}

public struct RefinementIdentity: Hashable, Codable, Sendable {
    fileprivate let value: String
    public init() { value = UUID().uuidString.lowercased() }
    public init?(_ opaqueValue: String) {
        let trimmed = opaqueValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 128 else { return nil }
        value = trimmed
    }
}

public struct GuestPassMissionID: Hashable, Codable, Sendable {
    fileprivate let value: String
    public init() { value = UUID().uuidString.lowercased() }
}

public struct GuestPassID: Hashable, Codable, Sendable {
    fileprivate let value: String
    public init() { value = UUID().uuidString.lowercased() }
}

public enum QuotaEventKind: String, Codable, Equatable, Sendable {
    case standardProject
    case precisionProject
    case basicRefinement
    case guestPassHostAcceptance
}

public enum QuotaEventReconciliationState: String, Codable, Equatable, Sendable {
    case localPending
    case reconciled
    case conflict
}

public enum QuotaTrustedTimeSource: String, Codable, Equatable, Sendable {
    case device
    case storeKit
    case privateStore
}

/// A monotonic marker, not an exact workout or transaction timestamp.
public struct QuotaTrustedTime: Codable, Equatable, Sendable {
    public let marker: Int64
    public let cycle: QuotaCycleID
    public let source: QuotaTrustedTimeSource

    public init(marker: Int64, cycle: QuotaCycleID, source: QuotaTrustedTimeSource) {
        self.marker = marker
        self.cycle = cycle
        self.source = source
    }
}

public struct SRQuotaEvent: Codable, Equatable, Sendable {
    public let id: QuotaEventID
    public let idempotencyKey: String
    public let cycle: QuotaCycleID
    public let kind: QuotaEventKind
    public let trustMarker: Int64
    public var reconciliationState: QuotaEventReconciliationState
    fileprivate let project: PersistedProjectID?
    fileprivate let refinement: RefinementIdentity?

    fileprivate init(
        id: QuotaEventID,
        idempotencyKey: String,
        cycle: QuotaCycleID,
        kind: QuotaEventKind,
        trustMarker: Int64,
        reconciliationState: QuotaEventReconciliationState,
        project: PersistedProjectID? = nil,
        refinement: RefinementIdentity? = nil
    ) {
        self.id = id
        self.idempotencyKey = idempotencyKey
        self.cycle = cycle
        self.kind = kind
        self.trustMarker = trustMarker
        self.reconciliationState = reconciliationState
        self.project = project
        self.refinement = refinement
    }
}

public struct SRQuotaCycle: Codable, Equatable, Sendable {
    public let id: QuotaCycleID
    public let trustedMarker: Int64

    public init(id: QuotaCycleID, trustedMarker: Int64) {
        self.id = id
        self.trustedMarker = trustedMarker
    }
}

public struct QuotaLedgerRecord: Codable, Equatable, Sendable {
    public let profile: QuotaProfileScope
    public var currentCycle: SRQuotaCycle
    public var events: [SRQuotaEvent]
    public var localRevision: Int

    public init(profile: QuotaProfileScope, currentCycle: SRQuotaCycle, events: [SRQuotaEvent] = [], localRevision: Int = 0) {
        self.profile = profile
        self.currentCycle = currentCycle
        self.events = events
        self.localRevision = localRevision
    }
}

public struct UsageQuotaSnapshot: Codable, Equatable, Sendable {
    public let cycle: QuotaCycleID
    public let standardRemaining: Int
    public let precisionRemaining: Int
    public let hasConflict: Bool
    public let pendingEventCount: Int

    public init(cycle: QuotaCycleID, standardRemaining: Int, precisionRemaining: Int, hasConflict: Bool, pendingEventCount: Int) {
        self.cycle = cycle
        self.standardRemaining = max(0, standardRemaining)
        self.precisionRemaining = max(0, precisionRemaining)
        self.hasConflict = hasConflict
        self.pendingEventCount = max(0, pendingEventCount)
    }
}

public enum RouteProjectPersistenceResult: Equatable, Sendable {
    case persisted(PersistedProjectID)
    case notPersisted
}

public enum QuotaAppendResult: Equatable, Sendable {
    case recorded(UsageQuotaSnapshot)
    case duplicate(UsageQuotaSnapshot)
    case notPersisted(UsageQuotaSnapshot)
    case limitReached(UsageQuotaSnapshot)
    case pendingRecovery(UsageQuotaSnapshot)
    case unavailable(UsageQuotaSnapshot)
}

public enum QuotaReconciliationResult: Equatable, Sendable {
    case reconciled(UsageQuotaSnapshot)
    case offline(UsageQuotaSnapshot)
    case conflictRecorded(UsageQuotaSnapshot)
}

public enum QuotaStoreFailure: Error, Equatable, Sendable {
    case unavailable
    case malformed
    case keychain
    case conflict
}

public protocol QuotaClock: Sendable {
    func currentTrustedTime() -> QuotaTrustedTime
}

public struct SystemQuotaClock: QuotaClock {
    private let calendar: Calendar

    public init(calendar: Calendar = .current) { self.calendar = calendar }

    public func currentTrustedTime() -> QuotaTrustedTime {
        let date = Date()
        let values = calendar.dateComponents([.year, .month], from: date)
        let cycle = QuotaCycleID(year: values.year ?? 1970, month: values.month ?? 1) ?? .bootstrap
        return .init(marker: Int64(date.timeIntervalSince1970), cycle: cycle, source: .device)
    }
}

public protocol QuotaLocalStore: Sendable {
    func load(profile: QuotaProfileScope) async throws -> QuotaLedgerRecord?
    func save(_ record: QuotaLedgerRecord) async throws
    func clear(profile: QuotaProfileScope) async throws
}

public protocol QuotaWatermarkStore: Sendable {
    func load(profile: QuotaProfileScope) async throws -> QuotaTrustedTime?
    func store(_ value: QuotaTrustedTime, profile: QuotaProfileScope) async throws
    func clear(profile: QuotaProfileScope) async throws
}

public struct PrivateQuotaLedger: Codable, Equatable, Sendable {
    public let cycle: SRQuotaCycle
    public let events: [SRQuotaEvent]
    public let revision: Int

    public init(cycle: SRQuotaCycle, events: [SRQuotaEvent], revision: Int) {
        self.cycle = cycle
        self.events = events
        self.revision = revision
    }
}

public enum PrivateQuotaWriteResult: Equatable, Sendable {
    case saved(PrivateQuotaLedger)
    case conflict
}

/// This is a typed private-database seam. No CloudKit record, shared/public
/// database operation, generic payload, or transaction material is exposed.
public protocol PrivateQuotaStore: Sendable {
    func fetch(profile: QuotaProfileScope) async throws -> PrivateQuotaLedger?
    func save(_ ledger: PrivateQuotaLedger, profile: QuotaProfileScope, expectedRevision: Int?) async throws -> PrivateQuotaWriteResult
}

// MARK: - Deterministic stores

public actor InMemoryQuotaLocalStore: QuotaLocalStore {
    private var records: [QuotaProfileScope: QuotaLedgerRecord] = [:]
    public init() {}
    public func load(profile: QuotaProfileScope) async throws -> QuotaLedgerRecord? { records[profile] }
    public func save(_ record: QuotaLedgerRecord) async throws { records[record.profile] = record }
    public func clear(profile: QuotaProfileScope) async throws { records[profile] = nil }
}

public actor InMemoryQuotaWatermarkStore: QuotaWatermarkStore {
    private var values: [QuotaProfileScope: QuotaTrustedTime] = [:]
    public init() {}
    public func load(profile: QuotaProfileScope) async throws -> QuotaTrustedTime? { values[profile] }
    public func store(_ value: QuotaTrustedTime, profile: QuotaProfileScope) async throws {
        if let current = values[profile], value.marker < current.marker { throw QuotaStoreFailure.malformed }
        values[profile] = value
    }
    public func clear(profile: QuotaProfileScope) async throws { values[profile] = nil }
}

public actor InMemoryPrivateQuotaStore: PrivateQuotaStore {
    private var values: [QuotaProfileScope: PrivateQuotaLedger] = [:]
    public init() {}
    public func fetch(profile: QuotaProfileScope) async throws -> PrivateQuotaLedger? { values[profile] }
    public func save(_ ledger: PrivateQuotaLedger, profile: QuotaProfileScope, expectedRevision: Int?) async throws -> PrivateQuotaWriteResult {
        if let expectedRevision, values[profile]?.revision != expectedRevision { return .conflict }
        let saved = PrivateQuotaLedger(cycle: ledger.cycle, events: ledger.events, revision: (values[profile]?.revision ?? -1) + 1)
        values[profile] = saved
        return .saved(saved)
    }
}

public actor UnavailablePrivateQuotaStore: PrivateQuotaStore {
    public init() {}
    public func fetch(profile: QuotaProfileScope) async throws -> PrivateQuotaLedger? { throw QuotaStoreFailure.unavailable }
    public func save(_ ledger: PrivateQuotaLedger, profile: QuotaProfileScope, expectedRevision: Int?) async throws -> PrivateQuotaWriteResult { throw QuotaStoreFailure.unavailable }
}

/// Durable, profile-scoped local store. Atomic replacement makes a persisted
/// event recoverable after interruption without using UserDefaults.
public actor FileQuotaLocalStore: QuotaLocalStore {
    private let directory: URL

    public init(directory: URL) { self.directory = directory }

    public func load(profile: QuotaProfileScope) async throws -> QuotaLedgerRecord? {
        let url = fileURL(for: profile)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            return try JSONDecoder().decode(QuotaLedgerRecord.self, from: Data(contentsOf: url))
        } catch {
            throw QuotaStoreFailure.malformed
        }
    }

    public func save(_ record: QuotaLedgerRecord) async throws {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(record)
            try data.write(to: fileURL(for: record.profile), options: .atomic)
        } catch {
            throw QuotaStoreFailure.unavailable
        }
    }

    public func clear(profile: QuotaProfileScope) async throws {
        let url = fileURL(for: profile)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do { try FileManager.default.removeItem(at: url) }
        catch { throw QuotaStoreFailure.unavailable }
    }

    private func fileURL(for profile: QuotaProfileScope) -> URL {
        directory.appendingPathComponent("quota-\(profile.value)").appendingPathExtension("json")
    }
}

// MARK: - Ledger

public protocol UsageQuotaRepository: Sendable {
    func snapshot(entitlement: EntitlementSnapshot) async -> UsageQuotaSnapshot
    func appendAfterPersistence(_ result: RouteProjectPersistenceResult, kind: QuotaEventKind, entitlement: EntitlementSnapshot) async -> QuotaAppendResult
    func recordSuccessfulRefinement(project: PersistedProjectID, refinement: RefinementIdentity, entitlement: EntitlementSnapshot) async -> QuotaAppendResult
    func recordGuestPassHostAcceptance(mission: GuestPassMissionID, pass: GuestPassID, entitlement: EntitlementSnapshot) async -> QuotaAppendResult
    func recoverPendingEvents(entitlement: EntitlementSnapshot) async -> QuotaReconciliationResult
    func reconcile(entitlement: EntitlementSnapshot) async -> QuotaReconciliationResult
    func clearLocalData() async
}

/// Actor-owned event ledger. It never creates projects: callers can append only
/// with an explicit successful persistence result and a stable project identity.
public actor UsageQuotaLedger: UsageQuotaRepository {
    private let profile: QuotaProfileScope
    private let local: any QuotaLocalStore
    private let watermark: any QuotaWatermarkStore
    private let privateStore: any PrivateQuotaStore
    private let clock: any QuotaClock
    private var record: QuotaLedgerRecord?
    private let maxReconciliationAttempts = 3

    public init(
        profile: QuotaProfileScope,
        local: any QuotaLocalStore,
        watermark: any QuotaWatermarkStore,
        privateStore: any PrivateQuotaStore,
        clock: any QuotaClock = SystemQuotaClock()
    ) {
        self.profile = profile
        self.local = local
        self.watermark = watermark
        self.privateStore = privateStore
        self.clock = clock
    }

    public func snapshot(entitlement: EntitlementSnapshot) async -> UsageQuotaSnapshot {
        await prepareRecord()
        return makeSnapshot(entitlement: entitlement)
    }

    public func appendAfterPersistence(
        _ result: RouteProjectPersistenceResult,
        kind: QuotaEventKind,
        entitlement: EntitlementSnapshot
    ) async -> QuotaAppendResult {
        await prepareRecord()
        guard case .persisted(let project) = result else { return .notPersisted(makeSnapshot(entitlement: entitlement)) }
        guard kind == .standardProject || kind == .precisionProject else { return .unavailable(makeSnapshot(entitlement: entitlement)) }
        return await append(
            kind: kind,
            idempotencyKey: "project.\(kind.rawValue).\(project.value)",
            project: project,
            refinement: nil,
            entitlement: entitlement
        )
    }

    public func recordSuccessfulRefinement(
        project: PersistedProjectID,
        refinement: RefinementIdentity,
        entitlement: EntitlementSnapshot
    ) async -> QuotaAppendResult {
        await prepareRecord()
        return await append(
            kind: .basicRefinement,
            idempotencyKey: "refinement.\(project.value).\(refinement.value)",
            project: project,
            refinement: refinement,
            entitlement: entitlement
        )
    }

    public func recordGuestPassHostAcceptance(
        mission: GuestPassMissionID,
        pass: GuestPassID,
        entitlement: EntitlementSnapshot
    ) async -> QuotaAppendResult {
        await prepareRecord()
        guard entitlement.grantsPro else { return .unavailable(makeSnapshot(entitlement: entitlement)) }
        return await append(
            kind: .guestPassHostAcceptance,
            idempotencyKey: "guest-pass.\(mission.value).\(pass.value)",
            project: nil,
            refinement: nil,
            entitlement: entitlement
        )
    }

    public func recoverPendingEvents(entitlement: EntitlementSnapshot) async -> QuotaReconciliationResult {
        await reconcile(entitlement: entitlement)
    }

    public func reconcile(entitlement: EntitlementSnapshot) async -> QuotaReconciliationResult {
        await prepareRecord()
        guard var localRecord = record else { return .offline(makeSnapshot(entitlement: entitlement)) }
        var expectedRevision: Int?

        for _ in 0..<maxReconciliationAttempts {
            do {
                let remote = try await privateStore.fetch(profile: profile)
                expectedRevision = remote?.revision
                if let remote {
                    localRecord = merged(local: localRecord, remote: remote)
                    record = localRecord
                    try await persistLocal(localRecord)
                }
                let outgoing = PrivateQuotaLedger(cycle: localRecord.currentCycle, events: localRecord.events, revision: expectedRevision ?? 0)
                switch try await privateStore.save(outgoing, profile: profile, expectedRevision: expectedRevision) {
                case .saved(let saved):
                    localRecord = merged(local: localRecord, remote: saved)
                    localRecord.events = localRecord.events.map { event in
                        var event = event
                        if event.reconciliationState == .localPending { event.reconciliationState = .reconciled }
                        return event
                    }
                    record = localRecord
                    try await persistLocal(localRecord)
                    let snapshot = makeSnapshot(entitlement: entitlement)
                    return snapshot.hasConflict ? .conflictRecorded(snapshot) : .reconciled(snapshot)
                case .conflict:
                    continue
                }
            } catch {
                let snapshot = makeSnapshot(entitlement: entitlement)
                return .offline(snapshot)
            }
        }

        if var current = record {
            current.events = current.events.map { event in
                var event = event
                if event.reconciliationState == .localPending { event.reconciliationState = .conflict }
                return event
            }
            record = current
            try? await persistLocal(current)
        }
        return .conflictRecorded(makeSnapshot(entitlement: entitlement))
    }

    public func clearLocalData() async {
        try? await local.clear(profile: profile)
        try? await watermark.clear(profile: profile)
        record = nil
    }

    private func append(
        kind: QuotaEventKind,
        idempotencyKey: String,
        project: PersistedProjectID?,
        refinement: RefinementIdentity?,
        entitlement: EntitlementSnapshot
    ) async -> QuotaAppendResult {
        guard var current = record else { return .unavailable(makeSnapshot(entitlement: entitlement)) }
        if current.events.contains(where: { $0.idempotencyKey == idempotencyKey }) {
            return .duplicate(makeSnapshot(entitlement: entitlement))
        }
        guard mayAppend(kind: kind, project: project, entitlement: entitlement, record: current) else {
            return .limitReached(makeSnapshot(entitlement: entitlement))
        }

        let trusted = trustedTime(for: current)
        current.currentCycle = SRQuotaCycle(id: trusted.cycle, trustedMarker: trusted.marker)
        let event = SRQuotaEvent(
            id: QuotaEventID(derived: idempotencyKey),
            idempotencyKey: idempotencyKey,
            cycle: trusted.cycle,
            kind: kind,
            trustMarker: trusted.marker,
            reconciliationState: .localPending,
            project: project,
            refinement: refinement
        )
        current.events.append(event)
        current.localRevision += 1

        do {
            // Persist the event first. If keychain update is interrupted, the
            // pending event remains recoverable and cannot be silently lost.
            try await persistLocal(current)
            record = current
            try await watermark.store(trusted, profile: profile)
            return .recorded(makeSnapshot(entitlement: entitlement))
        } catch {
            record = current
            return .pendingRecovery(makeSnapshot(entitlement: entitlement))
        }
    }

    private func mayAppend(
        kind: QuotaEventKind,
        project: PersistedProjectID?,
        entitlement: EntitlementSnapshot,
        record: QuotaLedgerRecord
    ) -> Bool {
        let snapshot = makeSnapshot(entitlement: entitlement, record: record)
        switch kind {
        case .standardProject: return snapshot.standardRemaining > 0
        case .precisionProject: return snapshot.precisionRemaining > 0
        case .basicRefinement:
            guard let project else { return false }
            if entitlement.grantsPro { return true }
            return refinementCount(project: project, in: record) < 3
        case .guestPassHostAcceptance: return entitlement.grantsPro
        }
    }

    private func prepareRecord() async {
        guard record == nil else {
            advanceTrustedCycleIfNeeded()
            return
        }
        let fallback = clock.currentTrustedTime()
        do {
            if var loaded = try await local.load(profile: profile) {
                if let savedWatermark = try await watermark.load(profile: profile) {
                    loaded.currentCycle = laterCycle(loaded.currentCycle, SRQuotaCycle(id: savedWatermark.cycle, trustedMarker: savedWatermark.marker))
                }
                record = loaded
            } else {
                record = QuotaLedgerRecord(profile: profile, currentCycle: SRQuotaCycle(id: fallback.cycle, trustedMarker: fallback.marker))
                try await persistLocal(record!)
                try await watermark.store(fallback, profile: profile)
            }
        } catch {
            // Preserve local functionality in memory, fail closed on any later
            // append that cannot be made durable.
            record = QuotaLedgerRecord(profile: profile, currentCycle: SRQuotaCycle(id: fallback.cycle, trustedMarker: fallback.marker))
        }
        advanceTrustedCycleIfNeeded()
    }

    private func advanceTrustedCycleIfNeeded() {
        guard var current = record else { return }
        let trusted = trustedTime(for: current)
        let candidate = SRQuotaCycle(id: trusted.cycle, trustedMarker: trusted.marker)
        if laterCycle(current.currentCycle, candidate) != current.currentCycle {
            current.currentCycle = candidate
            current.localRevision += 1
            record = current
        }
    }

    private func trustedTime(for current: QuotaLedgerRecord) -> QuotaTrustedTime {
        let proposed = clock.currentTrustedTime()
        if proposed.marker < current.currentCycle.trustedMarker { return .init(marker: current.currentCycle.trustedMarker, cycle: current.currentCycle.id, source: proposed.source) }
        if proposed.cycle.value < current.currentCycle.id.value { return .init(marker: max(proposed.marker, current.currentCycle.trustedMarker), cycle: current.currentCycle.id, source: proposed.source) }
        return proposed
    }

    private func makeSnapshot(entitlement: EntitlementSnapshot, record explicitRecord: QuotaLedgerRecord? = nil) -> UsageQuotaSnapshot {
        let current = explicitRecord ?? record ?? QuotaLedgerRecord(profile: profile, currentCycle: SRQuotaCycle(id: .bootstrap, trustedMarker: 0))
        let isPro = entitlement.grantsPro
        let activeCycle = current.currentCycle.id
        let standardUsed = current.events.filter { $0.cycle == activeCycle && $0.kind == .standardProject }.count
        let proPrecisionUsed = current.events.filter { $0.cycle == activeCycle && $0.kind == .precisionProject }.count
        let freePrecisionUsed = current.events.contains { $0.kind == .precisionProject }
        let standardLimit = isPro ? 60 : 4
        let precisionLimit = isPro ? 30 : (freePrecisionUsed ? 0 : 1)
        let precisionUsed = isPro ? proPrecisionUsed : 0
        let hasConflict = standardUsed > standardLimit || precisionUsed > precisionLimit || current.events.contains(where: { $0.reconciliationState == .conflict })
        let pending = current.events.filter { $0.reconciliationState == .localPending }.count
        return .init(
            cycle: activeCycle,
            standardRemaining: max(0, standardLimit - standardUsed),
            precisionRemaining: max(0, precisionLimit - precisionUsed),
            hasConflict: hasConflict,
            pendingEventCount: pending
        )
    }

    private func refinementCount(project: PersistedProjectID, in record: QuotaLedgerRecord) -> Int {
        record.events.filter { $0.kind == .basicRefinement && $0.project == project }.count
    }

    private func merged(local: QuotaLedgerRecord, remote: PrivateQuotaLedger) -> QuotaLedgerRecord {
        var byKey = Dictionary(uniqueKeysWithValues: local.events.map { ($0.idempotencyKey, $0) })
        for event in remote.events {
            if var existing = byKey[event.idempotencyKey] {
                existing.reconciliationState = existing.reconciliationState == .conflict || event.reconciliationState == .conflict ? .conflict : .reconciled
                byKey[event.idempotencyKey] = existing
            } else {
                byKey[event.idempotencyKey] = event
            }
        }
        var merged = local
        merged.currentCycle = laterCycle(local.currentCycle, remote.cycle)
        merged.events = byKey.values.sorted { $0.idempotencyKey < $1.idempotencyKey }
        merged.localRevision = max(local.localRevision, remote.revision)
        return merged
    }

    private func laterCycle(_ lhs: SRQuotaCycle, _ rhs: SRQuotaCycle) -> SRQuotaCycle {
        if rhs.id.value > lhs.id.value { return rhs }
        if rhs.id.value == lhs.id.value, rhs.trustedMarker > lhs.trustedMarker { return rhs }
        return lhs
    }

    private func persistLocal(_ candidate: QuotaLedgerRecord) async throws {
        try await local.save(candidate)
    }
}

// MARK: - Deprecated quota adapter

@available(*, deprecated, message: "Use UsageQuotaRepository with injected profile-scoped stores.")
public struct ProjectQuotaSnapshot: Equatable, Sendable {
    public let monthKey: String
    public let standardRemaining: Int
    public let precisionRemaining: Int
    /// `Int.max` means unbounded Guest Pass hosting, not a numeric product cap.
    public let guestPassRemaining: Int
    public let activeRoomLimit: Int

    public init(monthKey: String, standardRemaining: Int, precisionRemaining: Int, guestPassRemaining: Int, activeRoomLimit: Int) {
        self.monthKey = monthKey
        self.standardRemaining = standardRemaining
        self.precisionRemaining = precisionRemaining
        self.guestPassRemaining = guestPassRemaining
        self.activeRoomLimit = activeRoomLimit
    }

    public init(standardRemaining: Int, precisionRemaining: Int, guestPassRemaining: Int, activeRoomLimit: Int) {
        self.init(monthKey: "", standardRemaining: standardRemaining, precisionRemaining: precisionRemaining, guestPassRemaining: guestPassRemaining, activeRoomLimit: activeRoomLimit)
    }
}

@available(*, deprecated, message: "Use UsageQuotaRepository.")
public enum QuotaConsumption: Sendable { case standardProject, precisionProject, guestPassMission }

/// This adapter intentionally has no production persistence default. It exists
/// only until feature owners inject a profile-scoped UsageQuotaRepository.
@available(*, deprecated, message: "Inject UsageQuotaRepository from composition.")
public actor ProjectQuotaLedger {
    private let ledger: UsageQuotaLedger

    public init(
        defaults: UserDefaults? = nil,
        namespace: String = UUID().uuidString,
        calendar: Calendar = .current,
        storageDirectory: URL? = nil
    ) {
        _ = defaults
        let normalizedNamespace = String(namespace.prefix(128).map { character in
            character.isLetter || character.isNumber || character == "-" || character == "_" ? character : "-"
        })
        let scope = QuotaProfileScope(normalizedNamespace) ?? QuotaProfileScope()
        let localStore: any QuotaLocalStore
        let watermarkStore: any QuotaWatermarkStore

        if let storageDirectory {
            localStore = FileQuotaLocalStore(directory: storageDirectory)
#if canImport(Security)
            watermarkStore = KeychainQuotaWatermarkStore()
#else
            watermarkStore = InMemoryQuotaWatermarkStore()
#endif
        } else {
            localStore = InMemoryQuotaLocalStore()
            watermarkStore = InMemoryQuotaWatermarkStore()
        }

        ledger = UsageQuotaLedger(
            profile: scope,
            local: localStore,
            watermark: watermarkStore,
            privateStore: UnavailablePrivateQuotaStore(),
            clock: SystemQuotaClock(calendar: calendar)
        )
    }

    public func snapshot(state: PurchaseState, date: Date = Date()) async -> ProjectQuotaSnapshot {
        _ = date
        let entitlement = legacyEntitlement(for: state)
        let snapshot = await ledger.snapshot(entitlement: entitlement)
        return .init(
            monthKey: snapshot.cycle.value,
            standardRemaining: snapshot.standardRemaining,
            precisionRemaining: snapshot.precisionRemaining,
            guestPassRemaining: state == .pro ? .max : 0,
            activeRoomLimit: state == .pro ? 10 : 1
        )
    }

    public func consumeAfterSuccessfulPersistence(_ event: QuotaConsumption, state: PurchaseState, persistenceID: UUID, date: Date = Date()) async -> Bool {
        _ = date
        guard let project = PersistedProjectID(persistenceID.uuidString) else { return false }
        let entitlement = legacyEntitlement(for: state)
        let result: QuotaAppendResult
        switch event {
        case .standardProject:
            result = await ledger.appendAfterPersistence(.persisted(project), kind: .standardProject, entitlement: entitlement)
        case .precisionProject:
            result = await ledger.appendAfterPersistence(.persisted(project), kind: .precisionProject, entitlement: entitlement)
        case .guestPassMission:
            guard state == .pro else { return false }
            result = await ledger.recordGuestPassHostAcceptance(mission: GuestPassMissionID(), pass: GuestPassID(), entitlement: entitlement)
        }
        switch result {
        case .recorded, .duplicate, .pendingRecovery: return true
        case .notPersisted, .limitReached, .unavailable: return false
        }
    }

    @available(*, deprecated, message: "Pass the persisted project identifier for idempotence.")
    public func consumeAfterSuccessfulPersistence(_ event: QuotaConsumption, state: PurchaseState) async -> Bool {
        await consumeAfterSuccessfulPersistence(event, state: state, persistenceID: UUID())
    }

    public func clearLocalData() async {
        await ledger.clearLocalData()
    }

    private func legacyEntitlement(for state: PurchaseState) -> EntitlementSnapshot {
        .init(
            state: state == .pro ? .active : .free,
            provenance: state == .pro ? .storeKitVerified : .none,
            freshness: .current
        )
    }
}
