import XCTest
@testable import QueVer

final class GeminiTests: XCTestCase {
    func testParsesProposedTitlesAndReview() throws {
        let proposed = try GeminiSearch.parseTitles(
            #"```json {"reply":"Vale","titles":[{"title":"Dune","year":2021},{"title":"Alien","year":1979}]} ```"#)
        XCTAssertEqual(proposed.reply, "Vale")
        XCTAssertEqual(proposed.titles.map(\.title), ["Dune", "Alien"])
        XCTAssertEqual(proposed.titles.compactMap(\.year), [2021, 1979])

        let review = try GeminiSearch.parseReview(#"{"reply":"Estas","ids":["b","a"]}"#)
        XCTAssertEqual(review.ids, ["b", "a"])
    }

    func testPickPrefersExactTitleAndYear() {
        let found = [
            Film(id: "a", title: "Dune", year: 1984),
            Film(id: "b", title: "Dune", year: 2021),
            Film(id: "c", title: "Dune: Parte dos", year: 2024)
        ]
        XCTAssertEqual(GeminiSearch.pick(.init(title: "Dune", year: 2021), from: found)?.id, "b")
        XCTAssertEqual(GeminiSearch.pick(.init(title: "Otra", year: 2024), from: found)?.id, "c")
    }
}
