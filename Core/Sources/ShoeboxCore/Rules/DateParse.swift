import Foundation

/// A date read from the user's words, with the phrase that named it.
public struct ParsedDate: Equatable, Sendable {
    public var date: Date
    public var hasTime: Bool
    public var phrase: String
    public var label: String

    public init(date: Date, hasTime: Bool, phrase: String, label: String) {
        self.date = date
        self.hasTime = hasTime
        self.phrase = phrase
        self.label = label
    }
}

/// Reads a date from typed words. NSDataDetector first, then plain phrases, then Later-style fallbacks.
/// One default when nothing is named: tomorrow morning.
public enum DateParse {
    public static let fallbackHour = 8

    /// The date the words are about, or nil when they name none still ahead.
    public static func read(_ text: String, now: Date, calendar: Calendar = .current) -> ParsedDate? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        // Phrases and written month-days use the caller's `now` and calendar. NSDataDetector
        // resolves against the device clock, so it comes after those and is rebuilt on this calendar.
        if let found = phrases(trimmed, now: now, calendar: calendar) { return found }
        if let found = writtenMonthDay(trimmed, now: now, calendar: calendar) { return found }
        if let found = detector(trimmed, now: now, calendar: calendar) { return found }
        return nil
    }

    /// When to show a save: a parsed date, else tomorrow morning. Same fallback on Add and Later.
    public static func showDate(in text: String, now: Date, calendar: Calendar = .current) -> ParsedDate {
        if let found = read(text, now: now, calendar: calendar) { return found }
        let date = tomorrowMorning(now: now, calendar: calendar)
        return ParsedDate(date: date, hasTime: false, phrase: "", label: previewLabel(date, now: now, calendar: calendar))
    }

    public static func previewLine(_ parsed: ParsedDate, now: Date, calendar: Calendar = .current) -> String {
        "We'll show it \(previewLabel(parsed.date, now: now, calendar: calendar))"
    }

    public static func previewLabel(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEE, MMM d"
        return f.string(from: date)
    }

    public static func tomorrowMorning(now: Date, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: now)
        let day = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return calendar.date(byAdding: .hour, value: fallbackHour, to: day) ?? day
    }

    // MARK: NSDataDetector

    static func detector(_ text: String, now: Date, calendar: Calendar) -> ParsedDate? {
        let start = calendar.startOfDay(for: now)
        for hit in DateDetect.matches(in: text) {
            let placed = DateDetect.onCalendar(hit.date, calendar: calendar)
            let day = calendar.startOfDay(for: placed)
            guard day >= start else { continue }
            let hasTime = hit.hasTime
            let shown = hasTime ? placed : (calendar.date(byAdding: .hour, value: fallbackHour, to: day) ?? day)
            return ParsedDate(date: shown, hasTime: hasTime, phrase: hit.phrase,
                              label: previewLabel(shown, now: now, calendar: calendar))
        }
        return nil
    }

    /// "November 28", "Nov 28" when the detector is missing or found nothing still ahead.
    static func writtenMonthDay(_ text: String, now: Date, calendar: Calendar) -> ParsedDate? {
        let pattern = #"\b(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\.?\s+(\d{1,2})(?:st|nd|rd|th)?\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let monthWord = ns.substring(with: m.range(at: 1)).lowercased().prefix(3)
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        guard let month = months.firstIndex(of: String(monthWord)).map({ $0 + 1 }),
              let dayNum = Int(ns.substring(with: m.range(at: 2))), (1...31).contains(dayNum) else { return nil }
        var c = calendar.dateComponents([.year], from: now)
        c.month = month
        c.day = dayNum
        guard var day = calendar.date(from: c) else { return nil }
        if calendar.startOfDay(for: day) < calendar.startOfDay(for: now) {
            c.year = (c.year ?? 0) + 1
            day = calendar.date(from: c) ?? day
        }
        let shown = calendar.date(byAdding: .hour, value: fallbackHour, to: calendar.startOfDay(for: day)) ?? day
        return ParsedDate(date: shown, hasTime: false, phrase: ns.substring(with: m.range),
                          label: previewLabel(shown, now: now, calendar: calendar))
    }

    // MARK: Phrases NSDataDetector often misses

    static func phrases(_ text: String, now: Date, calendar: Calendar) -> ParsedDate? {
        let lower = text.lowercased()
        if lower.contains("next month") {
            let start = calendar.startOfDay(for: now)
            let next = calendar.date(byAdding: .month, value: 1, to: start) ?? start
            let day = calendar.date(byAdding: .hour, value: fallbackHour, to: calendar.startOfDay(for: next)) ?? next
            return ParsedDate(date: day, hasTime: false, phrase: "next month",
                              label: previewLabel(day, now: now, calendar: calendar))
        }
        if let nth = ordinalDay(in: lower) {
            if let day = nextDayOfMonth(nth, now: now, calendar: calendar) {
                let shown = calendar.date(byAdding: .hour, value: fallbackHour, to: day) ?? day
                return ParsedDate(date: shown, hasTime: false, phrase: "the \(nth)",
                                  label: previewLabel(shown, now: now, calendar: calendar))
            }
        }
        if lower.contains("tomorrow") {
            let day = tomorrowMorning(now: now, calendar: calendar)
            return ParsedDate(date: day, hasTime: false, phrase: "tomorrow",
                              label: previewLabel(day, now: now, calendar: calendar))
        }
        if lower.contains("this weekend") || (lower.contains("weekend") && !lower.contains("next")) {
            let day = nextWeekday(7, hour: 9, after: now, calendar: calendar)
            return ParsedDate(date: day, hasTime: false, phrase: "this weekend",
                              label: previewLabel(day, now: now, calendar: calendar))
        }
        if lower.contains("next week") {
            let day = nextWeekday(2, hour: fallbackHour, after: now, calendar: calendar)
            return ParsedDate(date: day, hasTime: false, phrase: "next week",
                              label: previewLabel(day, now: now, calendar: calendar))
        }
        for (name, number) in weekdays {
            if lower.contains("before \(name)") {
                // The deadline is that weekday; show it that morning so the preview matches the named day.
                let day = nextWeekday(number, hour: fallbackHour, after: now, calendar: calendar)
                return ParsedDate(date: day, hasTime: false, phrase: "before \(name)",
                                  label: previewLabel(day, now: now, calendar: calendar))
            }
            if lower.contains(name) {
                let day = nextWeekday(number, hour: fallbackHour, after: now, calendar: calendar)
                return ParsedDate(date: day, hasTime: false, phrase: name,
                                  label: previewLabel(day, now: now, calendar: calendar))
            }
        }
        return nil
    }

    private static let weekdays: [(String, Int)] = [
        ("sunday", 1), ("monday", 2), ("tuesday", 3), ("wednesday", 4),
        ("thursday", 5), ("friday", 6), ("saturday", 7),
    ]

    private static func nextWeekday(_ weekday: Int, hour: Int, after now: Date, calendar: Calendar) -> Date {
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: 0, weekday: weekday),
                          matchingPolicy: .nextTime)
            ?? tomorrowMorning(now: now, calendar: calendar)
    }

    /// "on the 14th", "the 3rd"
    private static func ordinalDay(in text: String) -> Int? {
        let pattern = #"\b(?:on\s+)?the\s+(\d{1,2})(?:st|nd|rd|th)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > 1 else { return nil }
        let n = Int(ns.substring(with: m.range(at: 1))) ?? 0
        return (1...31).contains(n) ? n : nil
    }

    private static func nextDayOfMonth(_ day: Int, now: Date, calendar: Calendar) -> Date? {
        let start = calendar.startOfDay(for: now)
        var c = calendar.dateComponents([.year, .month], from: start)
        c.day = day
        if let this = calendar.date(from: c), this >= start { return this }
        guard let nextMonth = calendar.date(byAdding: .month, value: 1, to: start) else { return nil }
        var n = calendar.dateComponents([.year, .month], from: nextMonth)
        n.day = min(day, calendar.range(of: .day, in: .month, for: nextMonth)?.count ?? day)
        return calendar.date(from: n)
    }
}
