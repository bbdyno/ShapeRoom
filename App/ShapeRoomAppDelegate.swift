import CloudKit
import UIKit

extension Notification.Name {
    static let shapeRoomAcceptedShare = Notification.Name("io.shaperoom.accepted-share")
}

/// Launch intentionally requests no notifications, iCloud-account access, location, HealthKit,
/// photo, StoreKit, or authentication permission. An accepted private share is only routed to
/// the already-composed Rooms flow; it is not persisted as a raw CloudKit identifier here.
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
        _ = cloudKitShareMetadata
        NotificationCenter.default.post(name: .shapeRoomAcceptedShare, object: nil)
    }
}
