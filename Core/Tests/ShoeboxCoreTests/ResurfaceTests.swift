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

    @Test func datedPostsResurfaceAtMostTwice() {
        let event = RulesTestClock.nov(12, 17)
        let days = DatedReminders.reminders(for: event, calendar: cal)
        #expect(days.count == 2)
        #expect(days[0] == RulesTestClock.nov(7, 8))
        #expect(days[1] == RulesTestClock.nov(11, 8))
    }

    @Test func nextReminderSkipsPastSlots() {
        let event = RulesTestClock.nov(12, 17)
        #expect(DatedReminders.next(after: RulesTestClock.nov(4, 9), event: event, calendar: cal) == RulesTestClock.nov(7, 8))
        #expect(DatedReminders.next(after: RulesTestClock.nov(7, 9), event: event, calendar: cal) == RulesTestClock.nov(11, 8))
        #expect(DatedReminders.next(after: RulesTestClock.nov(11, 9), event: event, calendar: cal) == nil)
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
