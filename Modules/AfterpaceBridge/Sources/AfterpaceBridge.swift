import Foundation

public enum AfterpaceBridgeBoundary { public static let isBootstrap = true }

public enum ExportAvailability: Sendable { case unavailable, ready }
public protocol AfterpaceExporting: Sendable { func availability() async -> ExportAvailability; func makeNormalizedExport() async throws -> Data }
public enum AfterpaceError: Error, Sendable { case unavailable }
public struct UnavailableAfterpaceExporter: AfterpaceExporting { public init() {} ; public func availability() async -> ExportAvailability { .unavailable }; public func makeNormalizedExport() async throws -> Data { throw AfterpaceError.unavailable } }
