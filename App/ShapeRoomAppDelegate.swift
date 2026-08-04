import CloudData
import CloudKit
import UIKit
import UserNotifications

extension Notification.Name {
    static let shapeRoomRemoteRoomChange = Notification.Name("io.shaperoom.remote-room-change")
    static let shapeRoomDeepLink = Notification.Name("io.shaperoom.deep-link")
}

final class ShapeRoomAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        guard !ProcessInfo.processInfo.arguments.contains("-SRDisableExternalServices") else { return true }
        application.registerForRemoteNotifications()
        installCloudKitSubscription()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        // APNs owns the token. ShapeRoom intentionally does not log or persist it.
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        NotificationCenter.default.post(name: .shapeRoomRemoteRoomChange, object: nil, userInfo: ["available": false])
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        NotificationCenter.default.post(name: .shapeRoomRemoteRoomChange, object: nil)
        completionHandler(.newData)
    }

    func application(_ application: UIApplication, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        guard let configuration = try? CloudDataConfiguration(containerIdentifier: "iCloud.io.shaperoom.app") else { return }
        let client = AppleCloudKitClient(configuration: configuration)
        Task {
            if let acceptedZone = try? await client.acceptShare(cloudKitShareMetadata) {
                guard let recordName = cloudKitShareMetadata.hierarchicalRootRecordID?.recordName else {
                    NotificationCenter.default.post(name: .shapeRoomRemoteRoomChange, object: nil)
                    return
                }
                let rawID = recordName.hasPrefix("room-") ? String(recordName.dropFirst("room-".count)) : recordName
                if let roomID = UUID(uuidString: rawID) {
                    NotificationCenter.default.post(name: .shapeRoomDeepLink, object: AcceptedRoomShareContext(roomID: roomID, zone: acceptedZone))
                }
                NotificationCenter.default.post(name: .shapeRoomRemoteRoomChange, object: nil)
            }
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let deepLink = response.notification.request.content.userInfo["shaperoom.deepLink"] as? String {
            NotificationCenter.default.post(name: .shapeRoomDeepLink, object: deepLink)
        }
        completionHandler()
    }

    private func installCloudKitSubscription() {
        guard let configuration = try? CloudDataConfiguration(containerIdentifier: "iCloud.io.shaperoom.app") else { return }
        let subscriber = AppleCloudKitClient(configuration: configuration)
        Task { _ = try? await subscriber.installSharedRoomChangeSubscription() }
    }
}
