import XCTest
@testable import Shoebox

final class WritingTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_793_620_000)

    func testAutomaticLetsTheWordsDecide() {
        XCTAssertNil(ReturnChoice.auto.start(now: now))
        XCTAssertEqual(ReturnLine.text(.auto, event: nil, why: "", now: now), "On Today now. Later brings it back tomorrow.")
    }

    func testChoicesStartInTheMorning() throws {
        let cal = Calendar.current
        let tomorrow = try XCTUnwrap(ReturnChoice.tomorrow.start(now: now))
        XCTAssertGreaterThan(tomorrow, now)
        XCTAssertLessThan(tomorrow.timeIntervalSince(now), 2 * 86_400)
        let weekend = try XCTUnwrap(ReturnChoice.weekend.start(now: now))
        XCTAssertEqual(cal.component(.weekday, from: weekend), 7)
        let week = try XCTUnwrap(ReturnChoice.nextWeek.start(now: now))
        XCTAssertEqual(cal.component(.weekday, from: week), 2)
        let day = try XCTUnwrap(cal.date(byAdding: .day, value: 9, to: now))
        let start = try XCTUnwrap(ReturnChoice.day(day).start(now: now))
        XCTAssertEqual(cal.component(.hour, from: start), 8)
        XCTAssertEqual(cal.startOfDay(for: start), cal.startOfDay(for: day))
    }

    func testAChosenDayWaitsAndClearsAnEarlierEventDate() throws {
        let cal = Calendar.current
        let s = Save(title: "Banquet", note: "", origin: "a note", kind: .note, createdAt: now)
        s.eventDate = cal.date(byAdding: .day, value: 3, to: now)
        s.status = .today
        let day = try XCTUnwrap(cal.date(byAdding: .day, value: 10, to: now))
        ReturnChoice.day(day).apply(to: [s], now: now)
        XCTAssertEqual(s.status, .away)
        XCTAssertNotNil(s.returnDate)
        XCTAssertNil(s.eventDate)
    }

    func testAutomaticLeavesASaveAlone() {
        let s = Save(title: "Note", note: "", origin: "a note", kind: .note, createdAt: now)
        s.status = .today
        ReturnChoice.auto.apply(to: [s], now: now)
        XCTAssertEqual(s.status, .today)
    }

    func testADatedSaveSaysWhenItComesBack() throws {
        let event = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 12, to: now))
        XCTAssertTrue(ReturnLine.text(.auto, event: event, why: "", now: now).hasSuffix(", 5 days before."))
        XCTAssertTrue(ReturnLine.text(.auto, event: event, why: "", now: now).hasPrefix("On Today now, then back "))
    }

    func testAReasonThatNamesATimeWins() {
        let line = ReturnLine.text(.auto, event: nil, why: "Read this weekend", now: now)
        XCTAssertTrue(line.hasPrefix("Back "), line)
        XCTAssertTrue(line.hasSuffix(": you said weekend."), line)
    }

    /// Edit, When, Next week on a post about this week: back on its day, not after it.
    func testAChosenDayNeverPassesTheDayThePostIsAbout() throws {
        let cal = Calendar.current
        let event = try XCTUnwrap(cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)))
        let late = try XCTUnwrap(cal.date(byAdding: .day, value: 9, to: now))
        let held = try XCTUnwrap(ReturnChoice.day(late).start(now: now, about: event))
        XCTAssertTrue(cal.isDate(held, inSameDayAs: event))
        XCTAssertEqual(ReturnChoice.day(late).start(now: now, about: nil), ReturnChoice.day(late).start(now: now))
        let far = try XCTUnwrap(cal.date(byAdding: .day, value: 20, to: now))
        XCTAssertEqual(ReturnChoice.day(late).start(now: now, about: far), ReturnChoice.day(late).start(now: now))
    }

    func testANoteNeverSendsAPostPastItsOwnDay() throws {
        let cal = Calendar.current
        let tomorrow = try XCTUnwrap(cal.date(byAdding: .day, value: 1, to: now))
        let words = "Picture day " + tomorrow.formatted(.dateTime.month(.wide).day())
        let s = Save(title: words, createdAt: now)
        // Monday, November 2: the weekend is after a Tuesday event, and before one on the 20th.
        Capture.place(s, note: "weekend", now: now)
        XCTAssertNotNil(s.eventDate)
        XCTAssertEqual(s.status, .today)
        let later = Save(title: "Picture day November 20", createdAt: now)
        Capture.place(later, note: "weekend", now: now)
        XCTAssertNotNil(later.eventDate)
        XCTAssertEqual(later.status, .away)
    }

    /// + New and the share sheet promise what Keep does: a written date in the note is a deadline, "weekend" is not.
    func testOnlyAWrittenDateInTheNoteMakesAnEvent() throws {
        for (note, dated) in [("by November 20", true), ("weekend", false), ("Read this Monday", false)] {
            let s = Save(title: "Passport form", note: note, createdAt: now)
            Capture.place(s, note: note, now: now)
            XCTAssertEqual(s.eventDate != nil, dated, note)
            XCTAssertEqual(DateReader.writtenDate(inNote: note, created: now)?.event, s.eventDate, note)
        }
    }

    /// Keep does what + New showed: the words' day counts before the post is placed, and beats the note's.
    func testTheDayInTheWordsCountsBeforeThePostIsPlaced() throws {
        let cal = Calendar.current
        let tomorrow = cal.startOfDay(for: try XCTUnwrap(cal.date(byAdding: .day, value: 1, to: now)))
        let s = Save(title: "Call plumber tomorrow", note: "weekend", createdAt: now)
        Capture.place(s, note: "weekend", now: now)
        Capture.place(s, about: tomorrow, hasTime: false, fromWords: true, note: "weekend", now: now)
        XCTAssertEqual(s.status, .today)
        XCTAssertEqual(s.eventDate, tomorrow)

        let note = "pay by November 20"
        let both = Save(title: "Call plumber tomorrow", note: note, createdAt: now)
        Capture.place(both, note: note, now: now)
        let read = try XCTUnwrap(both.eventDate)
        Capture.place(both, about: tomorrow, hasTime: false, fromWords: false, note: note, now: now)
        XCTAssertEqual(both.eventDate, read)
        Capture.place(both, about: tomorrow, hasTime: false, fromWords: true, note: note, now: now)
        XCTAssertEqual(both.eventDate, tomorrow)
    }

    func testChoosingTheEventsOwnDayKeepsItsDate() throws {
        let cal = Calendar.current
        let s = Save(title: "Dentist", createdAt: now)
        s.eventDate = cal.startOfDay(for: try XCTUnwrap(cal.date(byAdding: .day, value: 1, to: now)))
        ReturnChoice.tomorrow.apply(to: [s], now: now)
        XCTAssertEqual(s.status, .away)
        XCTAssertNotNil(s.eventDate)
    }

    func testPhotoTextBecomesATitleAndDetails() throws {
        let g = try XCTUnwrap(PhotoRead.plain("HARBOR 10K\nSaturday, December 5\n7:30 AM start\nRiverfront Park"))
        XCTAssertEqual(g.words.split(separator: "\n").first, "HARBOR 10K")
        XCTAssertTrue(g.words.contains("Saturday, December 5 · 7:30 AM start · Riverfront Park"))
    }

    func testNothingReadableMeansNoSuggestion() async {
        let none = await PhotoRead.gist(from: "  \n a ")
        XCTAssertNil(none)
    }

    func testAPhotoSuggestionDropsInstructionsAndEmptyClaims() {
        let text = "Travel To Austin\nDec 7TH\nDeadline: Dec 8"
        XCTAssertFalse(PhotoRead.goodWhy("Respond using the following JSON format.", source: text))
        XCTAssertTrue(PhotoRead.goodWhy("Deadline Dec 8", source: text))
        XCTAssertEqual(PhotoRead.dropEmptyClaims("Austin on Dec 7TH. Price: not stated. Deadline: Dec 8"), "Austin on Dec 7TH. Deadline: Dec 8")
        XCTAssertEqual(PhotoRead.fixTitle("rave Travel To Austin", source: text), "Travel To Austin")
    }
}
