import SwiftUI
import UIKit

extension Color {
    static let gold = adaptive(UIColor(red: 1, green: 0.87, blue: 0.18, alpha: 1), UIColor(red: 0.38, green: 0.29, blue: 0.01, alpha: 1))
    static let qvText = adaptive(UIColor(red: 0.93, green: 0.96, blue: 1, alpha: 1), UIColor(red: 0.06, green: 0.17, blue: 0.24, alpha: 1))
    static let qvQuiet = adaptive(UIColor(red: 0.74, green: 0.80, blue: 0.87, alpha: 1), UIColor(red: 0.25, green: 0.37, blue: 0.45, alpha: 1))
    static let qvPanel = adaptive(UIColor(white: 0, alpha: 0.30), UIColor(white: 1, alpha: 0.79))
    static let qvInset = adaptive(UIColor(white: 0, alpha: 0.40), UIColor(red: 0.86, green: 0.93, blue: 0.96, alpha: 0.75))
    static let qvLine = adaptive(UIColor(white: 1, alpha: 0.15), UIColor(red: 0.39, green: 0.65, blue: 0.74, alpha: 0.48))
    static let qvGlass = adaptive(UIColor(white: 0, alpha: 0.24), UIColor(white: 1, alpha: 0.54))
    static let badgeYellow = Color(red: 1, green: 0.87, blue: 0.18)
    static func controlInk(_ scheme: ColorScheme, selected: Bool) -> Color {
        if scheme == .light {
            return selected ? Color(red: 0.35, green: 0.26, blue: 0.005) : Color(red: 0.06, green: 0.17, blue: 0.24)
        }
        return selected ? .badgeYellow : Color(red: 0.93, green: 0.96, blue: 1)
    }
    static func glassTint(_ scheme: ColorScheme, selected: Bool) -> Color {
        if scheme == .light { return selected ? Color.yellow.opacity(0.20) : Color.white.opacity(0.27) }
        return selected ? Color.badgeYellow.opacity(0.22) : Color.black.opacity(0.22)
    }
    private static func adaptive(_ dark: UIColor, _ light: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

struct Horizon: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        LinearGradient(stops: [
            .init(color: scheme == .dark ? Color(red: 0.04, green: 0.10, blue: 0.28) : Color(red: 0.89, green: 0.94, blue: 0.96), location: 0),
            .init(color: scheme == .dark ? Color(red: 0.15, green: 0.10, blue: 0.24) : Color(red: 0.91, green: 0.95, blue: 0.97), location: 0.51),
            .init(color: scheme == .dark ? Color(red: 0.35, green: 0.22, blue: 0.035) : Color(red: 0.91, green: 0.95, blue: 0.97), location: 1)
        ], startPoint: .leading, endPoint: .trailing)
        .ignoresSafeArea()
    }
}

