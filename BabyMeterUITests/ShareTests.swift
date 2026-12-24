import XCTest

/// Drives the real iPhone share sheet in the Simulator: finds BabyMeter in it, saves, and checks the app filed it.
final class ShareTests: XCTestCase {
    private func start(_ how: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        let lang = ProcessInfo.processInfo.environment["BM_LANG"] ?? "ar"
        app.launchArguments = ["-BMDemo", "memories", "-BMDemoScreen", "shareout", "-BMFilm", how, "-BMIntake",
                               "-AppleLanguages", "(\(lang))", "-AppleLocale", lang == "ar" ? "ar_US" : "en_US"]
        app.launchEnvironment["BM_PHOTOS"] = ProcessInfo.processInfo.environment["BM_PHOTOS"] ?? ""
        app.launchEnvironment["BM_VIDEO"] = ProcessInfo.processInfo.environment["BM_VIDEO"] ?? ""
        app.launch()
        return app
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        if let folder = ProcessInfo.processInfo.environment["BM_OUT"] {
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
        }
    }

    private func openInBabyMeter(_ app: XCUIApplication) {
        XCTAssertTrue(app.buttons["demo.share"].waitForExistence(timeout: 30))
        sleep(4) // the app tells the sheet about the baby
        app.buttons["demo.share"].tap()
        let icon = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'BabyMeter' AND (elementType == 9 OR elementType == 75)")).firstMatch
        if !icon.waitForExistence(timeout: 20) { keep("share-sheet-missing"); print(app.debugDescription) }
        keep("share-sheet")
        XCTAssertTrue(icon.exists, "BabyMeter isn't in the share sheet")
        icon.tap()
        XCTAssertTrue(app.buttons["share.save"].waitForExistence(timeout: 30), "The form didn't open")
        sleep(4)
    }

    func testMoment() {
        let app = start("three")
        openInBabyMeter(app)
        keep("share-moment")
        let before = app.staticTexts["demo.count"].label
        app.buttons["share.save"].tap()
        sleep(1)
        keep("share-saved")
        sleep(4)
        app.buttons["demo.file"].tap()
        sleep(5)
        keep("share-filed")
        print("COUNTS moment:", before, "->", app.staticTexts["demo.count"].label)
        XCTAssertNotEqual(before, app.staticTexts["demo.count"].label, "Nothing was filed")
    }

    /// A video saved as a first: a still in the Firsts Book and the video in Moments.
    func testVideoAsFirst() {
        let app = start("video")
        openInBabyMeter(app)
        app.buttons["share.first"].firstMatch.tap()
        sleep(1)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'share.first.' AND identifier != 'share.first.custom'")).firstMatch.tap()
        sleep(1)
        keep("share-video")
        let before = app.staticTexts["demo.count"].label
        app.buttons["share.save"].tap()
        sleep(5)
        app.buttons["demo.file"].tap()
        let changed = NSPredicate(format: "label != %@", before)
        let filed = expectation(for: changed, evaluatedWith: app.staticTexts["demo.count"])
        let result = XCTWaiter().wait(for: [filed], timeout: 90)
        keep("share-video-filed")
        print("VIDEO filed:", result == .completed)
        print("COUNTS video:", before, "->", app.staticTexts["demo.count"].label)
        XCTAssertNotEqual(before, app.staticTexts["demo.count"].label, "Nothing was filed")
    }

    /// The free plan with its five photos used: the sheet explains and saves nothing.
    func testFreeLimit() {
        let app = start("free")
        openInBabyMeter(app)
        keep("share-free")
        XCTAssertFalse(app.buttons["share.save"].isEnabled)
    }

    func testFirst() {
        let app = start("one")
        openInBabyMeter(app)
        app.buttons["share.first"].firstMatch.tap()
        sleep(1)
        keep("share-first")
        app.buttons["share.first.steps"].firstMatch.exists ? app.buttons["share.first.steps"].firstMatch.tap()
            : app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'share.first.' AND identifier != 'share.first.custom'")).firstMatch.tap()
        sleep(1)
        keep("share-first-chosen")
        let before = app.staticTexts["demo.count"].label
        app.buttons["share.save"].tap()
        sleep(5)
        app.buttons["demo.file"].tap()
        sleep(5)
        print("COUNTS first:", before, "->", app.staticTexts["demo.count"].label)
        XCTAssertNotEqual(before, app.staticTexts["demo.count"].label, "Nothing was filed")
    }
}
