import XCTest

final class QueVerTests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }
    func testCarouselMovesAndOpensTheSelectedFilm() {
        let app = launch()
        tab(app, "Top 10").tap()
        let title = app.staticTexts["current-film"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Órbita de papel")
        XCTAssertTrue(app.tabBars.firstMatch.exists)
        let card = app.descendants(matching: .any)["disc-summary"].firstMatch
        XCTAssertTrue(card.exists)
        let initialCard = card.frame
        XCTAssertLessThan(app.buttons["open-film"].frame.maxY, tab(app, "Top 10").frame.minY)
        let platformNames = [("nfx", "Netflix"), ("mxx", "HBO Max"), ("dnp", "Disney+"), ("sst", "SkyShowtime"),
                             ("prv", "Prime Video"), ("mp9", "Movistar+"), ("fil", "Filmin")]
        for (id, name) in platformNames {
            let chip = app.buttons["platform-option-\(id)"].firstMatch
            XCTAssertTrue(chip.exists, name)
            XCTAssertEqual(chip.label, name)
        }
        let all = app.descendants(matching: .any)
        for id in ["nfx", "mxx", "dnp", "sst", "prv", "mp9", "fil"] {
            let mark = all["platform-summary-\(id)"].firstMatch
            XCTAssertTrue(mark.exists, id)
            XCTAssertLessThan(mark.frame.maxX, app.frame.maxX, id)
        }
        snapshot(app, "02-Top10-initial")
        let carousel = app.descendants(matching: .any)["disc-carousel"].firstMatch
        XCTAssertTrue(carousel.exists)
        XCTAssertFalse(app.staticTexts["top-platform"].exists)
        let selectedChip = app.buttons.matching(NSPredicate(format: "identifier == %@ AND selected == YES", "platform-option-nfx")).firstMatch
        XCTAssertTrue(selectedChip.exists)
        XCTAssertGreaterThan(carousel.frame.minY, selectedChip.frame.maxY)
        XCTAssertLessThan(carousel.frame.maxY, app.buttons["open-film"].frame.minY)
        let right = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.55))
        let left = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.55))
        right.press(forDuration: 0.08, thenDragTo: left, withVelocity: .slow, thenHoldForDuration: 0.16)
        expectation(for: NSPredicate(format: "label != %@", "Órbita de papel"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        let selected = title.label
        XCTAssertEqual(selected, "La última luz", "El gesto se detiene en la carátula contigua")
        XCTAssertTrue(app.staticTexts["Sin suscripción ahora"].exists)
        XCTAssertEqual(card.frame.height, initialCard.height, accuracy: 1)
        XCTAssertEqual(card.frame.minY, initialCard.minY, accuracy: 1)
        snapshot(app, "03-Top10-after-swipe")
        app.buttons["open-film"].tap()
        XCTAssertTrue(app.navigationBars["Ficha"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[selected].exists)
        snapshot(app, "04-Ficha")
        app.navigationBars["Ficha"].buttons.firstMatch.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        returnToFirst(title: title, from: left, to: right)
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
        XCTAssertNotEqual(title.label, "Órbita de papel", "A gesture toward later titles should leave the first title")
        snapshot(app, "11-Forward-hold-settled")
        XCTContext.runActivity(named: "Midpoint video: returning") { _ in
            left.press(forDuration: 0.14, thenDragTo: halfRight, withVelocity: .slow, thenHoldForDuration: 2.6)
        }
        returnToFirst(title: title, from: left, to: right)
        snapshot(app, "12-Reverse-hold-settled")
    }
    func testMediaKindSliderAcceptsDragAndTapWithoutMovingCarousel() {
        let app = launch()
        tab(app, "Top 10").tap()
        let films = app.buttons["Películas"]
        let series = app.buttons["Series"]
        let title = app.staticTexts["current-film"]
        XCTAssertTrue(films.waitForExistence(timeout: 5))
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Órbita de papel")
        let start = films.coordinate(withNormalizedOffset: CGVector(dx: 0.57, dy: 0.5))
        let end = series.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.5))
        start.press(forDuration: 0.12, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.16)
        expectation(for: NSPredicate(format: "label == %@", "El mapa del viento"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        snapshot(app, "18-Top10-series-deslizar")
        films.tap()
        expectation(for: NSPredicate(format: "label == %@", "Órbita de papel"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        let carousel = app.descendants(matching: .any)["disc-carousel"].firstMatch
        let right = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.55))
        let left = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.55))
        right.press(forDuration: 0.08, thenDragTo: left, withVelocity: .slow, thenHoldForDuration: 0.16)
        expectation(for: NSPredicate(format: "label != %@", "Órbita de papel"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(films.isSelected)
        XCTAssertFalse(series.isSelected)
    }
    func testPastedResponseReviewsBeforeLoadingAndKeepsOrder() {
        let app = launch(includePasteFixture: true)
        app.buttons["Por descripción"].tap()
        app.buttons["Pegar respuesta"].tap()
        XCTAssertTrue(app.buttons["paste-native"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["paste-load"].exists)
        app.buttons["paste-test-fixture"].tap()
        let first = app.descendants(matching: .any)["paste-preview-1"].firstMatch
        let second = app.descendants(matching: .any)["paste-preview-2"].firstMatch
        let third = app.descendants(matching: .any)["paste-preview-3"].firstMatch
        let fourth = app.descendants(matching: .any)["paste-preview-4"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(first.label.contains("El mapa del viento"))
        XCTAssertTrue(second.label.contains("Título sin ficha de prueba"))
        XCTAssertTrue(third.label.contains("La última luz"))
        XCTAssertTrue(fourth.label.contains("Órbita de papel"))
        XCTAssertLessThan(first.frame.midY, second.frame.midY)
        XCTAssertLessThan(second.frame.midY, third.frame.midY)
        XCTAssertLessThan(third.frame.midY, fourth.frame.midY)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "introducción de prueba")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts["current-film"].exists)
        snapshot(app, "13-Pegado-revision-previa")
        app.buttons["paste-load"].tap()
        let selected = app.staticTexts["current-film"]
        XCTAssertTrue(selected.waitForExistence(timeout: 5))
        XCTAssertEqual(selected.label, "El mapa del viento")
        XCTAssertTrue(app.buttons["paste-result-count"].label.contains("3 de 4"))
        snapshot(app, "14-Pegado-fichas-en-orden")
        let carousel = app.descendants(matching: .any)["disc-carousel"].firstMatch
        let start = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.64, dy: 0.55))
        let end = carousel.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.55))
        start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.16)
        expectation(for: NSPredicate(format: "label == %@", "La última luz"), evaluatedWith: selected)
        waitForExpectations(timeout: 5)
        snapshot(app, "15-Pegado-segunda-ficha-confirmada")
        app.buttons["paste-result-count"].tap()
        XCTAssertTrue(app.staticTexts["Título sin ficha de prueba (2020)"].waitForExistence(timeout: 5))
        snapshot(app, "16-Pegado-ficha-no-confirmada")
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
    func testExpandedMovieShowsAllProvidersAndFullCredits() {
        let app = launch()
        tab(app, "Top 10").tap()
        XCTAssertTrue(app.buttons["open-film"].waitForExistence(timeout: 5))
        app.buttons["open-film"].tap()
        XCTAssertTrue(app.navigationBars["Ficha"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Órbita de papel"].exists)
        XCTAssertEqual(app.staticTexts["detail-metadata"].label, "2025 · Película · Aventura · Ciencia ficción · Misterio")
        let all = app.descendants(matching: .any)
        XCTAssertTrue(all["detail-rating"].firstMatch.label.contains("IMDb"))
        XCTAssertTrue(all["detail-rating"].firstMatch.label.contains("7.8") || all["detail-rating"].firstMatch.label.contains("7,8"))
        XCTAssertEqual(app.staticTexts["detail-availability"].label, "Dónde verla")
        for id in ["nfx", "mxx", "dnp", "sst", "prv", "mp9", "fil"] {
            let provider = all["detail-provider-\(id)"].firstMatch
            XCTAssertTrue(provider.exists, id)
            XCTAssertLessThanOrEqual(provider.frame.maxX, app.frame.maxX, id)
        }
        XCTAssertFalse(app.staticTexts["Temporadas"].exists)
        XCTAssertTrue(app.staticTexts["Dirección"].exists)
        XCTAssertTrue(app.staticTexts["Nora Varela"].exists)
        XCTAssertTrue(app.staticTexts["Reparto principal"].exists)
        XCTAssertTrue(app.staticTexts["Iria Lago, Bruno Vidal, Leo Souto"].exists)
        XCTAssertTrue(app.staticTexts["Sinopsis"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label ENDSWITH %@", "órbitas que aún no existen.")).firstMatch.exists)
        snapshot(app, "21-Ficha-pelicula-completa")
    }
    func testExpandedSeriesFiltersOffersAndTargetsSeasonActions() {
        let app = launch()
        tab(app, "Top 10").tap()
        app.buttons["Series"].tap()
        let title = app.staticTexts["current-film"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "label == %@", "El mapa del viento"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        app.buttons["open-film"].tap()
        XCTAssertTrue(app.navigationBars["Ficha"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["detail-metadata"].label, "2024 · Serie · Misterio · Aventura")
        let all = app.descendants(matching: .any)
        XCTAssertTrue(all["detail-provider-prv"].firstMatch.exists)
        XCTAssertTrue(all["detail-provider-fil"].firstMatch.exists)
        let t1 = app.buttons["detail-season-1"]
        let t2 = app.buttons["detail-season-2"]
        let t3 = app.buttons["detail-season-3"]
        XCTAssertTrue(t1.exists && t2.exists && t3.exists)
        snapshot(app, "22-Ficha-serie-general")
        t2.tap()
        XCTAssertTrue(t2.isSelected)
        XCTAssertEqual(app.staticTexts["detail-availability"].label, "Dónde verla · temporada 2")
        XCTAssertTrue(all["detail-provider-prv"].firstMatch.exists)
        XCTAssertFalse(all["detail-provider-fil"].firstMatch.exists)
        XCTAssertTrue(app.buttons["detail-pending"].isSelected)
        XCTAssertTrue(app.buttons["detail-lola"].isSelected)
        snapshot(app, "23-Ficha-serie-temporada-2")
        t1.tap()
        XCTAssertEqual(app.staticTexts["detail-no-offers"].label, "Sin suscripción ahora")
        XCTAssertFalse(app.buttons["detail-pending"].isSelected)
        app.buttons["detail-pending"].tap()
        XCTAssertTrue(app.buttons["detail-pending"].isSelected)
        XCTAssertEqual(t1.value as? String, "Pendiente")
        t3.tap()
        XCTAssertEqual(app.staticTexts["detail-no-offers"].label, "Sin datos de esta temporada")
        XCTAssertFalse(app.buttons["detail-pending"].isSelected)
        t3.tap()
        XCTAssertFalse(t3.isSelected)
        XCTAssertEqual(app.staticTexts["detail-availability"].label, "Dónde verla")
        XCTAssertTrue(all["detail-provider-fil"].firstMatch.exists)
        XCTAssertFalse(app.buttons["detail-pending"].isSelected)
        app.scrollViews["detail-scroll"].swipeUp()
        XCTAssertTrue(app.staticTexts["Vega Castro"].exists)
        XCTAssertTrue(app.staticTexts["Aina Ríos, Hugo Paz, Mara Font"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label ENDSWITH %@", "una desaparición sin resolver.")).firstMatch.exists)
        snapshot(app, "24-Ficha-serie-creditos-sinopsis")
    }
    func testWatchedMonthsAndSettings() {
        let app = launch()
        tab(app, "Mi lista").tap()
        app.buttons["Vistas"].tap()
        let title = app.staticTexts["current-film"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Órbita de papel")
        XCTAssertTrue(app.descendants(matching: .any)["visible-months"].firstMatch.exists)
        snapshot(app, "06-Vistas")
        tab(app, "Ajustes").tap()
        XCTAssertTrue(app.buttons["Exportar"].exists)
        XCTAssertTrue(app.buttons["Importar"].exists)
        let theme = app.descendants(matching: .any)["theme-switch"].firstMatch
        XCTAssertTrue(theme.waitForExistence(timeout: 5))
        XCTAssertTrue(["Activado", "1"].contains(theme.value as? String ?? ""))
        snapshot(app, "07-Ajustes")
        let on = theme.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        let off = theme.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.5))
        on.press(forDuration: 0.08, thenDragTo: off, withVelocity: .slow, thenHoldForDuration: 0.14)
        expectation(for: NSPredicate(format: "value == %@ OR value == %@", "Desactivado", "0"), evaluatedWith: theme)
        waitForExpectations(timeout: 5)
        let appearanceSettled = expectation(description: "The color scheme transition has ended")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { appearanceSettled.fulfill() }
        wait(for: [appearanceSettled], timeout: 2)
        snapshot(app, "08-Ajustes-claro")
        theme.tap()
        expectation(for: NSPredicate(format: "value == %@ OR value == %@", "Activado", "1"), evaluatedWith: theme)
        waitForExpectations(timeout: 5)
        theme.tap()
        expectation(for: NSPredicate(format: "value == %@ OR value == %@", "Desactivado", "0"), evaluatedWith: theme)
        waitForExpectations(timeout: 5)
        tab(app, "Top 10").tap()
        XCTAssertTrue(app.staticTexts["current-film"].waitForExistence(timeout: 5))
        snapshot(app, "17-Top10-logos-claro")
    }
    func testListPickerDragsAndTaps() {
        let app = launch()
        tab(app, "Mi lista").tap()
        let pending = app.buttons["Pendientes"]
        let watched = app.buttons["Vistas"]
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        XCTAssertTrue(watched.exists)
        XCTAssertTrue(pending.isSelected)
        snapshot(app, "41-Mi-lista-pendientes")
        let from = pending.coordinate(withNormalizedOffset: CGVector(dx: 0.56, dy: 0.5))
        let to = watched.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.5))
        from.press(forDuration: 0.12, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.16)
        XCTAssertTrue(watched.isSelected)
        XCTAssertTrue(app.descendants(matching: .any)["visible-months"].firstMatch.waitForExistence(timeout: 5))
        snapshot(app, "42-Mi-lista-vistas")
        pending.tap()
        XCTAssertTrue(pending.isSelected)
    }

    func testGeminiKeyFieldShowsOnlyAMaskAfterSave() {
        let app = launch()
        tab(app, "Ajustes").tap()
        let field = app.secureTextFields["gemini-key-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.placeholderValue, "Clave de Gemini")
        field.tap()
        // Demo library stores only a Boolean; this string cannot reach Keychain or a network.
        field.typeText("demo-mask-only")
        app.buttons["Guardar"].tap()
        XCTAssertTrue(app.staticTexts["Clave de Gemini guardada en este iPhone."].waitForExistence(timeout: 5))
        XCTAssertEqual(field.placeholderValue, "••••••••••••")
        XCTAssertFalse(app.buttons["Guardar"].isEnabled)
        snapshot(app, "43-Clave-guardada-enmascarada")
        app.buttons["Quitar clave"].tap()
        XCTAssertEqual(field.placeholderValue, "Clave de Gemini")
        XCTAssertFalse(app.buttons["Quitar clave"].exists)
    }

    func testRealCatalogTopShowsATitle() {
        let app = launch(useFixtures: false)
        XCTAssertFalse(app.staticTexts["Simulación"].exists)
        tab(app, "Top 10").tap()

        let title = app.staticTexts["current-film"]
        XCTAssertTrue(title.waitForExistence(timeout: 25), "Top 10 no mostró un título real")
        XCTAssertFalse(title.label.isEmpty)
        XCTAssertNotEqual(title.label, "Órbita de papel")
        snapshot(app, "30-Top10-real-justwatch")
    }

    func testRealCatalogSearchShowsDune() {
        // Start a new process on Buscar. Top 10 must not have loaded in this test.
        let app = launch(useFixtures: false)
        XCTAssertFalse(app.staticTexts["Simulación"].exists)
        let input = app.textFields["search-field"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText("Dune\n")

        let title = app.staticTexts["current-film"]
        XCTAssertTrue(title.waitForExistence(timeout: 25), "Buscar no mostró resultados")
        XCTAssertTrue(title.label.localizedStandardContains("Dune"), title.label)
        snapshot(app, "31-Buscar-dune-real")
    }
    private func returnToFirst(title: XCUIElement, from left: XCUICoordinate, to right: XCUICoordinate,
                               file: StaticString = #filePath, line: UInt = #line) {
        // Every committed reverse swipe must move toward the first card.
        let order = ["Órbita de papel", "La última luz", "Círculo de arena", "La ruta del norte", "Una casa en la niebla"]
        for _ in 0..<order.count {
            let before = title.label
            if before == order[0] { return }
            left.press(forDuration: 0.08, thenDragTo: right, withVelocity: .slow, thenHoldForDuration: 0.16)
            let after = title.label
            guard let start = order.firstIndex(of: before), let end = order.firstIndex(of: after), end < start else {
                XCTFail("Reverse swipe did not move toward the first title: \(before) → \(after)", file: file, line: line)
                return
            }
        }
        XCTAssertEqual(title.label, order[0], file: file, line: line)
    }
    private func tab(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.tabBars.buttons[title].firstMatch
    }
    private func launch(useFixtures: Bool = true, includePasteFixture: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["QUEVER_TEST_FIXTURE"] = useFixtures ? "1" : "0"
        if includePasteFixture { app.launchEnvironment["QUEVER_TEST_PASTE"] = "1" }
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
