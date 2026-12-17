import SwiftUI

private enum Destination: String, CaseIterable {
    case find, top, lists, settings
    var name: String {
        switch self { case .find: "Buscar"; case .top: "Top 10"; case .lists: "Mi lista"; case .settings: "Ajustes" }
    }
    var symbol: String {
        switch self { case .find: "magnifyingglass"; case .top: "trophy.fill"; case .lists: "list.bullet.rectangle.portrait"; case .settings: "gearshape.fill" }
    }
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
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var library: Library
    @State private var destination = Destination.find
    @State private var detail: Film?
    var body: some View {
        ZStack(alignment: .bottom) {
            Horizon()
            VStack(spacing: 7) {
                brand
                ZStack {
                    page(.find) { FindFilms(active: destination == .find) { detail = $0 } }
                    page(.top) { PopularFilms(active: destination == .top) { detail = $0 } }
                    page(.lists) { MyFilms { detail = $0 } }
                    page(.settings) { SettingsView() }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.padding(.horizontal, 11).padding(.bottom, 8)
            if let notice = library.notice {
                Text(notice).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 9).glassEffect(.regular, in: .capsule)
                    .padding(.bottom, 9).padding(.horizontal, 15).allowsHitTesting(false)
                    .accessibilityIdentifier("notice")
            }
        }
        .foregroundStyle(Color.qvText)
        .tint(Color.gold)
        .safeAreaInset(edge: .bottom, spacing: 5) { dock.padding(.horizontal, 14).padding(.bottom, 2) }
        .sheet(item: $detail) { film in
            FilmDetail(film: film).environmentObject(library).foregroundStyle(Color.qvText).tint(Color.gold)
                .presentationDetents([.large]).presentationDragIndicator(.visible)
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
            Image("QueVerIcon").resizable().frame(width: 34, height: 34)
                .clipShape(.rect(cornerRadius: 8)).accessibilityHidden(true)
        }.frame(minHeight: 44)
            .padding(.horizontal, 3)
    }
    private var dock: some View {
        HStack(spacing: 2) {
            ForEach(Destination.allCases, id: \.self) { p in
                DockItem(destination: p, selected: destination == p) { destination = p }
            }
        }
        .padding(4).glassEffect(.regular.tint(Color.glassTint(scheme, selected: false)), in: .capsule)
    }
    private func page<Page: View>(_ p: Destination, @ViewBuilder _ view: () -> Page) -> some View {
        view().opacity(destination == p ? 1 : 0).allowsHitTesting(destination == p).accessibilityHidden(destination != p)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct DockItem: View {
    @Environment(\.colorScheme) private var scheme
    let destination: Destination
    let selected: Bool
    let tap: () -> Void
    var body: some View {
        let foreground = Color.controlInk(scheme, selected: selected)
        let background = selected ? Color.badgeYellow.opacity(0.19) : Color.clear
        let traits: AccessibilityTraits = selected ? .isSelected : []
        return Button(action: tap) {
            VStack(spacing: 3) {
                Image(systemName: destination.symbol).font(.system(size: 16, weight: .semibold)).accessibilityHidden(true)
                Text(destination.name).font(.caption2.weight(.semibold)).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(background, in: Capsule())
            .foregroundStyle(foreground)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(destination.name)
        .accessibilityIdentifier("tab-\(destination.rawValue)")
        .accessibilityAddTraits(traits)
    }
}
