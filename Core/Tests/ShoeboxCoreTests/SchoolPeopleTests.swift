import Foundation
import Testing
@testable import ShoeboxCore

/// SPEC 6a (1.1): each person matched on their own, teams and levels, whole-school dates, kindergarten, labels.
struct SchoolPeopleTests {
    static let sam = SchoolPerson(name: "Sam", grade: 4, sports: [.init(name: "soccer", team: .boys)])
    static let ava = SchoolPerson(name: "Ava", grade: 11, activities: ["band"])

    static func item(_ line: String, section: String? = nil) -> EmailCalendar.Item {
        EmailCalendar.Item(line: line, section: section, title: line, day: Date(timeIntervalSince1970: 1_793_595_660), link: nil)
    }

    static func match(_ line: String, section: String? = nil, people: [SchoolPerson] = [sam, ava], wholeSchool: Bool = true) -> EmailCalendar.Match? {
        EmailCalendar.matches([item(line, section: section)], people: people, wholeSchool: wholeSchool).first?.match
    }

    // MARK: Story 2, each person on their own

    @Test func anotherChildsActivityDoesNotPullInThisChildsGrade() {
        #expect(Self.match("4th grade band concert, 6 PM") == nil)
    }

    @Test func aLineUnderTheirGradeHeadingNamingTheirSportIsTheirs() {
        #expect(Self.match("Soccer practice moved to Thursday", section: "4TH GRADE") == .people([Self.sam.id]))
    }

    @Test func aGradeDateWithNoActivityIsForThatGrade() {
        #expect(Self.match("4th grade field trip to the zoo") == .people([Self.sam.id]))
        #expect(Self.match("Field trip forms due", section: "11TH GRADE") == .people([Self.ava.id]))
    }

    @Test func aLineMatchingTwoPeopleIsOneMatchWithBoth() {
        let lee = SchoolPerson(name: "Lee", grade: 4, activities: ["band"])
        let both = Self.match("Band concert for all students", people: [Self.ava, lee])
        #expect(both == .people([Self.ava.id, lee.id]))
    }

    @Test func emptyCardsAreIgnored() {
        #expect(Self.match("4th grade field trip", people: [SchoolPerson()]) == nil)
    }

    @Test func aChildWithNoGradeIsMatchedByWordsOnly() {
        let kit = SchoolPerson(name: "Kit", activities: ["robotics"])
        #expect(Self.match("Robotics meet Saturday", people: [kit]) == .people([kit.id]))
        #expect(Self.match("4th grade field trip", people: [kit], wholeSchool: false) == nil)
    }

    @Test func myselfIsMatchedByWhatToWatchFor() {
        let me = SchoolPerson(name: "Graham", isSelf: true, watch: ["PTO board"])
        #expect(Self.match("PTO board meeting Tuesday", people: [me], wholeSchool: false) == .people([me.id]))
    }

    // MARK: Story 3, teams and levels

    @Test func theBoysTeamKeepsSoccerAndBoysSoccerButNotGirlsSoccer() {
        #expect(Self.match("Soccer tryouts", section: "Athletics") == .people([Self.sam.id]))
        #expect(Self.match("Boys soccer at Hoggard", section: "Athletics") == .people([Self.sam.id]))
        #expect(Self.match("Girls soccer game Thursday", section: "Athletics") == nil)
    }

    @Test func aCoedTeamSkipsLinesForEitherTeam() {
        let jo = SchoolPerson(name: "Jo", sports: [.init(name: "swimming", team: .coed)])
        #expect(Self.match("Swimming meet at the Y", people: [jo]) == .people([jo.id]))
        #expect(Self.match("Girls swimming relay practice", people: [jo]) == nil)
        #expect(Self.match("Boys swimming relay practice", people: [jo]) == nil)
    }

    @Test func aLevelDropsTheOtherLevelAndNoLevelKeepsBoth() {
        let jv = SchoolPerson(name: "Max", sports: [.init(name: "basketball", level: .jv)])
        #expect(Self.match("Varsity basketball game Friday", people: [jv]) == nil)
        #expect(Self.match("JV basketball game Friday", people: [jv]) == .people([jv.id]))
        #expect(Self.match("Basketball game Friday", people: [jv]) == .people([jv.id]))
        let any = SchoolPerson(name: "Max", sports: [.init(name: "basketball")])
        #expect(Self.match("Varsity basketball game Friday", people: [any]) == .people([any.id]))
        #expect(Self.match("Junior varsity basketball game Friday", people: [any]) == .people([any.id]))
    }

    @Test func everydayATeamIsNotALevel() {
        #expect(EmailCalendar.levelNamed(in: "join a team this spring") == nil)
        #expect(EmailCalendar.levelNamed(in: "b team game at 4") == .bTeam)
        #expect(EmailCalendar.levelNamed(in: "junior varsity") == .jv)
    }

