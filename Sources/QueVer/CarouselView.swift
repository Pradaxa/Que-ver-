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

enum DiscDragPhysics {
    // Larger travel makes a committed change take more finger movement. Ease away
    // from each parked cover without interrupting the native ScrollView gesture.
    static let slot: CGFloat = 124
    static func visualPosition(_ raw: Double) -> Double {
        let base = floor(raw)
        let progress = raw - base
        let eased = progress * progress * (3 - 2 * progress)
        return base + 0.72 * eased + 0.28 * progress
    }
}

/// Native ScrollView owns scrolling, snapping and bouncing; only the 3D projection is drawn here.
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
    @State private var lastInfoIndex: Int?
    @State private var scrollIsIdle = true
    @State private var hapticTick = 0
    @ScaledMetric(relativeTo: .headline) private var titleBand: CGFloat = 43
    @ScaledMetric(relativeTo: .caption) private var metaBand: CGFloat = 34
    @ScaledMetric(relativeTo: .caption) private var providerBand: CGFloat = 30
    @ScaledMetric(relativeTo: .caption) private var actionBand: CGFloat = 44
    private let slot = DiscDragPhysics.slot
    private var cardHeight: CGFloat { titleBand + 18 + metaBand + providerBand + actionBand + 35 }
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
                let monthsSpace = watched ? monthHeight + 7 : 0
                let trackSpace = h - cardHeight - monthsSpace - 19
                let posterWidth = max(68, min(width * (ranked ? 0.56 : 0.53), 224, trackSpace / 1.5))
                if trackSpace < 102 {
                    ScrollView { contents(width: width, posterWidth: posterWidth) }
                        .scrollIndicators(.hidden)
                } else {
                    contents(width: width, posterWidth: posterWidth)
                }
            }
            .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: hapticTick)
        }
    }

    private func contents(width: CGFloat, posterWidth: CGFloat) -> some View {
        VStack(spacing: 7) {
            if watched { months }
            coverTrack(width: width, height: posterWidth * 1.5 + 12, posterWidth: posterWidth)
                .frame(maxHeight: .infinity)
            synopsis(films[selected])
        }
    }

    private func coverTrack(width: CGFloat, height: CGFloat, posterWidth: CGFloat) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(films) { film in
                    Button {
                        if films[selected].id == film.id { open(film) }
                        else { withAnimation(reduceMotion ? nil : .smooth(duration: 0.49)) { scrollID = film.id } }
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
        .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne, anchor: .center))
        .scrollPosition(id: $scrollID, anchor: .center)
        .onScrollGeometryChange(for: Double.self) { geometry in
            Double((geometry.contentOffset.x + geometry.contentInsets.leading) / slot)
        } action: { _, value in
            let visible = min(Double(films.count - 1) + 0.25, max(-0.25, value))
            presentation = visible
            // La info de abajo cambia al redondear a la portada siguiente:
            // la vibración salta en ese mismo instante, no al pararse el scroll.
            let infoIndex = min(max(0, Int(visible.rounded())), films.count - 1)
            if !scrollIsIdle, let lastInfoIndex, lastInfoIndex != infoIndex {
                hapticTick &+= 1
            }
            lastInfoIndex = infoIndex
        }
        .onScrollPhaseChange { _, phase, _ in
            scrollIsIdle = phase == .idle
        }
        .frame(width: width, height: height)
        .overlay {
            let visual = reduceMotion ? presentation : DiscDragPhysics.visualPosition(presentation)
            ZStack {
                ForEach(Array(visible), id: \.self) { index in
                    let film = films[index]
                    let gap = Double(index) - visual
                    if abs(gap) < 3.15 {
                        rendered(film, width: posterWidth, gap: gap)
                            .zIndex(Double(index))
                    }
                }
            }
            .frame(width: width, height: height).clipped()
            .allowsHitTesting(false).accessibilityHidden(true)
        }
        .accessibilityIdentifier("disc-carousel")
        .onChange(of: films.map(\.id), initial: true) { previous, now in
            let priorIndex = min(previous.count - 1, max(0, Int(presentation.rounded())))
            let active = previous.indices.contains(priorIndex) ? previous[priorIndex] : nil
            let retained = active.flatMap { now.firstIndex(of: $0) } ?? 0
            let id = now.indices.contains(retained) ? now[retained] : nil
            scrollID = id
            lastInfoIndex = retained
            presentation = Double(retained)
        }
    }

    private func rendered(_ film: Film, width: CGFloat, gap: Double) -> some View {
        DiscBox(film: film, width: width, gap: gap)
            .opacity(abs(gap) > 2.7 ? max(0, (3.15 - abs(gap)) / 0.45) : 1)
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
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top, spacing: 6) {
                if ranked { Text("#\(selected + 1)").font(.headline.weight(.heavy)).foregroundStyle(Color.gold) }
                Text(film.title).font(.headline.weight(.bold)).lineLimit(2).accessibilityIdentifier("current-film")
                if library.withLola(film) { Image(systemName: "heart.fill").foregroundStyle(.pink).accessibilityLabel("Con Lola") }
            }
            .frame(height: titleBand, alignment: .topLeading)
            Text(film.isSeries ? "Serie" : "Película").font(.caption.weight(.semibold)).foregroundStyle(Color.gold)
                .frame(height: 18, alignment: .topLeading).accessibilityIdentifier("film-kind")

            let metadata = ([film.dateInfo] + Array((film.genres ?? []).prefix(3)))
                .filter { !$0.isEmpty }.joined(separator: " · ")
            Text(metadata).font(.caption).foregroundStyle(Color.qvQuiet).lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: metaBand, alignment: .topLeading)
                .accessibilityHidden(metadata.isEmpty)

            SynopsisServices(offers: film.services)
                .frame(height: providerBand, alignment: .center)

            HStack(spacing: 6) {
                if let rating = film.imdb {
                    Text("IMDb").font(.caption2.weight(.heavy)).foregroundStyle(.black)
                        .padding(.horizontal, 4).padding(.vertical, 2).background(Color.badgeYellow, in: .rect(cornerRadius: 3))
                    Text(rating, format: .number.precision(.fractionLength(1))).font(.caption.weight(.bold))
                }
                let seasons = library.pendingSeasons(film)
                if !seasons.isEmpty {
                    let flags = library.lolaSeasons(film)
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            ForEach(seasons, id: \.self) { season in
                                if flags.contains(season) {
                                    Label("T\(season)", systemImage: "heart.fill").foregroundStyle(.pink)
                                        .accessibilityLabel("Temporada \(season) con Lola")
                                } else { Text("T\(season)").accessibilityLabel("Temporada \(season) pendiente") }
                            }
                        }.font(.caption2.weight(.semibold)).fixedSize(horizontal: true, vertical: false)
                    }.scrollIndicators(.hidden)
                } else { Spacer(minLength: 4) }
                Button { open(film) } label: {
                    Label("Abrir ficha", systemImage: "arrow.down").font(.caption.weight(.bold))
                        .lineLimit(1).minimumScaleFactor(0.8).frame(minHeight: 44)
                }.buttonStyle(.glass).tint(Color.gold).foregroundStyle(Color.controlInk(scheme, selected: false))
                    .layoutPriority(1).accessibilityIdentifier("open-film")
            }.frame(height: max(44, actionBand))
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: cardHeight, alignment: .topLeading)
        .modifier(CardSurface())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("disc-summary")
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(
                    LinearGradient(stops: [
                        .init(color: .gold.opacity(0.92), location: 0),
                        .init(color: .gold.opacity(0.56), location: 0.10),
                        .init(color: .gold.opacity(0.18), location: 0.22),
                        .init(color: .gold.opacity(0), location: 0.40)
                    ], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.5
                )
                .allowsHitTesting(false)
        }
    }
}
