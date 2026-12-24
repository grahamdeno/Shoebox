import Foundation
import ShoeboxCore

/// What is on Today right now. Pure logic, no UI, so it can be tested.
struct TodayRules {
    var calendar: Calendar = .current

    func isOnToday(_ s: Save, now: Date) -> Bool {
        if s.deletedAt != nil { return false }
        if let seen = s.seenOn, calendar.isDate(seen, inSameDayAs: now) { return false }
        if isPast(s, now: now) { return false }
        switch s.status {
        case .kept: return false
        case .today: return true
        case .away:
            guard let due = s.returnDate else { return false }
            return due <= now
        }
    }

    /// The day of its event has gone by.
    func isPast(_ s: Save, now: Date) -> Bool {
        guard let event = s.eventDate else { return false }
        return calendar.startOfDay(for: event) < calendar.startOfDay(for: now)
    }

    /// A dated save whose day has gone by is done: it moves to Kept (never deleted), searchable in the Box.
    /// Returns how many moved.
    @discardableResult
    func retirePast(_ all: [Save], now: Date) -> Int {
        var n = 0
        for s in all where s.deletedAt == nil && s.status != .kept && isPast(s, now: now) {
            s.status = .kept
            s.returnDate = nil
            s.updatedAt = now
            n += 1
        }
        return n
    }

    /// Builds before this one could send a dated save past its own day (Later the day before answered with the day after).
    /// Any still waiting that way come back on the next of their mornings. Returns how many moved.
    @discardableResult
    func mendMissedDays(_ all: [Save], now: Date) -> Int {
        var n = 0
        for s in all where s.deletedAt == nil && s.status == .away {
            guard let event = s.eventDate, let due = s.returnDate,
                  calendar.startOfDay(for: event) >= calendar.startOfDay(for: now),
                  calendar.startOfDay(for: due) > calendar.startOfDay(for: event) else { continue }
            // Put off today, on the day itself: that was meant.
            if let seen = s.seenOn, calendar.isDate(seen, inSameDayAs: event) { continue }
            let mornings = DatedReminders.reminders(for: event, calendar: calendar)
            guard let back = mornings.last(where: { $0 <= now }) ?? mornings.first else { continue }
            s.returnDate = back
            s.updatedAt = now
            n += 1
        }
        return n
    }

    /// Dated saves first, the nearest event soonest, then the rest coming back, then the rest, oldest first.
    func queue(_ all: [Save], now: Date) -> [Save] {
        let due = all.filter { isOnToday($0, now: now) }
        let returning = due.filter { $0.returnDate != nil }.sorted {
            ($0.eventDate ?? $0.returnDate ?? now) < ($1.eventDate ?? $1.returnDate ?? now)
        }
        let fresh = due.filter { $0.returnDate == nil }.sorted { $0.createdAt < $1.createdAt }
        return returning + fresh
    }

    /// The key for a day's pick, like "2026-10-30".
    func dayKey(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Today's pick. Everything coming back (put away until now, dated steps) always comes out.
    /// The pile fills the rest up to `perDay` (Int.max for no limit): posts passed before come first (back tomorrow means
    /// back tomorrow), then the oldest never seen. The pick is kept for the day so the count only goes down.
    func pick(_ all: [Save], now: Date, previousDay: String?, previousIds: [String], perDay: Int) -> [String] {
        let due = all.filter { isOnToday($0, now: now) }
        // Coming back always comes out: put away until now, and a dated post within 5 days of its day that was never
        // put away (one the daily limit left in the pile, or never flicked). Without the second, an event could miss its
        // own day behind older posts (UX audit time replay: day 9, Picture day sat behind a passed note).
        let returning = due.filter { $0.status == .away || datedSoon($0, now: now) }.sorted {
            ($0.eventDate ?? $0.returnDate ?? now) < ($1.eventDate ?? $1.returnDate ?? now)
        }
        // New since the morning (kept, shared or emailed today, never seen) always joins too: the limit never holds it
        // back (SPEC section 3, rule 1). Without this, with a limit, a note kept at noon could miss its own day.
        let fresh = due.filter { $0.status == .today && !datedSoon($0, now: now) && $0.seenOn == nil
            && calendar.isDate($0.createdAt, inSameDayAs: now) }.sorted { $0.createdAt < $1.createdAt }
        let freshIds = Set(fresh.map(\.id))
        let pileSaves = due.filter { $0.status == .today && !datedSoon($0, now: now) && !freshIds.contains($0.id) }
        let ranked = QueueRank.order(pileSaves.map {
            RankItem(id: $0.id.uuidString, seenOn: $0.seenOn, createdAt: $0.createdAt, eventDate: $0.eventDate, returnDate: $0.returnDate)
        })
        let byRank = Dictionary(pileSaves.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
        let pile = ranked.compactMap { byRank[$0.id] }
        if previousDay == dayKey(now) {
            var ids = previousIds
            for s in returning + fresh where !ids.contains(s.id.uuidString) { ids.append(s.id.uuidString) }
            // With no daily limit, anything kept since the morning joins the pile too.
            if perDay == Int.max {
                for s in pile where !ids.contains(s.id.uuidString) { ids.append(s.id.uuidString) }
            }
            return ids
        }
        let room = max(0, perDay - returning.count - fresh.count)
        return returning.map(\.id.uuidString) + fresh.map(\.id.uuidString) + pile.prefix(room).map(\.id.uuidString)
    }

    /// A post on the pile whose event is today or within the next 5 days: it counts as coming back.
    func datedSoon(_ s: Save, now: Date) -> Bool {
        guard s.status == .today, let event = s.eventDate else { return false }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: event)).day ?? 99
        return days >= 0 && days <= 5
    }

