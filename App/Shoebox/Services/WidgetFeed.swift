import Foundation
import SwiftData
import WidgetKit

/// Keeps the widgets in step with Today: what is left today, then each of the next 6 days as it would come out if
/// nothing changes (the same rules as the notification). Written whenever Today changes, the app opens or closes.
@MainActor
enum WidgetFeed {
    static func update(_ context: ModelContext, now: Date = Clock.now) {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "demo") && !UserDefaults.standard.bool(forKey: "widgetDemo") { return }
        #endif
        let all = (try? context.fetch(FetchDescriptor<Save>())) ?? []
        let (snapshot, photos) = make(all, now: now, pickDay: Prefs.pickDay, pickIds: Prefs.pickIds, perDay: Prefs.perDay,
                                      minute: Prefs.dailyMinute, colors: Prefs.colors, calendar: .current)
        guard snapshot.days != WidgetSnapshot.read()?.days || snapshot.colors != WidgetSnapshot.read()?.colors else { return }
        WidgetSnapshot.write(snapshot, photos: photos)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
    }

    static func clear() {
        WidgetSnapshot.clear()
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
    }

    /// The snapshot and the small pictures it needs. Pure, so it can be tested.
    static func make(_ all: [Save], now: Date, pickDay: String?, pickIds: [String], perDay: Int, minute: Int,
                     colors: String, calendar cal: Calendar) -> (WidgetSnapshot, [String: Data]) {
        let rules = TodayRules(calendar: cal)
        var days: [WidgetSnapshot.Day] = []
        var photos: [String: Data] = [:]

        func day(_ start: Date, _ posts: [Save]) -> WidgetSnapshot.Day {
            guard let first = posts.first else { return WidgetSnapshot.Day(start: start, count: 0) }
            let id = first.id.uuidString
            var hasPhoto = false
            if let data = first.imageData {
                if photos[id] == nil, let small = Relay.thumbnail(data, maxWidth: 600) { photos[id] = small }
                hasPhoto = photos[id] != nil
            }
            let why = first.note.trimmingCharacters(in: .whitespacesAndNewlines)
            return WidgetSnapshot.Day(start: start, count: posts.count, headline: first.headline,
                                      why: why.isEmpty ? nil : why, when: when(first, calendar: cal), post: id, hasPhoto: hasPhoto)
        }

        // Today: the day's pick as Today shows it, so the widget's count matches the app's.
        let todayStart = cal.startOfDay(for: now)
        let ids = pickDay == rules.dayKey(now) ? pickIds : rules.pick(all, now: now, previousDay: pickDay, previousIds: pickIds, perDay: perDay)
        days.append(day(todayStart, rules.today(all, ids: ids, now: now)))

        // The next 6 days, at the time the notification would come.
        for offset in 1..<7 {
            guard let start = cal.date(byAdding: .day, value: offset, to: todayStart),
                  let at = cal.date(byAdding: .minute, value: minute, to: start) else { continue }
            let next = rules.pick(all, now: at, previousDay: nil, previousIds: [], perDay: perDay)
            days.append(day(start, rules.today(all, ids: next, now: at)))
        }
        return (WidgetSnapshot(written: now, colors: colors, days: days), photos)
    }

    static func when(_ s: Save, calendar cal: Calendar) -> String? {
        guard let event = s.eventDate else { return nil }
        let f = DateFormatter()
        f.calendar = cal
        f.timeZone = cal.timeZone
        f.locale = Locale(identifier: "en_US")
        f.setLocalizedDateFormatFromTemplate("EEEEMMMd")
        var text = f.string(from: event)
        if s.eventHasTime {
            let t = DateFormatter()
            t.calendar = cal
            t.timeZone = cal.timeZone
            t.locale = Locale(identifier: "en_US")
            t.timeStyle = .short
            t.dateStyle = .none
            // Newer systems put a narrow space before AM and PM; the widget uses a plain one, like the post.
            text += " · " + t.string(from: event).replacingOccurrences(of: "\u{202F}", with: " ")
        }
        return text
    }
}
