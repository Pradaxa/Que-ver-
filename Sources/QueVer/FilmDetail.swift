import SwiftUI

struct FilmDetail: View {
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var library: Library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State var film: Film
    @State private var selectedSeason: Int?

    var body: some View {
        NavigationStack {
            ZStack {
                Horizon()
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        CardPanel(space: 12) {
                            header
                            Divider()
                            availability
                            primaryActions
                            if !film.detailSeasonNumbers.isEmpty { seasons }
                            detailAction(withLola: true)
                        }
                        if let details = film.detailCredits {
                            CardPanel(space: 13) {
                                if let direction = details.direction { field("Dirección", direction) }
                                if let cast = details.cast { field("Reparto principal", cast) }
                                if let synopsis = details.synopsis { field("Sinopsis", synopsis) }
                            }
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                }
                .accessibilityIdentifier("detail-scroll")
            }
            .navigationTitle("Ficha")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button("Cerrar", systemImage: "xmark") { dismiss() }.tint(Color.gold)
            } }
        }
        .task(id: film.id) {
            if let details = try? await library.catalog.detail(film), !Task.isCancelled {
                film = details
                if let selectedSeason, !details.detailSeasonNumbers.contains(selectedSeason) { self.selectedSeason = nil }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if Film.trustedMedia(film.posterBig ?? film.poster) != nil {
                    FilmCover(film: film)
                } else {
                    ZStack {
                        LinearGradient(colors: [FilmCover(film: film).base, .black.opacity(0.78)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                        Image(systemName: film.isSeries ? "tv" : "film.stack").font(.title2)
                            .foregroundStyle(.white.opacity(0.93))
                    }
                }
            }
            .frame(width: 70, height: 105)
            .clipShape(.rect(cornerRadius: 8)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 7) {
                Text(film.title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                Text(film.detailMetadata).font(.subheadline).foregroundStyle(Color.qvQuiet)
                    .accessibilityIdentifier("detail-metadata")
                HStack(spacing: 6) {
                    Text("IMDb").font(.caption.weight(.heavy)).foregroundStyle(.black)
                        .padding(.horizontal, 5).padding(.vertical, 3)
                        .background(Color.badgeYellow, in: .rect(cornerRadius: 4))
                    if let rating = film.imdb {
                        Text(rating, format: .number.precision(.fractionLength(1))).font(.subheadline.weight(.bold))
                    } else {
                        Text("Sin nota").font(.subheadline).foregroundStyle(Color.qvQuiet)
                    }
                }
                .accessibilityElement(children: .combine).accessibilityIdentifier("detail-rating")
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var availability: some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let selectedSeason { Text("Dónde verla · temporada \(selectedSeason)") }
                else { Text("Dónde verla") }
            }
            .font(.headline).accessibilityAddTraits(.isHeader).accessibilityIdentifier("detail-availability")
            if let offers = film.detailOffers(season: selectedSeason) {
                if offers.isEmpty { availabilityNote("Sin suscripción ahora") }
                else {
                    DetailFlow(spacing: 6) {
                        ForEach(offers) { offer in
                            DetailProvider(offer: offer)
                        }
                    }
                }
            } else { availabilityNote("Sin datos de esta temporada") }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func availabilityNote(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.subheadline).foregroundStyle(Color.qvQuiet).accessibilityIdentifier("detail-no-offers")
    }

    private var primaryActions: some View {
        let layout = dynamicType.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 5)) : AnyLayout(HStackLayout(spacing: 6))
        return GlassEffectContainer(spacing: 6) {
            layout {
                let isWatched = library.isWatched(film)
                pill(isWatched ? "Vista" : "Marcar vista", symbol: isWatched ? "checkmark" : "checkmark.circle", active: isWatched) {
                    library.mark(film, "seen")
                }.accessibilityIdentifier("detail-seen")
                detailAction(withLola: false)
            }
        }
    }

    private var seasons: some View {
        VStack(alignment: .leading, spacing: 4) {
            Divider()
            Text("Temporadas").font(.headline).accessibilityAddTraits(.isHeader)
            Text("Toca una para ver dónde está").font(.caption).foregroundStyle(Color.qvQuiet)
            GlassEffectContainer(spacing: 5) {
                DetailFlow(spacing: 5) {
                    ForEach(film.detailSeasonNumbers, id: \.self) { number in seasonChip(number) }
                }
            }
        }
    }

    private func seasonChip(_ number: Int) -> some View {
        let isSelected = selectedSeason == number
        let withLola = library.lolaSeasons(film).contains(number)
        let pending = library.pendingSeasons(film).contains(number)
        let state: LocalizedStringKey = withLola ? "Pendiente con Lola" : pending ? "Pendiente" : "Sin marcar"
        return Button {
            selectedSeason = isSelected ? nil : number
        } label: {
            HStack(spacing: 5) {
                Text("T\(number)").font(.subheadline.weight(.semibold))
                if withLola { Image(systemName: "heart.fill").font(.caption2) }
                else if pending { Image(systemName: "hourglass").font(.caption2) }
            }
            .padding(.horizontal, 11).frame(minWidth: 44, minHeight: 44)
            .foregroundStyle(Color.controlInk(scheme, selected: isSelected || pending))
            .glassEffect(.regular.tint(Color.glassTint(scheme, selected: isSelected || pending)).interactive(), in: .capsule)
            .overlay { Capsule().strokeBorder(Color.gold.opacity(isSelected ? 0.75 : 0), lineWidth: 1).allowsHitTesting(false) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Temporada \(number)")
        .accessibilityValue(Text(state))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("detail-season-\(number)")
    }

    private func detailAction(withLola: Bool) -> some View {
        let active: Bool
        if let selectedSeason {
            active = (withLola ? library.lolaSeasons(film) : library.pendingSeasons(film)).contains(selectedSeason)
        } else { active = withLola ? library.titleWithLola(film) : library.isPending(film) }
        let name: LocalizedStringKey = withLola ? (active ? "Con Lola" : "Ver con Lola") : (active ? "Pendiente de ver" : "Marcar pendiente")
        return pill(name, symbol: withLola ? (active ? "heart.fill" : "heart") : (active ? "checkmark" : "hourglass"), active: active) {
            if let selectedSeason { library.markSeason(film, selectedSeason, withLola: withLola) }
            else { library.mark(film, withLola ? "lola" : "pending") }
        }
        .accessibilityIdentifier(withLola ? "detail-lola" : "detail-pending")
    }

    private func pill(_ title: LocalizedStringKey, symbol: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8).padding(.vertical, 5)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(Color.controlInk(scheme, selected: active))
                .contentShape(Capsule())
                .glassEffect(.regular.tint(Color.glassTint(scheme, selected: active)).interactive(), in: .capsule)
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
    }

    private func field(_ name: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.headline).accessibilityAddTraits(.isHeader)
            Text(value).font(.subheadline).foregroundStyle(Color.qvQuiet)
                .fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DetailProvider: View {
    let offer: Offer
    var body: some View {
        HStack(spacing: 5) {
            if let artwork = PlatformMark.image(for: offer.id) {
                Image(uiImage: artwork).renderingMode(.original).resizable().scaledToFit()
                    .padding(2).frame(width: 21, height: 16)
                    .background(PlatformMark.plate(for: offer.id), in: .rect(cornerRadius: 3))
                    .accessibilityHidden(true)
            }
            Text(offer.name).font(.caption.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .foregroundStyle(Color.qvText).background(Color.qvInset, in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(offer.name))
        .accessibilityIdentifier("detail-provider-\(offer.id)")
    }
}

// Wrap rather than cut off availability or requiring a sideways scroll to reach a season.
private struct DetailFlow: Layout {
    let spacing: CGFloat
    private func frames(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var result: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for subview in subviews {
            let ideal = subview.sizeThatFits(.unspecified)
            let size = ideal.width > width ? subview.sizeThatFits(.init(width: width, height: nil)) : ideal
            if x > 0, x + size.width > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            result.append(.init(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return result
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rects = frames(subviews, width: proposal.width ?? .greatestFiniteMagnitude)
        return CGSize(width: rects.map(\.maxX).max() ?? 0, height: rects.map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rects = frames(subviews, width: proposal.width ?? bounds.width)
        for (subview, rect) in zip(subviews, rects) {
            subview.place(at: CGPoint(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY),
                          anchor: .topLeading, proposal: .init(rect.size))
        }
    }
}
