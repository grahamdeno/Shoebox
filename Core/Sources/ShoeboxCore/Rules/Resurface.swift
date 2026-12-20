import Foundation

/// When a post comes back after Later. Undated posts back off; dated posts resurface at most twice.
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

/// Dated posts come back at most twice: a few days before, then the day before. Never every day.
public enum DatedReminders {
    public static let offsets = [-5, -1]

    /// The two reminder mornings for an event, at 8 AM.
    public static func reminders(for eventDate: Date, calendar: Calendar = .current) -> [Date] {
        let day = calendar.startOfDay(for: eventDate)
        return offsets.compactMap { offset in
            guard let d = calendar.date(byAdding: .day, value: offset, to: day) else { return nil }
            return calendar.date(byAdding: .hour, value: 8, to: d)
        }
    }

    /// The next reminder still ahead of `now`, or nil when both have passed.
    public static func next(after now: Date, event: Date, calendar: Calendar = .current) -> Date? {
        reminders(for: event, calendar: calendar).first { $0 > now }
    }
}
