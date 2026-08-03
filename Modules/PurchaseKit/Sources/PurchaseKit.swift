import Foundation

public enum PurchaseKitBoundary { public static let isBootstrap = true }

public enum PurchaseState: Sendable { case free, pro, unavailable, cancelled, pending }
public enum ProAction: Sendable { case multipleCandidates, advancedRecap, afterpaceExport }
public protocol PurchaseProviding: Sendable { func state() async -> PurchaseState; func beginExplicitProAction(_ action: ProAction) async -> PurchaseState }
public struct UnavailablePurchaseProvider: PurchaseProviding { public init() {} ; public func state() async -> PurchaseState { .unavailable }; public func beginExplicitProAction(_ action: ProAction) async -> PurchaseState { .unavailable } }