struct CardSurface: ViewModifier {
    var radius: CGFloat = 18
    func body(content: Content) -> some View {
        content.background(Color.qvPanel, in: .rect(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius).strokeBorder(Color.qvLine, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

struct CardPanel<Content: View>: View {
    var space: CGFloat = 9
    var verticalInset: CGFloat = 12
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: space) { content }
            .padding(.horizontal, 12).padding(.vertical, verticalInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(CardSurface())
    }
}

struct Option: View {
    @Environment(\.colorScheme) private var scheme
    let name: String
    var icon: String? = nil
    var isOn = false
    var compact = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(compact ? .caption2 : .caption) }
                Text(name).font((compact ? Font.caption2 : .caption).weight(isOn ? .bold : .semibold)).lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, compact ? 6 : 11)
            .frame(maxWidth: compact ? .infinity : nil, minHeight: 44)
            .foregroundStyle(Color.controlInk(scheme, selected: isOn))
            .contentShape(Capsule())
            .glassEffect(.regular.tint(Color.glassTint(scheme, selected: isOn)).interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct GlassChoices<T: Equatable>: View {
    let values: [(T, String, String)]
    let selection: T
    let choose: (T) -> Void
    var body: some View {
        GlassEffectContainer(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(values.indices, id: \.self) { i in
                    let v = values[i]
                    Option(name: v.1, icon: v.2, isOn: selection == v.0, compact: true) { choose(v.0) }
                }
            }
        }
    }
}

struct MediaKindSlider: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var dragX: CGFloat? = nil
    let selection: String
    let choose: (String) -> Void

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let half = width / 2
            let center = dragX.map { min(max($0, half / 2), width - half / 2) }
                ?? (selection == "show" ? width - half / 2 : half / 2)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.qvInset)
                    .overlay { Capsule().strokeBorder(Color.qvLine, lineWidth: 1) }
                Capsule()
                    .fill(Color.glassTint(scheme, selected: true))
                    .frame(width: max(1, half - 6), height: 40)
                    .overlay { Capsule().strokeBorder(Color.gold.opacity(0.36), lineWidth: 1) }
                    .offset(x: center - half / 2 + 3)
                    .allowsHitTesting(false).accessibilityHidden(true)
                HStack(spacing: 0) {
                    segment("Películas", icon: "film", value: "movie")
                    segment("Series", icon: "tv", value: "show")
                }
            }
            .contentShape(Capsule())
            .simultaneousGesture(
                DragGesture(minimumDistance: 10, coordinateSpace: .local)
                    .updating($dragX) { event, state, _ in
                        if abs(event.translation.width) > abs(event.translation.height) { state = event.location.x }
                    }
                    .onEnded { event in
                        guard abs(event.translation.width) > abs(event.translation.height) else { return }
                        choose(event.location.x < half ? "movie" : "show")
                    }
            )
            .animation(reduceMotion || dragX != nil ? nil : .spring(response: 0.30, dampingFraction: 0.83), value: center)
        }
        .frame(height: 48)
        .accessibilityIdentifier("media-kind-slider")
    }

    private func segment(_ name: String, icon: String, value: String) -> some View {
        Button { choose(value) } label: {
            Label(name, systemImage: icon)
                .font(.caption.weight(selection == value ? .bold : .semibold))
                .foregroundStyle(Color.controlInk(scheme, selected: selection == value))
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(selection == value ? .isSelected : [])
    }
}

enum PlatformMark {
    static func assetName(for id: String) -> String? {
        switch id {
        case "nfx", "nfa": "PlatformMark-nfx"
        case "mxx": "PlatformMark-mxx"
        case "dnp": "PlatformMark-dnp"
        case "sst": "PlatformMark-sst"
        case "prv": "PlatformMark-prv"
        case "mp9": "PlatformMark-mp9"
        case "fil", "fip": "PlatformMark-fil"
        default: nil
        }
    }

    /// Icono oficial de la app de cada plataforma (App Store de España).
    static func iconURL(for id: String) -> URL? {
        switch id {
        case "nfx", "nfa": URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/e0/ae/ba/e0aebafc-ce8d-c03a-24e2-4170b869db28/AppIcon-0-0-1x_U007epad-0-1-0-sRGB-0-85-220.png/512x512bb.jpg")
        case "mxx": URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/9f/06/36/9f0636f9-2a00-d362-c93b-7bd6429f32d5/AppIcon-0-0-1x_U007epad-0-1-85-220.png/512x512bb.jpg")
        case "dnp": URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/0f/82/9c/0f829cae-8083-b346-c954-33ccde053237/AppIcon-0-0-1x_U007emarketing-0-8-0-0-0-85-220.png/512x512bb.jpg")
        case "sst": URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/05/df/eb/05dfeb55-3815-254d-8d48-281250fa3b83/AppIcon-0-0-1x_U007epad-0-1-0-85-220.png/512x512bb.jpg")
        case "prv": URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/eb/cc/ce/ebccce0a-aa03-fe29-16e2-49c709f12266/AppIcon-0-0-1x_U007epad-0-1-0-0-85-220.png/512x512bb.jpg")
        case "mp9": URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/57/74/8e/57748ef0-0013-202b-7dbe-7c4a192751b3/AppIcon-0-0-1x_U007emarketing-0-11-0-85-220.png/512x512bb.jpg")
        case "fil", "fip": URL(string: "https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/e7/b9/95/e7b995b2-bf3f-d8e9-0c16-10ac32592f75/AppIcon-0-0-1x_U007emarketing-0-8-0-0-85-220.png/512x512bb.jpg")
        default: nil
        }
    }
}

