import XCTest

final class QueVerTests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }
    func testCarouselMovesAndOpensTheSelectedFilm() {
        let app = launch()
        app.buttons["tab-top"].tap()
        let title = app.staticTexts["current-film"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Órbita de papel")
        XCTAssertLessThan(app.buttons["open-film"].frame.maxY, app.buttons["tab-top"].frame.minY)
        snapshot(app, "02-Top10-initial")
        let carousel = app.descendants(matching: .any)["disc-carousel"].firstMatch
        XCTAssertTrue(carousel.exists)
        let right = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.55))
        let left = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.55))
        right.press(forDuration: 0.08, thenDragTo: left, withVelocity: .slow, thenHoldForDuration: 0.16)
        expectation(for: NSPredicate(format: "label != %@", "Órbita de papel"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        let selected = title.label
        snapshot(app, "03-Top10-after-swipe")
        app.buttons["open-film"].tap()
        XCTAssertTrue(app.navigationBars["Ficha"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[selected].exists)
        snapshot(app, "04-Ficha")
        app.navigationBars["Ficha"].buttons.firstMatch.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        left.press(forDuration: 0.08, thenDragTo: right, withVelocity: .slow, thenHoldForDuration: 0.16)
        expectation(for: NSPredicate(format: "label == %@", "Órbita de papel"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        snapshot(app, "10-Top10-swipe-back")

        // Hold each partial drag long enough to capture the actual live projection
        // even if simctl's variable-frame-rate recording drops the fast frames.
        let halfLeft = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.51, dy: 0.55))
        let halfRight = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.46, dy: 0.55))
        XCTContext.runActivity(named: "Midpoint video: advancing") { _ in
            right.press(forDuration: 0.14, thenDragTo: halfLeft, withVelocity: .slow, thenHoldForDuration: 2.6)
        }
        if title.label == "Órbita de papel" {
            right.press(forDuration: 0.08, thenDragTo: left, withVelocity: .slow, thenHoldForDuration: 0.16)
        }
        expectation(for: NSPredicate(format: "label == %@", "La última luz"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        snapshot(app, "11-Forward-hold-settled")
        XCTContext.runActivity(named: "Midpoint video: returning") { _ in
            left.press(forDuration: 0.14, thenDragTo: halfRight, withVelocity: .slow, thenHoldForDuration: 2.6)
        }
        if title.label != "Órbita de papel" {
            left.press(forDuration: 0.08, thenDragTo: right, withVelocity: .slow, thenHoldForDuration: 0.16)
        }
        expectation(for: NSPredicate(format: "label == %@", "Órbita de papel"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        snapshot(app, "12-Reverse-hold-settled")
    }
    func testSearchByTitleShowsAResult() {
        let app = launch()
        snapshot(app, "01-Buscar")
        let input = app.textFields["search-field"]
        XCTAssertTrue(input.exists)
        input.tap()
        input.typeText("mapa\n")
        let selected = app.staticTexts["current-film"]
        XCTAssertTrue(selected.waitForExistence(timeout: 5))
        XCTAssertEqual(selected.label, "El mapa del viento")
        app.buttons["open-film"].tap()
        XCTAssertTrue(app.staticTexts["Temporadas"].waitForExistence(timeout: 5))
        snapshot(app, "05-Temporadas")
    }
    func testWatchedMonthsAndSettings() {
        let app = launch()
        app.buttons["tab-lists"].tap()
        app.buttons["Vistas"].tap()
        let title = app.staticTexts["current-film"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Órbita de papel")
        XCTAssertTrue(app.descendants(matching: .any)["visible-months"].firstMatch.exists)
        snapshot(app, "06-Vistas")
        app.buttons["tab-settings"].tap()
        XCTAssertTrue(app.buttons["Exportar"].exists)
        XCTAssertTrue(app.buttons["Importar"].exists)
        snapshot(app, "07-Ajustes")
        app.buttons["Claro"].tap()
        let appearanceSettled = expectation(description: "The color scheme transition has ended")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { appearanceSettled.fulfill() }
        wait(for: [appearanceSettled], timeout: 2)
        snapshot(app, "08-Ajustes-claro")
    }
    func testDevicePathNeverShowsSyntheticTitles() {
        let app = launch(useFixtures: false)
        XCTAssertFalse(app.staticTexts["Simulación"].exists)
        app.buttons["tab-top"].tap()
        XCTAssertTrue(app.staticTexts["Catálogo en directo no conectado"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Órbita de papel"].exists)
    }
    private func launch(useFixtures: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["QUEVER_TEST_FIXTURE"] = useFixtures ? "1" : "0"
        app.launch()
        return app
    }
    private func snapshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
