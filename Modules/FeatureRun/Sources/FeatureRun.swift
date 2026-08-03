import SwiftUI
import AppCore
import WorkoutTracking

public enum FeatureRunBoundary { public static let isBootstrap = true }

public protocol LocationPermissionPriming: Sendable { func status() async -> Bool; func requestAfterPrimer() async -> Bool }
public struct UnavailableLocationPermissionPrimer: LocationPermissionPriming { public init() {} ; public func status() async -> Bool { false }; public func requestAfterPrimer() async -> Bool { false } }
public struct RunHomeView: View { public init() {} ; public var body: some View { NavigationStack { VStack { Text(SRStrings.text("run")).font(.largeTitle.bold()).accessibilityIdentifier("tab.run"); Text(SRStrings.text("offlineFixture")); Text(SRStrings.text("privacy")); Spacer() }.padding().navigationTitle(SRStrings.text("run")) } } }
public struct DemoRunView: View { private let onFinish: () -> Void; @State private var paused = false; @State private var offRoute = false; public init(onFinish: @escaping () -> Void) { self.onFinish = onFinish }; public var body: some View { VStack(spacing: 18) { Text(SRStrings.text("demo")).font(.caption.bold()).accessibilityIdentifier("demo.badge"); Text("\(SRStrings.text("demo")) \(SRStrings.text("run"))").font(.largeTitle.bold()); Text(offRoute ? SRStrings.text("offRoute") : paused ? SRStrings.text("paused") : SRStrings.text("active")); Button(paused ? SRStrings.text("resume") : SRStrings.text("pause")) { paused.toggle() }.accessibilityIdentifier("demo.pause"); Button(SRStrings.text("showOffRoute")) { offRoute = true }.accessibilityIdentifier("demo.offroute"); Button(SRStrings.text("finishDemo")) { onFinish() }.accessibilityIdentifier("demo.finish"); Text(SRStrings.text("nothingRecorded")) }.padding() } }
