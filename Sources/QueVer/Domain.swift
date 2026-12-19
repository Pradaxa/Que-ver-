import Foundation
import SwiftUI
import Security

struct Service: Identifiable, Hashable {
    let id: String
    let name: String
    static let es: [Service] = [
        .init(id: "nfx", name: "Netflix"), .init(id: "mxx", name: "HBO Max"),
        .init(id: "dnp", name: "Disney+"), .init(id: "sst", name: "SkyShowtime"),
        .init(id: "prv", name: "Prime Video"), .init(id: "mp9", name: "Movistar+"),
        .init(id: "fil", name: "Filmin")
    ]
}

struct Offer: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var icon: String? = nil
    var mine: Bool? = nil
}
struct Season: Codable, Hashable, Identifiable {
    var num: Int
    var plats: [Offer]
    var id: Int { num }
}

@propertyWrapper struct Rating: Codable, Hashable {
    var wrappedValue: Double?
    init(wrappedValue: Double?) { self.wrappedValue = wrappedValue }
    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let numeric = try? value.decode(Double.self) { wrappedValue = numeric }
        else if let text = try? value.decode(String.self) { wrappedValue = Double(text) }
        else { wrappedValue = nil }
    }
    func encode(to encoder: Encoder) throws {
        var value = encoder.singleValueContainer()
        if let wrappedValue { try value.encode(wrappedValue) } else { try value.encodeNil() }
    }
}
extension KeyedDecodingContainer {
    func decode(_ type: Rating.Type, forKey key: Key) throws -> Rating {
        try decodeIfPresent(type, forKey: key) ?? Rating(wrappedValue: nil)
    }
}

struct Film: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var type: String? = nil
    var year: Int? = nil
    var releaseDate: String? = nil
    var poster: String? = nil
    var posterBig: String? = nil
    var genres: [String]? = nil
    var director: [String]? = nil
    var actors: [String]? = nil
    var synopsis: String? = nil
    @Rating var imdb: Double? = nil
    var imdbId: String? = nil
    var plats: [Offer]? = nil
    var seasonsList: [Season]? = nil
    var seasonCount: Int? = nil
    var ts: Double? = nil
    var watchedAt: Double? = nil
    // La web guarda una ficha completa también en el diccionario de temporadas pendientes.
    var temps: [Int]? = nil
    var tempsLola: [Int]? = nil

    var services: [Offer] { Self.unique(plats ?? []).filter { $0.mine != false } }
    var isSeries: Bool { type == "show" }
    var filmKind: String { isSeries ? "show" : "movie" }
    var dateInfo: String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "es_ES")
        format.calendar = Calendar(identifier: .gregorian)
        format.dateFormat = "yyyy-MM-dd"
        if let releaseDate, let date = format.date(from: releaseDate), date > Date() {
            format.dateStyle = .medium; format.timeStyle = .none
            return "Estreno: \(format.string(from: date))"
        }
        return year.map(String.init) ?? ""
    }
    var summary: String { ([dateInfo] + (genres ?? [])).filter { !$0.isEmpty }.joined(separator: " · ") }
    var kindName: String { isSeries ? "Serie" : "Película" }
    var detailMetadata: String {
        ([kindName, dateInfo] + Array((genres ?? []).prefix(3)))
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
    var detailMetadataAttributed: AttributedString {
        var kind = AttributedString(kindName)
        kind.foregroundColor = Color.gold
        kind.font = .subheadline.weight(.semibold)
        let rest = ([dateInfo] + Array((genres ?? []).prefix(3))).filter { !$0.isEmpty }.joined(separator: " · ")
        var tail = AttributedString(rest.isEmpty ? "" : " · \(rest)")
        tail.foregroundColor = Color.qvQuiet
        tail.font = .subheadline
        return kind + tail
    }
    func summaryAttributed(metadata: String) -> AttributedString {
        var kind = AttributedString(kindName)
        kind.foregroundColor = Color.gold
        kind.font = .caption.weight(.semibold)
        var tail = AttributedString(metadata.isEmpty ? "" : " · \(metadata)")
        tail.foregroundColor = Color.qvQuiet
        tail.font = .caption
        return kind + tail
    }
    var detailSeasonNumbers: [Int] {
        guard isSeries else { return [] }
        if let seasonCount, seasonCount > 0, seasonCount <= 250 { return Array(1...seasonCount) }
        return Set((seasonsList ?? []).map(\.num).filter { $0 > 0 }).sorted()
    }
    func detailOffers(season: Int?) -> [Offer]? {
        if let season, isSeries {
            guard let entry = seasonsList?.first(where: { $0.num == season }) else { return nil }
            return Self.unique(entry.plats)
        }
        return Self.unique(plats ?? [])
    }
    var detailCredits: (direction: String?, cast: String?, synopsis: String?)? {
        let direction = director?.lazy.compactMap(Self.detailText).first
        let names = (actors ?? []).compactMap(Self.detailText)
        let cast = names.isEmpty ? nil : names.joined(separator: ", ")
        let text = synopsis.flatMap(Self.detailText)
        if direction == nil, cast == nil, text == nil { return nil }
        return (direction, cast, text)
    }
    private static func detailText(_ raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
    var month: String {
        guard let watchedAt, watchedAt > 0 else { return "Sin fecha" }
        let format = DateFormatter(); format.locale = Locale(identifier: "es_ES"); format.dateFormat = "LLLL yyyy"
        return format.string(from: Date(timeIntervalSince1970: watchedAt / 1000))
    }
    static func unique(_ values: [Offer]) -> [Offer] {
        var keys = Set<String>()
        return values.filter { keys.insert($0.id).inserted }
    }
    static func trustedMedia(_ value: String?) -> URL? {
        guard let value, let url = URL(string: value), url.scheme == "https", url.host == "images.justwatch.com",
              url.user == nil, url.password == nil else { return nil }
        return url
    }
}

private struct Lists: Codable {
    var pendientes: [String: Film] = [:]
    var vistas: [String: Film] = [:]
    var lola: [String: Film]? = [:]
    var pendTemps: [String: Film]? = [:]
}
private struct Preferences: Codable {
    var topPlat: String? = "nfx"
    var topKind: String? = "movie"
    var platforms: [String]? = Service.es.map(\.id)
}
private struct CopyData: Codable {
    var lists: Lists
    var preferences: Preferences?
    var theme: String?
    enum CodingKeys: String, CodingKey {
        case lists = "qv-store-v1", preferences = "qv-settings-v1", theme = "mg-theme"
    }
}
private struct CopyEnvelope: Codable {
    var app = "que-ver"
    var v = "ios-1.0"
    var date: String?
    var data: CopyData
    private enum CodingKeys: String, CodingKey { case app, v, date, data }
    init(date: String?, data: CopyData) { self.date = date; self.data = data }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        app = try c.decode(String.self, forKey: .app)
        v = (try? c.decode(String.self, forKey: .v))
            ?? (try? c.decode(Int.self, forKey: .v)).map(String.init) ?? "unknown"
        date = try c.decodeIfPresent(String.self, forKey: .date)
        data = try c.decode(CopyData.self, forKey: .data)
    }
}

