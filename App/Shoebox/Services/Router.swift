import Foundation
import Observation
import SwiftData
import UIKit
import UserNotifications

/// Where a link from a widget, a notification or Shortcuts asked to go. Today reads it and clears it.
@MainActor @Observable
final class Router {
    static let shared = Router()
    var pending: ShoeboxLink?

    func open(_ url: URL) {
        guard let link = ShoeboxLink(url) else { return }
        pending = link
    }
}

/// The one store the whole app uses, so a notification button or a Shortcut changes the same posts Today shows.
@MainActor
enum SharedStore {
    static var container: ModelContainer?
}

/// Next and Put away on the daily notification (SPEC 2.9). Each acts on the post the notification names, without
/// opening the app. Tapping the notification itself opens Today.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifier.registerActions()
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let post = info["post"] as? String
        let action = response.actionIdentifier
        await MainActor.run {
            switch action {
            case Notifier.nextAction, Notifier.awayAction:
                if let post { Notifier.act(action, on: post) }
            default:
                Router.shared.pending = .today
            }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
