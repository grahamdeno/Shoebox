import Foundation
import SwiftData
import UserNotifications

/// One notification a day, at the time you choose: "5 came out of the box".
/// Scheduled on the phone for the next 7 days; rescheduled every time the app opens or closes.
/// Next and Put away on the notification act on the post it names, without opening the app.
@MainActor
enum Notifier {
    static let category = "daily"
    static let nextAction = "next"
    static let awayAction = "away"

    /// The two buttons, registered once at launch.
    nonisolated static func registerActions() {
        let next = UNNotificationAction(identifier: nextAction, title: "Next", options: [])
        let away = UNNotificationAction(identifier: awayAction, title: "Put away", options: [])
        let daily = UNNotificationCategory(identifier: category, actions: [next, away], intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([daily])
    }

    /// A button on the notification: Next or Put away, on the post it names. Same rules as the moves on Today.
    static func act(_ action: String, on post: String, now: Date = Clock.now) {
        guard let id = UUID(uuidString: post) else { return }
        let opened = SharedStore.container ?? (try? Store.make())
        guard let container = opened else { return }
        if SharedStore.container == nil { SharedStore.container = container }
        let context = container.mainContext
        let d = FetchDescriptor<Save>(predicate: #Predicate { $0.id == id })
        guard let save = try? context.fetch(d).first, save.deletedAt == nil, save.status != .kept else { return }
        let actions = SaveActions()
        if action == awayAction {
            actions.done(save, now: now)
        } else {
            _ = actions.next(save, planner: LaterPlanner(), now: now)
        }
        try? context.save()
        WidgetFeed.update(context, now: now)
        Task { await schedule(context) }
    }

    static func ask() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        Prefs.notificationsOn = granted
        return granted
    }

    static func schedule(_ context: ModelContext) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<8).map { "daily-\($0)" })
        guard Prefs.notificationsOn else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let all = (try? context.fetch(FetchDescriptor<Save>())) ?? []
        let cal = Calendar.current
        for (offset, n) in plan(all, now: Clock.now, minute: Prefs.dailyMinute, perDay: Prefs.perDay, calendar: cal).enumerated() {
            let content = UNMutableNotificationContent()
            content.title = n.title
            content.body = n.body
            content.sound = .default
            content.categoryIdentifier = category
            if let post = n.post { content.userInfo = ["post": post] }
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: n.at)
            let req = UNNotificationRequest(identifier: "daily-\(offset)", content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            try? await center.add(req)
        }
    }

    /// One planned notification: when, and its words.
    struct Planned: Equatable {
        let at: Date
        let title: String
        let body: String
        /// The post the notification names first: Next and Put away act on it.
        var post: String? = nil
    }

    /// The next 7 days' notifications, if nothing changes before then (SPEC 2.9): one a day at the chosen time, naming
    /// the first post and how many more. A day with nothing coming out has none, and a time already gone today is skipped.
    static func plan(_ all: [Save], now: Date, minute: Int, perDay: Int, calendar cal: Calendar) -> [Planned] {
        let rules = TodayRules(calendar: cal)
        var out: [Planned] = []
        for offset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)),
                  let at = cal.date(byAdding: .minute, value: minute, to: day), at > now else { continue }
            let ids = rules.pick(all, now: at, previousDay: nil, previousIds: [], perDay: perDay)
            let posts = rules.today(all, ids: ids, now: at)
            guard let first = posts.first else { continue }
            out.append(Planned(at: at,
                               title: posts.count == 1 ? "1 came out of the box" : "\(posts.count) came out of the box",
                               body: posts.count == 1 ? first.headline : "\(first.headline), plus \(posts.count - 1) more.",
                               post: first.id.uuidString))
        }
        return out
    }

    static func timeLabel(_ minute: Int) -> String {
        let cal = Calendar.current
        let d = cal.date(byAdding: .minute, value: minute, to: cal.startOfDay(for: Clock.now)) ?? Clock.now
        return d.formatted(date: .omitted, time: .shortened)
    }
}
