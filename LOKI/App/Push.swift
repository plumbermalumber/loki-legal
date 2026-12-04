import Foundation
import UIKit
import Observation
import UserNotifications
import Supabase

/// Where a tapped notification or a shared link should take the app.
@MainActor
@Observable
final class Router {
    static let shared = Router()
    var openPost: UUID?
    var openThread: UUID?
    var openInbox = false
    var showArgumentOfTheDay = false
    var showLabels = false
    var openWrite = false
    var openIdeas = false

    /// Handles loki-legal:// links: post/<id> from shares and the widget, and the places Siri
    /// opens (today, write, ideas, inbox). Returns false for anything else.
    func handle(_ url: URL) -> Bool {
        guard url.scheme == "loki-legal" else { return false }
        switch url.host {
        case "post":
            guard let id = UUID(uuidString: url.lastPathComponent) else { return false }
            openPost = id
        case "today": showArgumentOfTheDay = true
        case "write": openWrite = true
        case "ideas": openIdeas = true
        case "inbox": openInbox = true
        default: return false
        }
        return true
    }

    func handleNotification(_ info: [AnyHashable: Any]) {
        if info["kind"] as? String == "daily" {
            showArgumentOfTheDay = true
        } else if let s = info["thread_id"] as? String, let id = UUID(uuidString: s) {
            openThread = id
            openInbox = true
        } else if let s = info["post_id"] as? String, let id = UUID(uuidString: s) {
            openPost = id
        } else {
            openInbox = true
        }
    }
}

enum Push {
    /// Sends push notifications for anything the signed-in person just caused.
    /// Harmless to call extra times; it never fails loudly.
    static func flush() {
        Task.detached {
            _ = try? await supabase.functions.invoke("push")
        }
    }

    /// Asks once for permission, then registers this iPhone for push.
    @MainActor
    static func requestPermission() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
        let now = await center.notificationSettings()
        if now.authorizationStatus == .authorized || now.authorizationStatus == .provisional {
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    private struct DeviceParam: Encodable, Sendable { let p_token: String; let p_env: String }
    private struct TokenParam: Encodable, Sendable { let p_token: String }
    private static let tokenKey = "loki.pushToken"

    static func register(token: Data) {
        let hex = token.map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.set(hex, forKey: tokenKey)
        #if DEBUG
        let env = "sandbox"
        #else
        let env = "production"
        #endif
        Task {
            _ = try? await supabase.rpc("register_device", params: DeviceParam(p_token: hex, p_env: env)).execute()
        }
    }

    /// Before signing out: stop sending this person's notifications to this iPhone.
    static func unregister() async {
        guard let hex = UserDefaults.standard.string(forKey: tokenKey) else { return }
        _ = try? await supabase.rpc("unregister_device", params: TokenParam(p_token: hex)).execute()
    }

    // MARK: Argument of the day (a local reminder; nothing leaves the phone)

    private static let dailyID = "loki.argument-of-the-day"

    static func scheduleDaily(_ on: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [dailyID])
        guard on else { return }
        let content = UNMutableNotificationContent()
        content.title = "Argument of the day"
        content.body = "Today's argument is up. Sound, or not?"
        content.sound = .default
        content.userInfo = ["kind": "daily"]
        var time = DateComponents()
        time.hour = 9
        time.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        center.add(UNNotificationRequest(identifier: dailyID, content: content, trigger: trigger))
    }
}

/// Receives the push token and notification taps from iOS.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// iOS wakes LOKI when background model downloads finish; hand the downloader the
    /// completion so iOS knows when LOKI is done.
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        guard identifier == ModelDownloader.identifier else { completionHandler(); return }
        ModelDownloader.backgroundCompletion = completionHandler
        ModelDownloader.shared.restore { _ in }
    }

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        PhoneSession.shared.activate()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Push.register(token: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Push isn't available (for example in the Simulator). The in-app inbox still works.
    }

    // Show notifications even while LOKI is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        await MainActor.run { Router.shared.handleNotification(info) }
    }
}
