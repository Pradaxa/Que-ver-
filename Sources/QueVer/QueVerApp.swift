import SwiftUI

private enum Destination: Hashable {
    case find, top, lists, settings
}

@main struct QueVerApp: App {
    @StateObject private var library = Library()
    var body: some Scene {
        WindowGroup {
            RootScreen().environmentObject(library)
                .preferredColorScheme(library.theme == "light" ? .light : .dark)
        }
    }
}

struct RootScreen: View {
    @EnvironmentObject private var library: Library
    @State private var destination = Destination.find
    @State private var detail: Film?
    var body: some View {
        ZStack {
            Horizon()
            TabView(selection: $destination) {
                Tab("Buscar", systemImage: "magnifyingglass", value: Destination.find) {
                    page { FindFilms(active: destination == .find) { detail = $0 } }
                }
                Tab("Top 10", systemImage: "trophy.fill", value: Destination.top) {
                    page { PopularFilms(active: destination == .top) { detail = $0 } }
                }
                Tab("Mi lista", systemImage: "list.bullet.rectangle.portrait", value: Destination.lists) {
                    page { MyFilms { detail = $0 } }
                }
                Tab("Ajustes", systemImage: "gearshape.fill", value: Destination.settings) {
                    page { SettingsView() }
                }
            }
            .tabBarMinimizeBehavior(.never)
        }
        .foregroundStyle(Color.qvText)
        .tint(Color.gold)
        .sheet(item: $detail) { film in
            FilmDetail(film: film).environmentObject(library).foregroundStyle(Color.qvText).tint(Color.gold)
                .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }
    private func page<Page: View>(@ViewBuilder _ content: () -> Page) -> some View {
        // El fondo va dentro de cada pestaña: el TabView nativo tapa el de la raíz.
        ZStack {
            Horizon()
            VStack(spacing: 7) {
                brand
                content().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(.horizontal, 11).padding(.bottom, 8)
        }
        .overlay(alignment: .bottom) {
            if let notice = library.notice {
                Text(notice).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 9).glassEffect(.regular, in: .capsule)
                    .padding(.bottom, 16).padding(.horizontal, 15).allowsHitTesting(false)
                    .accessibilityIdentifier("notice")
            }
        }
    }
    private var brand: some View {
        HStack(spacing: 8) {
            Text("Que ver..?").font(.system(size: 22, weight: .heavy)).foregroundStyle(Color.gold)
                .accessibilityLabel("Qué ver").accessibilityAddTraits(.isHeader)
            Image(systemName: "popcorn.fill").font(.subheadline.weight(.bold)).foregroundStyle(Color.gold).accessibilityHidden(true)
            Spacer(minLength: 0)
            if library.isDemo {
                Text("Simulación").font(.caption2.weight(.bold)).foregroundStyle(Color.gold)
                    .padding(5).background(.black.opacity(0.14), in: .capsule)
            }
        }.frame(minHeight: 44)
            .padding(.horizontal, 3)
    }
}