    /// The posts on Today right now, in pick order.
    func today(_ all: [Save], ids: [String], now: Date) -> [Save] {
        let byId = Dictionary(all.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
        return ids.compactMap { byId[$0] }.filter { isOnToday($0, now: now) }
    }

    func away(_ all: [Save], now: Date) -> [Save] {
        all.filter { $0.deletedAt == nil && $0.status == .away && !isOnToday($0, now: now) }
            .sorted { ($0.returnDate ?? .distantFuture) < ($1.returnDate ?? .distantFuture) }
    }

    /// Everything not put away, the way the stack brings it: what is on Today first, then by when it comes back.
    func library(_ all: [Save], now: Date) -> [Save] {
        let first = queue(all, now: now)
        let onToday = Set(first.map(\.id))
        let rest = all.filter { $0.deletedAt == nil && $0.status != .kept && !onToday.contains($0.id) }.sorted {
            let a = comesBack($0, now: now) ?? Date.distantFuture
            let b = comesBack($1, now: now) ?? Date.distantFuture
            return a == b ? $0.createdAt < $1.createdAt : a < b
        }
        return first + rest
    }

    /// When a post that is not on Today comes back. Nil when it is on Today now.
    func comesBack(_ s: Save, now: Date) -> Date? {
        if isOnToday(s, now: now) { return nil }
        if s.status == .away, let due = s.returnDate { return due }
        // Seen today: back tomorrow morning.
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        return calendar.date(byAdding: .hour, value: 8, to: tomorrow) ?? tomorrow
    }

    /// Under the lid on Today, and what VoiceOver reads for it: "7 in your Shoebox" (1.0.1 item E: a bare number said
    /// nothing to a new person).
    static func boxLine(_ count: Int) -> String {
        count == 0 ? "Nothing in your Shoebox" : "\(count) in your Shoebox"
    }

    func kept(_ all: [Save]) -> [Save] {
        all.filter { $0.deletedAt == nil && $0.status == .kept }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    // MARK: Coming back after time away (GD-15)

    /// Away this many days or more, Today opens with one card saying what came back and what passed.
    static let awayDays = 3

    /// Whole days from a day key ("2026-11-12") to today. Nil with no day, or one that can't be read.
    func daysAway(since day: String?, now: Date) -> Int? {
        guard let day else { return nil }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let then = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
        return calendar.dateComponents([.day], from: then, to: calendar.startOfDay(for: now)).day
    }

    /// The card, when there is one: after `awayDays` or more, if anything came back or any event passed.
    func awayReport(daysAway: Int?, cameBack: Int, passed: Int) -> AwayReport? {
        guard let daysAway, daysAway >= Self.awayDays, cameBack + passed > 0 else { return nil }
        return AwayReport(days: daysAway, cameBack: cameBack, passed: passed)
    }

    /// "Put the rest off a week": of what came back, the first `keep` stay on Today, and so does anything dated within
    /// 5 days. The rest waits a week, until 8 AM. Returns what moved, so Undo can put it back.
    func putOffAWeek(_ cameBack: [Save], keep: Int, now: Date) -> [Save] {
        let soon = SaveActions(calendar: calendar)
        var kept = 0
        var moved: [Save] = []
        let weekOn = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: now)) ?? now
        let start = calendar.date(byAdding: .hour, value: 8, to: weekOn) ?? weekOn
        for s in cameBack {
            if let event = s.eventDate, let first = soon.reminders(for: event).first, first <= start {
                continue
            }
            if kept < keep { kept += 1; continue }
            s.status = .away
            s.returnDate = start
            s.seenOn = nil
            s.updatedAt = now
            moved.append(s)
        }
        return moved
    }
}

/// What happened while you were away: how many came back and how many events passed (they moved to Put away).
struct AwayReport: Equatable {
    var days: Int
    var cameBack: Int
    var passed: Int

    var headline: String { "While you were away" }

