import SwiftUI

extension Color {
    static let gold = Color(red: 1, green: 0.87, blue: 0.18)
    static let qvText = Color(red: 0.93, green: 0.96, blue: 1)
    static let qvQuiet = Color(red: 0.74, green: 0.80, blue: 0.87)
}

struct Horizon: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        LinearGradient(stops: [
            .init(color: scheme == .dark ? Color(red: 0.04, green: 0.10, blue: 0.28) : Color(red: 0.13, green: 0.23, blue: 0.45), location: 0),
            .init(color: scheme == .dark ? Color(red: 0.15, green: 0.10, blue: 0.24) : Color(red: 0.30, green: 0.23, blue: 0.41), location: 0.51),
            .init(color: scheme == .dark ? Color(red: 0.35, green: 0.22, blue: 0.035) : Color(red: 0.55, green: 0.40, blue: 0.14), location: 1)
        ], startPoint: .leading, endPoint: .trailing)
        .ignoresSafeArea()
    }
}

struct CardSurface: ViewModifier {
    var radius: CGFloat = 18
    func body(content: Content) -> some View {
        content.background(.black.opacity(0.30), in: .rect(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius).strokeBorder(.white.opacity(0.13), lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

struct CardPanel<Content: View>: View {
    var space: CGFloat = 9
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: space) { content }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .modifier(CardSurface())
    }
}

struct Option: View {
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
            .foregroundStyle(isOn ? Color.gold : .qvText)
            .contentShape(Capsule())
            .glassEffect(.regular.tint(isOn ? .gold.opacity(0.22) : .black.opacity(0.28)).interactive(), in: .capsule)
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

struct PlatformGrid: View {
    let choices: [Service]
    let selection: String
    let choose: (String) -> Void
    var body: some View {
        GlassEffectContainer(spacing: 5) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 4), spacing: 5) {
                ForEach(choices) { p in
                    Option(name: p.name, isOn: selection == p.id, compact: true) { choose(p.id) }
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
            Image(systemName: icon).font(.system(size: 28)).foregroundStyle(.gold).accessibilityHidden(true)
            Text(title).font(.headline.weight(.bold))
            Text(message).font(.subheadline).multilineTextAlignment(.center).foregroundStyle(.qvQuiet)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16).padding(.vertical, 22).frame(maxWidth: .infinity)
        .modifier(CardSurface())
    }
}

struct MainAction: View {
    let title: String
    let systemImage: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage).font(.subheadline.weight(.bold))
                .lineLimit(1).frame(minHeight: 44)
        }
        .buttonStyle(.glassProminent).tint(.gold).foregroundStyle(Color.black)
    }
}

struct CompactServices: View {
    let offers: [Offer]
    var body: some View {
        if offers.isEmpty {
            Text("Sin suscripción ahora").font(.caption).foregroundStyle(.qvQuiet)
        } else {
            HStack(spacing: 8) {
                ForEach(Array(offers.prefix(5))) { offer in
                    if let icon = Film.trustedMedia(offer.icon) {
                        AsyncImage(url: icon) { phase in
                            if let image = phase.image { image.resizable().scaledToFit() }
                            else { Image(systemName: "play.tv.fill").foregroundStyle(.gold) }
                        }
                        .frame(width: 23, height: 23).clipShape(.rect(cornerRadius: 5))
                        .accessibilityLabel(offer.name)
                    } else {
                        Text(offer.name).font(.caption2.weight(.semibold)).lineLimit(1)
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .background(.white.opacity(0.09), in: .capsule)
                    }
                }
            }
        }
    }
}
