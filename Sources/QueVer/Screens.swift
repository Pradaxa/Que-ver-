import SwiftUI
import UniformTypeIdentifiers

@MainActor struct FindFilms: View {
    @EnvironmentObject private var library: Library
    let active: Bool
    let open: (Film) -> Void
    @State private var query = ""
    @State private var mode = "title"
    @State private var entries: [Film] = []
    @State private var pending = false
    @State private var didSearch = false
    @State private var errorText: String?
    @State private var pastePanel = false
    @State private var paste = ""
    @State private var extractedCount: Int?
    @State private var searchTask: Task<Void, Never>?
    @FocusState private var focus: Bool

    var body: some View {
        VStack(spacing: 9) {
            CardPanel {
                HStack {
                    TextField("", text: $query, prompt: Text(mode == "title" ? "Película o serie…" : "Describe la película o serie…")
                        .foregroundColor(Color.qvQuiet))
                        .foregroundStyle(Color.qvText).tint(Color.gold).padding(.horizontal, 12)
                        .submitLabel(.search).autocorrectionDisabled().focused($focus)
                        .accessibilityIdentifier("search-field").onSubmit { focus = false; submit() }
                    if !query.isEmpty {
                        Button { query = ""; clearResults() } label: { Image(systemName: "xmark.circle.fill").frame(width: 42, height: 44) }
                            .buttonStyle(.plain).accessibilityLabel("Borrar búsqueda")
                    }
                }.frame(minHeight: 44).background(Color.qvInset, in: .rect(cornerRadius: 13))
                GlassEffectContainer(spacing: 5) {
                    HStack(spacing: 6) {
                        Option(name: "Por título", icon: "magnifyingglass", isOn: mode == "title") { setMode("title") }
                        Option(name: "Por descripción", icon: "sparkles", isOn: mode == "ai") { setMode("ai") }
                        Spacer(minLength: 0)
                    }
                }
                if mode == "ai" {
                    HStack(spacing: 6) {
                        MainAction(title: "Preguntar a Gemini", systemImage: "sparkles") { focus = false; submit() }
                        Option(name: "Pegar respuesta", icon: "clipboard") { focus = false; pastePanel = true }
                    }
                }
            }
            if pending {
                ProgressView("Buscando…").tint(Color.gold).frame(maxWidth: .infinity).padding()
                Spacer(minLength: 0)
            } else if !entries.isEmpty {
                DiscCarousel(films: entries, open: open)
            } else {
                InfoBox(icon: errorText == nil ? "popcorn" : "exclamationmark.circle", title: errorText ?? (didSearch ? "Sin resultados" : "Qué ver"), message: hint)
                Spacer(minLength: 0)
            }
        }
        .onChange(of: query) { _, value in
            guard mode == "title", active else { return }
            let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleaned.count < 2 { clearResults(); return }
            scheduleSearch(cleaned, debounce: true)
        }
        .onChange(of: active) { _, selected in
            if !selected { searchTask?.cancel(); pending = false; focus = false }
        }
        .sheet(isPresented: $pastePanel) {
            NavigationStack {
                ZStack {
                    Horizon()
                    VStack(spacing: 12) {
                        Text("Pega la lista de Gemini. El orden se conserva al buscar sus fichas.").font(.subheadline)
                        TextEditor(text: $paste).scrollContentBackground(.hidden).padding(7).modifier(CardSurface())
                        MainAction(title: "Cargar fichas", systemImage: "list.bullet") { pastePanel = false; loadPasted() }
                    }.padding(16)
                }
                .navigationTitle("Pegar respuesta")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { pastePanel = false } } }
            }
            .presentationDetents([.medium, .large])
        }
    }
    private var hint: String {
        if errorText != nil {
            if let extractedCount {
                return "Títulos detectados: \(extractedCount). Sin conexión al catálogo no se pueden mostrar sus fichas."
            }
            return "El catálogo real depende de una fuente autorizada. Tus listas locales sí pueden abrirse."
        }
        if didSearch { return "Prueba otra palabra o revisa el título." }
        if mode == "ai" { return library.hasGeminiKey ? "Describe lo que quieres encontrar o pega una respuesta de Gemini." : "Añade tu clave en Ajustes o pega una respuesta de Gemini." }
        return "Empieza a escribir para buscar películas o series."
    }
    private func setMode(_ value: String) {
        guard mode != value else { return }
        focus = false; mode = value; query = ""; clearResults()
    }
    private func clearResults() {
        searchTask?.cancel(); pending = false; didSearch = false; entries = []; errorText = nil; extractedCount = nil
    }
    private func submit() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else { return }
        if mode == "title" { scheduleSearch(text, debounce: false) }
        else { library.notify("La búsqueda por descripción está pendiente de conectar con el catálogo") }
    }
    private func scheduleSearch(_ text: String, debounce: Bool) {
        searchTask?.cancel()
        searchTask = Task {
            if debounce { try? await Task.sleep(for: .milliseconds(500)) }
            guard !Task.isCancelled else { return }
            pending = true; didSearch = true; errorText = nil
            do {
                let found = try await library.catalog.search(text)
                guard !Task.isCancelled else { return }
                entries = found
            } catch {
                guard !Task.isCancelled else { return }
                entries = []; errorText = error.localizedDescription
            }
            pending = false
        }
    }
    private func loadPasted() {
        let list = PastedTitle.extract(from: paste)
        guard !list.isEmpty else { library.notify("No se detectaron títulos"); return }
        extractedCount = list.count
        searchTask?.cancel()
        searchTask = Task {
            pending = true; didSearch = true; errorText = nil
            var found: [Film] = []
            do {
                for title in list {
                    let results = try await library.catalog.search(title.name)
                    guard !Task.isCancelled else { return }
                    let preferred = results.first { film in
                        film.title.compare(title.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                            && (title.year == nil || film.year == title.year)
                    } ?? results.first
                    if let preferred, !found.contains(where: { $0.id == preferred.id }) { found.append(preferred) }
                }
                entries = found
            } catch {
                guard !Task.isCancelled else { return }
                entries = []; errorText = error.localizedDescription
            }
            pending = false
        }
    }
}

