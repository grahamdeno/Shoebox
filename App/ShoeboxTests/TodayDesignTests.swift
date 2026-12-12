import XCTest
@testable import Shoebox

/// SPEC 7c stories 1 to 5 (the 1.2 design pass, Today): the panel's words, the teaching aids, the haptics, Reduce Motion
/// and Undo for VoiceOver. What can only be judged by eye is in the PR's phone checklist.
final class TodayDesignTests: XCTestCase {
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

    // MARK: Story 2: the date line is a countdown inside 5 days

    func testCountdownSaysTodayTomorrowAndDays() {
        XCTAssertEqual(DateLine.countdown(for: date(2026, 10, 30, 17), hasTime: false, now: now, calendar: cal), "Today")
        XCTAssertEqual(DateLine.countdown(for: date(2026, 10, 31, 9), hasTime: false, now: now, calendar: cal), "Tomorrow")
        XCTAssertEqual(DateLine.countdown(for: date(2026, 11, 2, 9), hasTime: false, now: now, calendar: cal), "In 3 days")
        XCTAssertEqual(DateLine.countdown(for: date(2026, 11, 4, 9), hasTime: false, now: now, calendar: cal), "In 5 days")
    }

    func testCountdownStopsAfterFiveDaysAndNeverCountsDownAPastDay() {
        XCTAssertNil(DateLine.countdown(for: date(2026, 11, 5, 9), hasTime: false, now: now, calendar: cal), "6 days is the date, not a countdown")
        XCTAssertNil(DateLine.countdown(for: date(2026, 10, 29, 9), hasTime: false, now: now, calendar: cal), "yesterday")
    }

    func testCountdownAddsTheTimeOnlyWhenThePostHasOne() {
        let at5 = date(2026, 10, 31, 17)
        let time = DateLine.time(at5, calendar: cal)
        XCTAssertTrue(time.contains("5"), time)
        XCTAssertEqual(DateLine.countdown(for: at5, hasTime: true, now: now, calendar: cal), "Tomorrow · " + time)
        XCTAssertEqual(DateLine.countdown(for: at5, hasTime: false, now: now, calendar: cal), "Tomorrow")
        let todayAt5 = date(2026, 10, 30, 17)
        XCTAssertEqual(DateLine.countdown(for: todayAt5, hasTime: true, now: now, calendar: cal), "Today · " + DateLine.time(todayAt5, calendar: cal))
        let in3 = date(2026, 11, 2, 8, 30)
        XCTAssertEqual(DateLine.countdown(for: in3, hasTime: true, now: now, calendar: cal), "In 3 days · " + DateLine.time(in3, calendar: cal))
    }

    func testThePanelsDateLineIsTheCountdownThenTheDate() {
        let near = Save(title: "Picture day", eventDate: date(2026, 11, 2, 9), createdAt: now)
        XCTAssertEqual(near.panelDateLine(now: now, calendar: cal), "In 3 days")

        let far = Save(title: "Concert", eventDate: date(2026, 11, 5, 9), createdAt: now)
        XCTAssertEqual(far.panelDateLine(now: now, calendar: cal), far.whenLine, "6 days out shows the date")
        XCTAssertNotNil(far.panelDateLine(now: now, calendar: cal))

        XCTAssertNil(Save(title: "A note", createdAt: now).panelDateLine(now: now, calendar: cal))
    }

    // MARK: Story 2: a leading date that repeats the date line is taken off the snippet

    private var thursdayNov12: Date { date(2026, 11, 12, 17) }

    func testLeadingDateIsStrippedWhenItIsThePostsOwnDate() {
        func strip(_ s: String) -> String { SnippetText.strippingLeadingDate(s, event: thursdayNov12, calendar: cal) }
        XCTAssertEqual(strip("Thu, Nov 12 · 5:00 PM: Picture day is here"), "Picture day is here")
        XCTAssertEqual(strip("Nov 12 - Picture day"), "Picture day")
        XCTAssertEqual(strip("November 12th. Bring the form"), "Bring the form")
        XCTAssertEqual(strip("11/12 Picture day"), "Picture day")
        XCTAssertEqual(strip("Thursday, November 12, 2026 at 5 PM — Concert"), "Concert")
        XCTAssertEqual(strip("nov. 12, picture day"), "Picture day")
    }

    func testALeadingDateThatIsNotThePostsDateStays() {
        func strip(_ s: String) -> String { SnippetText.strippingLeadingDate(s, event: thursdayNov12, calendar: cal) }
        XCTAssertEqual(strip("Nov 13: Concert"), "Nov 13: Concert")
        XCTAssertEqual(strip("Picture day is Nov 12"), "Picture day is Nov 12", "a date inside the words is not leading")
        XCTAssertEqual(strip("Bring a form"), "Bring a form")
        XCTAssertEqual(SnippetText.strippingLeadingDate("Nov 12: Picture day", event: nil, calendar: cal), "Nov 12: Picture day", "no date on the post")
    }

    func testASnippetThatIsOnlyTheDateBecomesEmpty() {
        XCTAssertEqual(SnippetText.strippingLeadingDate("Nov 12", event: thursdayNov12, calendar: cal), "")
    }

    func testThePanelSnippetUsesIt() {
        let s = Save(title: "Picture day", snippet: "Nov 12: Wear the green shirt", eventDate: thursdayNov12, createdAt: now)
        XCTAssertEqual(s.panelSnippet, "Wear the green shirt")
        XCTAssertEqual(Save(title: "A note", snippet: "Nov 12: a plain note", createdAt: now).panelSnippet, "Nov 12: a plain note")
    }

    // MARK: Story 2: the source line

