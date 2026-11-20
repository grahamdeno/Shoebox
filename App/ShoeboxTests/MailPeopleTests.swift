import XCTest
@testable import Shoebox

/// GD-34: one card per person, written back as the same lines the newsletter rules read.
final class MailPeopleTests: XCTestCase {
    func testAOneLineAnswerBecomesOneCard() {
        let people = MailPerson.people(from: "Sam, 4th grade: soccer, band")
        XCTAssertEqual(people.count, 1)
        XCTAssertEqual(people[0].name, "Sam")
        XCTAssertEqual(people[0].grade, 4)
        XCTAssertEqual(people[0].activities, "soccer, band")
    }

    func testEachLineIsItsOwnCard() {
        let people = MailPerson.people(from: "Sam, 4th grade: soccer\nAva, 11th grade: band")
        XCTAssertEqual(people.map(\.name), ["Sam", "Ava"])
        XCTAssertEqual(people.map(\.grade), [4, 11])
    }

    func testALineTheCardsCantTakeApartStaysWhole() {
        let text = "my son plays boys soccer and trumpet"
        let people = MailPerson.people(from: text)
        XCTAssertEqual(people.count, 1)
        XCTAssertEqual(people[0].name, "")
        XCTAssertEqual(MailPerson.text(people), text)
    }

    func testOpeningAndSavingChangesNothing() {
        for text in ["Sam, 7th grade, band", "Sam, 8th grade: cross country, band (trumpet)", "Sam, 1st grade", "Lee"] {
            XCTAssertEqual(MailPerson.text(MailPerson.people(from: text)), text, text)
        }
    }

    func testCardsWriteTheLineTheRulesRead() {
        let people = [MailPerson(name: "Sam", grade: 3, activities: "soccer"), MailPerson(name: "Ava", grade: 12), MailPerson()]
        XCTAssertEqual(MailPerson.text(people), "Sam, 3rd grade: soccer\nAva, 12th grade")
    }

    func testNothingYetGivesOneEmptyCard() {
        XCTAssertEqual(MailPerson.people(from: "").count, 1)
        XCTAssertTrue(MailPerson.people(from: "")[0].isEmpty)
    }

    func testOrdinals() {
        XCTAssertEqual([1, 2, 3, 4, 11, 12].map(MailPerson.ordinal), ["1st", "2nd", "3rd", "4th", "11th", "12th"])
    }
}