    // MARK: Story 4, whole-school dates

    @Test func wholeSchoolDatesAreKeptByDefault() {
        #expect(Self.match("Picture day, wear your best", section: "School news") == .school)
        #expect(Self.match("Book fair opens in the library", section: "Dates to remember") == .school)
        #expect(Self.match("Teacher workday, no students") == .school)
        #expect(Self.match("Two-hour delay for weather", section: "Reminders") == .school)
    }

    @Test func wholeSchoolOffKeepsOnlyPeople() {
        #expect(Self.match("Picture day, wear your best", section: "School news", wholeSchool: false) == nil)
    }

    @Test func anActivityNobodyDoesIsDropped() {
        #expect(Self.match("Meet at Laney High", section: "WRESTLING") == nil)
        #expect(Self.match("Wrestling sign-ups close Friday") == nil)
    }

    @Test func schoolWidePhrasesAreWholeWords() {
        // "pto" inside "laptop" is not the PTO.
        #expect(Self.match("Bring a laptop on Monday", section: "6TH GRADE", people: [Self.sam]) == nil)
        #expect(EmailCalendar.contains("laptop day", word: "pto") == false)
    }

    // MARK: Kindergarten

    @Test func kindergartenIsAGrade() {
        #expect(EmailCalendar.grades(in: "kindergarten roundup") == [0])
        let kid = SchoolPerson(name: "Nell", grade: 0)
        #expect(Self.match("Kindergarten roundup, 9 AM", people: [kid]) == .people([kid.id]))
        #expect(Self.match("Kindergarten roundup, 9 AM", people: [Self.sam], wholeSchool: true) == nil)
        #expect(EmailCalendar.grades(in: "pre-k open house").isEmpty)
    }

    // MARK: Labels

    @Test func labelsNameThePeopleOrTheSchool() {
        #expect(EmailCalendar.label(.people([Self.sam.id]), people: [Self.sam, Self.ava]) == "Sam")
        #expect(EmailCalendar.label(.people([Self.sam.id, Self.ava.id]), people: [Self.sam, Self.ava]) == "Sam and Ava")
        #expect(EmailCalendar.label(.school, people: [Self.sam, Self.ava]) == "School")
        var withSchool = Self.sam
        withSchool.school = "Roosevelt"
        #expect(EmailCalendar.label(.school, people: [withSchool, Self.ava]) == "Roosevelt")
    }

    @Test func aDeletedCardLeavesItsNameOff() {
        #expect(EmailCalendar.label(.people([Self.sam.id, Self.ava.id]), people: [Self.ava]) == "Ava")
        #expect(EmailCalendar.label(.people([Self.sam.id]), people: []) == "")
    }

    @Test func matchesAreStoredAndReadBack() {
        let m = EmailCalendar.Match.people([Self.sam.id, Self.ava.id])
        #expect(EmailCalendar.Match(stored: m.stored) == m)
        #expect(EmailCalendar.Match(stored: "school") == .school)
        #expect(EmailCalendar.Match(stored: "") == nil)
    }

    @Test func namesAreCleaned() {
        #expect(SchoolPerson.cleanName("  Mary-Kate O'Neil ") == "Mary-Kate O'Neil")
        #expect(SchoolPerson.cleanName("Sam123!") == "Sam")
        #expect(SchoolPerson.cleanName(String(repeating: "a", count: 50)).count == 30)
    }

    // MARK: The 27-date newsletter, as one card

    @Test func theNewsletterAsOneCardKeepsWhatThe10ProfileKept() throws {
        let items = EmailCalendar.items(in: try EmailCalendarTests.newsletter(), received: EmailCalendarTests.received, calendar: EmailCalendarTests.cal)
        let sam = SchoolPerson(name: "Sam", grade: 8,
                               sports: [.init(name: "cross country"), .init(name: "soccer"), .init(name: "lacrosse")],
                               activities: ["band (trumpet)"])
        let kept = EmailCalendar.matches(items, people: [sam], wholeSchool: true)
        let titles = kept.map(\.item.title)
        #expect(titles.contains("Cross country regional championship"))
        #expect(titles.contains("Trumpet and brass sectional"))
        #expect(titles.contains("Winter band concert"))
        #expect(titles.contains("Lacrosse interest meeting for spring"))
        #expect(titles.contains("8th grade field trip"))
        #expect(titles.contains("No school"))
        #expect(!titles.contains(where: { $0.contains("6th grade") || $0.contains("orchestra") || $0.contains("Chess") || $0.contains("Drama") || $0.contains("Swim") || $0.contains("Art show") }))
        #expect(kept.first(where: { $0.item.title == "No school" })?.match == .school)
        #expect(kept.first(where: { $0.item.title == "Winter band concert" })?.match == .people([sam.id]))
        #expect(kept.count == 16)
    }
}
