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
                    GlassChoices(values: [("light", "Claro", "sun.max"), ("dark", "Oscuro", "moon")], selection: library.theme) { library.theme = $0 }
                }
                CardPanel {
                    Label("Búsqueda por descripción", systemImage: "sparkles").font(.headline)
                    Text(library.hasGeminiKey ? "Clave de Gemini guardada en este iPhone." : "Sin clave de Gemini.")
                        .font(.subheadline).foregroundStyle(Color.qvQuiet)
                    SecureField("Clave de Gemini", text: $key, prompt: Text("Clave de Gemini").foregroundColor(.qvQuiet)).textContentType(.password).font(.subheadline)
                        .autocorrectionDisabled().textInputAutocapitalization(.never).padding(12)
                        .frame(minHeight: 44).background(Color.qvInset, in: .rect(cornerRadius: 10))
                    HStack {
                        MainAction(title: "Guardar", systemImage: "lock") { save(key) }
                            .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        if library.hasGeminiKey { Option(name: "Quitar clave", icon: "trash") { save("") } }
                    }
                    Text("La búsqueda en directo aún no está disponible.").font(.caption).foregroundStyle(Color.qvQuiet)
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
                    Text("Versión nativa · iOS 26 · Catálogo en directo pendiente de conexión").font(.caption).foregroundStyle(Color.qvQuiet)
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
        do { try library.saveGeminiKey(value); key = ""; library.notify(value.isEmpty ? "Clave eliminada" : "Clave guardada") }
        catch { library.notify("No se pudo guardar la clave") }
    }
}
