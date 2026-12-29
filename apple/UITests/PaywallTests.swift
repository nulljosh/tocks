import StoreKitTest
import XCTest

/// Buys Pro in the real app from Apple's local test store: no card, no Apple ID, nothing charged.
/// The plans come from the .storekit file, so keep its price and trial the same as App Store Connect.
/// Needs a signed build (CODE_SIGN_IDENTITY=-) on iOS 26.2: from 26.3 to 26.5 the simulator ignores test stores outside Xcode.
@MainActor
final class PaywallTests: XCTestCase {
    // The app's own words and the way to its Get Pro button. The rest is the same in every app.
    private let proName = "Tocks Pro", plans = "Tocks", yearly = "com.nulljosh.clock.pro.yearly"

    /// A fresh launch, on the screen with the Get Pro button.
    private func openPro() { launch(["-demo", "-tab", "world", "-settings", "YES"]) }

    private var store: SKTestSession!
    private static var asked = false
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        store = try SKTestSession(configurationFileNamed: plans)
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
    }

    /// Locked, plans, buy, unlocked, still unlocked after a restart, locked again once the plan runs out.
    /// The "paywall" picture is also the App Review image.
    func testBuyUnlocksAndExpiryLocks() throws {
        openPro()
        waitFor("Get \(proName)")
        app.buttons["get-pro"].firstMatch.tap()
        let screen = waitFor("14.99")
        sleep(5)   // the plans fade in, and a sheet in the wrong place closes itself
        picture("paywall")
        for (what, pattern) in [("title", proName), ("yearly price", "14\\.99"), ("monthly price", "[^0-9]1\\.99"), ("3-day trial", "(3|three)[ -]?days?"), ("restore", "restore")] {
            XCTAssertNotNil(screen.range(of: pattern, options: [.regularExpression, .caseInsensitive]), "\(what) missing from: \(screen)")
        }
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Try It Free'")).firstMatch.tap()
        waitFor("You have \(proName)")
        picture("bought")
        XCTAssertEqual(store.allTransactions().map(\.productIdentifier), [yearly])

        openPro()
        waitFor("You have \(proName)")

        try store.expireSubscription(productIdentifier: yearly)
        openPro()
        waitFor("Get \(proName)")
        picture("expired")
    }

    /// Pink noise is free; rain opens the plans.
    func testRainAsksForPro() {
        launch(["-demo", "-tab", "alarms", "-nzKind", "rain"])
        waitFor("Sleep Sounds")
        app.buttons["Play"].firstMatch.tap()
        waitFor("Save as many routines as you like")
    }

    /// An empty TimelineView in a List drew a blank card on top of Alarms (Ege's report). Every row must say something.
    func testNoBlankRows() {
        for tab in ["alarms", "timers", "world"] {
            launch(["-tab", tab])
            let cells = app.collectionViews.cells
            XCTAssertTrue(cells.firstMatch.waitForExistence(timeout: 20))
            sleep(1)
            picture("rows-\(tab)")
            for i in 0..<min(cells.count, 4) {
                let c = cells.element(boundBy: i)
                XCTAssertGreaterThan(c.descendants(matching: .any).matching(NSPredicate(format: "label != ''")).count, 0, "blank row \(i) on \(tab)")
            }
        }
    }

    /// Accent and the top of World Clock, as picked in Settings.
    func testLooks() {
        for (accent, top) in [("pink", "map"), ("bright", "clock"), ("green", "cities")] {
            launch(["-demo", "-tab", "world", "-accent", accent, "-worldTop", top])
            XCTAssertTrue(app.collectionViews.cells.firstMatch.waitForExistence(timeout: 20))
            sleep(1)
            picture("world-\(top)-\(accent)")
        }
        launch(["-demo", "-tab", "world", "-settings", "YES"])
        waitFor("Accent Color")
        picture("settings")
    }

    /// Reported: a one-time alarm stayed on after it was dismissed. Sets one, lets it ring, stops it, looks at the switch.
    func testStoppedAlarmTurnsOff() throws {
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        launch(["-tab", "alarms"])
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "HH:mm"
        let t = f.string(from: .now.addingTimeInterval(120))
        app.open(URL(string: "tocks://alarm?t=\(t)&label=Ring")!)
        let toggle = app.switches["Alarm \(t)"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 20))
        XCTAssertEqual(toggle.value as? String, "1")
        let stop = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'stop' AND NOT label CONTAINS[c] 'stopwatch'")).firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 180), "the alarm never rang: \(home.debugDescription)")
        picture("ringing")
        XCTAssertEqual(toggle.value as? String, "1", "still on while it rings")
        // The first thing labelled "stop" was not always the banner's button: take a real button, and press until it has gone.
        let button = home.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'stop' AND NOT label CONTAINS[c] 'stopwatch'")).firstMatch
        let target = button.exists ? button : stop
        print("Stopping with: \(target.debugDescription)")
        for _ in 0..<3 where target.exists { target.tap(); sleep(3) }
        picture("after-stop")
        app.activate()
        let off = expectation(for: NSPredicate(format: "value == '0'"), evaluatedWith: toggle)
        let r = XCTWaiter().wait(for: [off], timeout: 30)
        picture("stopped")
        XCTAssertEqual(r, .completed, "the switch stayed on")
    }

    /// The flat pages: every tab, light and dark, then Helvetica, any colour, and most things hidden.
    func testFlatPages() {
        for tab in ["world", "alarms", "stopwatch", "timers"] {
            launch(["-demo", "-tab", tab])
            sleep(4); picture("flat-\(tab)")
        }
        for tab in ["alarms", "timers"] {
            launch(["-demo", "-tab", tab, "-face", "helvetica", "-accent", "#FF3B30", "-hidden", "nightstand,plan,sleep,sounds,check,intervals,speak,recents,routines,countdowns"])
            sleep(4); picture("lean-\(tab)")
        }
        launch(["-demo", "-tab", "world", "-hidden", "world,stopwatch", "-face", "helvetica"])
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 20), "Settings must stay in reach with World Clock hidden")
        app.buttons["Settings"].tap()
        waitFor("Accent Color"); picture("settings-helvetica")
        app.swipeUp(); sleep(1); picture("settings-show")
    }

    private func launch(_ arguments: [String]) {
        app.terminate()
        app.launchArguments = arguments
        app.launch()
        // The first page that wants alarms asks once. Left alone, the next test starts the app over and iOS takes that as a no for good.
        guard !Self.asked, arguments.contains(where: { ["alarms", "timers"].contains($0) }) else { return }
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 30) { allow.tap(); Self.asked = true }
    }

    /// One whole snapshot every few seconds: a live query times out on a slow CI simulator.
    @discardableResult
    private func waitFor(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        var screen = ""
        for _ in 0..<15 {
            sleep(3)
            if let now = try? app.snapshot() { screen = labels(in: now).joined(separator: " | ") }
            if screen.contains(text) { return screen }
        }
        picture("missing")
        XCTFail("\(text) missing from: \(screen)", file: file, line: line)
        return screen
    }

    private func picture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func labels(in element: XCUIElementSnapshot) -> [String] {
        (element.label.isEmpty ? [] : [element.label]) + element.children.flatMap { labels(in: $0) }
    }
}
