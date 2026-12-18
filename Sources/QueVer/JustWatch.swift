import Foundation

/// Catálogo real de JustWatch España: GraphQL directo y, si falla, el proxy
/// propio de la web (que-ver.pages.dev/api/jw). Sin claves en el código.
/// De aquí salen carátulas, plataformas, nota IMDb, reparto y sinopsis.
struct JustWatchCatalog: FilmCatalog {
    private static let base = "https://que-ver.pages.dev"
    private static let fields = """
    content(country:$country,language:$language){title fullPath posterUrl originalReleaseYear originalReleaseDate shortDescription genres{shortName translation(language:$language)} externalIds{imdbId} credits{role name} scoring{imdbScore}} offers(country:$country,platform:WEB){monetizationType package{shortName clearName icon}}
    """
    private static var fieldsNoMeta: String {
        "content(country:$country,language:$language){title fullPath posterUrl} ... on Movie {\(fields)} ... on Show {\(fields)}"
    }
    /// Alias de paquete JustWatch por plataforma propia.
    static func aliases(for id: String) -> [String] {
        switch id {
        case "nfx": ["nfx", "nfa"]
        case "fil": ["fil", "fip"]
        default: [id]
        }
    }
    static func canonical(short: String?, clear: String?) -> Service? {
        if let short, let hit = Service.es.first(where: { aliases(for: $0.id).contains(short.lowercased()) }) { return hit }
        let name = (clear ?? "").lowercased()
        if name.contains("netflix") { return Service.es[0] }
        if name.contains("hbo") || name == "max" { return Service.es[1] }
        if name.contains("disney") { return Service.es[2] }
        if name.contains("skyshowtime") { return Service.es[3] }
        if name.contains("movistar") { return Service.es[5] }
        if name.contains("filmin") { return Service.es[6] }
        if name.contains("amazon") || name.contains("prime") { return Service.es[4] }
        return nil
    }

    struct Response: Decodable { let data: DataBox?; let errors: [GraphError]? }
    struct GraphError: Decodable { let message: String }
    struct DataBox: Decodable { let popularTitles: Popular?; let node: Node? }
    struct Popular: Decodable { let edges: [Edge] }
    struct Edge: Decodable { let node: Node }
    struct Node: Decodable {
        let id: String; let objectType: String?; let content: Content?
        let offers: [RawOffer]?; let seasons: [RawSeason]?
    }
    struct RawSeason: Decodable { let content: SeasonContent?; let offers: [RawOffer]? }
    struct SeasonContent: Decodable { let seasonNumber: Int? }
    struct Content: Decodable {
        let title: String?; let posterUrl: String?; let originalReleaseYear: Int?
        let originalReleaseDate: String?; let shortDescription: String?
        let genres: [Genre]?; let externalIds: External?; let credits: [Credit]?; let scoring: Scoring?
    }
    struct Genre: Decodable { let translation: String? }
    struct External: Decodable { let imdbId: String? }
    struct Credit: Decodable { let role: String?; let name: String? }
    struct Scoring: Decodable { let imdbScore: Double? }
    struct RawOffer: Decodable { let monetizationType: String?; let package: Package? }
    struct Package: Decodable { let shortName: String?; let clearName: String?; let icon: String? }

    static func imageURL(_ template: String?, _ profile: String) -> String? {
        guard let template, template.hasPrefix("/") else { return nil }
        return "https://images.justwatch.com" + template
            .replacingOccurrences(of: "{profile}", with: profile)
            .replacingOccurrences(of: "{format}", with: "webp")
    }
    static func offers(_ raw: [RawOffer]?) -> [Offer] {
        var seen = Set<String>(), out: [Offer] = []
        for offer in raw ?? [] where offer.monetizationType == "FLATRATE" {
            guard let short = offer.package?.shortName, !short.lowercased().contains("fubo") else { continue }
            if let mine = canonical(short: short, clear: offer.package?.clearName) {
                if seen.insert(mine.id).inserted { out.append(Offer(id: mine.id, name: mine.name, mine: true)) }
            } else if seen.insert(short).inserted {
                out.append(Offer(id: short, name: offer.package?.clearName ?? short,
                                 icon: imageURL(offer.package?.icon, "s100"), mine: false))
            }
        }
        return out.sorted { ($0.mine == true ? 0 : 1) < ($1.mine == true ? 0 : 1) }
    }
    static func film(_ node: Node) -> Film {
        let content = node.content, credits = content?.credits ?? []
        var seasons: [Season] = []
        for season in node.seasons ?? [] {
            if let number = season.content?.seasonNumber, number > 0 {
                seasons.append(Season(num: number, plats: offers(season.offers)))
            }
        }
        seasons.sort { $0.num < $1.num }
        let directors = credits.filter { $0.role == "DIRECTOR" }.compactMap(\.name)
        let actors = Array(credits.filter { $0.role == "ACTOR" }.compactMap(\.name).prefix(6))
        return Film(
            id: node.id, title: content?.title ?? "",
            type: node.objectType == "SHOW" ? "show" : "movie",
            year: content?.originalReleaseYear, releaseDate: content?.originalReleaseDate,
            poster: imageURL(content?.posterUrl, "s166"), posterBig: imageURL(content?.posterUrl, "s592"),
            genres: (content?.genres ?? []).compactMap(\.translation),
            director: directors.isEmpty ? nil : directors,
            actors: actors.isEmpty ? nil : actors,
            synopsis: content?.shortDescription,
            imdb: content?.scoring?.imdbScore, imdbId: content?.externalIds?.imdbId,
            plats: offers(node.offers), seasonsList: seasons.isEmpty ? nil : seasons,
            seasonCount: seasons.map(\.num).max())
    }

