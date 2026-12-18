import SwiftUI
import UniformTypeIdentifiers

struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var content: Data
    init(_ content: Data) { self.content = content }
    init(configuration: ReadConfiguration) throws {
        guard let original = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        content = original
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: content) }
}

struct SettingsView: View {
    @EnvironmentObject private var library: Library
    @State private var key = ""
    @FocusState private var editingKey: Bool
    @State private var exporting = false
    @State private var importing = false
    @State private var askImport = false
    @State private var restore: Data?
    @State private var backup: BackupFile?
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                CardPanel {
                    Label("Apariencia", systemImage: "circle.lefthalf.filled").font(.headline)
                    HStack {
                        Text("Modo oscuro").font(.subheadline).foregroundStyle(Color.qvText)
                            .accessibilityHidden(true)
                        Spacer()
                        DayNightSwitch(isOn: Binding(
                            get: { library.theme == "dark" },
                            set: { library.theme = $0 ? "dark" : "light" }
                        ))
                    }
                }
                CardPanel {
                    Label("Búsqueda por descripción", systemImage: "sparkles").font(.headline)
                    Text(library.hasGeminiKey ? "Clave de Gemini guardada en este iPhone." : "Sin clave de Gemini.")
                        .font(.subheadline).foregroundStyle(Color.qvQuiet)
                    SecureField("Clave de Gemini", text: $key,
                                prompt: Text(library.hasGeminiKey ? "••••••••••••" : "Clave de Gemini").foregroundColor(.qvQuiet))
                        .textContentType(.password).font(.subheadline)
                        .autocorrectionDisabled().textInputAutocapitalization(.never).padding(12)
                        .frame(minHeight: 44).background(Color.qvInset, in: .rect(cornerRadius: 10))
                        .accessibilityHint(library.hasGeminiKey ? "Clave guardada y oculta. Escribe para sustituirla." : "Escribe una clave para guardarla.")
                        .focused($editingKey)
                        .accessibilityIdentifier("gemini-key-field")
                    HStack {
                        MainAction(title: "Guardar", systemImage: "lock") { save(key) }
                            .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        if library.hasGeminiKey { Option(name: "Quitar clave", icon: "trash") { save("") } }
                    }
                    Text("Con tu clave guardada, «Preguntar a Gemini» busca por descripción.").font(.caption).foregroundStyle(Color.qvQuiet)
                }
                CardPanel {
                    Label("Copia local", systemImage: "externaldrive").font(.headline)
                    Text("Exporta tus listas y ajustes o importa una copia JSON de Qué ver. Las claves no se copian.")
                        .font(.subheadline).foregroundStyle(Color.qvQuiet)
                    GlassEffectContainer(spacing: 5) {
                        HStack(spacing: 5) {
                            Option(name: "Exportar", icon: "square.and.arrow.up", compact: true) {
                                do { backup = try BackupFile(library.exportFile()); exporting = true }
                                catch { library.notify("No se pudo preparar la copia") }
                            }
                            Option(name: "Importar", icon: "square.and.arrow.down", compact: true) { importing = true }
                        }
                    }
                }
                CardPanel {
                    Text("Qué ver \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")").font(.subheadline.weight(.semibold))
                    Text("Versión nativa · iOS 26 · Catálogo JustWatch España").font(.caption).foregroundStyle(Color.qvQuiet)
                }
            }.padding(.bottom, 9)
        }
        .scrollIndicators(.hidden)
        .fileExporter(isPresented: $exporting, document: backup, contentType: .json, defaultFilename: "que-ver-copia.json") { result in
            switch result {
            case .success: library.notify("Copia exportada")
            case .failure: library.notify("No se pudo exportar")
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let fileSize = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard fileSize < 12_000_000 else { library.notify("La copia es demasiado grande"); return }
                restore = try Data(contentsOf: url)
                askImport = true
            } catch { library.notify("No se pudo abrir la copia") }
        }
        .confirmationDialog("¿Sustituir tus listas locales?", isPresented: $askImport, titleVisibility: .visible) {
            Button("Sustituir por la copia", role: .destructive) {
                if let restore {
                    do { try library.importFile(restore); library.notify("Copia importada") }
                    catch { library.notify("No es una copia compatible de Qué ver") }
                }
                restore = nil
            }
            Button("Cancelar", role: .cancel) { restore = nil }
        } message: { Text("Este iPhone conservará las listas de la copia en lugar de las actuales.") }
    }
    private func save(_ value: String) {
        do {
            try library.saveGeminiKey(value)
            key = ""
            editingKey = false
            library.notify(value.isEmpty ? "Clave eliminada" : "Clave guardada")
        }
        catch { library.notify("No se pudo guardar la clave") }
    }
}


private struct DayNightSwitch: View {
    @Binding var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var dragOffset: CGFloat = 0
    private let travel: CGFloat = 24

    var body: some View {
        Button { isOn.toggle() } label: {
            track
                .frame(width: 70, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .highPriorityGesture(
            DragGesture(minimumDistance: 0)
                .updating($dragOffset) { event, offset, _ in
                    guard abs(event.translation.width) > abs(event.translation.height) else { return }
                    offset = event.translation.width
                }
                .onEnded { event in
                    let shift = event.translation.width
                    let vertical = abs(event.translation.height)
                    if abs(shift) < 7 && vertical < 7 {
                        isOn.toggle()
                    } else if abs(shift) > vertical && abs(shift) >= travel / 2 {
                        isOn = shift > 0
                    }
                }
        )
        .accessibilityLabel("Modo oscuro")
        .accessibilityValue(isOn ? "Activado" : "Desactivado")
        .accessibilityAddTraits(.isToggle)
        .accessibilityIdentifier("theme-switch")
    }

    private var track: some View {
        let x = min(travel, max(0, (isOn ? travel : 0) + dragOffset))
        return ZStack(alignment: .leading) {
            Capsule().fill(LinearGradient(
                colors: isOn ? [Color(red: 0.12, green: 0.19, blue: 0.28), Color(red: 0.035, green: 0.065, blue: 0.12)]
                             : [Color(red: 0.45, green: 0.72, blue: 0.90), Color(red: 0.79, green: 0.91, blue: 0.98)],
                startPoint: .top, endPoint: .bottom
            )).overlay { Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1) }
            Image(systemName: isOn ? "sparkles" : "cloud.fill")
                .font(.system(size: isOn ? 13 : 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))
                .offset(x: isOn ? 9 : 38)
            ZStack {
                Circle().fill(RadialGradient(
                    colors: isOn ? [.white, Color(red: 0.78, green: 0.83, blue: 0.89)]
                                 : [Color(red: 1, green: 0.95, blue: 0.68), Color(red: 1, green: 0.72, blue: 0.22)],
                    center: .topLeading, startRadius: 0, endRadius: 27
                ))
                Image(systemName: isOn ? "moon.fill" : "sun.max.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(isOn ? Color(red: 0.13, green: 0.22, blue: 0.34) : Color(red: 0.42, green: 0.25, blue: 0))
            }
            .frame(width: 30, height: 30)
            .shadow(color: (isOn ? Color.blue : Color.yellow).opacity(0.38), radius: 5, x: 0, y: 1)
            .offset(x: 3 + x)
        }
        .frame(width: 60, height: 36)
        .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.77), value: isOn)
        .accessibilityHidden(true)
    }
}
