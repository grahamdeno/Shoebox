import Foundation
import Testing
@testable import ShoeboxCore

struct ResurfaceTests {
    let cal = RulesTestClock.calendar

    @Test func skipBackoffIsOneThreeSevenTwentyOne() {
        #expect(Resurface.daysAfterSkip(1) == 1)
        #expect(Resurface.daysAfterSkip(2) == 3)
        #expect(Resurface.daysAfterSkip(3) == 7)
        #expect(Resurface.daysAfterSkip(4) == 21)
        #expect(Resurface.daysAfterSkip(9) == 21)
    }

    @Test func stillWantThisAfterThreeSkips() {
        #expect(!Resurface.stillWantThis(skipCount: 2))
        #expect(Resurface.stillWantThis(skipCount: 3))
        #expect(Resurface.stillWantThis(skipCount: 4))
    }

    @Test func firstSkipReturnsTomorrowMorning() {
        let now = RulesTestClock.nov(4, 16)
        let back = Resurface.returnDate(afterSkip: 1, now: now, calendar: cal)
        #expect(back == RulesTestClock.nov(5, 8))
    }

    @Test func secondSkipReturnsInThreeDays() {
        let now = RulesTestClock.nov(4, 16)
        let back = Resurface.returnDate(afterSkip: 2, now: now, calendar: cal)
        #expect(back == RulesTestClock.nov(7, 8))
    }
}

struct DatedReminderTests {
    let cal = RulesTestClock.calendar
    let event = RulesTestClock.nov(12, 17)

    @Test func comesBackFiveDaysBeforeThenEveryDayThroughTheDay() {
        #expect(DatedReminders.reminders(for: event, calendar: cal) == (7...12).map { RulesTestClock.nov($0, 8) })
    }

    @Test func laterInsideTheWindowIsTomorrow() {
        #expect(DatedReminders.next(after: RulesTestClock.nov(4, 9), event: event, calendar: cal) == RulesTestClock.nov(7, 8))
        #expect(DatedReminders.next(after: RulesTestClock.nov(7, 9), event: event, calendar: cal) == RulesTestClock.nov(8, 8))
        // Before 8 AM too: never back later the same morning.
        #expect(DatedReminders.next(after: RulesTestClock.nov(7, 6), event: event, calendar: cal) == RulesTestClock.nov(8, 8))
    }

    /// The show stopper: Later the day before used to answer with the day after.
    @Test func laterTheDayBeforeReturnsOnTheDay() {
        #expect(DatedReminders.next(after: RulesTestClock.nov(11, 9), event: event, calendar: cal) == RulesTestClock.nov(12, 8))
        #expect(DatedReminders.next(after: RulesTestClock.nov(12, 9), event: event, calendar: cal) == nil)
    }
}

/// Wednesday, November 4, 2026.
struct ReturnWordsTests {
    let words = ReturnWords(calendar: RulesTestClock.calendar)
    let now = RulesTestClock.nov(4, 9)
    private func at(_ day: Int, _ hour: Int = 8) -> Date { RulesTestClock.nov(day, hour) }

    @Test func waitingPostsSayWhenAndWhy() {
        #expect(words.line(.init(due: at(7, 9), because: "you said weekend"), now: now) == "Back Saturday: you said weekend.")
        #expect(words.line(.init(due: at(5), passed: true), now: now) == "Back tomorrow, because you chose Later.")
        #expect(words.line(.init(due: at(20)), now: now) == "Back Nov 20, as you asked.")
        #expect(words.line(.init(event: at(17), due: at(12)), now: now) == "Back Nov 12, 5 days before.")
        #expect(words.line(.init(event: at(6), due: at(5), passed: true), now: now) == "Back tomorrow, and every day until its day.")
        #expect(words.line(.init(event: at(5), due: at(5), passed: true), now: now) == "Back tomorrow, on the day.")
    }

    /// A day chosen past the event: never "its day is today" on another day, never "every day until".
    @Test func aDayPastTheEventIsSaidPlainly() {
        #expect(words.line(.init(event: at(7), due: at(9)), now: now) == "Back Monday, as you asked.")
        #expect(words.line(.init(event: at(4), due: at(5), passed: true), now: now) == "Its day is today. It moves to Done tomorrow.")
        #expect(words.fresh(chosen: nil, said: at(7), because: "you said weekend", event: at(5), now: now)
            == "On Today now, and every day until tomorrow.")
    }

    @Test func postsOnTodaySayWhyTheyAreHere() {
        #expect(words.line(.init(event: at(4, 17)), now: now) == "Here because it's today.")
        #expect(words.line(.init(event: at(5)), now: now) == "Here every day until it's Done: it's tomorrow.")
        #expect(words.line(.init(event: at(7)), now: now) == "Here every day until it's Done: it's in 3 days.")
        #expect(words.line(.init(event: at(20)), now: now) == "Back Nov 15, 5 days before, then every day.")
        #expect(words.line(.init(ifLater: at(5)), now: now) == "Later brings it back tomorrow.")
        #expect(words.line(.init(ifLater: at(7), ifLaterBecause: "you said weekend"), now: now)
                == "Later brings it back Saturday: you said weekend.")
        #expect(words.line(.init(due: at(4), because: "you said Wednesday", ifLater: at(5)), now: now)
                == "Back today: you said Wednesday. Later brings it back tomorrow.")
        #expect(words.line(.init(due: at(4), passed: true, ifLater: at(7)), now: now)
                == "Back today, because you chose Later. Later brings it back Saturday.")
    }

    @Test func aPostWhoseDayHasGoneSaysNothing() {
        #expect(words.line(.init(event: at(3)), now: now) == nil)
    }

    @Test func plusNewSaysWhereItGoes() {
        #expect(words.fresh(chosen: at(20), said: at(7), because: "you said weekend", event: nil, now: now) == "Back Nov 20, as you asked.")
        #expect(words.fresh(chosen: nil, said: at(7, 9), because: "you said weekend", event: at(7), now: now) == "Back Saturday: you said weekend.")
        #expect(words.fresh(chosen: nil, said: nil, because: nil, event: at(20), now: now) == "On Today now, then back Nov 15, 5 days before.")
        #expect(words.fresh(chosen: nil, said: nil, because: nil, event: at(7), now: now) == "On Today now, and every day until Saturday.")
        #expect(words.fresh(chosen: nil, said: nil, because: nil, event: nil, now: now) == "On Today now. Later brings it back tomorrow.")
    }
}

