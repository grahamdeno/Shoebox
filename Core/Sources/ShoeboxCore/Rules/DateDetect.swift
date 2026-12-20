import Foundation

/// Dates found in text. NSDataDetector on Apple; a written-date fallback elsewhere so Core tests run on Linux.
enum DateDetect {
    struct Hit {
        var date: Date
        var phrase: String
        var hasTime: Bool
    }

    static func matches(in text: String) -> [Hit] {
        #if canImport(Darwin)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return [] }
        let ns = text as NSString
        return detector.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            guard let date = m.date else { return nil }
            let parts = civilComponents(date)
            let hasTime = (parts.hour ?? 0) != 0 || (parts.minute ?? 0) != 0
            return Hit(date: date, phrase: ns.substring(with: m.range), hasTime: hasTime)
        }
        #else
        return linuxMonthDays(in: text)
        #endif
    }

    /// NSDataDetector returns midnight in the current time zone. Rebuild that civil day on the caller's calendar
    /// so a UTC runner does not shift "Nov 28" to the evening before in New York.
    static func onCalendar(_ date: Date, calendar: Calendar) -> Date {
        let parts = civilComponents(date)
        var c = DateComponents()
        c.year = parts.year
        c.month = parts.month
        c.day = parts.day
        c.hour = parts.hour
        c.minute = parts.minute
        return calendar.date(from: c) ?? date
    }

    static func civilComponents(_ date: Date) -> DateComponents {
        var source = Calendar(identifier: .gregorian)
        source.timeZone = .current
        return source.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    #if !canImport(Darwin)
    /// Linux Foundation has no NSDataDetector and no English month symbols unless a locale is set.
    private static func linuxMonthDays(in text: String) -> [Hit] {
        let pattern = #"\b(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\.?\s+(\d{1,2})(?:st|nd|rd|th)?\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let ns = text as NSString
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_US_POSIX")
        cal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        let year = cal.component(.year, from: Date())
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            let word = ns.substring(with: m.range(at: 1)).lowercased().prefix(3)
            guard let month = months.firstIndex(of: String(word)).map({ $0 + 1 }),
                  let day = Int(ns.substring(with: m.range(at: 2))), (1...31).contains(day) else { return nil }
            var c = DateComponents()
            c.year = year; c.month = month; c.day = day
            guard let date = cal.date(from: c) else { return nil }
            return Hit(date: date, phrase: ns.substring(with: m.range), hasTime: false)
        }
    }
    #endif

    static func days(in text: String, calendar: Calendar) -> [Date] {
        matches(in: text).map { calendar.startOfDay(for: onCalendar($0.date, calendar: calendar)) }
    }

    /// "Friday", "next Monday": a weekday with no month or day number.
    static func isBareWeekday(_ phrase: String) -> Bool {
        let lower = phrase.lowercased()
        let names = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        guard names.contains(where: { lower.contains($0) }) else { return false }
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        if months.contains(where: { lower.contains($0) }) { return false }
        return !lower.contains(where: \.isNumber)
    }

    static func hasYear(_ phrase: String) -> Bool {
        phrase.range(of: #"\b\d{4}\b"#, options: .regularExpression) != nil
    }
}
