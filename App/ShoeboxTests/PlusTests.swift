import XCTest
@testable import Shoebox

/// SPEC 9 (1.0.1 item B, November 19): Plus is offered in Settings from the first day, never in the first run.
/// Review and TestFlight builds (the App Store sandbox) get the address free and keep Buy as a second row.
@MainActor
final class PlusTests: XCTestCase {
    func testTheEmailRowSaysPlusBeforeBuying() {
        let row = Plus.emailRow(hasAddress: false, owned: false)
        XCTAssertEqual(row.answer, "Shoebox Plus")
        XCTAssertTrue(row.note.contains("with Shoebox Plus"))
    }

    func testTheEmailRowAfterBuyingAndWithAnAddress() {
        XCTAssertEqual(Plus.emailRow(hasAddress: false, owned: true).answer, "Set up")
        XCTAssertEqual(Plus.emailRow(hasAddress: true, owned: false).answer, "On")
        XCTAssertEqual(Plus.emailRow(hasAddress: true, owned: true).note, "Forward an email to keep it. Only your phone can read it.")
    }

    func testTheOfferSaysWhatPlusDoesAndThatItIsBoughtOnce() {
        XCTAssertEqual(Plus.offerLines.count, 3)
        XCTAssertTrue(Plus.offerLines.contains { $0.contains("newsletter") })
        XCTAssertTrue(Plus.offerLines.contains { $0.contains("family") })
        XCTAssertEqual(Plus.oneTimeLine, "One payment. No subscription.")
    }

    func testAPaidAddressProblemSaysThePurchaseIsSafe() {
        XCTAssertEqual(Plus.addressProblem("Couldn't reach Shoebox's server.", bought: true),
                       "Your purchase is safe. Couldn't reach Shoebox's server.")
        XCTAssertEqual(Plus.addressProblem("Type your first name first.", bought: false), "Type your first name first.")
    }

    /// TestFlight and App Review send the install's proof as `beta`; a real purchase goes as `purchase` (decided November 5).
    func testAccessGoesInItsOwnField() {
        XCTAssertEqual(Plus.Access.purchase("p").field.key, "purchase")
        XCTAssertEqual(Plus.Access.beta("b").field.key, "beta")
        XCTAssertEqual(Plus.Access.beta("b").field.value, "b")
    }
}
