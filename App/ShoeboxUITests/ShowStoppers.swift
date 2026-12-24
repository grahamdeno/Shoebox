import XCTest

/// A new person's first minutes with Shoebox, and the three things Graham reported on 1.2 (Dec 23, 2026): why a post
/// comes back, how to get from Today to the whole Shoebox, and the next post's arrival after a flick up.
/// Run only by show-stoppers.yml. Evidence, not a gate: every check is written down and the walk goes on.
@MainActor
final class ShowStoppers: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    /// Unlike `Audit.launch`, this never flicks past Coming up: a new person has to do that.
    private func launch(_ a: Audit, _ args: [String]) {
        a.app.terminate()
        a.app.launchArguments = args
        a.app.launch()
        a.pause(2.5)
    }

    private let demo = ["-demo", "YES", "-demoDate", "2026-11-07"]

    /// Found by its words: Coming up's own identifier covers the one on this button, so a search by identifier misses it.
    private func next(_ a: Audit) -> XCUIElement {
        a.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'See ' AND (label ENDSWITH 'in Today' OR label == 'See Today')")).firstMatch
    }

    private func onComingUp(_ a: Audit) -> Bool { next(a).exists }

    private func drag(_ a: Audit, from: Double, to: Double, x: Double = 0.4) {
        a.app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: from))
            .press(forDuration: 0.03, thenDragTo: a.app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: to)),
                   withVelocity: .fast, thenHoldForDuration: 0)
    }

    // N1. A real first launch: what Shoebox does, how to save, the first save, and when it says it comes back.
    func testN1_FirstRun() {
        let a = Audit("N1-first-run")
        defer { a.finish() }
        launch(a, [])
        a.shot("welcome"); a.labels("welcome")
        guard a.tap("Start", a.app.buttons["Start"]) else { return }
        a.pause(1); a.shot("save-from-anywhere"); a.labels("save-from-anywhere")
        a.tap("Keep something now", a.app.buttons["Keep something now"])
        a.pause(2); a.shot("first-save"); a.labels("first-save")
        let words = a.field("write.words")
        a.check("the writing screen opens", words.exists, severity: 4)
        a.tap("Cancel", a.app.buttons["Cancel"].firstMatch)
        a.pause(1.5); a.shot("welcome-post"); a.labels("welcome-post")
        a.pullDown(); a.pause(7); a.shot("nothing-kept"); a.labels("nothing-kept")
        a.check("no newsletter offer on an empty Today", !a.text(containing: "newsletter").exists, severity: 3)
    }

    // N7. The changed screens at the largest text size.
    func testN7_LargestText() {
        let a = Audit("N7-largest-text")
        defer { a.finish() }
        let big = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        launch(a, big)
        a.shot("welcome")
        if a.tap("Start", a.app.buttons["Start"]) { a.pause(1); a.shot("save-from-anywhere") }
        a.tap("Go to Today", a.app.buttons["Go to Today"]); a.pause(1.5); a.shot("welcome-post")
        launch(a, demo + big)
        a.shot("coming-up"); a.labels("coming-up")
        if onComingUp(a) { next(a).tap(); a.pause(1) }
        a.shot("first-post")
        a.tap("the lid", a.app.buttons["today.box"]); a.pause(1.5); a.shot("shoebox")
        a.tap("Go through", a.app.buttons["box.goThrough"]); a.pause(1.5); a.shot("going-through"); a.labels("going-through")
    }

    // N3. From Today's list to swiping through the whole Shoebox.
    func testN3_WholeShoebox() {
        let a = Audit("N3-whole-shoebox")
        defer { a.finish() }
        launch(a, demo)
        a.shot("coming-up"); a.labels("coming-up")
        for i in 1...3 where onComingUp(a) {
            drag(a, from: 0.6, to: 0.25); a.pause(1)
            a.shot("coming-up-swipe-\(i)")
            a.check("swipe \(i) up on the list leaves Coming up", !onComingUp(a), severity: 4)
        }
        if onComingUp(a) { next(a).tap(); a.pause(1) }
        a.shot("first-post"); a.labels("first-post")
        let go = a.button(startingWith: "Go through your Shoebox")
        a.check("a post on Today offers the whole Shoebox", go.exists && go.isHittable, severity: 3)
        a.tap("the lid", a.app.buttons["today.box"])
        a.pause(1.5); a.shot("shoebox"); a.labels("shoebox")
        a.check("the opened Shoebox shows Go through without scrolling", go.exists && go.isHittable, severity: 3)
        var swipes = 0
        while !(go.exists && go.isHittable), swipes < 12 { a.app.swipeUp(); a.pause(0.7); swipes += 1 }
        a.shot("go-through-found")
        a.check("swipes to reach Go through your Shoebox", go.exists, severity: 3, detail: "\(swipes) swipes")
        guard go.exists else { return }
        go.tap(); a.pause(1.5); a.shot("going-through"); a.labels("going-through")
        a.check("going through says where you are", a.counter != nil, severity: 3)
        for i in 1...3 { a.flickUp(); a.pause(1.1); a.shot("going-through-flick-\(i)"); a.labels("going-through-flick-\(i)") }
        a.app.buttons["today.box"].tap(); a.pause(1.2)
        a.shot("shoebox-while-going-through")
        let today = a.app.buttons.matching(NSPredicate(format: "label == 'Today'")).firstMatch
        if today.exists { today.tap(); a.pause(1.2) }
        a.shot("after-tapping-today"); a.labels("after-tapping-today")
        a.check("Today takes you back to Today, out of going through", !a.app.buttons["today.browse.end"].exists, severity: 3, detail: a.counter ?? "-")
    }

    // N3b. The end of the day, where the other way in sits, and what Later does to a post you were only looking at.
    func testN3b_EndOfDay() {
        let a = Audit("N3b-end-of-day")
        defer { a.finish() }
        launch(a, demo + ["-screen", "clear"])
        if onComingUp(a) { a.shot("coming-up-again"); next(a).tap(); a.pause(1) }
        a.shot("end-of-day"); a.labels("end-of-day")
        guard a.tap("Go through your Shoebox", a.button(startingWith: "Go through your Shoebox")) else { return }
        a.pause(1.2); a.shot("browse-1"); a.labels("browse-1")
        for i in 1...12 { a.flickUp(); a.pause(1); a.shot("browse-flick-\(i)"); a.labels("browse-flick-\(i)") }
    }

    // N4. The next post's arrival, for the screen recording. Slow and fast, and with the button.
    func testN4_NextPost() {
        let a = Audit("N4-next-post")
        defer { a.finish() }
        launch(a, demo)
        if onComingUp(a) { next(a).tap(); a.pause(1.5) }
        a.shot("before")
        a.flickUp(); a.pause(2)
        a.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            .press(forDuration: 0.05, thenDragTo: a.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28)),
                   withVelocity: 250, thenHoldForDuration: 0.4)
        a.pause(2)
        a.app.buttons["today.later"].tap(); a.pause(2)
        a.shot("after")
        // Pull down: does this build do anything?
        let before = a.counter
        a.pullDown(); a.pause(1.5); a.shot("after-pull-down")
        a.check("pull down does something in this build", a.counter != before, severity: 3, detail: "\(before ?? "-") then \(a.counter ?? "-")")
    }

    // N5. Later on the day before an event: when does the app say it comes back, and does it?
    func testN5_LaterTheDayBefore() {
        let a = Audit("N5-later-the-day-before")
        defer { a.finish() }
        let base = ["-demo", "YES", "-demoDate", "2026-11-06", "-replay", "YES"]
        launch(a, base + ["-dayOffset", "0", "-replayReset", "YES"])
        launch(a, base + ["-dayOffset", "9"])
        a.shot("day-before-list"); a.labels("day-before-list")
        if onComingUp(a) { next(a).tap(); a.pause(1) }
        for _ in 0..<8 where !a.text(containing: "Picture day").exists { a.app.buttons["today.later"].tap(); a.pause(1.2) }
        a.shot("picture-day-tomorrow"); a.labels("picture-day-tomorrow")
        a.app.buttons["today.later"].tap(); a.pause(0.9)
        a.shot("later-says"); a.labels("later-says")
        launch(a, base + ["-dayOffset", "10"])
        a.shot("on-the-day-list"); a.labels("on-the-day-list")
        if onComingUp(a) { next(a).tap(); a.pause(1) }
        a.shot("on-the-day-first-post"); a.labels("on-the-day-first-post")
        launch(a, base + ["-dayOffset", "11"])
        a.tap("the lid", a.app.buttons["today.box"]); a.pause(1.2)
        let done = a.app.segmentedControls.buttons["Done"].firstMatch
        if done.exists { done.tap(); a.pause(1) }
        a.shot("day-after-done-tab"); a.labels("day-after-done-tab")
    }

    // N6. What the app says about when things come back: + New, then How Shoebox works.
    func testN6_WhyItComesBack() {
        let a = Audit("N6-why-it-comes-back")
        defer { a.finish() }
        launch(a, demo)
        a.tap("+ New", a.app.buttons["Keep something new"]); a.pause(1.2)
        let words = a.field("write.words")
        if words.exists { words.tap(); a.app.typeText("Pumpkin soup recipe") }
        a.pause(0.6); a.shot("new-no-note"); a.labels("new-no-note")
        let why = a.field("write.why")
        if why.exists { why.tap(); a.app.typeText("Make it this weekend") }
        a.pause(0.8); a.shot("new-with-note"); a.labels("new-with-note")
        a.tap("Keep", a.app.buttons["Keep"]); a.pause(1.2)
        a.shot("kept"); a.labels("kept")
        launch(a, demo + ["-screen", "settings"])
        for _ in 0..<4 where !a.button(startingWith: "How Shoebox works").isHittable { a.app.swipeUp(); a.pause(0.5) }
        a.tap("How Shoebox works", a.button(startingWith: "How Shoebox works")); a.pause(1)
        a.shot("how-it-works"); a.labels("how-it-works")
        a.app.swipeUp(); a.pause(0.6); a.shot("how-it-works-2")
        a.app.swipeUp(); a.pause(0.6); a.shot("how-it-works-3")
    }
}
