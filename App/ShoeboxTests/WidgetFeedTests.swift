import XCTest
@testable import Shoebox

/// The widget shows what Today shows: what is left today, then each coming day as the notification would name it.
@MainActor
final class WidgetFeedTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private var now: Date { date(2026, 11, 16, 9) }

    private func make(_ all: [Save], pickDay: String? = nil, pickIds: [String] = [], perDay: Int = 10) -> WidgetSnapshot {
        WidgetFeed.make(all, now: now, pickDay: pickDay, pickIds: pickIds, perDay: perDay, minute: 450,
                        colors: "pistachio", calendar: cal).0
    }

    func testNothingKeptIsAClearDay() {
        let snap = make([])
        XCTAssertEqual(snap.days.count, 7)
        XCTAssertEqual(snap.days.first?.count, 0)
        XCTAssertNil(snap.days.first?.headline)
    }

    func testTodayMatchesTheDaysPick() {
        let a = Save(title: "Call the dentist", note: "Before lunch", createdAt: now - 7_200)
        let b = Save(title: "Field trip form", createdAt: now - 3_600)
        let key = TodayRules(calendar: cal).dayKey(now)
        let snap = make([a, b], pickDay: key, pickIds: [a.id.uuidString, b.id.uuidString])
        XCTAssertEqual(snap.days.first?.count, 2)
        XCTAssertEqual(snap.days.first?.headline, a.headline)
        XCTAssertEqual(snap.days.first?.why, "Before lunch")
        XCTAssertEqual(snap.days.first?.post, a.id.uuidString)
    }

    func testAPostSeenTodayIsLeftOut() {
        let a = Save(title: "Call the dentist", createdAt: now - 7_200)
        let b = Save(title: "Field trip form", createdAt: now - 3_600)
        a.seenOn = now - 60
        let key = TodayRules(calendar: cal).dayKey(now)
        let snap = make([a, b], pickDay: key, pickIds: [a.id.uuidString, b.id.uuidString])
        XCTAssertEqual(snap.days.first?.count, 1)
        XCTAssertEqual(snap.days.first?.post, b.id.uuidString)
    }

    func testAPostAwayUntilWednesdayShowsOnWednesday() {
        let s = Save(title: "Renew the car tag", status: .away, returnDate: date(2026, 11, 18, 7), createdAt: now - 86_400)
        let snap = make([s])
        let wednesday = snap.days.first { cal.isDate($0.start, inSameDayAs: date(2026, 11, 18)) }
        XCTAssertEqual(wednesday?.count, 1)
        XCTAssertEqual(wednesday?.headline, s.headline)
        XCTAssertEqual(snap.days.first?.count, 0)
    }

    func testADatedPostCarriesItsDay() {
        let s = Save(title: "Band concert", eventDate: date(2026, 11, 21, 17), createdAt: now - 3_600)
        s.eventHasTime = true
        XCTAssertEqual(WidgetFeed.when(s, calendar: cal), "Saturday, Nov 21 · 5:00 PM")
    }

    func testTheDailyLimitHoldsTheCount() {
        // Kept days ago: posts kept today always join Today, past the limit (SPEC 3, rule 1).
        let posts = (0..<14).map { Save(title: "Post \($0)", createdAt: now - 3 * 86_400 - Double(14 - $0) * 600) }
        let snap = make(posts, perDay: 10)
        XCTAssertEqual(snap.days.first?.count, 10)
    }

    func testLinksReadBack() {
        XCTAssertEqual(ShoeboxLink(URL(string: "shoebox://new")!), .new)
        XCTAssertEqual(ShoeboxLink(URL(string: "shoebox://box")!), .box)
        XCTAssertNil(ShoeboxLink(URL(string: "https://inmyshoebox.com")!))
        XCTAssertNil(ShoeboxLink(URL(string: "shoebox://elsewhere")!))
    }
}