struct QueueRankTests {
    @Test func unseenPostsRankBeforeSkipped() {
        let now = RulesTestClock.nov(4, 9)
        let skipped = RankItem(id: "skipped", seenOn: now.addingTimeInterval(-86_400), createdAt: now.addingTimeInterval(-200_000))
        let unseen = RankItem(id: "unseen", createdAt: now.addingTimeInterval(-10_000))
        let order = QueueRank.order([skipped, unseen]).map(\.id)
        #expect(order == ["unseen", "skipped"])
    }

    @Test func returningPostsStillLead() {
        let now = RulesTestClock.nov(4, 9)
        let returning = RankItem(id: "back", createdAt: now, returnDate: now, returning: true)
        let unseen = RankItem(id: "unseen", createdAt: now.addingTimeInterval(-10_000))
        #expect(QueueRank.order([unseen, returning]).map(\.id) == ["back", "unseen"])
    }
}

struct LibraryStateTests {
    @Test func unifiedTabsMapStoredStatus() {
        #expect(LibraryState.place(status: "kept", onToday: false) == .done)
        #expect(LibraryState.place(status: "today", onToday: true) == .today)
        #expect(LibraryState.place(status: "away", onToday: false) == .later)
        #expect(LibraryState.place(status: "today", onToday: false) == .later)
        #expect(LibraryState.place(status: "today", onToday: true, deleted: true) == nil)
    }

    @Test func tabsFilterPlaces() {
        #expect(LibraryState.matches(tab: .today, place: .today))
        #expect(!LibraryState.matches(tab: .today, place: .later))
        #expect(LibraryState.matches(tab: .later, place: .later))
        #expect(LibraryState.matches(tab: .done, place: .done))
        #expect(LibraryState.matches(tab: .allSaved, place: .done))
        #expect(LibraryTab.allSaved.title == "All saved")
        #expect(LibraryTab.done.title == "Done")
    }
}

struct NotificationCopyTests {
    @Test func namesTheFirstItem() {
        #expect(NotificationCopy.title(firstHeadline: "Picture day", count: 5) == "Picture day, plus 4 more")
        #expect(NotificationCopy.title(firstHeadline: "Picture day", count: 1) == "Picture day")
    }
}

struct DateParseTests {
    let cal = RulesTestClock.calendar
    /// Monday, November 23, 2026, matching the approved Add sheet mockup week.
    var now: Date { RulesTestClock.nov(23, 9) }

    @Test func beforeThursdayShowsThatThursday() {
        let parsed = DateParse.read("Book fair volunteer sign-up before Thursday", now: now, calendar: cal)
        #expect(parsed != nil)
        let day = cal.startOfDay(for: parsed!.date)
        #expect(cal.component(.weekday, from: day) == 5)
        #expect(cal.component(.month, from: day) == 11)
        #expect(cal.component(.day, from: day) == 26)
        #expect(DateParse.previewLine(parsed!, now: now, calendar: cal).contains("Thu"))
    }

    @Test func onTheFourteenth() {
        let parsed = DateParse.read("Pay rent on the 14th", now: now, calendar: cal)
        #expect(parsed != nil)
        let day = cal.startOfDay(for: parsed!.date)
        #expect(cal.component(.day, from: day) == 14)
        #expect(parsed!.date > now)
    }

    @Test func nextMonth() {
        let parsed = DateParse.read("Look at houses next month", now: now, calendar: cal)
        #expect(parsed != nil)
        #expect(cal.component(.month, from: parsed!.date) == 12)
    }

    @Test func writtenDateUsesDetectorOrPhrases() {
        let parsed = DateParse.read("Concert on November 28", now: now, calendar: cal)
        #expect(parsed != nil)
        let day = cal.startOfDay(for: parsed!.date)
        #expect(cal.component(.month, from: day) == 11)
        #expect(cal.component(.day, from: day) == 28)
    }

    @Test func fallbackIsTomorrowMorning() {
        let shown = DateParse.showDate(in: "Buy milk", now: now, calendar: cal)
        #expect(shown.date == DateParse.tomorrowMorning(now: now, calendar: cal))
        #expect(DateParse.previewLine(shown, now: now, calendar: cal).hasPrefix("We'll show it "))
    }
}