protocol FilmCatalog {
    func search(_ text: String) async throws -> [Film]
    func top(_ service: Service, kind: String) async throws -> [Film]
    func detail(_ film: Film) async throws -> Film
}
struct CatalogUnavailable: LocalizedError {
    var errorDescription: String? { "Sin conexión con el catálogo" }
}

#if targetEnvironment(simulator)
struct DemoCatalog: FilmCatalog {
    static let films: [Film] = [
        Film(id: "mock-orbita", title: "Órbita de papel", type: "movie", year: 2025, genres: ["Aventura", "Ciencia ficción", "Misterio", "Drama"],
             director: ["Nora Varela"], actors: ["Iria Lago", "Bruno Vidal", "Leo Souto"],
             synopsis: "Una estación imaginaria recibe un mensaje que nunca debió llegar. Para descubrir quién lo envió, una joven cartógrafa tendrá que reconstruir la ruta de una nave perdida antes de que termine la noche. En el camino encuentra un mapa que dibuja órbitas que aún no existen.",
             imdb: 7.8, plats: Service.es.map { Offer(id: $0.id, name: $0.name) }),
        Film(id: "mock-mapa", title: "El mapa del viento", type: "show", year: 2024, genres: ["Misterio", "Aventura"],
             director: ["Vega Castro"], actors: ["Aina Ríos", "Hugo Paz", "Mara Font"],
             synopsis: "En un pueblo de costa, dos hermanos descubren que las corrientes dibujan cada noche una ruta distinta. Un viejo faro guarda la pista que une las rutas con una desaparición sin resolver.",
             imdb: 8.1, plats: [.init(id: "prv", name: "Prime Video"), .init(id: "fil", name: "Filmin")],
             seasonsList: [.init(num: 1, plats: []), .init(num: 2, plats: [.init(id: "prv", name: "Prime Video")])], seasonCount: 3),
        Film(id: "mock-luz", title: "La última luz", type: "movie", year: 2023, genres: ["Drama"], imdb: 7.2),
        Film(id: "mock-circulo", title: "Círculo de arena", type: "movie", year: 2024, genres: ["Comedia"]),
        Film(id: "mock-norte", title: "La ruta del norte", type: "movie", year: 2022, genres: ["Drama"]),
        Film(id: "mock-casa", title: "Una casa en la niebla", type: "movie", year: 2021, genres: ["Aventura"])
    ]
    func search(_ text: String) async throws -> [Film] { Self.films.filter { $0.title.localizedStandardContains(text) } }
    func top(_ service: Service, kind: String) async throws -> [Film] { Self.films.filter { $0.filmKind == kind } }
    func detail(_ film: Film) async throws -> Film { film }
}
#endif

