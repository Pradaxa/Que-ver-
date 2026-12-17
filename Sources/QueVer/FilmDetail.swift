import SwiftUI

struct FilmDetail: View {
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var library: Library
    @Environment(\.dismiss) private var dismiss
    @State var film: Film
    @State private var fullSynopsis = false

    var body: some View {
        NavigationStack {
            ZStack {
                Horizon()
                ScrollView {
                    VStack(alignment: .leading, spacing: 11) {
                        CardPanel {
                            HStack(alignment: .top, spacing: 12) {
                                FilmCover(film: film).frame(width: 96, height: 144)
                                    .clipShape(.rect(cornerRadius: 10)).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(film.title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                                    Text(film.summary).font(.subheadline).foregroundStyle(Color.qvQuiet)
                                    if let rating = film.imdb {
                                        HStack(spacing: 5) {
                                            Text("IMDb").font(.caption.weight(.heavy)).foregroundStyle(.black)
                                                .padding(4).background(Color.badgeYellow, in: .rect(cornerRadius: 4))
                                            Text(rating, format: .number.precision(.fractionLength(1))).font(.subheadline.weight(.bold))
                                        }
                                    }
                                    CompactServices(offers: film.services)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Divider()
                            GlassEffectContainer(spacing: 5) {
                                HStack(spacing: 5) {
                                    Option(name: "Pendiente", icon: "hourglass", isOn: library.isPending(film), compact: true) { library.mark(film, "pending") }
                                    Option(name: "Vista", icon: "checkmark.circle", isOn: library.isWatched(film), compact: true) { library.mark(film, "seen") }
                                    Option(name: "Con Lola", icon: "heart", isOn: library.titleWithLola(film), compact: true) { library.mark(film, "lola") }
                                }
                            }
                        }
                        if let seasons = film.seasonsList, !seasons.isEmpty {
                            CardPanel {
                                Text("Temporadas").font(.headline).accessibilityAddTraits(.isHeader)
                                ForEach(seasons.sorted { $0.num < $1.num }) { season in
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text("Temporada \(season.num)").font(.subheadline.weight(.semibold))
                                            Spacer()
                                            let isPending = library.pendingSeasons(film).contains(season.num)
                                            let withLola = library.lolaSeasons(film).contains(season.num)
                                            GlassEffectContainer(spacing: 5) {
                                                HStack(spacing: 5) {
                                                    seasonButton("hourglass", "Temporada \(season.num) pendiente", isPending) { library.markSeason(film, season.num, withLola: false) }
                                                    seasonButton("heart", "Temporada \(season.num) con Lola", withLola) { library.markSeason(film, season.num, withLola: true) }
                                                }
                                            }
                                        }
                                        CompactServices(offers: season.plats)
                                    }
                                }
                            }
                        }
                        if let text = film.synopsis, !text.isEmpty {
                            CardPanel {
                                Text("Sinopsis").font(.headline).accessibilityAddTraits(.isHeader)
                                Text(text).font(.subheadline).foregroundStyle(Color.qvQuiet).lineLimit(fullSynopsis ? nil : 4)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if text.count > 150 {
                                    Button(fullSynopsis ? "Leer menos" : "Leer más") { fullSynopsis.toggle() }
                                        .buttonStyle(.glass).tint(Color.gold)
                                }
                            }
                        }
                        if !(film.director ?? []).isEmpty || !(film.actors ?? []).isEmpty {
                            CardPanel {
                                if let a = film.director, !a.isEmpty {
                                    Text("Dirección").font(.headline); Text(a.joined(separator: ", ")).font(.subheadline).foregroundStyle(Color.qvQuiet)
                                }
                                if let a = film.actors, !a.isEmpty {
                                    Text("Reparto").font(.headline); Text(a.joined(separator: ", ")).font(.subheadline).foregroundStyle(Color.qvQuiet)
                                }
                            }
                        }
                    }.padding(12)
                }
            }
            .navigationTitle("Ficha")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cerrar", systemImage: "xmark") { dismiss() }.tint(Color.gold) } }
        }
        .task(id: film.id) { if let details = try? await library.catalog.detail(film), !Task.isCancelled { film = details } }
    }
    private func seasonButton(_ icon: String, _ label: String, _ selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).frame(width: 44, height: 44)
                .foregroundStyle(Color.controlInk(scheme, selected: selected))
                .glassEffect(.regular.tint(Color.glassTint(scheme, selected: selected)).interactive(), in: .circle)
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
