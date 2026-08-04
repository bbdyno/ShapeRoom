import SwiftUI

@main
struct ShapeRoomApp: App {
    @UIApplicationDelegateAdaptor(ShapeRoomAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup { RootView() }
    }
}