@MainActor final class Library: ObservableObject {
    @Published private var lists = Lists()
    @Published private var preferences = Preferences()
    @Published var theme = "dark" { didSet { if !isDemo { UserDefaults.standard.set(theme, forKey: "quever-theme") } } }
    @Published var notice: String?
    private var noticeTask: Task<Void, Never>?
    let catalog: any FilmCatalog
    let isDemo: Bool
    var topService: String { preferences.topPlat ?? "nfx" }
    var topKind: String { preferences.topKind ?? "movie" }
    var watched: [Film] {
        lists.vistas.values.sorted { ($0.watchedAt ?? 0, $0.id) > ($1.watchedAt ?? 0, $1.id) }
    }
    var selectedServices: Set<String> { Set(preferences.platforms ?? Service.es.map(\.id)) }
    var file: URL { URL.documentsDirectory.appending(path: "que-ver-listas.json") }
    @Published private var hasFixtureGeminiKey = false
    var hasGeminiKey: Bool { isDemo ? hasFixtureGeminiKey : SavedKey.isStored }
    /// Solo para llamar a Gemini; nunca se muestra. En demo no hay clave real.
    func geminiKey() -> String { isDemo ? "" : ((try? SavedKey.get()) ?? "") }

    init(useSimulatorFixture: Bool = ProcessInfo.processInfo.environment["QUEVER_TEST_FIXTURE"] == "1") {
        #if targetEnvironment(simulator)
        if useSimulatorFixture {
            isDemo = true; catalog = DemoCatalog()
            var a = DemoCatalog.films[0]; a.watchedAt = 1_796_860_800_000
            var b = DemoCatalog.films[2]; b.watchedAt = 1_792_137_600_000
            var s = DemoCatalog.films[1]; s.temps = [2]; s.tempsLola = [2]
            lists = Lists(vistas: [a.id: a, b.id: b], pendTemps: [s.id: s]); return
        }
        #endif
        isDemo = false; catalog = JustWatchCatalog()
        if let data = try? Data(contentsOf: file), let record = try? JSONDecoder().decode(CopyEnvelope.self, from: data) {
            lists = record.data.lists; preferences = record.data.preferences ?? Preferences()
        }
        theme = UserDefaults.standard.string(forKey: "quever-theme") ?? "dark"
    }

