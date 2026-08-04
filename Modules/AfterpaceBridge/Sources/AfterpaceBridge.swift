import Foundation

public enum AfterpaceBridgeBoundary { public static let isBootstrap = false }
public enum ExportAvailability: Equatable, Sendable { case unavailable, ready }
public struct NormalizedExportPayload: Codable, Equatable, Sendable {
    public let distanceMeters: Double
    public let durationSeconds: Int
    public let version: Int
    public init(distanceMeters: Double, durationSeconds: Int, version: Int = 1) {
        self.distanceMeters = distanceMeters; self.durationSeconds = durationSeconds; self.version = version
    }
}
public protocol AfterpaceExporting: Sendable {
    func availability() async -> ExportAvailability
    func makeNormalizedExport(_ payload: NormalizedExportPayload) async throws -> Data
}
public enum AfterpaceError: Error, Sendable { case unavailable }
public struct UnavailableAfterpaceExporter: AfterpaceExporting {
    public init() {}
    public func availability() async -> ExportAvailability { .unavailable }
    public func makeNormalizedExport(_: NormalizedExportPayload) async throws -> Data { throw AfterpaceError.unavailable }
}
/// Versioned, normalized-only bridge. A host app can inject a connected exporter later.
public struct JSONAfterpaceExporter: AfterpaceExporting {
    public init() {}
    public func availability() async -> ExportAvailability { .ready }
    public func makeNormalizedExport(_ payload: NormalizedExportPayload) async throws -> Data { try JSONEncoder().encode(payload) }
}
