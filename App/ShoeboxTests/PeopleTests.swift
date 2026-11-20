import ShoeboxCore
import XCTest
@testable import Shoebox

/// SPEC 6a (1.1): the cards, their migration from 1.0.1, and where a child's name may and may not go.
@MainActor
final class PeopleTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let name = "people-test-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        addTeardownBlock { d.removePersistentDomain(forName: name) }
        return d
    }

    // MARK: R3, the migration

    func testA101LineBecomesACardWithSportsAndActivities() {
        let cards = People.cards(fromLines: "Sam, 8th grade: boys soccer, band (trumpet), JV basketball")
        XCTAssertEqual(cards.count, 1)
        let sam = cards[0]
        XCTAssertEqual(sam.name, "Sam")
        XCTAssertEqual(sam.grade, 8)
        XCTAssertEqual(sam.sports.map(\.name), ["soccer", "basketball"])
        XCTAssertEqual(sam.sports.first?.team, .boys)
        XCTAssertEqual(sam.sports.last?.level, .jv)
        XCTAssertEqual(sam.activities, ["band (trumpet)"])
    }

    func testALineTheCardsCantTakeApartKeepsItsWholeTextUnderWatchFor() {
        let cards = People.cards(fromLines: "my son is in 7th grade and plays trumpet")
        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(cards[0].name, "")
        XCTAssertEqual(cards[0].watch, ["my son is in 7th grade and plays trumpet"])
        XCTAssertEqual(cards[0].grade, 7)
    }

    func testEachLineIsACard() {
        XCTAssertEqual(People.cards(fromLines: "Sam, 4th grade: soccer\nAva, 11th grade: band").map(\.name), ["Sam", "Ava"])
    }

    func testTheMigrationRunsOnceAndTwiceGivesTheSameCards() {
        let d = defaults()
        d.set("Sam, 4th grade: soccer\nAva, 11th grade: band", forKey: People.oldKey)
        let first = People.load(d)
        let second = People.load(d)
        XCTAssertEqual(first.people.map(\.name), ["Sam", "Ava"])
        XCTAssertEqual(first, second)
        XCTAssertTrue(d.bool(forKey: People.migratedKey))
        // The old text is kept, unread, for one release.
        XCTAssertEqual(d.string(forKey: People.oldKey), "Sam, 4th grade: soccer\nAva, 11th grade: band")
    }

    func testTheFlagGuardsItNotEmptyCards() {
        let d = defaults()
        d.set("Sam, 4th grade: soccer", forKey: People.oldKey)
        var s = People.load(d)
        s.people = []
        People.save(s, d)
        // Emptied on purpose: the old text must not come back.
        XCTAssertTrue(People.load(d).people.isEmpty)
    }

    func testCardsALaterBuildWroteAreNeverReplaced() {
        let d = defaults()
        People.save(.init(people: [SchoolPerson(name: "Lee", grade: 2)], wholeSchool: false), d)
        d.set("Sam, 4th grade: soccer", forKey: People.oldKey)
        let s = People.load(d)
        XCTAssertEqual(s.people.map(\.name), ["Lee"])
        XCTAssertFalse(s.wholeSchool)
    }

    func testNothingYetIsNoCardsWithWholeSchoolOn() {
        let s = People.load(defaults())
        XCTAssertTrue(s.people.isEmpty)
        XCTAssertTrue(s.wholeSchool)
    }

    func testSavingDropsEmptyCardsAndCleansNames() {
        let d = defaults()
        People.save(.init(people: [SchoolPerson(name: " Sam99 "), SchoolPerson()], wholeSchool: true), d)
        XCTAssertEqual(People.load(d).people.map(\.name), ["Sam"])
    }

    func testDeleteEverythingRemovesTheCardsAndTheOldText() {
        let d = defaults()
        d.set("Sam, 4th grade: soccer", forKey: People.oldKey)
        _ = People.load(d)
        People.clear(d)
        XCTAssertTrue(People.load(d).people.isEmpty)
        XCTAssertEqual(d.string(forKey: People.oldKey), "")
    }

    // MARK: R1, where names go

    func testCardNamesAndSchoolWordsAreKeptOutOfPictureSearches() {
        let stored = People.Stored(people: [SchoolPerson(name: "Field", school: "Garden Grove")], wholeSchool: true)
        let banned = People.privateWords(stored)
        XCTAssertTrue(banned.isSuperset(of: ["field", "garden", "grove"]))
        // "field" and "garden" are plain scene words, but here they are a name and a school, so they never go.
        XCTAssertEqual(StockPhoto.clean("soccer field garden", banned: banned), "soccer")
    }

    func testTheAddressRequestHasOnlyItsThreeKeys() {
        let fields = Inbox.addressFields(name: "graham", pub: "PUB", accessKey: "proof", accessValue: "X")
        XCTAssertEqual(Set(fields.keys), ["name", "pub", "proof"])
    }

    private func labeledPost() -> Save {
        let sam = SchoolPerson(name: "Zebedee", grade: 4, activities: ["band"])
        let item = EmailCalendar.Item(line: "Fri Dec 11: Winter band concert, 6:30 PM", section: "BAND",
                                      title: "Winter band concert", day: Date(timeIntervalSince1970: 1_796_000_000),
                                      link: URL(string: "https://example.com/concert?for=you"))
        return Inbox.datePost(item: item, match: .people([sam.id]), people: [sam], words: "Fri, Dec 11, 6:30 PM",
                              reason: "", subject: "Roosevelt newsletter", received: Date(timeIntervalSince1970: 1_795_000_000))
    }

    func testANewsletterPostIsNamedFromTheCardAndItsLinkWaitsForATap() {
        let s = labeledPost()
        XCTAssertEqual(s.forWhom, "Zebedee")
        XCTAssertFalse(s.forPeople.isEmpty)
        // Marked read, so no preview or page picture is ever fetched on its own (SPEC 6a item 6).
        XCTAssertNotNil(s.enrichedAt)
        XCTAssertNil(s.imageURL)
        XCTAssertEqual(s.urlString, "https://example.com/concert?for=you")
    }

    func testTheNameIsNeverInTheWidgetsDataOrANotification() throws {
        let s = labeledPost()
        s.createdAt = Date(timeIntervalSince1970: 1_795_000_000)
        let now = Date(timeIntervalSince1970: 1_795_010_000)
        let (snap, _) = WidgetFeed.make([s], now: now, pickDay: nil, pickIds: [], perDay: 10, minute: 450,
                                        colors: "pistachio", calendar: .current)
        let json = String(decoding: try JSONEncoder().encode(snap), as: UTF8.self)
        XCTAssertFalse(json.contains("Zebedee"))
        let plan = Notifier.plan([s], now: now, minute: 480, perDay: Prefs.noLimit, calendar: .current)
        XCTAssertFalse(plan.contains { $0.title.contains("Zebedee") || $0.body.contains("Zebedee") })
    }

    // MARK: SEC-10, names follow the cards

    func testLabelsFollowARenameAndADelete() throws {
        let container = try Store.make(inMemory: true)
        let context = container.mainContext
        var sam = SchoolPerson(name: "Sam", grade: 4)
        let ava = SchoolPerson(name: "Ava", grade: 11)
        let s = Save(title: "Concert", kind: .email)
        Inbox.label(s, .people([sam.id, ava.id]), [sam, ava])
        context.insert(s)
        try context.save()
        XCTAssertEqual(s.forWhom, "Sam and Ava")

        sam.name = "Sammy"
        People.refreshLabels(context, people: [sam, ava])
        XCTAssertEqual(s.forWhom, "Sammy and Ava")

        People.refreshLabels(context, people: [ava])
        XCTAssertEqual(s.forWhom, "Ava")
    }
}
