import SwiftUI

struct FilmCover: View {
    let film: Film
    private let colors = [Color(red: 0.33, green: 0.22, blue: 0.48), Color(red: 0.23, green: 0.39, blue: 0.53),
                          Color(red: 0.59, green: 0.3, blue: 0.2), Color(red: 0.40, green: 0.28, blue: 0.12)]
    var base: Color {
        colors[film.id.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % colors.count }]
    }
    private var blankCover: some View {
        ZStack {
            LinearGradient(colors: [base, .black.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 12) {
                Image(systemName: film.isSeries ? "tv" : "film.stack").font(.title)
                Text(film.title).font(.headline).multilineTextAlignment(.center).lineLimit(3).padding(.horizontal, 5)
            }.foregroundStyle(.white.opacity(0.93))
        }
    }
    var body: some View {
        Group {
            if let url = Film.trustedMedia(film.posterBig ?? film.poster) {
                AsyncImage(url: url) { state in
                    if let image = state.image { image.resizable().scaledToFill() }
                    else { blankCover }
                }
            } else { blankCover }
        }
        .clipped()
    }
}

/// El desplazamiento, encaje y rebote son del ScrollView de iOS. Las caras son
/// vistas decorativas SwiftUI: no se maneja ningún gesto a mano ni se usa WebKit.
struct DiscCarousel: View {
    @EnvironmentObject private var library: Library
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let films: [Film]
    var ranked = false
    var watched = false
    @Environment(\.colorScheme) private var scheme
    let open: (Film) -> Void
    @State private var scrollID: String?
    @State private var presentation: Double = 0
    @State private var advancing = true
    private let slot: CGFloat = 84
    private var selected: Int { min(max(0, Int(presentation.rounded())), films.count - 1) }
    private var visible: Range<Int> {
        films.indices.dropFirst(max(0, selected - 4)).prefix(9)
    }
    private var monthLabels: [String] {
        var seen = Set<String>()
        return films.map(\.month).filter { seen.insert($0).inserted }
    }
    private var monthHeight: CGFloat { CGFloat(min(3, monthLabels.count)) * 20 }

    var body: some View {
        if !films.isEmpty {
            GeometryReader { layout in
                let h = layout.size.height
                let width = layout.size.width
                let captions: CGFloat = films[selected].services.isEmpty ? 161 : 176
                let seasonSpace: CGFloat = library.pendingSeasons(films[selected]).isEmpty ? 0 : 20
                let posterWidth = max(74, min(width * 0.53, 224, (h - captions - seasonSpace - (watched ? monthHeight + 7 : 0)) / 1.5))
                let posterHeight = posterWidth * 1.5
                VStack(spacing: 7) {
                    if watched { months }
                    coverTrack(width: width, height: posterHeight + 12, posterWidth: posterWidth)
                        .frame(maxHeight: .infinity)
                    synopsis(films[selected])
                }
            }
        }
    }