    private func call(query: String, variables: [String: Any]) async throws -> DataBox {
        var last: Error = CatalogUnavailable()
        // Directo primero; el proxy propio de la web como respaldo.
        let endpoints = ["https://apis.justwatch.com/graphql", Self.base + "/api/jw"]
        for attempt in 0..<4 {
            do {
                let endpoint = endpoints[min(attempt, endpoints.count - 1)]
                var request = URLRequest(url: URL(string: endpoint)!)
                request.httpMethod = "POST"; request.timeoutInterval = 20
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                if endpoint.hasPrefix(Self.base) {
                    request.setValue(Self.base, forHTTPHeaderField: "Origin")
                    request.setValue(Self.base + "/", forHTTPHeaderField: "Referer")
                } else {
                    request.setValue("https://www.justwatch.com", forHTTPHeaderField: "Origin")
                    request.setValue("https://www.justwatch.com/", forHTTPHeaderField: "Referer")
                }
                request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 Version/26.0 Mobile/15E148 Safari/604.1",
                                 forHTTPHeaderField: "User-Agent")
                request.httpBody = try JSONSerialization.data(withJSONObject: ["query": query, "variables": variables])
                let (data, response) = try await URLSession.shared.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 429, attempt < 3 {
                    try await Task.sleep(for: .milliseconds(1500 * (attempt + 1))); continue
                }
                guard code == 200 else { throw CatalogUnavailable() }
                let decoded = try JSONDecoder().decode(Response.self, from: data)
                if decoded.errors?.first != nil { throw CatalogUnavailable() }
                guard let box = decoded.data else { throw CatalogUnavailable() }
                return box
            } catch is CancellationError { throw CancellationError() }
            catch {
                last = error
                if attempt == 3 { throw last }
                try await Task.sleep(for: .milliseconds(600 * (attempt + 1)))
            }
        }
        throw last
    }

    func search(_ text: String) async throws -> [Film] {
        let query = "query($country:Country!,$language:Language!,$first:Int!,$filter:TitleFilter){popularTitles(country:$country,first:$first,filter:$filter){edges{node{id objectId objectType \(Self.fieldsNoMeta)}}}}"
        let box = try await call(query: query, variables: [
            "first": 14, "filter": ["searchQuery": text], "country": "ES", "language": "es"])
        return (box.popularTitles?.edges ?? []).map { Self.film($0.node) }.filter { !$0.title.isEmpty }
    }
    func top(_ service: Service, kind: String) async throws -> [Film] {
        let query = "query($country:Country!,$language:Language!,$filter:TitleFilter){popularTitles(country:$country,first:10,filter:$filter,sortBy:POPULAR){edges{node{id objectId objectType \(Self.fieldsNoMeta)}}}}"
        let box = try await call(query: query, variables: [
            "filter": ["packages": Self.aliases(for: service.id),
                       "objectTypes": [kind == "show" ? "SHOW" : "MOVIE"]],
            "country": "ES", "language": "es"])
        return (box.popularTitles?.edges ?? []).map { Self.film($0.node) }.filter { !$0.title.isEmpty }
    }
    func detail(_ film: Film) async throws -> Film {
        guard !film.id.hasPrefix("mock-") else { return film }
        let query = "query($id:ID!,$country:Country!,$language:Language!){node(id:$id){id ... on Movie {objectId objectType \(Self.fields)} ... on Show {objectId objectType seasons{content(country:$country,language:$language){seasonNumber} offers(country:$country,platform:WEB){monetizationType package{shortName clearName icon}}} \(Self.fields)}}}"
        let box = try await call(query: query, variables: ["id": film.id, "country": "ES", "language": "es"])
        guard let node = box.node else { return film }
        var fresh = Self.film(node)
        // Conserva el estado local de la ficha guardada.
        fresh.ts = film.ts; fresh.watchedAt = film.watchedAt
        fresh.temps = film.temps; fresh.tempsLola = film.tempsLola
        if fresh.poster == nil { fresh.poster = film.poster; fresh.posterBig = film.posterBig }
        return fresh
    }
}
