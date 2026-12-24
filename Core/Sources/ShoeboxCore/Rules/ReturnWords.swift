import Foundation

/// The one line on every post that says when it comes back and why. Pure words from plain facts, so the post, the opened
/// post and + New always say the same thing the rules do.
public struct ReturnWords: Sendable {
    public var calendar: Calendar

    public init(calendar: Calendar = .current) { self.calendar = calendar }

    /// What the line is built from.
    public struct Facts: Equatable, Sendable {
        /// The day the post is about, when it has one.
        public var event: Date?
        /// When it is due back, or was, if it was ever set aside. Nil for a post that never left Today.
        public var due: Date?
        /// Its own words named that day: "you said weekend".
        public var because: String?
        /// It was set aside with Later at least once.
        public var passed: Bool
        /// Where Later would send an undated post now, and the words behind it when its note names a day.
        public var ifLater: Date?
        public var ifLaterBecause: String?

        public init(event: Date? = nil, due: Date? = nil, because: String? = nil, passed: Bool = false,
                    ifLater: Date? = nil, ifLaterBecause: String? = nil) {
            self.event = event; self.due = due; self.because = because; self.passed = passed
            self.ifLater = ifLater; self.ifLaterBecause = ifLaterBecause
        }
    }

    /// "Back Saturday: you said weekend." and its relatives. Nil for a post whose day has gone by.
    public func line(_ f: Facts, now: Date) -> String? {
        if let event = f.event, days(now, event) < 0 { return nil }
        if let due = f.due, due > now { return waiting(f, due: due, now: now) }
        return onToday(f, now: now)
    }

    /// What + New says before Keep: where the post goes, by the same rules.
    public func fresh(chosen: Date?, said: Date?, because: String?, event: Date?, now: Date) -> String {
        if let chosen { return "Back \(day(chosen, now: now)), as you asked." }
        // A post is never sent past the day it is about.
        if let said, event.map({ days(now, $0) < 0 || days(said, $0) >= 0 }) ?? true { return "Back \(day(said, now: now))\(reason(because))." }
        guard let event, let first = DatedReminders.next(after: now, event: event, calendar: calendar) else {
            return event == nil ? "On Today now. Later brings it back tomorrow." : "On Today now."
        }
        if isFirst(first, of: event) { return "On Today now, then back \(day(first, now: now)), 5 days before." }
        return "On Today now, and every day until \(day(event, now: now))."
    }

    /// "today", "tomorrow", a weekday inside a week, else "Nov 12".
    public func day(_ date: Date, now: Date) -> String {
        switch days(now, date) {
        case ...0: return "today"
        case 1: return "tomorrow"
        case 2...6: return format(date, "EEEE")
        default: return format(date, "MMM d")
        }
    }

    // MARK: Pieces

    private func waiting(_ f: Facts, due: Date, now: Date) -> String {
        let back = "Back \(day(due, now: now))"
        if let because = f.because { return back + reason(because) + "." }
        if let event = f.event {
            if days(now, event) == 0 { return "Its day is today. It moves to Done tomorrow." }
            if isFirst(due, of: event) { return back + ", 5 days before." }
            if days(due, event) == 0 { return back + ", on the day." }
            if (1..<DatedReminders.daysBefore).contains(days(due, event)) { return back + ", and every day until its day." }
        }
        return back + (f.passed ? ", because you chose Later." : ", as you asked.")
    }

    private func onToday(_ f: Facts, now: Date) -> String {
        if let event = f.event {
            let left = days(now, event)
            if left == 0 { return "Here because it's today." }
            if left <= DatedReminders.daysBefore {
                return "Here every day until it's Done: it's \(left == 1 ? "tomorrow" : "in \(left) days")."
            }
            let first = DatedReminders.reminders(for: event, calendar: calendar)[0]
            return "Back \(day(first, now: now)), 5 days before, then every day."
        }
        var parts: [String] = []
        if f.due != nil {
            if let because = f.because { parts.append("Back today\(reason(because)).") }
            else { parts.append(f.passed ? "Back today, because you chose Later." : "Back today, as you asked.") }
        }
        if let later = f.ifLater {
            parts.append("Later brings it back \(day(later, now: now))\(f.due == nil ? reason(f.ifLaterBecause) : "").")
        }
        return parts.joined(separator: " ")
    }

    private func reason(_ because: String?) -> String { because.map { ": \($0)" } ?? "" }

    private func isFirst(_ date: Date, of event: Date) -> Bool { days(date, event) == DatedReminders.daysBefore }

    /// Whole days from one day to another.
    private func days(_ from: Date, _ to: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)).day ?? 0
    }

    private func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = pattern
        return f.string(from: date)
    }
}
