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
            let cal = Calendar.current
            let hasTime = cal.component(.hour, from: date) != 0 || cal.component(.minute, from: date) != 0
            return Hit(date: date, phrase: ns.substring(with: m.range), hasTime: hasTime)
        }
        #else
        return linuxMonthDays(in: text)
        #endif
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
        matches(in: text).map { calendar.startOfDay(for: $0.date) }
    }
}
