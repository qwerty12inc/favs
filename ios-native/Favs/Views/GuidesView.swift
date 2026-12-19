import SwiftUI

struct GuidesView: View {
    @Environment(CatalogStore.self) private var catalog

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(catalog.guides) { guide in
                        NavigationLink(value: guide) { GuideCard(guide: guide, city: guide.city.flatMap(catalog.city(id:))) }
                            .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(Color.favsCanvas)
            .navigationTitle("Guides")
            .navigationDestination(for: Guide.self) { GuideDetailView(guide: $0) }
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .overlay {
                if catalog.guides.isEmpty {
                    ContentUnavailableView("Guides are coming", systemImage: "book",
                                           description: Text("Event guides and local picks will appear here."))
                }
            }
        }
    }
}

/// Wise-like cover: the guide title in huge caps on a bright color (design system v0.1).
struct GuideCard: View {
    let guide: Guide
    let city: City?
    @Environment(CatalogStore.self) private var catalog
    var body: some View {
        GuideCover(title: guide.title, kicker: guide.kicker(city: city), meta: "\(catalog.places(for: guide).count) places",
                   tone: GuideCover.tone(for: guide.id))
    }
}

extension Guide {
    /// "20–25 Apr · Milan": dates (if any) and the city name.
    func kicker(city: City?) -> String? {
        let parts = [dateRange, city?.name].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// "Apr 20", "Apr 20–25" or "Apr 28–May 2".
    var dateRange: String? {
        guard let start = startDate.flatMap(Self.parse) else { return startDate }
        let end = endDate.flatMap(Self.parse) ?? start
        let cal = Calendar.current
        let from = Self.format(start, "MMM d")
        if cal.isDate(start, inSameDayAs: end) { return from }
        let sameMonth = cal.isDate(start, equalTo: end, toGranularity: .month)
        return "\(from)–\(Self.format(end, sameMonth ? "d" : "MMM d"))"
    }

    private static func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = pattern
        return f.string(from: date)
    }

    private static func parse(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)
    }
}

/// Guide page per Figma "03 Подборка": big cover, intro text, then numbered places.
struct GuideDetailView: View {
    let guide: Guide
    @Environment(CatalogStore.self) private var catalog

    var body: some View {
        let places = catalog.places(for: guide)
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                GuideCover(title: guide.title, kicker: guide.kicker(city: guide.city.flatMap(catalog.city(id:))),
                           meta: "\(places.count) places", tone: GuideCover.tone(for: guide.id), height: 300)

                if guide.subtitle != nil || guide.body != nil {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        if let sub = guide.subtitle {
                            Text(sub).font(.title3.weight(.bold)).foregroundStyle(Color.favsTextPrimary)
                        }
                        if let body = guide.body {
                            Text(body).font(.body).foregroundStyle(Color.favsTextSecondary)
                        }
                    }
                    .padding(.horizontal, Spacing.xs)
                }

                FavsSectionHeader(title: "Places")
                VStack(spacing: Spacing.md) {
                    ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                        NavigationLink(value: place) {
                            HStack(alignment: .center, spacing: Spacing.md) {
                                Text("\(index + 1)")
                                    .font(.favsDisplay(17))
                                    .foregroundStyle(Color.favsTextOnHighlight)
                                    .frame(width: 32, height: 32)
                                    .background(Color.favsSun, in: Circle())
                                PlaceRow(place: place)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Color.favsTextTertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .background(Color.favsCanvas)
        .navigationTitle(guide.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