@MainActor struct PopularFilms: View {
    @EnvironmentObject private var library: Library
    let active: Bool
    let open: (Film) -> Void
    @State private var results: [Film] = []
    @State private var issue: String?
    @State private var loading = false
    @State private var retained: [String: (Date, [Film])] = [:]
    private var chosen: Service { Service.es.first { $0.id == library.topService } ?? Service.es[0] }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            CardPanel {
                GlassChoices(values: [("movie", "Películas", "film"), ("show", "Series", "tv")], selection: library.topKind) {
                    library.setTop(kind: $0)
                }
                PlatformGrid(choices: Service.es, selection: chosen.id) { library.setTop(service: $0) }
            }
            Text(chosen.name).font(.subheadline.weight(.semibold)).padding(.leading, 7).accessibilityIdentifier("top-platform")
            if loading {
                ProgressView("Cargando lo más visto…").tint(Color.gold).frame(maxWidth: .infinity).padding()
                Spacer(minLength: 0)
            } else if !results.isEmpty {
                DiscCarousel(films: results, ranked: true, open: open)
            } else {
                InfoBox(icon: "trophy", title: issue ?? "Top 10", message: issue == nil ? "Sin datos para esta plataforma" : "Top 10 necesita una fuente autorizada.")
                Spacer(minLength: 0)
            }
        }
        .task(id: "\(active):\(chosen.id):\(library.topKind)") {
            guard active else { return }
            let key = "\(chosen.id):\(library.topKind)"
            if let saved = retained[key], Date().timeIntervalSince(saved.0) < 12 * 3600 {
                results = saved.1; issue = nil; loading = false; return
            }
            loading = true
            do {
                let fetched = try await library.catalog.top(chosen, kind: library.topKind)
                guard !Task.isCancelled else { return }
                results = fetched; issue = nil; retained[key] = (Date(), fetched)
            } catch {
                guard !Task.isCancelled else { return }
                results = []; issue = error.localizedDescription
            }
            loading = false
        }
    }
}

struct MyFilms: View {
    @EnvironmentObject private var library: Library
    let open: (Film) -> Void
    @State private var section = "pending"
    @State private var filter = "all"
    var body: some View {
        let watched = section == "watched"
        let results = watched ? library.watched : library.pending(filter)
        VStack(spacing: 9) {
            CardPanel {
                GlassChoices(values: [("pending", "Pendientes", "hourglass"), ("watched", "Vistas", "checkmark.circle")], selection: section) { section = $0 }
                if !watched && (!library.pending("all").isEmpty || !library.pending("lola").isEmpty) {
                    PlatformGrid(choices: [.init(id: "all", name: "Todas")] + Service.es
                                 + [.init(id: "none", name: "Ninguna"), .init(id: "lola", name: "Con Lola")], selection: filter) { filter = $0 }
                }
            }
            if results.isEmpty {
                InfoBox(icon: watched ? "checkmark.circle" : "hourglass", title: watched ? "Nada visto todavía" : "Nada pendiente",
                        message: watched ? "Cuando marques algo como visto aparecerá aquí, ordenado por meses." : "Marca algo como pendiente en su ficha o cambia el filtro.")
                Spacer(minLength: 0)
            } else {
                DiscCarousel(films: results, watched: watched, open: open).id(section)
            }
        }
    }
}
