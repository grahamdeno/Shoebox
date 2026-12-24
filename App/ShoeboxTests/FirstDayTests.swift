import XCTest
@testable import Shoebox

/// Shoebox 1.0.1, "First day" (items D and E): what you keep shows up, and the box says what it holds.
/// SPEC section 3, rules 1 and 6.
final class FirstDayTests: XCTestCase {
    private let now = Date()
    private var cal: Calendar { .current }

    private func daysAgo(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: now)! }

    /// Words with a date about 20 days ahead, the way a school notice says it: "Forms due Dec 9".
    private var datedWords: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MMM d"
        return "Forms due " + f.string(from: cal.date(byAdding: .day, value: 20, to: now)!)
    }

    func testANewSaveWithNoDateAndNoReasonIsOnTodayNow() {
        let s = Save(title: "Call the dentist about Sam's cleaning", createdAt: now)
        Capture.place(s, note: "", now: now)
        XCTAssertEqual(s.status, .today)
        XCTAssertNil(s.returnDate)
        XCTAssertTrue(TodayRules().isOnToday(s, now: now))
    }

    func testAReasonThatNamesATimeWaitsAsTheReturnLineSaid() {
        let s = Save(title: "Clean out the garage", createdAt: now)
        Capture.place(s, note: "This weekend", now: now)
        XCTAssertEqual(s.status, .away)
        XCTAssertNotNil(s.returnDate)
        XCTAssertGreaterThan(s.returnDate!, now)
        XCTAssertFalse(TodayRules().isOnToday(s, now: now))
        XCTAssertTrue(ReturnLine.kept(s, now: now).hasPrefix("Back "))
    }

    func testADatedSaveIsOnTodayNowToo() {
        let s = Save(title: datedWords, createdAt: now)
        Capture.place(s, note: "", now: now)
        XCTAssertNotNil(s.eventDate)
        XCTAssertEqual(s.status, .today)
        XCTAssertTrue(TodayRules().isOnToday(s, now: now))
    }

    /// The daily limit never holds back something kept today (rule 1), even once the day's pick is full.
    func testANewSaveJoinsAfterTheDailyLimitIsReached() {
        let rules = TodayRules()
        let pile = (1...9).map { Save(title: "old \($0)", createdAt: daysAgo(10 + $0)) }
        let first = rules.pick(pile, now: now, previousDay: nil, previousIds: [], perDay: 3)
        XCTAssertEqual(first.count, 3)
        let fresh = Save(title: "A new note", createdAt: now)
        Capture.place(fresh, note: "", now: now)
        let all = pile + [fresh]
        let again = rules.pick(all, now: now, previousDay: rules.dayKey(now), previousIds: first, perDay: 3)
        XCTAssertTrue(again.contains(fresh.id.uuidString))
        XCTAssertEqual(rules.today(all, ids: again, now: now).last?.title, "A new note")
    }

    func testTheReturnLineSaysOnTodayNowWhenNothingNamesATime() {
        XCTAssertEqual(ReturnLine.text(.auto, event: nil, why: "", now: now), "On Today now. Later brings it back tomorrow.")
        let s = Save(title: "A note", createdAt: now)
        Capture.place(s, note: "", now: now)
        XCTAssertEqual(ReturnLine.kept(s, now: now), "On Today now")
    }

    func testAChosenDayStillWaits() {
        let s = Save(title: "A note", createdAt: now)
        Capture.place(s, note: "", now: now)
        ReturnChoice.nextWeek.apply(to: [s], now: now)
        XCTAssertEqual(s.status, .away)
        XCTAssertTrue(ReturnLine.kept(s, now: now).hasPrefix("Back "))
        XCTAssertFalse(ReturnLine.kept(s, now: now).contains("back "), "days and months stay capitalized")
    }

    func testTheBoxSaysWhatItHolds() {
        XCTAssertEqual(TodayRules.boxLine(7), "7 in your Shoebox")
        XCTAssertEqual(TodayRules.boxLine(1), "1 in your Shoebox")
        XCTAssertEqual(TodayRules.boxLine(0), "Nothing in your Shoebox")
    }
}
