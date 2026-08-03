import SwiftUI
import AppCore

public enum FeatureRoomsBoundary { public static let isBootstrap = true }

public protocol RoomExperienceProviding: Sendable { func report() async throws; func block() async throws }
public struct DemoRoomExperience: RoomExperienceProviding { public init() {} ; public func report() async throws {}; public func block() async throws {} }
public struct RoomsView: View { @State private var state = SRStrings.text("roomsEmpty"); @State private var offline = false; public init() {} ; public var body: some View { NavigationStack { VStack(alignment: .leading, spacing: 16) { Text(SRStrings.text("rooms")).font(.largeTitle.bold()).accessibilityIdentifier("tab.rooms"); Text(state); Text(SRStrings.text("roomsSafety")); Button(SRStrings.text("challenge")) { state = SRStrings.text("challengeText") }; Button(SRStrings.text("report")) { state = SRStrings.text("reported") }; Button(SRStrings.text("block")) { state = SRStrings.text("blocked") }; Button(SRStrings.text("offline")) { offline = true; state = SRStrings.text("offline") }; if offline { Button(SRStrings.text("retry")) { offline = false; state = SRStrings.text("roomsEmpty") }.accessibilityIdentifier("retry") }; Spacer() }.padding().navigationTitle(SRStrings.text("rooms")) } } }
