import XCTest

@MainActor
final class GrokShowStoppersAuditTests: XCTestCase {
    private let outRoot: URL = {
        let env = ProcessInfo.processInfo.environment
        let path = env["AUDIT_OUT"] ?? (NSTemporaryDirectory() + "grok-show-stoppers")
        return URL(fileURLWithPath: path)
    }()

    private var app: XCUIApplication!
    private var journeyDir: URL!
    private var stepNum = 0
    private var logLines: [String] = []
    private var started = Date()

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        stepNum = 0
        logLines = []
        started = Date()
    }

    private func startJourney(_ name: String) {
        journeyDir = outRoot.appendingPathComponent("screenshots").appendingPathComponent(name)
        try? FileManager.default.removeItem(at: journeyDir)
        try? FileManager.default.createDirectory(at: journeyDir, withIntermediateDirectories: true)
        log("START journey: \(name)")
    }

    private func log(_ msg: String) {
        let t = String(format: "%.2f", Date().timeIntervalSince(started))
        let line = "[\(t)s] \(msg)"
        logLines.append(line)
        print(line)
        flushLog()
    }

    private func flushLog() {
        guard let journeyDir else { return }
        let data = logLines.joined(separator: "\n").data(using: .utf8)
        try? data?.write(to: journeyDir.appendingPathComponent("log.txt"))
    }

    private func pause(_ seconds: Double) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func shot(_ name: String, dumpUI: Bool = true) {
        stepNum += 1
        let clean = name.replacingOccurrences(of: " ", with: "-")
        let file = String(format: "%02d-%@.png", stepNum, clean)
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: journeyDir.appendingPathComponent(file))
        log("SHOT \(file)")
        if dumpUI {
            let texts = app.staticTexts.allElementsBoundByIndex.prefix(25).map { $0.label }.filter { !$0.isEmpty }
            let buttons = app.buttons.allElementsBoundByIndex.prefix(20).map {
                let id = $0.identifier
                return id.isEmpty ? $0.label : "\($0.label)[\(id)]"
            }.filter { !$0.isEmpty }
            log("  TEXTS: " + texts.joined(separator: " | "))
            log("  BUTTONS: " + buttons.joined(separator: " | "))
        }
    }

    private func launchDirect(_ args: [String], settle: Double = 2.5) {
        app.terminate()
        app.launchArguments = args
        app.launch()
        pause(settle)
        log("LAUNCHED args=\(args)")
    }

    private func tapIfExists(_ element: XCUIElement, label: String, timeout: Double = 3.0) -> Bool {
        if element.waitForExistence(timeout: timeout) && element.isHittable {
            element.tap()
            log("TAP \(label)")
            return true
        }
        if element.exists {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            log("TAP(coord) \(label)")
            return true
        }
        log("MISSING \(label)")
        return false
    }

    private func drag(from: CGVector, to: CGVector, duration: Double = 0.05) {
        let start = app.coordinate(withNormalizedOffset: from)
        let end = app.coordinate(withNormalizedOffset: to)
        start.press(forDuration: duration, thenDragTo: end)
    }

    private func passComingUpIfPresent() {
        let next = app.buttons["today.comingUp.next"]
        if next.waitForExistence(timeout: 2.0) {
            log("ComingUp present -> tapping today.comingUp.next")
            next.tap()
            pause(1.0)
        }
    }

    // MARK: Journey 1a - First launch (Start saving links path)
    func test01_FirstLaunch_StartSavingLinks() {
        startJourney("j1a-first-launch-links")
        launchDirect([], settle: 3.0)
        shot("01-welcome-screen")

        if tapIfExists(app.buttons["Start saving links"], label: "Start saving links") {
            pause(1.0)
            shot("02-walkthrough-screen")
        }

        if tapIfExists(app.buttons["Paste a newsletter"], label: "Paste a newsletter") {
            pause(1.0)
            shot("03-paste-newsletter-sheet")
            _ = tapIfExists(app.buttons["Cancel"], label: "Cancel paste", timeout: 2.0)
            pause(0.8)
        }

        if tapIfExists(app.buttons["Go to Today"], label: "Go to Today") {
            pause(1.5)
            shot("04-today-first-arrival")
        }

        // Try interacting with welcome card if shown
        if app.otherElements["today.welcome"].exists || app.staticTexts["Tap Done when you are finished."].exists {
            log("Welcome card detected on Today")
            // Test swipe down on welcome card
            drag(from: CGVector(dx: 0.5, dy: 0.35), to: CGVector(dx: 0.5, dy: 0.85))
            pause(1.5)
            shot("05-after-welcome-swipe-down")
        }

        // Pause to see empty state after toast clears
        pause(5.5)
        shot("06-today-empty-state")
    }

    // MARK: Journey 1b - First launch (Try a sample newsletter free path)
    func test01b_FirstLaunch_SampleNewsletter() {
        startJourney("j1b-first-launch-sample")
        launchDirect([], settle: 3.0)
        shot("01-welcome-screen")

        if tapIfExists(app.buttons["Try a sample newsletter free"], label: "Try a sample newsletter free") {
            pause(1.5)
            shot("02-walkthrough-after-sample")
        }

        if tapIfExists(app.buttons["Go to Today"], label: "Go to Today") {
            pause(1.5)
            shot("03-today-after-sample")
        }

        if app.buttons["today.comingUp.next"].waitForExistence(timeout: 2.0) {
            app.buttons["today.comingUp.next"].tap()
            pause(1.0)
            shot("04-today-after-coming-up")
        }
    }

    // MARK: Journey 2 - Save something new with a reason
    func test02_SaveSomethingNew() {
        startJourney("j2-save-new")
        launchDirect(["-demo", "YES", "-demoDate", "2026-11-07"], settle: 2.5)
        passComingUpIfPresent()
        shot("01-today-before-new")

        let newBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'New'")).firstMatch
        if tapIfExists(newBtn, label: "+ New") {
            pause(1.0)
            shot("02-add-sheet-blank")
        }

        let words = app.textViews["write.words"].exists ? app.textViews["write.words"] : app.textFields["write.words"]
        if words.waitForExistence(timeout: 3.0) {
            words.tap()
            words.typeText("Renew passport before summer trip")
            pause(0.8)
        } else {
            log("MISSING write.words")
        }

        let why = app.textFields["write.why"].exists ? app.textFields["write.why"] : app.textViews["write.why"]
        if why.waitForExistence(timeout: 2.0) {
            why.tap()
            why.typeText("Need 6 months validity for Europe")
            pause(0.8)
        } else {
            log("MISSING write.why")
        }
        shot("03-add-sheet-filled")

        if tapIfExists(app.buttons["Keep"], label: "Keep") {
            pause(1.0)
            shot("04-after-keep-toast")
            // Dismiss notification sheet if it popped up
            if app.buttons["Not now"].waitForExistence(timeout: 2.0) {
                shot("04b-notify-ask-sheet")
                app.buttons["Not now"].tap()
                pause(0.8)
            }
        }

        // Open Shoebox to inspect the saved item
        if tapIfExists(app.buttons["today.box"], label: "today.box") {
            pause(1.2)
            shot("05-shoebox-find-saved")
            let saved = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'passport'")).firstMatch
            if saved.waitForExistence(timeout: 3.0) {
                saved.tap()
                pause(1.0)
                shot("06-saved-item-opened")
            } else {
                log("Saved passport item not immediately visible in Shoebox")
            }
        }
    }

    // MARK: Journey 3 - Full day on Today from first screen to end
    func test03_FullDayOnToday() {
        startJourney("j3-full-day-today")
        launchDirect(["-demo", "YES", "-demoDate", "2026-11-07"], settle: 2.5)
        shot("01-opening-screen")

        passComingUpIfPresent()
        shot("02-today-card-1")

        for i in 1...12 {
            let later = app.buttons["today.later"]
            let done = app.buttons["today.done"]
            if !later.exists && !done.exists {
                log("Reached end of Today after \(i - 1) cards")
                break
            }
            // Alternate Done and Later to see both flows
            if i % 2 == 1 && later.exists {
                later.tap()
                log("Card \(i): tapped Later")
            } else if done.exists {
                done.tap()
                log("Card \(i): tapped Done")
            }
            pause(1.2)
            shot("03-after-card-\(i)")
        }
        pause(1.0)
        shot("04-end-of-today")
    }

    // MARK: Journey 4 - Today to everything in Shoebox and back
    func test04_TodayToShoeboxAndBack() {
        startJourney("j4-today-to-shoebox")
        launchDirect(["-demo", "YES", "-demoDate", "2026-11-07"], settle: 2.5)
        passComingUpIfPresent()
        shot("01-today")

        if tapIfExists(app.buttons["today.box"], label: "today.box") {
            pause(1.2)
            shot("02-shoebox-top")
        }

        // Scroll down to find "Go through your Shoebox"
        let browseBtn = app.buttons["Go through your Shoebox"]
        for scrollIdx in 1...6 {
            if browseBtn.exists && browseBtn.isHittable { break }
            app.swipeUp()
            pause(0.6)
            log("Scrolled Shoebox list #\(scrollIdx)")
        }
        shot("03-shoebox-scrolled-for-browse")

        if tapIfExists(browseBtn, label: "Go through your Shoebox") {
            pause(1.2)
            shot("04-browsing-shoebox-card-1")
            if tapIfExists(app.buttons["today.later"], label: "Later while browsing") {
                pause(1.2)
                shot("05-browsing-shoebox-card-2")
            }
        }

        // Open Shoebox again and go back to Today
        if tapIfExists(app.buttons["today.box"], label: "today.box again") {
            pause(1.2)
            shot("06-shoebox-reopened")
            if tapIfExists(app.buttons["Today"], label: "Today button in Shoebox") {
                pause(1.0)
                shot("07-back-on-today")
            }
        }
    }

    // MARK: Journey 5 - Every move on a post (recorded cleanly for frame-by-frame motion review)
    func test05_EveryMoveOnPost() {
        startJourney("j5-every-move")
        launchDirect(["-demo", "YES", "-demoDate", "2026-11-07"], settle: 2.5)
        passComingUpIfPresent()
        pause(1.0)
        shot("01-initial-card")

        // 1. Tap to open
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        pause(1.2)
        shot("02-after-tap-opened")
        _ = tapIfExists(app.buttons["Close"], label: "Close opened post")
        pause(1.2)
        shot("03-after-close")

        // 2. Swipe UP (Later) - key motion check!
        log("MOTION: swipe UP starting")
        drag(from: CGVector(dx: 0.5, dy: 0.72), to: CGVector(dx: 0.5, dy: 0.18), duration: 0.04)
        pause(2.0)
        shot("04-after-swipe-up")

        // 3. Swipe DOWN - check what happens
        log("MOTION: swipe DOWN starting")
        drag(from: CGVector(dx: 0.5, dy: 0.30), to: CGVector(dx: 0.5, dy: 0.82), duration: 0.04)
        pause(2.0)
        shot("05-after-swipe-down")

        // 4. Swipe LEFT (reveal Delete) -> tap Delete -> tap Undo
        log("MOTION: swipe LEFT starting")
        drag(from: CGVector(dx: 0.85, dy: 0.50), to: CGVector(dx: 0.18, dy: 0.50), duration: 0.04)
        pause(1.5)
        shot("06-after-swipe-left")
        if tapIfExists(app.buttons["today.delete"], label: "today.delete", timeout: 2.0) {
            pause(1.2)
            shot("07-after-swipe-delete")
            if tapIfExists(app.buttons["Undo"], label: "Undo delete", timeout: 2.5) {
                pause(1.2)
                shot("08-after-delete-undo")
            }
        }

        // 5. Later button + Undo
        log("MOTION: Later button")
        if tapIfExists(app.buttons["today.later"], label: "today.later") {
            pause(1.8)
            shot("09-after-later-btn")
            if tapIfExists(app.buttons["Undo"], label: "Undo later", timeout: 2.5) {
                pause(1.2)
                shot("10-after-later-undo")
            }
        }

        // 6. Done button + Undo
        log("MOTION: Done button")
        if tapIfExists(app.buttons["today.done"], label: "today.done") {
            pause(1.8)
            shot("11-after-done-btn")
            if tapIfExists(app.buttons["Undo"], label: "Undo done", timeout: 2.5) {
                pause(1.2)
                shot("12-after-done-undo")
            }
        }

        // 7. Second clean Swipe UP for clear video comparison
        log("MOTION: second swipe UP starting")
        drag(from: CGVector(dx: 0.5, dy: 0.72), to: CGVector(dx: 0.5, dy: 0.18), duration: 0.04)
        pause(2.0)
        shot("13-after-second-swipe-up")

        // 8. Delete from Edit sheet
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        pause(1.0)
        if tapIfExists(app.buttons["Edit"], label: "Edit") {
            pause(1.0)
            shot("14-edit-sheet")
            if tapIfExists(app.buttons["Delete"], label: "Delete in Edit") {
                pause(1.2)
                shot("15-after-edit-delete")
            }
        }
    }

    // MARK: Journey 6 - Find something saved earlier & bring back Done
    func test06_FindSavedAndBringBackDone() {
        startJourney("j6-find-and-bring-back")
        launchDirect(["-demo", "YES", "-demoDate", "2026-11-07"], settle: 2.5)
        passComingUpIfPresent()

        if tapIfExists(app.buttons["today.box"], label: "today.box") {
            pause(1.2)
            shot("01-shoebox-open")
        }

        // Search for "cast iron"
        let search = app.searchFields.firstMatch
        if search.waitForExistence(timeout: 3.0) {
            search.tap()
            search.typeText("cast iron")
            pause(1.2)
            shot("02-search-cast-iron")
            if app.buttons["Cancel"].exists {
                app.buttons["Cancel"].tap()
                pause(0.8)
            } else if app.buttons["Clear text"].exists {
                app.buttons["Clear text"].tap()
                pause(0.8)
            }
        } else {
            log("MISSING searchField")
        }

        // Switch to Done tab
        if tapIfExists(app.buttons["Done"], label: "Done tab") {
            pause(1.0)
            shot("03-done-tab")
        }

        // Open "Gutter cleaning quotes" (seeded as Done)
        let gutter = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Gutter'")).firstMatch
        if tapIfExists(gutter, label: "Gutter cleaning quotes") {
            pause(1.0)
            shot("04-done-post-opened")
            if tapIfExists(app.buttons["Bring back"], label: "Bring back") {
                pause(1.2)
                shot("05-after-bring-back")
            }
        }

        if tapIfExists(app.buttons["Today"], label: "Today button") {
            pause(1.0)
            shot("06-today-after-bring-back")
        }
    }

    // MARK: Journey 7 - Dated event lifecycle (days before, day of, day after)
    func test07_DatedEventLifecycle() {
        startJourney("j7-dated-event-lifecycle")
        let days = [0, 6, 7, 8, 9, 10]
        for day in days {
            var args = ["-demo", "YES", "-demoDate", "2026-11-07", "-replay", "YES", "-dayOffset", "\(day)"]
            if day == 0 { args += ["-replayReset", "YES"] }
            launchDirect(args, settle: 2.5)
            shot("day\(day)-01-open")

            if app.buttons["today.comingUp.next"].waitForExistence(timeout: 1.5) {
                app.buttons["today.comingUp.next"].tap()
                pause(1.0)
                shot("day\(day)-02-today")
            }

            if tapIfExists(app.buttons["today.box"], label: "today.box day \(day)", timeout: 2.0) {
                pause(1.2)
                shot("day\(day)-03-shoebox")
                if tapIfExists(app.buttons["Done"], label: "Done tab day \(day)", timeout: 2.0) {
                    pause(1.0)
                    shot("day\(day)-04-done")
                }
            }
        }
    }

    // MARK: Journey 8 - Shoebox Plus & Email as unpaid user
    func test08_PlusAndEmailUnpaid() {
        startJourney("j8-plus-and-email")
        launchDirect(["-demo", "YES", "-demoDate", "2026-11-07", "-plusState", "store"], settle: 2.5)
        passComingUpIfPresent()

        if !tapIfExists(app.buttons["today.settings"], label: "today.settings", timeout: 2.5) {
            _ = tapIfExists(app.buttons["today.box"], label: "today.box fallback")
            pause(1.0)
            _ = tapIfExists(app.buttons["Settings"], label: "Settings in Shoebox")
        }
        pause(1.2)
        shot("01-settings-root")

        // Tap Try one newsletter free -> PlusSheet
        if tapIfExists(app.buttons["Try one newsletter free"], label: "Try one newsletter free") {
            pause(1.2)
            shot("02-plus-sheet-top")
            app.swipeUp()
            pause(0.8)
            shot("03-plus-sheet-bottom")

            if tapIfExists(app.buttons["Paste a newsletter to see it work"], label: "Paste a newsletter to see it work", timeout: 2.0) {
                pause(1.0)
                shot("04-plus-paste-sheet")
                _ = tapIfExists(app.buttons["Cancel"], label: "Cancel paste", timeout: 2.0)
                pause(0.6)
            }

            // Dismiss PlusSheet by swiping down
            drag(from: CGVector(dx: 0.5, dy: 0.15), to: CGVector(dx: 0.5, dy: 0.85))
            pause(1.0)
        }

        // Tap Email row in Settings
        let emailRow = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Email'")).firstMatch
        if tapIfExists(emailRow, label: "Email row in Settings", timeout: 3.0) {
            pause(1.2)
            shot("05-settings-email-top")
            app.swipeUp()
            pause(0.8)
            shot("06-settings-email-bottom")
        }
    }
}