    func testTheSourceLineDropsYouAndStartsWithACapital() {
        XCTAssertEqual(SourceLine.panel(from: "You, 2 weeks ago, from Safari"), "2 weeks ago, from Safari")
        XCTAssertEqual(SourceLine.panel(from: "You, today, from Safari"), "Today, from Safari")
        XCTAssertEqual(SourceLine.panel(from: "You, yesterday, via your Shoebox email"), "Yesterday, via your Shoebox email")
        XCTAssertEqual(SourceLine.panel(from: "You, last week, from a note"), "Last week, from a note")
        XCTAssertEqual(SourceLine.panel(from: "your Shoebox email"), "Your Shoebox email")
        XCTAssertEqual(SourceLine.panel(from: "Maple Grove newsletter"), "Maple Grove newsletter")
        XCTAssertEqual(SourceLine.panel(from: ""), "")
    }

    func testASaveGetsItsSourceLineFromItsByline() {
        let kept = Save(title: "Recipe", origin: "Safari", kind: .link, createdAt: now)
        XCTAssertFalse(kept.panelSource(now: now).hasPrefix("You"))
        XCTAssertEqual(kept.panelSource(now: now).first?.isUppercase, true)
        let mail = Save(title: "Dates", source: "your Shoebox email", createdAt: now)
        XCTAssertEqual(mail.panelSource(now: now), "Your Shoebox email")
    }

    // MARK: Story 3: when the hints show

    func testTheHintsShowForTheFirstFivePostsOnly() {
        for seen in 0..<5 { XCTAssertTrue(Teaching.showsHints(postsSeen: seen), "post \(seen + 1)") }
        XCTAssertFalse(Teaching.showsHints(postsSeen: 5))
        XCTAssertFalse(Teaching.showsHints(postsSeen: 40))
    }

    func testTheHintsStartOverAfterFourteenDaysAway() {
        XCTAssertTrue(Teaching.showsHints(postsSeen: Teaching.postsSeen(40, daysAway: 14)))
        XCTAssertTrue(Teaching.showsHints(postsSeen: Teaching.postsSeen(40, daysAway: 30)))
        XCTAssertFalse(Teaching.showsHints(postsSeen: Teaching.postsSeen(40, daysAway: 13)), "13 days is not enough")
        XCTAssertFalse(Teaching.showsHints(postsSeen: Teaching.postsSeen(40, daysAway: nil)), "first launch or no record")
        XCTAssertFalse(Teaching.showsHints(postsSeen: Teaching.postsSeen(40, daysAway: 1)))
        XCTAssertEqual(Teaching.postsSeen(3, daysAway: 2), 3, "a short break keeps the count")
    }

    func testTheLidLiftsOnTheFirstThreeLaunches() {
        XCTAssertTrue(Teaching.liftsLid(launch: 1))
        XCTAssertTrue(Teaching.liftsLid(launch: 3))
        XCTAssertFalse(Teaching.liftsLid(launch: 4))
        XCTAssertFalse(Teaching.liftsLid(launch: 0))
    }

    func testTheNudgeIsTwelvePointsAfterThreeSeconds() {
        XCTAssertEqual(Teaching.nudgeLift, 12)
        XCTAssertEqual(Teaching.idleSeconds, 3)
    }

    // MARK: Story 4: which haptic each move plays

    func testEachMovePlaysItsOwnHaptic() {
        XCTAssertEqual(MoveHaptic.forMove(.next, lastOfDay: false), .softTap)
        XCTAssertEqual(MoveHaptic.forMove(.putAway, lastOfDay: false), .fullRattle)
        XCTAssertEqual(MoveHaptic.softTapIntensity, 0.4)
    }

    func testTheLastPostOfTheDayGetsOneKnock() {
        XCTAssertEqual(MoveHaptic.forMove(.next, lastOfDay: true), .knock)
        XCTAssertEqual(MoveHaptic.forMove(.putAway, lastOfDay: true), .knock)
    }

    // MARK: Story 4: the Reduce Motion path

    func testReduceMotionCrossFadesInTwoTenthsWithNoThrowNudgeLiftOrTwitch() {
        let plan = MoveMotion.plan(reduceMotion: true)
        XCTAssertEqual(plan.fadeSeconds, 0.2)
        XCTAssertFalse(plan.throwsCard)
        XCTAssertFalse(plan.nudges)
        XCTAssertFalse(plan.liftsLid)
        XCTAssertFalse(plan.twitchesLid)
    }

    func testWithoutReduceMotionTheMovesMove() {
        let plan = MoveMotion.plan(reduceMotion: false)
        XCTAssertTrue(plan.throwsCard)
        XCTAssertTrue(plan.nudges)
        XCTAssertTrue(plan.liftsLid)
        XCTAssertTrue(plan.twitchesLid)
    }

    // MARK: Story 5: Undo for everyone

    func testUndoStaysWhileVoiceOverOrSwitchControlIsOn() {
        XCTAssertFalse(UndoPolicy.holds(voiceOver: false, switchControl: false))
        XCTAssertTrue(UndoPolicy.holds(voiceOver: true, switchControl: false))
        XCTAssertTrue(UndoPolicy.holds(voiceOver: false, switchControl: true))
        XCTAssertTrue(UndoPolicy.holds(voiceOver: true, switchControl: true))
        XCTAssertEqual(UndoPolicy.seconds, 5, "otherwise it is the usual 5 seconds")
    }

    func testEveryMoveIsAnnounced() {
        XCTAssertEqual(UndoPolicy.announcement(for: "Put away"), "Put away. Undo available.")
        XCTAssertEqual(UndoPolicy.announcement(for: "Back tomorrow"), "Back tomorrow. Undo available.")
        XCTAssertEqual(UndoPolicy.announcement(for: "Kept. Back Friday."), "Kept. Back Friday. Undo available.")
    }
}