    func notify(_ text: String) {
        notice = text; noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(2700))
            if !Task.isCancelled { self?.notice = nil }
        }
    }
    func pending(_ filter: String) -> [Film] {
        var all = lists.lola ?? [:]
        for (id, film) in lists.pendTemps ?? [:] { all[id] = film }
        for (id, film) in lists.pendientes { all[id] = film }
        return all.values.filter { film in
            switch filter {
            case "all": !withLola(film)
            case "lola": withLola(film)
            case "none": Set(film.services.map(\.id)).intersection(selectedServices).isEmpty
            default: film.services.contains { $0.id == filter }
            }
        }.sorted { ($0.ts ?? 0, $0.id) > ($1.ts ?? 0, $1.id) }
    }
    func isPending(_ film: Film) -> Bool { lists.pendientes[film.id] != nil }
    func isWatched(_ film: Film) -> Bool { lists.vistas[film.id] != nil }
    func withLola(_ film: Film) -> Bool { lists.lola?[film.id] != nil || !lolaSeasons(film).isEmpty }
    func titleWithLola(_ film: Film) -> Bool { lists.lola?[film.id] != nil }
    func pendingSeasons(_ film: Film) -> [Int] { (lists.pendTemps?[film.id]?.temps ?? []).sorted() }
    func lolaSeasons(_ film: Film) -> [Int] { (lists.pendTemps?[film.id]?.tempsLola ?? []).sorted() }
    func setTop(service: String? = nil, kind: String? = nil) {
        if let service { preferences.topPlat = service }
        if let kind { preferences.topKind = kind }
        persist()
    }
    func mark(_ film: Film, _ status: String) {
        var snapshot = film; snapshot.ts = Date().timeIntervalSince1970 * 1000
        switch status {
        case "seen":
            if isWatched(film) { lists.vistas[film.id] = nil }
            else {
                snapshot.watchedAt = snapshot.ts; lists.vistas[film.id] = snapshot
                lists.pendientes[film.id] = nil; lists.pendTemps?[film.id] = nil; lists.lola?[film.id] = nil
            }
        case "pending":
            if isPending(film) { lists.pendientes[film.id] = nil }
            else { lists.pendientes[film.id] = snapshot; lists.vistas[film.id] = nil; lists.pendTemps?[film.id] = nil }
        case "lola":
            if lists.lola == nil { lists.lola = [:] }
            lists.lola?[film.id] = titleWithLola(film) ? nil : snapshot
        default: return
        }
        persist()
    }
    func markSeason(_ film: Film, _ number: Int, withLola: Bool) {
        var pending = Set(pendingSeasons(film)), together = Set(lolaSeasons(film))
        if withLola {
            if !together.insert(number).inserted { together.remove(number) }
            else { pending.insert(number) }
        } else if !pending.insert(number).inserted {
            pending.remove(number); together.remove(number)
        }
        var copy = film
        copy.ts = Date().timeIntervalSince1970 * 1000
        copy.temps = pending.sorted(); copy.tempsLola = together.sorted()
        if lists.pendTemps == nil { lists.pendTemps = [:] }
        lists.pendTemps?[film.id] = pending.isEmpty ? nil : copy
        persist()
    }
    func exportFile() throws -> Data {
        let payload = CopyEnvelope(date: Date().ISO8601Format(), data: CopyData(lists: lists, preferences: preferences, theme: theme))
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(payload)
    }
    func importFile(_ data: Data) throws {
        let backup = try JSONDecoder().decode(CopyEnvelope.self, from: data)
        guard backup.app == "que-ver" else { throw CocoaError(.fileReadCorruptFile) }
        if !isDemo { try dataForDisk(backup).write(to: file, options: .atomic) }
        lists = backup.data.lists
        preferences = backup.data.preferences ?? Preferences()
        if let theme = backup.data.theme, theme == "dark" || theme == "light" { self.theme = theme }
    }
    func saveGeminiKey(_ value: String) throws {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if isDemo { hasFixtureGeminiKey = !trimmed.isEmpty; return }
        try SavedKey.set(trimmed)
        objectWillChange.send()
    }
    private func dataForDisk(_ backup: CopyEnvelope) throws -> Data { try JSONEncoder().encode(backup) }
    private func persist() {
        guard !isDemo else { return }
        do { try exportFile().write(to: file, options: .atomic) }
        catch { notify("No se pudo guardar la copia local") }
    }
}

private enum SavedKey {
    private static let lookup: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                                kSecAttrService as String: "com.pradaxa.quever",
                                                kSecAttrAccount as String: "gemini"]
    static var isStored: Bool {
        var query = lookup
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        // Existence check only: never request the secret to render the masked field.
        return SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess
    }
    static func get() throws -> String {
        var query = lookup
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var value: CFTypeRef?
        let r = SecItemCopyMatching(query as CFDictionary, &value)
        if r == errSecItemNotFound { return "" }
        guard r == errSecSuccess, let value = value as? Data else { throw CocoaError(.fileReadNoPermission) }
        return String(decoding: value, as: UTF8.self)
    }
    static func set(_ value: String) throws {
        if value.isEmpty {
            let r = SecItemDelete(lookup as CFDictionary)
            guard r == errSecSuccess || r == errSecItemNotFound else { throw CocoaError(.fileWriteNoPermission) }
            return
        }
        let data = Data(value.utf8)
        let r = SecItemUpdate(lookup as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if r == errSecItemNotFound {
            var query = lookup; query[kSecValueData as String] = data
            query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(query as CFDictionary, nil) == errSecSuccess else { throw CocoaError(.fileWriteNoPermission) }
        } else if r != errSecSuccess { throw CocoaError(.fileWriteNoPermission) }
    }
}
