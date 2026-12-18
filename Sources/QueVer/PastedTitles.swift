import Foundation

struct PastedTitle: Equatable {
    static let maximumCount = 50
    static let maximumCharacters = 100_000
    let name: String
    let year: Int?

    var displayName: String { year.map { "\(name) (\($0))" } ?? name }

    static func titleKey(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_ES"))
            .replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func extract(from text: String) -> [Self] {
        let candidateMark = #"^\s*(?:#{1,6}\s*)?(?:\d+[.)]\s*|[-*•]\s+)"#
        let parentheticYear = #"\(\s*((?:18|19|20)\d{2})\s*\)"#
        let heading = #"^\s*#{1,6}\s+"#
        let ignored = #"^(?:nota|a[nñ]o|g[eé]nero|director|sinopsis|por qu[eé]|IMDb|ranking|puesto|posici[oó]n|n[uú]mero|resumen|conclusi[oó]n|recomendaciones?|t[ií]tulo|pel[ií]cula|serie)\s*:?$"#
        var seen = Set<String>()
        var result: [Self] = []
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            var year = capture(parentheticYear, line).flatMap(Int.init)
            var name: String
            let bold = capture(#"\*\*([^*]+)\*\*"#, line)
            if line.contains("|") {
                var cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                guard cells.count >= 2 else { continue }
                let rank = #"^\d{1,2}[.)]?$"#
                if cells.count > 2, cells[0].range(of: rank, options: .regularExpression) != nil { cells.removeFirst() }
                name = cells[0]
                if year == nil {
                    year = cells.dropFirst().compactMap { capture(#"^\s*((?:18|19|20)\d{2})\s*$"#, $0).flatMap(Int.init) }.first
                }
            } else if let bold, line.hasPrefix("**") || line.range(of: candidateMark, options: .regularExpression) != nil || year != nil {
                name = bold
            } else if line.range(of: candidateMark, options: .regularExpression) != nil || line.range(of: heading, options: .regularExpression) != nil || year != nil {
                name = line.replacingOccurrences(of: candidateMark, with: "", options: .regularExpression)
                    .replacingOccurrences(of: heading, with: "", options: .regularExpression)
            } else { continue }
            name = name.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
                .replacingOccurrences(of: #"\*\*|__|`"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: parentheticYear + #".*$"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"\s*[-:|]\s*(?:IMDb|nota|puntuaci[oó]n|g[eé]nero|director)\b.*$"#, with: "", options: [.regularExpression, .caseInsensitive])
                .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'.:;“”")))
            guard (2...160).contains(name.count), name.range(of: ignored, options: [.caseInsensitive, .regularExpression]) == nil,
                  name.range(of: #"^[\-:]+$"#, options: .regularExpression) == nil else { continue }
            let key = titleKey(name) + ":" + (year.map(String.init) ?? "")
            if seen.insert(key).inserted { result.append(Self(name: name, year: year)) }
            if result.count > maximumCount { break }
        }
        return result
    }
    private static func capture(_ pattern: String, _ text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
}
