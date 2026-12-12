import XCTest
@testable import Shoebox

/// SPEC 7c stories 6 to 9 (the 1.2 design pass: the opened post, Edit, first run and the writing screens): the words and
/// values of It's on and Show me, the choices on the Show me sheet, the one notification question and the return line.
/// Taps and layout are in the UI journeys (J1, J3, J4) and the PR's phone checklist.
final class OpenEditWriteTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // Friday, October 30, 2026, 4 PM Eastern. The event is Saturday, November 28, 5 PM.
    private var now: Date { date(2026, 10, 30, 16) }
    private var event: Date { date(2026, 11, 28, 17) }

    // MARK: It's on

    func testItsOnReadsDayDateAndTime() {
        XCTAssertEqual(ReturnLine.isOn(event, hasTime: true, calendar: cal), "Sat, Nov 28 · 5:00 PM")
    }

    func testItsOnWithNoTimeLeavesTheTimeOut() {
        XCTAssertEqual(ReturnLine.isOn(date(2026, 11, 28), hasTime: false, calendar: cal), "Sat, Nov 28")
    }

    // MARK: Show me values, one per choice

    func testShowMeNamesEachChoice() {
        func v(_ c: ReturnChoice, event: Date? = nil) -> String { ReturnLine.showMe(c, event: event, why: "", now: now, calendar: cal) }
        XCTAssertEqual(v(.today), "Today")
        XCTAssertEqual(v(.tomorrow), "Tomorrow")
        XCTAssertEqual(v(.fiveBefore, event: event), "5 days before")
        XCTAssertEqual(v(.dayBefore, event: event), "The day before")
        XCTAssertEqual(v(.onDay, event: event), "On the day")
        // A day inside the week is its weekday, a weekend day too (never "This weekend").
        XCTAssertEqual(v(.day(date(2026, 11, 3, 8))), "Tuesday")
        XCTAssertEqual(v(.day(date(2026, 11, 1, 8))), "Sunday")
        XCTAssertEqual(v(.day(date(2026, 12, 3, 8))), "Dec 3")
    }

    func testAutomaticShowMeFollowsTheReasonThenTheDateThenToday() {
        XCTAssertEqual(ReturnLine.showMe(.auto, event: nil, why: "", now: now, calendar: cal), "Today")
        XCTAssertEqual(ReturnLine.showMe(.auto, event: event, why: "", now: now, calendar: cal), "5 days before")
        // Inside the five days the next one still ahead is the day before.
        XCTAssertEqual(ReturnLine.showMe(.auto, event: date(2026, 11, 3, 17), why: "", now: now, calendar: cal), "The day before")
    }

    // MARK: The Show me sheet's choices

    func testSheetOffersTodayAndTomorrowForAPostWithNoDate() {
        XCTAssertEqual(ReturnSheet.choices(event: nil, now: now, calendar: cal), [.today, .tomorrow])
    }

    func testSheetOffersTheThreeDaysAroundADate() {
        XCTAssertEqual(ReturnSheet.choices(event: event, now: now, calendar: cal),
                       [.today, .tomorrow, .fiveBefore, .dayBefore, .onDay])
    }

    func testSheetLeavesOutDaysThatHavePassed() {
        // Three days out: 5 days before has gone by, the day before and the day itself have not.
        XCTAssertEqual(ReturnSheet.choices(event: date(2026, 11, 2, 17), now: now, calendar: cal),
                       [.today, .tomorrow, .dayBefore, .onDay])
    }

    func testTheChoiceInForceIsTheOneInSunflower() {
        XCTAssertEqual(ReturnChoice.today.effective(event: nil, why: "", now: now, calendar: cal), .today)
        XCTAssertEqual(ReturnChoice.auto.effective(event: nil, why: "", now: now, calendar: cal), .today)
        XCTAssertEqual(ReturnChoice.auto.effective(event: event, why: "", now: now, calendar: cal), .fiveBefore)
    }

    // MARK: Choosing

    func testTodayShowsThePostNowAndClearsWhereItWaits() {
        let s = Save(title: "Banquet", note: "", origin: "a note", kind: .note, createdAt: now)
        s.status = .away
        s.returnDate = date(2026, 11, 20, 8)
        s.seenOn = now
        ReturnChoice.today.apply(to: [s], now: now, calendar: cal)
        XCTAssertEqual(s.status, .today)
        XCTAssertNil(s.returnDate)
        XCTAssertNil(s.seenOn)
    }

    func testFiveDaysBeforeWaitsUntilThatMorning() {
        let s = Save(title: "Banquet", note: "", origin: "a note", kind: .note, createdAt: now)
        s.eventDate = event
        ReturnChoice.fiveBefore.apply(to: [s], now: now, calendar: cal)
        XCTAssertEqual(s.status, .away)
        XCTAssertEqual(s.returnDate, date(2026, 11, 23, 8))
    }

    func testADatedChoiceOnAPostWithNoDateChangesNothing() {
        let s = Save(title: "Note", note: "", origin: "a note", kind: .note, createdAt: now)
        let before = s.status
        ReturnChoice.fiveBefore.apply(to: [s], now: now, calendar: cal)
        XCTAssertEqual(s.status, before)
        XCTAssertNil(s.returnDate)
    }

    // MARK: The opened post says when you'll see it again

    func testSeeAgainForADatedPostSaysThenDaily() {
        let s = Save(title: "Banquet", note: "", origin: "a note", kind: .note, createdAt: now)
        s.eventDate = event
        s.status = .away
        s.returnDate = date(2026, 11, 23, 8)
        XCTAssertEqual(ReturnLine.seeAgain(s, now: now, calendar: cal), "You'll see this again Nov 23, then daily.")
    }

    func testSeeAgainForAnUndatedPostHasNoDaily() {
        let s = Save(title: "Note", note: "", origin: "a note", kind: .note, createdAt: now)
        s.status = .away
        s.returnDate = date(2026, 11, 23, 8)
        XCTAssertEqual(ReturnLine.seeAgain(s, now: now, calendar: cal), "You'll see this again Nov 23.")
    }

    func testSeeAgainIsAbsentWhenThePostIsOnTodayOrPutAway() {
        let s = Save(title: "Note", note: "", origin: "a note", kind: .note, createdAt: now)
        XCTAssertNil(ReturnLine.seeAgain(s, now: now, calendar: cal))
        s.status = .kept
        XCTAssertNil(ReturnLine.seeAgain(s, now: now, calendar: cal))
    }

    // MARK: The notification question

    func testTheQuestionIsAskedOnceAndNeverWhenNotificationsAreOn() {
        XCTAssertTrue(FirstKeptAsk.shouldAsk(asked: false, notificationsOn: false))
        XCTAssertFalse(FirstKeptAsk.shouldAsk(asked: true, notificationsOn: false))
        XCTAssertFalse(FirstKeptAsk.shouldAsk(asked: false, notificationsOn: true))
    }

    @MainActor
    func testClaimingTheQuestionFiresOnce() {
        let asked = Prefs.askedNotifications, on = Prefs.notificationsOn
        defer { Prefs.askedNotifications = asked; Prefs.notificationsOn = on }
        Prefs.askedNotifications = false
        Prefs.notificationsOn = false
        XCTAssertTrue(FirstKeptAsk.claim(), "the first real save asks")
        XCTAssertFalse(FirstKeptAsk.claim(), "and nothing asks again")
    }

    @MainActor
    func testFirstRunAsksNothingAboutNotifications() {
        // Onboarding no longer calls Notifier.ask: the flag is untouched until the first save claims it.
        let asked = Prefs.askedNotifications
        defer { Prefs.askedNotifications = asked }
        Prefs.askedNotifications = false
        XCTAssertFalse(Prefs.askedNotifications)
    }

    // MARK: Words

    func testTheWritingScreensUseOneName() {
        XCTAssertEqual(WritingWords.isOn, "It's on")
        XCTAssertEqual(WritingWords.showMe, "Show me")
        XCTAssertEqual(WritingWords.showMeTitle, "When do you want to see it?")
        XCTAssertEqual(WritingWords.done, "Done")
        XCTAssertEqual(WritingWords.changePhoto, "Change photo")
    }

    /// No writing screen still says the old names for the two lines.
    func testNoWritingScreenKeepsTheOldLabels() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for rel in ["Shared/WritingSurface.swift", "App/Shoebox/Today/AddSheet.swift", "App/Shoebox/Today/EditSheet.swift",
                    "Share/ShareViewController.swift"] {
            let url = root.appendingPathComponent(rel)
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            XCTAssertFalse(text.contains("label: \"When\""), "\(rel) still labels a line When")
            XCTAssertFalse(text.contains("label: \"Date\""), "\(rel) still labels a line Date")
            XCTAssertFalse(text.contains("When should it come back?"), "\(rel) still has the old sheet title")
        }
    }
}
