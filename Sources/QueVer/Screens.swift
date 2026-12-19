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
    @State private var pastedTitles: [PastedTitle] = []
    @State private var pasteProblem: String?
    @State private var pastedUnresolved: [PastedTitle] = []
    @State private var showUnresolved = false
    @State private var extractedCount: Int?
    @State private var searchTask: Task<Void, Never>?
    @State private var progressText = "Buscando…"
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
                ProgressView(progressText).tint(Color.gold).frame(maxWidth: .infinity).padding()
                Spacer(minLength: 0)
            } else if !entries.isEmpty {
                if let extractedCount {
                    Button { showUnresolved = true } label: {
                        Label("\(entries.count) de \(extractedCount) fichas · Mismo orden", systemImage: "list.number")
                            .font(.caption.weight(.semibold)).foregroundStyle(Color.qvText)
                    }.buttonStyle(.plain).disabled(pastedUnresolved.isEmpty)
                     .accessibilityIdentifier("paste-result-count")
                }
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
            pasteReview
        }
        .sheet(isPresented: $showUnresolved) {
            NavigationStack {
                List(Array(pastedUnresolved.enumerated()), id: \.offset) { row in Text(row.element.displayName) }
                    .navigationTitle("Fichas no confirmadas")
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { showUnresolved = false } } }
            }
        }
    }
    private var pasteReview: some View {
        NavigationStack {
            ZStack {
                Horizon()
                VStack(alignment: .leading, spacing: 12) {
                    if pastedTitles.isEmpty {
                        Text("Pega la respuesta de Gemini")
                            .font(.headline).foregroundStyle(Color.qvText)
                        Text("El texto completo no se muestra. Revisa los títulos y su orden antes de cargar las fichas.")
                            .font(.subheadline).foregroundStyle(Color.qvQuiet)
                        PasteButton(payloadType: String.self) { values in
                            if let text = values.first { acceptPaste(text) }
                        }.buttonStyle(.glass).accessibilityIdentifier("paste-native")
                        if let pasteProblem {
                            Text(pasteProblem).font(.footnote).foregroundStyle(Color.qvText)
                        }
                        #if targetEnvironment(simulator)
                        if library.isDemo && ProcessInfo.processInfo.environment["QUEVER_TEST_PASTE"] == "1" {
                            Button("Usar respuesta de prueba") { acceptPaste(Self.simulatedPaste) }
                                .accessibilityIdentifier("paste-test-fixture")
                        }
                        #endif
                        Spacer(minLength: 0)
                    } else {
                        HStack {
                            Label("Respuesta pegada", systemImage: "checkmark.circle.fill").foregroundStyle(Color.qvText)
                            Spacer()
                            Button("Quitar") { pastedTitles = []; pasteProblem = nil }
                                .buttonStyle(.glass).accessibilityIdentifier("paste-remove")
                        }.font(.headline)
                        Text("Títulos detectados: \(pastedTitles.count). Revisa el orden.")
                            .font(.subheadline).foregroundStyle(Color.qvQuiet).accessibilityIdentifier("paste-detected")
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(pastedTitles.enumerated()), id: \.offset) { row in
                                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                                        Text("\(row.offset + 1).").monospacedDigit().foregroundStyle(Color.gold)
                                        Text(row.element.displayName).foregroundStyle(Color.qvText)
                                    }.font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 12).padding(.vertical, 11)
                                        .accessibilityElement(children: .combine).accessibilityIdentifier("paste-preview-\(row.offset + 1)")
                                    if row.offset < pastedTitles.count - 1 { Divider().padding(.horizontal, 12) }
                                }
                            }.modifier(CardSurface())
                        }.defaultScrollAnchor(.top)
                        MainAction(title: "Cargar estas fichas", systemImage: "list.bullet") {
                            pastePanel = false
                            loadPasted(pastedTitles)
                        }.accessibilityIdentifier("paste-load")
                    }
                }.padding(16)
            }
            .navigationTitle("Pegar respuesta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { pastePanel = false } } }
        }
        .presentationDetents([.medium, .large])
    }
    private func acceptPaste(_ text: String) {
        pastedTitles = []; pasteProblem = nil
        guard text.count <= PastedTitle.maximumCharacters else {
            pasteProblem = "La respuesta es demasiado larga. Pega solo la parte con los títulos."
            return
        }
        let extracted = PastedTitle.extract(from: text)
        guard !extracted.isEmpty else {
            pasteProblem = "No he detectado títulos. Prueba con una lista numerada, una tabla o títulos en negrita."
            return
        }
        guard extracted.count <= PastedTitle.maximumCount else {
            pasteProblem = "Pega una lista de hasta 50 títulos."
            return
        }
        pastedTitles = extracted
    }
    #if targetEnvironment(simulator)
    private static let simulatedPaste = """
    Esta introducción de prueba no debe mostrarse.
    1. **El mapa del viento** (2024)
    2. **Título sin ficha de prueba** (2020)
    3. **La última luz** (2023)
    4. **Órbita de papel** (2025)
    """
    #endif
    private var hint: String {
        if errorText == nil, !pastedUnresolved.isEmpty { return "No se pudieron confirmar los títulos detectados. Revisa el nombre y el año." }
        if errorText != nil {
            if let extractedCount {
                return "Títulos detectados: \(extractedCount). Sin conexión al catálogo no se pueden mostrar sus fichas."
            }
            return "Revisa la conexión y prueba otra vez. Tus listas locales sí pueden abrirse."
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
        searchTask?.cancel(); pending = false; didSearch = false; entries = []; errorText = nil; extractedCount = nil; pastedUnresolved = []; progressText = "Buscando…"
    }
    private func submit() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else { return }
        if mode == "title" { scheduleSearch(text, debounce: false) }
        else { scheduleDescription(text) }
    }
    private func scheduleSearch(_ text: String, debounce: Bool) {
        searchTask?.cancel()
        searchTask = Task {
            if debounce { try? await Task.sleep(for: .milliseconds(500)) }
            guard !Task.isCancelled else { return }
            pending = true; didSearch = true; errorText = nil; progressText = "Buscando…"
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
    private func scheduleDescription(_ text: String) {
        let key = library.geminiKey()
        guard !key.isEmpty else {
            library.notify("Añade tu clave de Gemini en Ajustes")
            return
        }
        searchTask?.cancel()
        entries = []; extractedCount = nil; pastedUnresolved = []
        searchTask = Task {
            pending = true; didSearch = true; errorText = nil
            do {
                let result = try await GeminiSearch.search(
                    description: text, key: key, catalog: library.catalog,
                    selectedServices: library.selectedServices
                ) { progressText = $0 }
                guard !Task.isCancelled else { return }
                entries = result.films
                if !result.reply.isEmpty { library.notify(result.reply) }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                entries = []; errorText = error.localizedDescription
            }
            pending = false; progressText = "Buscando…"
        }
    }
    private func loadPasted(_ list: [PastedTitle]) {
        guard !list.isEmpty else { return }
        clearResults()
        extractedCount = list.count
        searchTask = Task {
            pending = true; didSearch = true; errorText = nil
            var found: [Film] = [], unresolved: [PastedTitle] = []
            for (index, title) in list.enumerated() {
                do {
                    let results = try await library.catalog.search(title.name)
                    guard !Task.isCancelled else { return }
                    let key = PastedTitle.titleKey(title.name)
                    let candidates = results.filter { film in
                        PastedTitle.titleKey(film.title) == key && (title.year == nil || film.year == title.year)
                    }
                    let unique = Set(candidates.map(\.id))
                    if unique.count == 1, let film = candidates.first, !found.contains(where: { $0.id == film.id }) {
                        found.append(film)
                    } else { unresolved.append(title) }
                } catch {
                    guard !Task.isCancelled else { return }
                    unresolved.append(contentsOf: list[index...])
                    errorText = error.localizedDescription
                    break
                }
            }
            entries = found; pastedUnresolved = unresolved; pending = false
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
                NativeSegmentedPicker(label: "Tipo", first: ("Películas", "movie"), second: ("Series", "show"),
                                      selection: Binding(get: { library.topKind }, set: { library.setTop(kind: $0) }),
                                      identifier: "media-kind-slider")
                PlatformGrid(choices: Service.es, selection: chosen.id) { library.setTop(service: $0) }
            }
            if loading {
                ProgressView("Cargando lo más visto…").tint(Color.gold).frame(maxWidth: .infinity).padding()
                Spacer(minLength: 0)
            } else if !results.isEmpty {
                DiscCarousel(films: results, ranked: true, open: open)
            } else {
                InfoBox(icon: "trophy", title: issue ?? "Top 10", message: issue == nil ? "Sin datos para esta plataforma" : "Revisa la conexión y prueba otra vez.")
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
    @State private var kind = "all"
    var body: some View {
        let watched = section == "watched"
        let base = watched ? library.watched : library.pending(filter)
        let results = kind == "all" ? base : base.filter { $0.filmKind == kind }
        VStack(spacing: 9) {
            CardPanel {
                NativeSegmentedPicker(label: "Estado", first: ("Pendientes", "pending"), second: ("Vistas", "watched"),
                                      selection: $section, identifier: "list-section-slider")
                Picker("Tipo", selection: $kind) {
                    Text("Todos").tag("all"); Text("Series").tag("show"); Text("Películas").tag("movie")
                }.pickerStyle(.segmented).frame(minHeight: 44).accessibilityIdentifier("list-kind-slider")
                if !watched && (!library.pending("all").isEmpty || !library.pending("lola").isEmpty) {
                    PlatformGrid(choices: [.init(id: "all", name: "Todas")] + Service.es
                                 + [.init(id: "none", name: "Ninguna"), .init(id: "lola", name: "Con Lola")], selection: filter, columns: 5) { filter = $0 }
                }
            }
            if results.isEmpty {
                InfoBox(icon: watched ? "checkmark.circle" : "hourglass", title: watched ? "Nada visto todavía" : "Nada pendiente",
                        message: watched ? "Cuando marques algo como visto aparecerá aquí, ordenado por meses." : "Marca algo como pendiente en su ficha o cambia el filtro.")
                Spacer(minLength: 0)
            } else {
                DiscCarousel(films: results, watched: watched, open: open).id("\(section)-\(kind)-\(filter)")
            }
        }
    }
}