/// Icono de la app de cada plataforma, cuadrado y redondeado como en iPhone.
struct PlatformMarkImage: View {
    let id: String
    var side: CGFloat
    var body: some View {
        Group {
            if let url = PlatformMark.iconURL(for: id) {
                AsyncImage(url: url) { state in
                    if let image = state.image {
                        image.resizable().scaledToFill()
                    } else if let asset = PlatformMark.assetName(for: id), let fallback = UIImage(named: asset) {
                        Image(uiImage: fallback).renderingMode(.original).resizable().scaledToFit()
                            .padding(side * 0.12).background(Color.black.opacity(0.55))
                    } else {
                        Color.black.opacity(0.55)
                    }
                }
            } else {
                Color.black.opacity(0.55)
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: side * 0.24))
        .overlay {
            RoundedRectangle(cornerRadius: side * 0.24)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
                .allowsHitTesting(false)
        }
        .accessibilityHidden(true)
    }
}

private struct PlatformChoice: View {
    @Environment(\.colorScheme) private var scheme
    let platform: Service
    let selected: Bool
    let choose: () -> Void
    var body: some View {
        Button(action: choose) {
            HStack(spacing: 3) {
                PlatformMarkImage(id: platform.id, side: 24)
                Text(platform.name).font(.caption2.weight(selected ? .bold : .semibold))
                    .lineLimit(2).minimumScaleFactor(0.82)
                    .multilineTextAlignment(.leading).layoutPriority(1)
            }
            .padding(.horizontal, 3).padding(.vertical, 3)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(Color.controlInk(scheme, selected: selected))
            .contentShape(Capsule())
            .glassEffect(.regular.tint(Color.glassTint(scheme, selected: selected)).interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(platform.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct PlatformGrid: View {
    let choices: [Service]
    let selection: String
    let choose: (String) -> Void
    var body: some View {
        GlassEffectContainer(spacing: 5) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 4), spacing: 5) {
                ForEach(choices) { p in
                    if PlatformMark.iconURL(for: p.id) != nil {
                        PlatformChoice(platform: p, selected: selection == p.id) { choose(p.id) }
                            .accessibilityIdentifier("platform-option-\(p.id)")
                    } else {
                        Option(name: p.name, isOn: selection == p.id, compact: true) { choose(p.id) }
                            .accessibilityIdentifier("platform-option-\(p.id)")
                    }
                }
            }
        }
    }
}

struct InfoBox: View {
    var icon: String
    var title: String
    var message: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 28)).foregroundStyle(Color.gold).accessibilityHidden(true)
            Text(title).font(.headline.weight(.bold))
            Text(message).font(.subheadline).multilineTextAlignment(.center).foregroundStyle(Color.qvQuiet)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16).padding(.vertical, 22).frame(maxWidth: .infinity)
        .modifier(CardSurface())
    }
}

struct MainAction: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme
    let title: String
    let systemImage: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage).font(.subheadline.weight(.bold))
                .lineLimit(1).frame(minHeight: 44)
        }
        .buttonStyle(.glassProminent).tint(Color.badgeYellow).foregroundStyle(isEnabled ? Color.black : Color.controlInk(scheme, selected: false).opacity(0.70))
    }
}

struct SynopsisServices: View {
    let offers: [Offer]
    var body: some View {
        if offers.isEmpty {
            Text("Sin suscripción ahora").font(.caption).foregroundStyle(Color.qvQuiet)
        } else {
            ViewThatFits(in: .horizontal) {
                row.fixedSize(horizontal: true, vertical: false)
                ScrollView(.horizontal) { row }.scrollIndicators(.hidden)
            }
        }
    }
    private var row: some View {
        HStack(spacing: 7) {
            ForEach(offers) { offer in
                if PlatformMark.iconURL(for: offer.id) != nil {
                    ZStack {
                        PlatformMarkImage(id: offer.id, side: 28)
                    }.accessibilityElement(children: .ignore).accessibilityLabel(offer.name)
                        .accessibilityIdentifier("platform-summary-\(offer.id)")
                } else {
                    Text(offer.name).font(.caption2.weight(.semibold)).foregroundStyle(Color.qvText)
                        .lineLimit(1).padding(.horizontal, 7)
                        .frame(height: 28)
                        .background(Color.qvInset, in: .capsule)
                }
            }
        }
    }
}
