import XCTest
@testable import QueVer

final class BackupTests: XCTestCase {
    @MainActor func testImportsAndExportsWebListsWithoutCredentials() throws {
        let mock = #"""
        {
          "app":"que-ver","v":103,"date":"2026-12-01T12:00:00Z",
          "data":{
            "qv-store-v1":{
              "pendientes":{},
              "vistas":{"test1":{"id":"test1","title":"Título inventado","imdb":"7.6","watchedAt":1796126400000}},
              "pendTemps":{"test2":{"id":"test2","title":"Serie inventada","type":"show","temps":[2],"tempsLola":[2]}}
            },
            "qv-settings-v1":{"geminiKey":"fake-not-a-real-key","platforms":["fil"],"topPlat":"fil","topKind":"show"},
            "mg-theme":"light"
          }
        }
        """#
        let library = Library(useSimulatorFixture: true)
        try library.importFile(Data(mock.utf8))
        let watched = try XCTUnwrap(library.watched.first)
        XCTAssertEqual(watched.title, "Título inventado")
        XCTAssertEqual(watched.imdb, 7.6)
        XCTAssertTrue(watched.month.contains("2026"))
        let series = try XCTUnwrap(library.pending("lola").first)
        XCTAssertEqual(library.pendingSeasons(series), [2])
        XCTAssertEqual(library.lolaSeasons(series), [2])
        XCTAssertTrue(library.pending("all").isEmpty)
        XCTAssertEqual(library.topService, "fil")
        XCTAssertEqual(library.theme, "light")
        let copy = try library.exportFile()
        let text = String(decoding: copy, as: UTF8.self)
        XCTAssertFalse(text.contains("geminiKey"))
        XCTAssertFalse(text.contains("fake-not-a-real-key"))
        let fresh = Library(useSimulatorFixture: true)
        try fresh.importFile(copy)
        XCTAssertEqual(fresh.watched, library.watched)
        XCTAssertEqual(fresh.pending("lola"), library.pending("lola"))
    }
    func testRespondedTitlesKeepOrderAndIgnoreProse() {
        let text = """
        Tendrías estas opciones:
        1. **Órbita de papel** (2025)
        - [El mapa del viento](https://example.test) (2024)
        | Título | Año |
        | --- | --- |
        | 3 | La última luz (2023) | Drama |
        4. **Órbita de papel** (2025)
        """
        let result = PastedTitle.extract(from: text)
        XCTAssertEqual(result.map(\.name), ["Órbita de papel", "El mapa del viento", "La última luz"])
        XCTAssertEqual(result.compactMap(\.year), [2025, 2024, 2023])
    }
    func testPlatformMarksMapOnlyKnownServiceIDs() {
        XCTAssertEqual(Service.es.compactMap { PlatformMark.assetName(for: $0.id) }.count, 7)
        XCTAssertEqual(PlatformMark.assetName(for: "nfa"), "PlatformMark-nfx")
        XCTAssertEqual(PlatformMark.assetName(for: "fip"), "PlatformMark-fil")
        for id in ["all", "none", "lola", "unknown-package"] {
            XCTAssertNil(PlatformMark.assetName(for: id))
        }
    }
    func testPasteRecognizesYearsInTablesAndDetectsOverflow() {
        let table = """
        | Puesto | Título | Año |
        | :---: | --- | ---: |
        | 1. | La bruma | 2024 |
        | 2 | La bruma | 1999 |
        | 1999 | 2022 |
        """
        let result = PastedTitle.extract(from: table)
        XCTAssertEqual(result.map(\.displayName), ["La bruma (2024)", "La bruma (1999)", "1999 (2022)"])
        let overflow = (1...55).map { "\($0). Título de prueba \($0)" }.joined(separator: "\n")
        XCTAssertEqual(PastedTitle.extract(from: overflow).count, PastedTitle.maximumCount + 1)
    }
    @MainActor func testInvalidBackupDoesNotChangeLists() throws {
        let library = Library(useSimulatorFixture: true)
        let original = library.watched
        XCTAssertThrowsError(try library.importFile(Data(#"{"app":"other","data":{}}"#.utf8)))
        XCTAssertEqual(library.watched, original)
    }
    @MainActor func testMarkingWatchedClearsPendingSeasonAndCompanion() throws {
        let library = Library(useSimulatorFixture: true)
        let series = try XCTUnwrap(library.pending("lola").first)
        XCTAssertEqual(library.pendingSeasons(series), [2])
        library.mark(series, "seen")
        XCTAssertTrue(library.isWatched(series))
        XCTAssertFalse(library.withLola(series))
        XCTAssertTrue(library.pendingSeasons(series).isEmpty)
    }

    func testJustWatchMappingBuildsPosterAndCanonicalOffers() throws {
        let json = #"""
        {"id":"tm305113","objectType":"MOVIE",
         "content":{"title":"Dune","posterUrl":"/poster/357103082/{profile}/dune-2021.{format}",
                    "originalReleaseYear":2021,"genres":[{"translation":"Ciencia ficción"}],
                    "credits":[{"role":"DIRECTOR","name":"Denis Villeneuve"}],
                    "scoring":{"imdbScore":8.0}},
         "offers":[{"monetizationType":"FLATRATE","package":{"shortName":"nfa","clearName":"Netflix"}},
                   {"monetizationType":"RENT","package":{"shortName":"prv","clearName":"Amazon Prime Video"}},
                   {"monetizationType":"FLATRATE","package":{"shortName":"xyz","clearName":"Otra"}}]}
        """#
        let node = try JSONDecoder().decode(JustWatchCatalog.Node.self, from: Data(json.utf8))
        let film = JustWatchCatalog.film(node)
        XCTAssertEqual(film.title, "Dune")
        XCTAssertEqual(film.posterBig, "https://images.justwatch.com/poster/357103082/s592/dune-2021.webp")
        XCTAssertEqual(Film.trustedMedia(film.posterBig)?.host, "images.justwatch.com")
        XCTAssertEqual(film.services.map(\.id), ["nfx"])
        XCTAssertEqual(film.imdb, 8.0)
        XCTAssertEqual(JustWatchCatalog.aliases(for: "fil"), ["fil", "fip"])
    }
    func testDiscProjectionDampensNearSettledPositions() {
        XCTAssertEqual(DiscDragPhysics.slot, 124)
        XCTAssertEqual(DiscDragPhysics.visualPosition(0), 0, accuracy: 0.0001)
        XCTAssertEqual(DiscDragPhysics.visualPosition(0.5), 0.5, accuracy: 0.0001)
        XCTAssertEqual(DiscDragPhysics.visualPosition(1), 1, accuracy: 0.0001)
        XCTAssertLessThan(DiscDragPhysics.visualPosition(0.2), 0.2)
        XCTAssertEqual(DiscDragPhysics.visualPosition(-0.2), -DiscDragPhysics.visualPosition(0.2), accuracy: 0.0001)
    }

}