    private func coverTrack(width: CGFloat, height: CGFloat, posterWidth: CGFloat) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(films) { film in
                    Button {
                        if films[selected].id == film.id { open(film) }
                        else { withAnimation(reduceMotion ? nil : .smooth(duration: 0.32)) { scrollID = film.id } }
                    } label: {
                        Color.clear.frame(width: slot, height: height).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(film.title)
                    .accessibilityAddTraits(films[selected].id == film.id ? .isSelected : [])
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, max(0, (width - slot) / 2), for: .scrollContent)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .never, anchor: .center))
        .scrollPosition(id: $scrollID, anchor: .center)
        .onScrollGeometryChange(for: Double.self) { geometry in
            Double((geometry.contentOffset.x + geometry.contentInsets.leading) / slot)
        } action: { _, value in
            let visible = min(Double(films.count - 1) + 0.25, max(-0.25, value))
            if abs(visible - presentation) > 0.0005 { advancing = visible > presentation }
            presentation = visible
        }
        .frame(width: width, height: height)
        .overlay {
            ZStack {
                ForEach(Array(visible), id: \.self) { index in
                    let film = films[index]
                    let gap = Double(index) - presentation
                    if abs(gap) < 3.15 {
                        rendered(film, width: posterWidth, gap: gap)
                            .zIndex(-abs(gap) + ((advancing ? gap > 0 : gap < 0) ? 0.002 : 0))
                    }
                }
            }
            .frame(width: width, height: height).clipped()
            .allowsHitTesting(false).accessibilityHidden(true)
        }
        .accessibilityIdentifier("disc-carousel")
        .onChange(of: films.map(\.id)) { previous, now in
            let priorIndex = min(previous.count - 1, max(0, Int(presentation.rounded())))
            let active = previous.indices.contains(priorIndex) ? previous[priorIndex] : nil
            let retained = active.flatMap { now.firstIndex(of: $0) } ?? 0
            scrollID = now.indices.contains(retained) ? now[retained] : nil
            presentation = Double(retained)
        }
    }

    private func rendered(_ film: Film, width: CGFloat, gap: Double) -> some View {
        let magnitude = abs(gap)
        let progress = min(1, magnitude)
        let direction = gap < 0 ? -1.0 : 1.0
        let shape = progress * progress * (3 - 2 * progress)
        let spacing = Double(width) * 0.49 * progress + magnitude * 49
        let angle = 79 * shape
        let h = width * 1.5
        let spine = FilmCover(film: film).base
        return ZStack {
            FilmCover(film: film)
                .frame(width: width, height: h)
                .clipShape(.rect(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.2), lineWidth: 1) }
                .rotation3DEffect(.degrees(-direction * angle), axis: (0, 1, 0), perspective: 0.58)
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 5)
                    .fill(LinearGradient(colors: [.white.opacity(0.24), spine, .black.opacity(0.74)], startPoint: .leading, endPoint: .trailing))
                    .overlay {
                        Text(film.title).font(.caption2.weight(.bold)).lineLimit(1)
                            .frame(width: h - 22).rotationEffect(.degrees(-90)).foregroundStyle(.white)
                    }
                    .frame(width: 23, height: h - 8)
            }
            .opacity(max(0, (progress - 0.18) / 0.82))
            .offset(x: CGFloat(-direction) * width * 0.15 * CGFloat(progress))
        }
        .scaleEffect(1 - 0.10 * progress)
        .offset(x: CGFloat(direction * spacing))
        .opacity(magnitude > 2.7 ? max(0, (3.15 - magnitude) / 0.45) : 1)
    }

    private var months: some View {
        let names = monthLabels
        let counts = Dictionary(grouping: films, by: \.month).mapValues(\.count)
        let active = films[selected].month
        return ScrollViewReader { reader in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(names, id: \.self) { name in
                        HStack(spacing: 7) {
                            Label(name.capitalized, systemImage: "calendar").font(.caption.weight(.semibold))
                            Text("\(counts[name, default: 0])").font(.caption2.monospacedDigit())
                        }
                        .foregroundStyle(name == active ? Color.gold : Color.qvQuiet.opacity(0.65))
                        .frame(minHeight: 19).id(name)
                    }
                }.padding(.horizontal, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onChange(of: active) { _, value in
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { reader.scrollTo(value, anchor: .center) }
            }
        }
        .frame(height: monthHeight)
        .accessibilityIdentifier("visible-months")
    }

    private func synopsis(_ film: Film) -> some View {
        CardPanel(space: 5) {
            HStack(spacing: 6) {
                if ranked { Text("#\(selected + 1)").font(.headline.weight(.heavy)).foregroundStyle(Color.gold) }
                Text(film.title).font(.headline.weight(.bold)).lineLimit(2).accessibilityIdentifier("current-film")
                if library.withLola(film) { Image(systemName: "heart.fill").foregroundStyle(.pink).accessibilityLabel("Con Lola") }
            }
            Text(film.summary).font(.caption).foregroundStyle(Color.qvQuiet).lineLimit(2)
            let seasons = library.pendingSeasons(film)
            if !seasons.isEmpty {
                let flags = library.lolaSeasons(film)
                HStack(spacing: 7) {
                    ForEach(seasons.prefix(8), id: \.self) { season in
                        if flags.contains(season) {
                            Label("T\(season)", systemImage: "heart.fill").foregroundStyle(.pink)
                                .accessibilityLabel("Temporada \(season) con Lola")
                        } else { Text("T\(season)").accessibilityLabel("Temporada \(season) pendiente") }
                    }
                }.font(.caption2.weight(.semibold))
            }
            CompactServices(offers: film.services)
            HStack {
                if let rating = film.imdb {
                    Text("IMDb").font(.caption2.weight(.heavy)).foregroundStyle(.black)
                        .padding(.horizontal, 4).padding(.vertical, 2).background(Color.badgeYellow, in: .rect(cornerRadius: 3))
                    Text(rating, format: .number.precision(.fractionLength(1))).font(.caption.weight(.bold))
                }
                Spacer(minLength: 6)
                Button { open(film) } label: {
                    Label("Abrir ficha", systemImage: "arrow.down").font(.caption.weight(.bold)).frame(minHeight: 44)
                }.buttonStyle(.glass).tint(Color.gold).foregroundStyle(Color.controlInk(scheme, selected: false)).accessibilityIdentifier("open-film")
            }
        }
        .overlay(alignment: .top) { Capsule().fill(Color.gold).frame(height: 1.5).padding(.horizontal, 12).allowsHitTesting(false) }
    }
}
