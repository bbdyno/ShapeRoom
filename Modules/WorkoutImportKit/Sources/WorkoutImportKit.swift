import Foundation
import Domain
#if canImport(HealthKit)
import HealthKit
import CoreLocation
#endif

/// Read-only imported-workout boundary. It intentionally exposes no HealthKit write/session API.
public enum WorkoutImportSource: String, Codable, CaseIterable, Sendable { case preferredWorkoutApp, healthKitReadOnly, gpxExport, manualFile }
public enum WorkoutImportIssue: Error, Equatable, Sendable { case missingRoute, permissionDenied, multipleWorkouts, duplicate, unsupportedFile, corruptFile, unavailable }
public enum HealthReadAuthorizationReadiness: Equatable, Sendable { case unavailable, needsExplicitRequest, requestIssued, deniedOrRevoked }
public protocol HealthAuthorizationProviding: Sendable {
    func authorizationReadiness() async -> HealthReadAuthorizationReadiness
    func requestReadAuthorization() async -> HealthReadAuthorizationReadiness
}
public struct UnavailableHealthAuthorizationProvider: HealthAuthorizationProviding {
    public init() {}
    public func authorizationReadiness() async -> HealthReadAuthorizationReadiness { .unavailable }
    public func requestReadAuthorization() async -> HealthReadAuthorizationReadiness { .unavailable }
}
/// `localPath` is local-only input to completion matching; never navigate or publish it.
public struct ImportedWorkoutSummary: Equatable, Sendable {
    public let id: UUID
    public let source: WorkoutImportSource
    public let distanceMeters: Double
    public let durationSeconds: Int
    public let localPath: LocalRoutePath
    public var recordedTrace: RecordedWorkoutTrace { RecordedWorkoutTrace(localPath: localPath) }
    public init(id: UUID = UUID(), source: WorkoutImportSource, distanceMeters: Double, durationSeconds: Int, localPath: LocalRoutePath) {
        self.id = id; self.source = source; self.distanceMeters = distanceMeters; self.durationSeconds = durationSeconds; self.localPath = localPath
    }
}
public protocol WorkoutImporting: Sendable { func importWorkout(forRouteID routeID: UUID, source: WorkoutImportSource) async -> Result<ImportedWorkoutSummary, WorkoutImportIssue> }
public protocol WorkoutCandidateDiscovering: Sendable { func candidateWorkouts(forRouteID routeID: UUID, source: WorkoutImportSource) async -> [ImportedWorkoutSummary] }
/// Import IDs are committed only after FeatureRun verifies the route against the planned course.
public protocol WorkoutImportCommitting: Sendable { func markImported(_ id: UUID) async }

public struct UnavailableWorkoutImporter: WorkoutImporting, HealthAuthorizationProviding {
    public init() {}
    public func importWorkout(forRouteID: UUID, source: WorkoutImportSource) async -> Result<ImportedWorkoutSummary, WorkoutImportIssue> { .failure(.unavailable) }
    public func authorizationReadiness() async -> HealthReadAuthorizationReadiness { .unavailable }
    public func requestReadAuthorization() async -> HealthReadAuthorizationReadiness { .unavailable }
}

