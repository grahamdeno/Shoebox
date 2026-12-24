import Foundation

/// When a post comes back after Later. Undated posts back off; dated posts come back 5 days before and
/// then every day through the day itself (SPEC 2.1 and 4, rule 5).
public enum Resurface {
    /// Days until an undated post returns after the 1st, 2nd, 3rd and later skips.
    public static let skipDays = [1, 3, 7, 21]
    /// After this many skips, Today asks "Still want this?"
    public static let stillWantAfter = 3

    /// How many days to wait after `skipCount` skips (1-based: the first Later is skip 1).
    public static func daysAfterSkip(_ skipCount: Int) -> Int {
        guard skipCount > 0 else { return skipDays[0] }
        let i = min(skipCount, skipDays.count) - 1
        return skipDays[i]
    }

    /// True once the post has been put off enough times to ask if it is still wanted.
    public static func stillWantThis(skipCount: Int) -> Bool {
        skipCount >= stillWantAfter
    }

    /// The morning an undated post comes back after a skip.
    public static func returnDate(afterSkip skipCount: Int, now: Date, calendar: Calendar = .current) -> Date {
        let days = daysAfterSkip(skipCount)
        let start = calendar.startOfDay(for: now)
        let day = calendar.date(byAdding: .day, value: days, to: start) ?? start
        return calendar.date(byAdding: .hour, value: 8, to: day) ?? day
    }
}

/// Dated posts come back 5 days before, then every morning through the event's own day. Later skips one day, never the event.
public enum DatedReminders {
    /// How many days before the event it starts coming back.
    public static let daysBefore = 5

    /// The mornings an event comes back, at 8 AM: 5 days before through the day itself, earliest first.
    public static func reminders(for eventDate: Date, calendar: Calendar = .current) -> [Date] {
        let day = calendar.startOfDay(for: eventDate)
        return (0...daysBefore).reversed().compactMap { before in
            guard let d = calendar.date(byAdding: .day, value: -before, to: day) else { return nil }
            return calendar.date(byAdding: .hour, value: 8, to: d)
        }
    }

    /// Where Later sends a dated post: the next of its mornings on a later day than today, or nil on the event's own day
    /// (there is no morning left; the post moves to Done once the day is over).
    public static func next(after now: Date, event: Date, calendar: Calendar = .current) -> Date? {
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return nil }
        return reminders(for: event, calendar: calendar).first { $0 >= tomorrow }
    }
}