    /// "22 came back. 3 events passed; they're in Put away."
    var line: String {
        var parts: [String] = []
        if cameBack > 0 { parts.append("\(cameBack) came back.") }
        if passed == 1 { parts.append("1 event passed; it's in Done.") }
        else if passed > 1 { parts.append("\(passed) events passed; they're in Done.") }
        return parts.joined(separator: " ")
    }
}

/// What each action does to a save.
struct SaveActions {
    var calendar: Calendar = .current

    /// The mornings a dated save comes back: 5 days before through the day itself, at 8 AM.
    func reminders(for eventDate: Date) -> [Date] {
        DatedReminders.reminders(for: eventDate, calendar: calendar)
    }

    /// Later. Seen once. A dated save waits for the next of its mornings: 5 days before, then every day through its day.
    /// An undated save backs off 1, 3, 7, then 21 days.
    func pass(_ s: Save, now: Date, log: SkipLog = .shared) {
        s.seenOn = now
        let skips = log.bump(s.id)
        if let event = s.eventDate {
            if let next = DatedReminders.next(after: now, event: event, calendar: calendar) {
                s.status = .away
                s.returnDate = next
            } else {
                // It is the day itself: nothing left to come back for. It moves to Done once the day is over.
                let day = calendar.startOfDay(for: event)
                let after = calendar.date(byAdding: .day, value: 1, to: day) ?? day
                s.status = .away
                s.returnDate = calendar.date(byAdding: .hour, value: 8, to: after) ?? after
            }
        } else {
            s.status = .away
            s.returnDate = Resurface.returnDate(afterSkip: skips, now: now, calendar: calendar)
        }
        s.updatedAt = now
    }

    /// Put away by you: kept, and noted for "Just put away" (`PutAwayLog`).
    func done(_ s: Save, now: Date, log: PutAwayLog = .shared) {
        s.status = .kept
        s.returnDate = nil
        s.updatedAt = now
        log.set(s.id, now)
    }

    func later(_ s: Save, until date: Date, now: Date) {
        s.status = .away
        s.returnDate = date
        s.seenOn = nil
        s.updatedAt = now
    }

    func letGo(_ s: Save, now: Date) {
        s.deletedAt = now
        s.updatedAt = now
    }

    /// Pulled out of the Box by hand.
    func bringBack(_ s: Save, now: Date, log: PutAwayLog = .shared) {
        log.set(s.id, nil)
        // A post whose day has gone by would go straight back to Kept; you asked for it, so it stays.
        if let event = s.eventDate, Calendar.current.startOfDay(for: event) < Calendar.current.startOfDay(for: now) {
            s.eventDate = nil
            s.eventHasTime = false
            s.otherDatesRaw = ""
        }
        s.status = .today
        s.returnDate = nil
        s.seenOn = nil
        s.deletedAt = nil
        s.updatedAt = now
    }
}

extension SaveActions {
    /// Later (flick up or the Later button): back when your why says, else the skip backoff.
    /// Dated posts keep their own mornings. After 3 skips, ask if an undated one is still wanted.
    func next(_ s: Save, planner: LaterPlanner, now: Date) -> String {
        if s.eventDate == nil, let when = planner.match(words: s.note, now: now) {
            later(s, until: when.date, now: now)
            SkipLog.shared.bump(s.id)
            return "Back " + (when.label == "Tomorrow" ? "tomorrow" : when.label)
        }
        pass(s, now: now)
        if let event = s.eventDate, calendar.isDate(event, inSameDayAs: now) { return "Moves to Done tomorrow" }
        if Resurface.stillWantThis(skipCount: SkipLog.shared.count(s.id)), s.eventDate == nil {
            return "Still want this?"
        }
        if s.status == .away, let back = s.returnDate {
            let label = LaterPlanner(calendar: calendar).label(for: back, now: now)
            return "Back " + (["Today", "Tomorrow", "This weekend"].contains(label) ? label.lowercased() : label)
        }
        return "Back tomorrow"
    }
}

/// A copy of the fields an action can change, so every action can be undone.
struct SaveSnapshot {
    let status: SaveStatus
    let returnDate: Date?
    let seenOn: Date?
    let deletedAt: Date?
    let updatedAt: Date
    /// When it was put away, if it was, so Undo puts "Just put away" back as it was.
    let putAwayAt: Date?
    let log: PutAwayLog
    let skipCount: Int
    let skips: SkipLog

    init(_ s: Save, log: PutAwayLog = .shared, skips: SkipLog = .shared) {
        status = s.status
        returnDate = s.returnDate
        seenOn = s.seenOn
        deletedAt = s.deletedAt
        updatedAt = s.updatedAt
        putAwayAt = log.at(s.id)
        self.log = log
        skipCount = skips.count(s.id)
        self.skips = skips
    }

    func restore(_ s: Save) {
        s.status = status
        s.returnDate = returnDate
        s.seenOn = seenOn
        s.deletedAt = deletedAt
        s.updatedAt = updatedAt
        log.set(s.id, putAwayAt)
        skips.set(s.id, skipCount)
    }
}
