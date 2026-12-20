import SwiftUI
import MapKit
import CoreLocation

/// Home tab per Figma "01 Гиды": city and title, search that opens Ask, the next event,
/// the city's guides, mood chips (sent to Ask) and places open nearby.
struct GuidesView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(LocationProvider.self) private var location
    @AppStorage("explore.cityID") private var cityID: String = ""
    @AppStorage("explore.jumpCityID") private var jumpCityID: String = ""
    @AppStorage("root.tab") private var tab = "guides"
    @AppStorage("ask.prefill") private var askPrefill = ""

    private var city: City? { catalog.city(id: cityID) ?? catalog.cities.first }

    /// Guides with dates that haven't ended yet, soonest first.
    private var events: [Guide] {
        let today = Self.day.string(from: .now)
        return catalog.guides
            .filter { ($0.endDate ?? $0.startDate).map { $0 >= today } ?? false }
            .sorted { ($0.startDate ?? "") < ($1.startDate ?? "") }
    }

    /// Undated guides for the current city.
    private var cityGuides: [Guide] {
        catalog.guides.filter { $0.startDate == nil && ($0.city == nil || $0.city == city?.id) }
    }

    /// Three nearest places in the current city that are open now.
    private var nearby: [Place] {
        guard let city else { return [] }
        let here = location.location ?? CLLocation(latitude: city.center.latitude, longitude: city.center.longitude)
        return catalog.places(in: city.id)
            .filter { if case .open = PlaceMatcher.openState($0.openingHours, at: .now) { true } else { false } }
            .sorted {
                here.distance(from: CLLocation(latitude: $0.coordinates.latitude, longitude: $0.coordinates.longitude))
                    < here.distance(from: CLLocation(latitude: $1.coordinates.latitude, longitude: $1.coordinates.longitude))
            }
            .prefix(3).map { $0 }
    }

    private struct Mood: Identifiable {
        let emoji: String, title: LocalizedStringResource, ask: LocalizedStringResource
        var id: String { emoji }
    }

    private let moods: [Mood] = [
        .init(emoji: "💻", title: "Work", ask: "A quiet cafe to work on my laptop"),
        .init(emoji: "🥐", title: "Breakfast", ask: "Somewhere nice for breakfast"),
        .init(emoji: "🍷", title: "Evening with wine", ask: "A wine bar for the evening"),
        .init(emoji: "❤️", title: "Date", ask: "A cosy place for a date"),
        .init(emoji: "🖼", title: "After a show", ask: "Coffee after a museum or exhibition"),
        .init(emoji: "☔", title: "If it rains", ask: "A cosy indoor place for a rainy day"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    header
                    searchField
                    if let event = events.first { eventSection(event) }
                    if !cityGuides.isEmpty { guidesSection }
                    moodSection
                    if !nearby.isEmpty { nearbySection }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.xs)
                .padding(.bottom, 120)
            }
            .background(Color.favsCanvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Guide.self) { GuideDetailView(guide: $0) }
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .onAppear { location.request() }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Menu {
                    ForEach(catalog.cities.sorted { $0.name < $1.name }) { c in
                        Button(c.name) { cityID = c.id; jumpCityID = c.id }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text((city?.name ?? "").uppercased()).font(.caption2.weight(.semibold))
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(Color.favsAccent)
                }
                .accessibilityLabel("City: \(city?.name ?? ""). Change city")
                Text("Guides").font(.largeTitle.bold()).foregroundStyle(Color.favsTextPrimary)
            }
            Spacer()
            Button { tab = "profile" } label: {
                Circle()
                    .fill(LinearGradient(colors: [.favsLime, .favsCobalt], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 40, height: 40)
                    .overlay(Image(systemName: "person.fill").foregroundStyle(.white).font(.system(size: 17)))
            }
            .accessibilityLabel("Profile")
        }
    }

    /// Looks like a search field; opens Ask, where the sparkle does AI picks.
    private var searchField: some View {
        Button { tab = "ask" } label: {
            HStack(spacing: Spacing.xs) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.favsTextSecondary)
                Text("Coffee, museums, brunch…").font(.body).foregroundStyle(Color.favsTextSecondary)
                Spacer()
                Image(systemName: "sparkles").foregroundStyle(Color.favsAccent)
            }
            .padding(.horizontal, Spacing.md)
            .frame(height: 48)
            .background(Color.favsSurface, in: Capsule())
            .shadow(color: .black.opacity(0.1), radius: 6, y: 8)
        }
        .buttonStyle(.plain)
    }

    // MARK: Sections

    private func eventSection(_ event: Guide) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FavsSectionHeader(title: String(localized: "Coming up"))
            NavigationLink(value: event) {
                GuideCover(title: event.title, kicker: event.kicker(city: event.city.flatMap(catalog.city(id:))),
                           meta: String(localized: "\(catalog.places(for: event).count) places"),
                           tone: .lime, illustration: true)
            }
            .buttonStyle(.plain)
        }
    }

    private var guidesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FavsSectionHeader(title: city.map { String(localized: "Guides to \($0.name)") } ?? String(localized: "Guides"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    ForEach(cityGuides) { guide in
                        NavigationLink(value: guide) { guideTile(guide) }.buttonStyle(.plain)
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    /// 200 × 250 tile: title in display caps on top, places and author at the bottom.
    private func guideTile(_ guide: Guide) -> some View {
        let tone = GuideCover.tone(for: guide.id)
        return VStack(alignment: .leading, spacing: 2) {
            Text(guide.title.uppercased())
                .font(.favsDisplay(24)).lineLimit(4).minimumScaleFactor(0.7)
                .multilineTextAlignment(.leading)
            Spacer(minLength: Spacing.xs)
            Text("\(catalog.places(for: guide).count) places").font(.footnote)
            if let author = guide.author { Text(author).font(.subheadline.weight(.semibold)).lineLimit(1) }
        }
        .foregroundStyle(tone.foreground)
        .padding(Spacing.md)
        .frame(width: 200, height: 250, alignment: .topLeading)
        .background(tone.background, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
    }

    private var moodSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FavsSectionHeader(title: String(localized: "For your mood"))
            FlowLayout(spacing: Spacing.xs) {
                ForEach(moods) { mood in
                    Button {
                        askPrefill = String(localized: mood.ask)
                        tab = "ask"
                    } label: {
                        Text("\(mood.emoji) \(String(localized: mood.title))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.favsTextPrimary)
                            .padding(.horizontal, Spacing.sm).padding(.vertical, Spacing.xs)
                            .background(Capsule().fill(Color.favsSurface).overlay(Capsule().strokeBorder(Color.favsBorder)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var nearbySection: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            FavsSectionHeader(title: String(localized: "Nearby now"), action: String(localized: "On map")) { tab = "explore" }
            ForEach(nearby) { place in
                NavigationLink(value: place) { PlaceRow(place: place) }.buttonStyle(.plain)
            }
        }
    }

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
}

/// Wraps chips onto as many lines as needed.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].indices.isEmpty, rows[rows.count - 1].width + spacing + size.width > width {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(i)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

/// Wise-like cover: the guide title in huge caps on a bright color (design system v0.1).
struct GuideCard: View {
    let guide: Guide
    let city: City?
    @Environment(CatalogStore.self) private var catalog
    var body: some View {
        GuideCover(title: guide.title, kicker: guide.kicker(city: city), meta: String(localized: "\(catalog.places(for: guide).count) places"),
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

/// Guide page per Figma "03 Подборка": coloured hero with the title in display caps, the local
/// author, intro, then the places as a numbered list, on a map, or as a walking route.
struct GuideDetailView: View {
    let guide: Guide
    @Environment(CatalogStore.self) private var catalog
    @Environment(VisitsStore.self) private var visits
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    enum Mode: Hashable { case list, map, route }
    @State private var mode: Mode = .list

    private var places: [Place] { catalog.places(for: guide) }
    private var tone: GuideCover.Tone { GuideCover.tone(for: guide.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                hero
                if guide.author != nil || guide.subtitle != nil || guide.body != nil { about }
                FavsSegmented(options: [Mode.list, .map, .route], selection: $mode) { m in
                    switch m { case .list: "List"; case .map: "Map"; case .route: "Route" }
                }
                .padding(.horizontal, Spacing.md)
                switch mode {
                case .list: list
                case .map: map
                case .route: route
                }
            }
            .padding(.bottom, 120)
        }
        .background(Color.favsCanvas)
        .ignoresSafeArea(edges: .top)
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .top) { navButtons }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let kicker = guide.kicker(city: guide.city.flatMap(catalog.city(id:))) {
                Text("\(kicker.uppercased()) · \(String(localized: "\(places.count) places").uppercased())")
                    .font(.caption2.weight(.semibold))
            } else {
                Text(String(localized: "\(places.count) places").uppercased()).font(.caption2.weight(.semibold))
            }
            Text(guide.title.uppercased())
                .font(.favsDisplay(56))
                .lineSpacing(-6)
                .minimumScaleFactor(0.5)
                .lineLimit(4)
                .accessibilityAddTraits(.isHeader)
        }
        .foregroundStyle(tone.foreground)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.lg)
        .padding(.top, 130)
        .padding(.bottom, 28)
        .background(tone.background, in: UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous))
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if let author = guide.author { FavsAuthorRow(name: author, bio: guide.authorBio) }
            if let sub = guide.subtitle {
                Text(sub).font(.title3.weight(.bold)).foregroundStyle(Color.favsTextPrimary)
            }
            if let body = guide.body {
                Text(body).font(.body).foregroundStyle(Color.favsTextPrimary)
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private var navButtons: some View {
        HStack {
            FavsIconButton(systemImage: "chevron.left", label: "Back") { dismiss() }
            Spacer()
            ShareLink(item: SharedList(name: guide.title, cityID: guide.city, placeIDs: guide.placeIDs).url,
                      subject: Text(guide.title)) {
                Image(systemName: "square.and.arrow.up")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.favsTextPrimary)
                    .frame(width: 44, height: 44)
                    .favsGlass(in: Circle())
            }
            .accessibilityLabel("Share")
            FavsIconButton(systemImage: visits.isSaved(guide) ? "bookmark.fill" : "bookmark",
                           label: visits.isSaved(guide) ? "Remove from saved" : "Save guide") {
                visits.toggleSaved(guide)
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private func index(_ n: Int) -> some View {
        Text("\(n)")
            .font(.footnote.weight(.bold))
            .foregroundStyle(Color.favsTextInverse)
            .frame(width: 28, height: 28)
            .background(Color.favsInverse, in: Circle())
            .accessibilityHidden(true)
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(Array(places.enumerated()), id: \.element.id) { i, place in
                NavigationLink(value: place) {
                    HStack(spacing: Spacing.sm) {
                        index(i + 1)
                        PlaceRow(place: place)
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private var map: some View {
        Map(initialPosition: .automatic) {
            ForEach(Array(places.enumerated()), id: \.element.id) { i, place in
                Annotation(place.name, coordinate: place.coordinates.clLocation) {
                    NavigationLink(value: place) {
                        Text("\(i + 1)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(PlaceCategory.color(place.category)))
                            .overlay(Circle().stroke(.white, lineWidth: 3))
                            .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 420)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .padding(.horizontal, Spacing.md)
    }

    /// Places in guide order with the walk between each pair, and the whole walk in Google Maps.
    private var route: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(places.enumerated()), id: \.element.id) { i, place in
                if i > 0 {
                    let meters = places[i - 1].coordinates.location.distance(from: place.coordinates.location)
                    Label(walk(meters), systemImage: "figure.walk")
                        .font(.footnote)
                        .foregroundStyle(Color.favsTextTertiary)
                        .padding(.leading, 6)
                        .padding(.vertical, 2)
                }
                NavigationLink(value: place) {
                    HStack(spacing: Spacing.sm) {
                        index(i + 1)
                        PlaceRow(place: place)
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if let url = routeURL {
                Button { openURL(url) } label: {
                    Label("Open walking route", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.favsPrimary)
                .padding(.top, Spacing.md)
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private func walk(_ meters: CLLocationDistance) -> String {
        // ~80 m a minute on foot, straight-line distance times 1.3 for streets.
        let minutes = max(1, Int((meters * 1.3 / 80).rounded()))
        return String(localized: "\(minutes) min walk")
    }

    /// Google Maps directions through the guide's places (up to 9 stops in between).
    private var routeURL: URL? {
        guard places.count >= 2 else { return nil }
        func ll(_ p: Place) -> String { "\(p.coordinates.latitude),\(p.coordinates.longitude)" }
        var c = URLComponents(string: "https://www.google.com/maps/dir/")!
        let stops = places.prefix(11)
        c.queryItems = [
            .init(name: "api", value: "1"),
            .init(name: "origin", value: ll(stops.first!)),
            .init(name: "destination", value: ll(stops.last!)),
            .init(name: "waypoints", value: stops.dropFirst().dropLast().map(ll).joined(separator: "|")),
            .init(name: "travelmode", value: "walking"),
        ]
        return c.url
    }
}
