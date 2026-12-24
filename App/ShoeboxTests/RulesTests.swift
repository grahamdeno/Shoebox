import XCTest
@testable import Shoebox

final class RulesTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // Friday, October 30, 2026, 4 PM Eastern.
    private var now: Date { date(2026, 10, 30, 16) }

    private var rules: TodayRules { TodayRules(calendar: cal) }
    private var actions: SaveActions { SaveActions(calendar: cal) }

    func testNewSaveIsOnToday() {
        let s = Save(title: "A")
        XCTAssertTrue(rules.isOnToday(s, now: now))
    }

    func testPassHidesUntilTomorrow() {
        let s = Save(title: "A")
        actions.pass(s, now: now)
        XCTAssertFalse(rules.isOnToday(s, now: now))
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 10, 30, 23, 59)))
        XCTAssertTrue(rules.isOnToday(s, now: date(2026, 10, 31, 8)))
    }

    func testPassBacksOffInsteadOfEveryDay() {
        SkipLog.shared.clear()
        let s = Save(title: "A")
        actions.pass(s, now: now)
        XCTAssertEqual(s.status, .away)
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 10, 31, 7)))
        XCTAssertTrue(rules.isOnToday(s, now: date(2026, 10, 31, 8)))
        actions.pass(s, now: date(2026, 10, 31, 9))
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 11, 2, 9)))
        XCTAssertTrue(rules.isOnToday(s, now: date(2026, 11, 3, 8)))
    }

    func testDoneLeavesToday() {
        let s = Save(title: "A")
        actions.done(s, now: now)
        XCTAssertEqual(s.status, .kept)
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 11, 5)))
        XCTAssertEqual(rules.kept([s]).count, 1)
    }

    func testLaterWaitsUntilDate() {
        let s = Save(title: "A")
        let back = date(2026, 11, 7, 9)
        actions.later(s, until: back, now: now)
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 11, 6, 12)))
        XCTAssertTrue(rules.isOnToday(s, now: date(2026, 11, 7, 9, 1)))
        XCTAssertEqual(rules.away([s], now: now).count, 1)
    }

    func testLetGoRemovesSoftly() {
        let s = Save(title: "A")
        actions.letGo(s, now: now)
        XCTAssertNotNil(s.deletedAt)
        XCTAssertFalse(rules.isOnToday(s, now: now))
        XCTAssertTrue(rules.away([s], now: now).isEmpty)
        XCTAssertTrue(rules.kept([s]).isEmpty)
    }

    func testUndoRestoresEveryChange() {
        let s = Save(title: "A")
        let snap = SaveSnapshot(s)
        actions.later(s, until: date(2026, 11, 7, 9), now: now)
        snap.restore(s)
        XCTAssertEqual(s.status, .today)
        XCTAssertNil(s.returnDate)
        XCTAssertTrue(rules.isOnToday(s, now: now))
    }

    func testBringBackPutsItOnToday() {
        let s = Save(title: "A", status: .away, returnDate: date(2026, 12, 1))
        actions.bringBack(s, now: now)
        XCTAssertTrue(rules.isOnToday(s, now: now))
    }

    func testDatedSaveReturnsFiveDaysBeforeThenEveryDayThroughItsDay() {
        SkipLog.shared.clear()
        let event = date(2026, 11, 12)
        XCTAssertEqual(actions.reminders(for: event), (7...12).map { date(2026, 11, $0, 8) })
        let s = Save(title: "Picture day", status: .away, returnDate: date(2026, 11, 7, 8), eventDate: event)
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 11, 6, 20)))
        // Later every day from 5 days before: back each next morning, the day itself included.
        for day in 7...11 {
            XCTAssertTrue(rules.isOnToday(s, now: date(2026, 11, day, 9)), "Nov \(day)")
            XCTAssertEqual(actions.next(s, planner: LaterPlanner(calendar: cal), now: date(2026, 11, day, 9)), "Back tomorrow")
            XCTAssertFalse(rules.isOnToday(s, now: date(2026, 11, day, 20)))
        }
        XCTAssertTrue(rules.isOnToday(s, now: date(2026, 11, 12, 9)))
        XCTAssertEqual(actions.next(s, planner: LaterPlanner(calendar: cal), now: date(2026, 11, 12, 9)), "Moves to Done tomorrow")
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 11, 12, 20)))
        XCTAssertEqual(rules.mendMissedDays([s], now: date(2026, 11, 12, 20)), 0)
        XCTAssertEqual(rules.retirePast([s], now: date(2026, 11, 13, 9)), 1)
        XCTAssertEqual(s.status, .kept)
    }

    /// Later the day before, in a build that answered with the day after the event.
    func testAPostSentPastItsOwnDayComesBackOnIt() {
        let s = Save(title: "Picture day", status: .away, returnDate: date(2026, 11, 13, 8), eventDate: date(2026, 11, 12))
        s.seenOn = date(2026, 11, 11, 9)
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 11, 12, 9)))
        XCTAssertEqual(rules.mendMissedDays([s], now: date(2026, 11, 12, 9)), 1)
        XCTAssertTrue(rules.isOnToday(s, now: date(2026, 11, 12, 9)))
        XCTAssertEqual(rules.mendMissedDays([s], now: date(2026, 11, 12, 9)), 0)
    }

    func testDatedSaveSeenOnArrivalWaitsForFiveDaysBefore() {
        let s = Save(title: "Band concert", eventDate: date(2026, 12, 10))
        XCTAssertTrue(rules.isOnToday(s, now: date(2026, 11, 2, 9)))
        XCTAssertEqual(actions.next(s, planner: LaterPlanner(calendar: cal), now: date(2026, 11, 2, 9)), "Back Dec 5")
        XCTAssertEqual(s.returnDate, date(2026, 12, 5, 8))
        XCTAssertFalse(rules.isOnToday(s, now: date(2026, 12, 4, 20)))
        XCTAssertTrue(rules.isOnToday(s, now: date(2026, 12, 5, 9)))
    }

    func testQueueOrdersReturningFirstThenOldest() {
        let old = Save(title: "old", createdAt: date(2026, 10, 1))
        let newer = Save(title: "newer", createdAt: date(2026, 10, 20))
        let returning = Save(title: "returning", status: .away, returnDate: date(2026, 10, 30, 8), createdAt: date(2026, 10, 25))
        let order = rules.queue([newer, returning, old], now: now).map(\.title)
        XCTAssertEqual(order, ["returning", "old", "newer"])
    }

    // The day's pick: everything returning, then the pile up to the daily number.
    func testPickCapsThePileButNotReturns() {
        let pile = (1...9).map { Save(title: "p\($0)", createdAt: date(2026, 10, $0)) }
        let back1 = Save(title: "b1", status: .away, returnDate: date(2026, 10, 30, 8))
        let back2 = Save(title: "b2", status: .away, returnDate: date(2026, 10, 30, 9))
        let all = pile + [back1, back2]
        let ids = rules.pick(all, now: now, previousDay: nil, previousIds: [], perDay: 5)
        let titles = rules.today(all, ids: ids, now: now).map(\.title)
        XCTAssertEqual(titles, ["b1", "b2", "p1", "p2", "p3"])
    }

    /// UX audit time replay: an event never flicked (left in the pile) must still come out on its day, first, even
    /// when the daily limit is full of older posts.
    func testADatedPostInThePileComesOutBeforeItsDay() {
        let pile = (1...5).map { Save(title: "p\($0)", createdAt: date(2026, 10, $0)) }
        let picture = Save(title: "Picture day", createdAt: date(2026, 10, 20))
        picture.eventDate = date(2026, 11, 2)   // Monday, 3 days out
        let far = Save(title: "Concert", createdAt: date(2026, 10, 20))
        far.eventDate = date(2026, 11, 20)      // weeks out: stays in the pile
        let all = pile + [picture, far]
        let ids = rules.pick(all, now: now, previousDay: nil, previousIds: [], perDay: 3)
        XCTAssertEqual(rules.today(all, ids: ids, now: now).map(\.title), ["Picture day", "p1", "p2"])
    }

    func testUnseenPostsComeBeforeSkipped() {
        let a = Save(title: "a", createdAt: date(2026, 10, 1))
        let b = Save(title: "b", createdAt: date(2026, 10, 2))
        let passed = Save(title: "passed", createdAt: date(2026, 10, 20))
        passed.seenOn = date(2026, 10, 29, 9)
        let ids = rules.pick([a, b, passed], now: now, previousDay: nil, previousIds: [], perDay: 2)
        XCTAssertEqual(rules.today([a, b, passed], ids: ids, now: now).map(\.title), ["a", "b"])
    }

    func testPickHoldsForTheDaySoTheCountOnlyGoesDown() {
        let a = Save(title: "a", createdAt: date(2026, 10, 1))
        let b = Save(title: "b", createdAt: date(2026, 10, 2))
        let first = rules.pick([a, b], now: now, previousDay: nil, previousIds: [], perDay: 1)
        actions.pass(a, now: now)
        let again = rules.pick([a, b], now: now, previousDay: rules.dayKey(now), previousIds: first, perDay: 1)
        XCTAssertTrue(rules.today([a, b], ids: again, now: now).isEmpty)
    }

    func testNoLimitShowsEverythingAndPicksUpNewSavesTheSameDay() {
        let pile = (1...9).map { Save(title: "p\($0)", createdAt: date(2026, 10, $0)) }
        let first = rules.pick(pile, now: now, previousDay: nil, previousIds: [], perDay: .max)
        XCTAssertEqual(first.count, 9)
        let late = Save(title: "late", createdAt: date(2026, 10, 30, 7))
        let again = rules.pick(pile + [late], now: now, previousDay: rules.dayKey(now), previousIds: first, perDay: .max)
        XCTAssertEqual(rules.today(pile + [late], ids: again, now: now).last?.title, "late")
    }

    /// SPEC section 3, rule 1: anything kept today joins Today even when the daily limit is full (default 10 since
    /// November 8; before, with All, this never showed).
    func testSomethingKeptTodayJoinsEvenWhenTheLimitIsFull() {
        let pile = (1...9).map { Save(title: "p\($0)", createdAt: date(2026, 10, $0)) }
        let morning = Save(title: "kept this morning", createdAt: date(2026, 10, 30, 9))
        let all = pile + [morning]
        let ids = rules.pick(all, now: now, previousDay: nil, previousIds: [], perDay: 3)
        XCTAssertEqual(rules.today(all, ids: ids, now: now).map(\.title), ["kept this morning", "p1", "p2"])
    }

    func testSomethingKeptLaterTheSameDayJoinsUnderALimit() {
        let pile = (1...9).map { Save(title: "p\($0)", createdAt: date(2026, 10, $0)) }
        let first = rules.pick(pile, now: date(2026, 10, 30, 8), previousDay: nil, previousIds: [], perDay: 3)
        XCTAssertEqual(first.count, 3)
        let noon = Save(title: "kept at noon", createdAt: date(2026, 10, 30, 12))
        let again = rules.pick(pile + [noon], now: now, previousDay: rules.dayKey(now), previousIds: first, perDay: 3)
        XCTAssertEqual(rules.today(pile + [noon], ids: again, now: now).last?.title, "kept at noon")
    }

    func testBylineReadsLikeAPerson() {
        let s = Save(title: "Trail", origin: "Safari", createdAt: date(2026, 10, 16))
        XCTAssertEqual(s.byline(now: date(2026, 10, 30, 12)), "You, 2 weeks ago, from Safari")
        let e = Save(title: "Picture day", origin: "via your Shoebox email", createdAt: date(2026, 10, 29))
        XCTAssertEqual(e.byline(now: date(2026, 10, 30, 12)), "You, yesterday, via your Shoebox email")
    }
}

