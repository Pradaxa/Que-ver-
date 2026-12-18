import Foundation

/// Búsqueda por descripción con la clave de Gemini guardada en Ajustes,
/// con la misma lógica que la web: Gemini propone candidatos, el catálogo
/// JustWatch completa las fichas y Gemini revisa la lista final usando
/// solo los datos reales del catálogo de España.
enum GeminiSearch {
    struct Candidate: Decodable, Equatable {
        let title: String
        let year: Int?
    }
    struct TitlesOut: Decodable {
        let reply: String
        let titles: [Candidate]
    }
    struct ReviewOut: Decodable {
        let reply: String
        let ids: [String]
    }
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    // Mismo orden de preferencia que la web.
    private static let preferredModels = [
        "models/gemini-3.6-flash",
        "models/gemini-3.8-flash",
        "models/gemini-flash-latest"
    ]

    static func search(description: String, key: String, catalog: any FilmCatalog,
                       selectedServices: Set<String>,
                       status: @escaping (String) -> Void) async throws -> (reply: String, films: [Film]) {
        status("1/3 · Gemini está preparando candidatos…")
        let today = String(ISO8601DateFormatter().string(from: Date()).prefix(10))
        let platforms = Service.es.filter { selectedServices.contains($0.id) }.map(\.name)
        let platformText = platforms.isEmpty ? "sin plataformas marcadas" : platforms.joined(separator: ", ")
        let prompt = """
        Hoy es \(today). Eres un experto en cine y series en España. \
        La petición del usuario es \(description.debugDescription). \
        Plataformas del usuario: \(platformText). Interpreta TODOS sus criterios. \
        Devuelve una introducción breve y hasta 15 candidatos. \
        Si pide terror, SOLO Terror/Horror; si pide comedia, SOLO Comedia/Comedy. \
        Si pide películas no incluyas series, y al revés. Respeta fechas y plataformas. \
        JSON obligatorio {"reply":"breve","titles":[{"title":"título en España","year":2000}]}.
        """
        let proposed = try parseTitles(try await generate(key: key, prompt: prompt))
        try Task.checkCancellation()

        status("2/3 · Buscando fichas en el catálogo…")
        var films: [Film] = []
        for candidate in proposed.titles.prefix(25) {
            try Task.checkCancellation()
            guard let found = try? await catalog.search(candidate.title),
                  let pick = pick(candidate, from: found),
                  !films.contains(where: { $0.id == pick.id }) else { continue }
            films.append(pick)
        }
        guard !films.isEmpty else {
            throw Failure(message: "No he podido encontrar las fichas en el catálogo de España")
        }
        try Task.checkCancellation()

        status("3/3 · Gemini está revisando su lista…")
        let facts: [[String: Any]] = films.map { film in
            ["id": film.id, "title": film.title, "year": film.year ?? 0,
             "type": film.filmKind, "genres": film.genres ?? [],
             "imdb": film.imdb ?? 0, "plats": film.services.map(\.name)]
        }
        let factsJSON = String(data: (try? JSONSerialization.data(withJSONObject: facts)) ?? Data("[]".utf8),
                               encoding: .utf8) ?? "[]"
        let reviewPrompt = """
        Petición original: \(description.debugDescription). \
        Plataformas del usuario: \(platformText). \
        Selecciona la lista FINAL usando EXCLUSIVAMENTE ids de estos datos del catálogo de España: \(factsJSON). \
        Cumple género, fechas, tipo, plataforma y cantidad pedida. Sin cantidad, hasta 10. \
        Devuelve SOLO JSON {"reply":"introducción breve","ids":["id"]}.
        """
        if let review = try? parseReview(try await generate(key: key, prompt: reviewPrompt)) {
            let selected = review.ids.compactMap { id in films.first { $0.id == id } }
            if !selected.isEmpty { return (review.reply, selected) }
        }
        return (proposed.reply, Array(films.prefix(10)))
    }

    static func pick(_ candidate: Candidate, from found: [Film]) -> Film? {
        let key = PastedTitle.titleKey(candidate.title)
        let exact = found.filter { PastedTitle.titleKey($0.title) == key }
        if let hit = exact.first(where: { candidate.year == nil || $0.year == candidate.year }) { return hit }
        if let hit = found.first(where: { candidate.year != nil && $0.year == candidate.year }) { return hit }
        return exact.first ?? found.first
    }

    static func parseTitles(_ text: String) throws -> TitlesOut {
        guard let out = try? JSONDecoder().decode(TitlesOut.self, from: Data(jsonText(text).utf8)),
              !out.titles.isEmpty else {
            throw Failure(message: "Gemini ha respondido sin candidatos")
        }
        return out
    }

    static func parseReview(_ text: String) throws -> ReviewOut {
        guard let out = try? JSONDecoder().decode(ReviewOut.self, from: Data(jsonText(text).utf8)) else {
            throw Failure(message: "Gemini ha respondido sin revisión")
        }
        return out
    }

    private static func jsonText(_ text: String) -> String {
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned.replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}"), start <= end {
            return String(cleaned[start...end])
        }
        return cleaned
    }

    private static func models(key: String) async throws -> [String] {
        var request = URLRequest(url: URL(string: "https://generativelanguage.googleapis.com/v1beta/models")!)
        request.timeoutInterval = 20
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw Failure(message: "Google ha rechazado la clave o la petición")
        }
        let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let available = (object?["models"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        let found = preferredModels.filter { available.contains($0) }
        guard !found.isEmpty else {
            throw Failure(message: "Tu clave no tiene ningún modelo de texto disponible")
        }
        return found
    }

    private static func generate(key: String, prompt: String) async throws -> String {
        var last: Error = Failure(message: "Gemini no responde")
        for model in try await models(key: key) {
            do {
                var request = URLRequest(
                    url: URL(string: "https://generativelanguage.googleapis.com/v1beta/\(model):generateContent")!)
                request.httpMethod = "POST"
                request.timeoutInterval = 45
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
                request.httpBody = try JSONSerialization.data(withJSONObject: [
                    "contents": [["role": "user", "parts": [["text": prompt]]]],
                    "generationConfig": ["responseMimeType": "application/json",
                                         "temperature": 0.2, "maxOutputTokens": 8192]
                ])
                let (data, response) = try await URLSession.shared.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 429 {
                    throw Failure(message: "Gemini ha alcanzado la cuota de tu clave. Espera un minuto.")
                }
                guard code == 200 else { throw Failure(message: "Gemini \(code)") }
                let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
                let candidate = (object?["candidates"] as? [[String: Any]])?.first
                let parts = (candidate?["content"] as? [String: Any])?["parts"] as? [[String: Any]]
                if let text = parts?.compactMap({ $0["text"] as? String }).first(where: { !$0.isEmpty }) {
                    return text
                }
                throw Failure(message: "Gemini ha respondido sin resultado")
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                last = error
            }
        }
        throw last
    }
}