/// Rich deterministic fixtures let the UI exercise every import recovery path without device data.
public enum DemoImportScenario: Sendable { case success, missingRoute, multipleWorkouts, duplicate, permissionDenied }
public struct DemoWorkoutImporter: WorkoutImporting, WorkoutCandidateDiscovering {
    public let scenario: DemoImportScenario
    public init(scenario: DemoImportScenario = .success) { self.scenario = scenario }
    public func importWorkout(forRouteID: UUID, source: WorkoutImportSource) async -> Result<ImportedWorkoutSummary, WorkoutImportIssue> {
        let path = try! LocalRoutePath(points: [try! GeographicPoint(latitude: 37.5665, longitude: 126.9780), try! GeographicPoint(latitude: 37.5667, longitude: 126.9783)])
        switch scenario {
        case .success:
            return .success(.init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000020")!, source: source, distanceMeters: 1_020, durationSeconds: 720, localPath: path))
        case .missingRoute: return .failure(.missingRoute)
        case .multipleWorkouts: return .failure(.multipleWorkouts)
        case .duplicate: return .failure(.duplicate)
        case .permissionDenied: return .failure(.permissionDenied)
        }
    }
    public func candidateWorkouts(forRouteID: UUID, source: WorkoutImportSource) async -> [ImportedWorkoutSummary] {
        guard case .multipleWorkouts = scenario else { return [] }
        let first = try! LocalRoutePath(points: [try! GeographicPoint(latitude: 37.5665, longitude: 126.9780), try! GeographicPoint(latitude: 37.5667, longitude: 126.9783)])
        let second = try! LocalRoutePath(points: [try! GeographicPoint(latitude: 37.5665, longitude: 126.9780), try! GeographicPoint(latitude: 37.5670, longitude: 126.9788)])
        return [
            .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000021")!, source: source, distanceMeters: 1_020, durationSeconds: 720, localPath: first),
            .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000022")!, source: source, distanceMeters: 1_280, durationSeconds: 840, localPath: second)
        ]
    }
}

#if canImport(HealthKit)
/// Queries completed workouts after explicit user intent, reads a route only to validate it, and returns no raw locations.
public final class HealthKitReadOnlyWorkoutImporter: @unchecked Sendable, WorkoutImporting, WorkoutCandidateDiscovering, WorkoutImportCommitting, HealthAuthorizationProviding {
    private let store: HKHealthStore
    private let repository = LocalImportedWorkoutRepository()
    public init(store: HKHealthStore = HKHealthStore()) { self.store = store }
    public func authorizationReadiness() async -> HealthReadAuthorizationReadiness {
        HKHealthStore.isHealthDataAvailable() ? .needsExplicitRequest : .unavailable
    }
    public func requestReadAuthorization() async -> HealthReadAuthorizationReadiness {
        guard HKHealthStore.isHealthDataAvailable() else { return .unavailable }
        do {
            try await store.requestAuthorization(toShare: [], read: [.workoutType(), HKSeriesType.workoutRoute()])
            // HealthKit read access is intentionally not inferred as granted from this call.
            return .requestIssued
        } catch {
            return .deniedOrRevoked
        }
    }
    public func importWorkout(forRouteID routeID: UUID, source: WorkoutImportSource) async -> Result<ImportedWorkoutSummary, WorkoutImportIssue> {
        guard source == .healthKitReadOnly || source == .preferredWorkoutApp else { return .failure(.unavailable) }
        guard HKHealthStore.isHealthDataAvailable() else { return .failure(.unavailable) }
        let workoutType = HKObjectType.workoutType()
        do {
            try await store.requestAuthorization(toShare: [], read: [workoutType, HKSeriesType.workoutRoute()])
            let workouts = try await latestWorkouts()
            guard !workouts.isEmpty else { return .failure(.missingRoute) }
            guard workouts.count == 1, let workout = workouts.first else { return .failure(.multipleWorkouts) }
            let stableID = workout.uuid
            guard !(await repository.contains(stableID)) else { return .failure(.duplicate) }
            guard let path = try await readRoute(for: workout) else { return .failure(.missingRoute) }
            return .success(.init(id: stableID, source: .healthKitReadOnly, distanceMeters: workout.totalDistance?.doubleValue(for: .meter()) ?? 0, durationSeconds: Int(workout.duration), localPath: path))
        } catch { return .failure(.permissionDenied) }
    }
    public func markImported(_ id: UUID) async { await repository.markImported(id) }
    public func candidateWorkouts(forRouteID: UUID, source: WorkoutImportSource) async -> [ImportedWorkoutSummary] {
        guard source == .healthKitReadOnly || source == .preferredWorkoutApp, HKHealthStore.isHealthDataAvailable() else { return [] }
        do {
            try await store.requestAuthorization(toShare: [], read: [.workoutType(), HKSeriesType.workoutRoute()])
            var values: [ImportedWorkoutSummary] = []
            for workout in try await latestWorkouts() where !(await repository.contains(workout.uuid)) {
                guard let path = try await readRoute(for: workout) else { continue }
                values.append(.init(id: workout.uuid, source: source, distanceMeters: workout.totalDistance?.doubleValue(for: .meter()) ?? 0, durationSeconds: Int(workout.duration), localPath: path))
            }
            return values
        } catch { return [] }
    }
    private func latestWorkouts() async throws -> [HKWorkout] {
        try await withCheckedThrowingContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-6 * 60 * 60), end: Date())
            let query = HKSampleQuery(sampleType: .workoutType(), predicate: predicate, limit: 2, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { _, samples, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: samples?.compactMap { $0 as? HKWorkout } ?? []) }
            }; store.execute(query)
        }
    }
    private func readRoute(for workout: HKWorkout) async throws -> LocalRoutePath? {
        let routes: [HKWorkoutRoute] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: HKSeriesType.workoutRoute(), predicate: HKQuery.predicateForObjects(from: workout), limit: 1, sortDescriptors: nil) { _, samples, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: samples?.compactMap { $0 as? HKWorkoutRoute } ?? []) }
            }; store.execute(query)
        }
        guard let route = routes.first else { return nil }
        return try await withCheckedThrowingContinuation { continuation in
            var points: [GeographicPoint] = []
            let query = HKWorkoutRouteQuery(route: route) { _, locations, done, error in
                if let error { continuation.resume(throwing: error); return }
                for location in locations ?? [] where points.count < 2_048 { if let point = try? GeographicPoint(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude) { points.append(point) } }
                if done { continuation.resume(returning: try? LocalRoutePath(points: points)) }
            }; store.execute(query)
        }
    }
}

public actor LocalImportedWorkoutRepository {
    private let defaultsKey = "shaperoom.importedWorkoutIDs.v1"
    private var values: Set<UUID>
    public init() { values = Set((UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []).compactMap(UUID.init(uuidString:))) }
    public func contains(_ id: UUID) -> Bool { values.contains(id) }
    public func markImported(_ id: UUID) { values.insert(id); UserDefaults.standard.set(values.map(\.uuidString), forKey: defaultsKey) }
}
#else
public typealias HealthKitReadOnlyWorkoutImporter = UnavailableWorkoutImporter
#endif
