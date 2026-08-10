import CloudKit
import UIKit

extension Notification.Name {
    static let shapeRoomAcceptedShare = Notification.Name("io.shaperoom.accepted-share")
}

/// CloudKit can deliver an accepted share before SwiftUI has installed RootView's notification
/// subscription on a cold launch. Keep the opaque system metadata only in memory until the
/// composed CloudData acceptor drains it; no participant or share identifier is persisted here.
@MainActor
final class AcceptedCloudShareInbox {
    static let shared = AcceptedCloudShareInbox()
    private var pending: [CKShare.Metadata] = []

    private init() {}

    func enqueue(_ metadata: CKShare.Metadata) {
        pending.append(metadata)
    }

    func drain() -> [CKShare.Metadata] {
        defer { pending.removeAll() }
        return pending
    }
}

/// Launch intentionally requests no notifications, iCloud-account access, location, HealthKit,
/// photo, StoreKit, or authentication permission. An accepted private share is only routed to
/// the already-composed Rooms flow; the app-owned CloudData transport performs acceptance.
@MainActor
final class ShapeRoomAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        _ = application
        _ = launchOptions
        return true
    }

    func application(_ application: UIApplication, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        _ = application
        AcceptedCloudShareInbox.shared.enqueue(cloudKitShareMetadata)
        NotificationCenter.default.post(name: .shapeRoomAcceptedShare, object: nil)
    }
}
