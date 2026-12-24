import XCTest
@testable import Shoebox

/// The design evaluation's findings (Nov 18, 2026) that are rules, not looks: coming back after time away (GD-15) and
/// the dated line on a post (GD-8).
final class AuditFindingsTests: XCTestCase {
    private let cal = Calendar.current
    /// Noon, so day sums never cross midnight.
    private var now: Date { cal.date(bySettingHour: 12, minute: 0, second: 0, of: Date())! }
    private func days(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: now)! }

    // MARK: GD-15, coming back after time away

    func testDaysAwayCountsWholeDays() {
        let rules = TodayRules()
        XCTAssertEqual(rules.daysAway(since: rules.dayKey(days(-4)), now: now), 4)
        XCTAssertEqual(rules.daysAway(since: rules.dayKey(now), now: now), 0)
        XCTAssertNil(rules.daysAway(since: nil, now: now))
        XCTAssertNil(rules.daysAway(since: "not a day", now: now))
    }

    func testTheCardShowsOnlyAfterThreeDaysAndOnlyWithNews() {
        let rules = TodayRules()
        XCTAssertNil(rules.awayReport(daysAway: 2, cameBack: 20, passed: 3))
        XCTAssertNil(rules.awayReport(daysAway: 5, cameBack: 0, passed: 0))
        XCTAssertNil(rules.awayReport(daysAway: nil, cameBack: 4, passed: 0))
        XCTAssertEqual(rules.awayReport(daysAway: 3, cameBack: 22, passed: 3), AwayReport(days: 3, cameBack: 22, passed: 3))
    }

    func testTheCardSaysWhatHappened() {
        XCTAssertEqual(AwayReport(days: 4, cameBack: 22, passed: 3).line, "22 came back. 3 events passed; they're in Done.")
        XCTAssertEqual(AwayReport(days: 4, cameBack: 0, passed: 1).line, "1 event passed; it's in Done.")
        XCTAssertEqual(AwayReport(days: 4, cameBack: 5, passed: 0).line, "5 came back.")
    }

    func testPutTheRestOffAWeekKeepsTheLimitAndAnythingDatedSoon() {
        let rules = TodayRules()
        let back = (1...6).map { i -> Save in
            let s = Save(title: "back \(i)", createdAt: days(-20))
            s.status = .away
            s.returnDate = days(-1)
            return s
        }
        let soon = Save(title: "Picture day", createdAt: days(-20))
        soon.status = .away
        soon.returnDate = days(-1)
        soon.eventDate = days(3)
        let moved = rules.putOffAWeek(back + [soon], keep: 2, now: now)
        XCTAssertEqual(moved.count, 4)
        XCTAssertFalse(moved.contains { $0 === soon })
        XCTAssertTrue(rules.isOnToday(soon, now: now))
        XCTAssertTrue(rules.isOnToday(back[0], now: now))
        XCTAssertTrue(rules.isOnToday(back[1], now: now))
        for s in moved {
            XCTAssertEqual(s.status, .away)
            XCTAssertFalse(rules.isOnToday(s, now: now))
            XCTAssertEqual(cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: s.returnDate!)).day, 7)
        }
    }

    // MARK: GD-8, the dated line

    func testTheDayLeadsWithItsWeekday() {
        let s = Save(title: "Concert", createdAt: now)
        s.eventDate = days(10)
        s.eventHasTime = false
        XCTAssertEqual(s.whenLine, days(10).formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
        s.eventHasTime = true
        XCTAssertTrue(s.whenLine?.contains(" · ") == true)
    }

    func testTheLineSaysWhenItComesBackTheWayTheRulesDo() {
        let far = Save(title: "Concert", createdAt: now)
        far.eventDate = days(10)
        XCTAssertTrue(far.returnsLine(now: now)?.hasPrefix("Back ") == true)
        XCTAssertTrue(far.returnsLine(now: now)?.contains("then") == true)

        let near = Save(title: "Picture day", createdAt: now)
        near.eventDate = days(2)
        XCTAssertEqual(near.returnsLine(now: now), "Here every day until it's Done: it's in 2 days.")

        let today = Save(title: "Field trip", createdAt: now)
        today.eventDate = cal.startOfDay(for: now)
        XCTAssertEqual(today.returnsLine(now: now), "Here because it's today.")
    }

    // The audit's first show stopper: no post without a date said when it comes back, or why.
    func testEveryPostNotDoneSaysWhenItComesBackAndWhy() {
        SkipLog.shared.clear()
        let plain = Save(title: "No date", createdAt: now)
        XCTAssertEqual(plain.returnsLine(now: now), "Later brings it back tomorrow.")
        XCTAssertEqual(plain.returnsLine(now: now, offersLater: false), "On Today now.")
        XCTAssertEqual(plain.returnsLine(now: now, offersLater: false, waitsItsTurn: true),
                       "On Today when its turn comes: the oldest come out first.")
        SaveActions().pass(plain, now: now)
        XCTAssertEqual(plain.returnsLine(now: now), "Back tomorrow, because you chose Later.")

        let said = Save(title: "Soup", note: "Make it tomorrow", createdAt: now)
        Capture.place(said, note: said.note, now: now)
        XCTAssertEqual(said.returnsLine(now: now), "Back tomorrow: you said tomorrow.")

        SaveActions().done(plain, now: now)
        XCTAssertNil(plain.returnsLine(now: now))
        SkipLog.shared.clear()
    }

    // Finding a photo's subject held every shared thread at once, and the rest of the app stopped (Dec 24, 2026).
    func testStalledPhotoWorkNeverStopsTheRestOfTheApp() async {
        let gate = DispatchSemaphore(value: 0)
        let stalled = (0..<32).map { _ in Task.detached { await VisionQueue.run { gate.wait() } } }
        let other = expectation(description: "other work still runs")
        Task.detached { try? await Task.sleep(for: .milliseconds(100)); other.fulfill() }
        await fulfillment(of: [other], timeout: 5)
        for _ in stalled { gate.signal() }
        for t in stalled { await t.value }
    }
}