final class LaterPlannerTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private var now: Date { date(2026, 10, 30, 16) } // Friday
    private var planner: LaterPlanner { LaterPlanner(calendar: cal) }

    func testWeekendMeansSaturdayMorning() {
        let s = Save(title: "Trail", note: "Take the kids this weekend")
        XCTAssertEqual(planner.suggestion(for: s, now: now).date, date(2026, 10, 31, 9))
    }

    func testBeforeMondayMeansSundayEvening() {
        let s = Save(title: "Article", note: "Read before Monday")
        XCTAssertEqual(planner.suggestion(for: s, now: now).date, date(2026, 11, 1, 18))
    }

    func testNamedWeekdayMeansThatMorning() {
        let s = Save(title: "Retro", note: "Ask the team Tuesday")
        XCTAssertEqual(planner.suggestion(for: s, now: now).date, date(2026, 11, 3, 8))
    }

    func testEveningStaysToday() {
        let s = Save(title: "Recipe", note: "Make at dinner")
        XCTAssertEqual(planner.suggestion(for: s, now: now).date, date(2026, 10, 30, 18))
    }

    func testNoDateFallsBackToNextWeek() {
        let s = Save(title: "Cast iron", note: "")
        let result = planner.suggestion(for: s, now: now)
        XCTAssertEqual(result.date, date(2026, 10, 31, 8))
        XCTAssertEqual(result.label, "Tomorrow")
    }

    func testDatedSaveSuggestsNextReminder() {
        let s = Save(title: "Picture day", eventDate: date(2026, 11, 12))
        XCTAssertEqual(planner.suggestion(for: s, now: now).date, date(2026, 11, 7, 8))
    }

    func testNewSaveWithoutAWhyComesBackTomorrowMorning() {
        XCTAssertEqual(planner.firstReturn(note: "", now: now), date(2026, 10, 31, 8))
    }

    func testLabels() {
        XCTAssertEqual(planner.label(for: date(2026, 10, 31, 8), now: now), "Tomorrow")
        XCTAssertEqual(planner.label(for: date(2026, 11, 1, 8), now: now), "This weekend")
        XCTAssertEqual(planner.label(for: date(2026, 11, 3, 8), now: now), "Tuesday")
        XCTAssertEqual(planner.label(for: date(2026, 11, 12, 8), now: now), "Nov 12")
    }
}
