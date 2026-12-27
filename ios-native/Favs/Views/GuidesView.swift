import SwiftUI
import EventKit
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
    /// Counts taps on a city in the iPad sidebar: each one goes back from an open guide to the city's page.
    @AppStorage("guides.homeRequests") private var homeRequests = 0
    @State private var path = NavigationPath()

    @State private var width = FavsWidth.initial
    private var isWide: Bool { width >= FavsWidth.twoColumns }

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
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    if isWide {
                        wideContent
                    } else {
                        header
                        searchField
                        if let event = events.first { eventSection(event) }
                        if !cityGuides.isEmpty { guidesSection }
                        moodSection
                        if !nearby.isEmpty { nearbySection }
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.xs)
                .padding(.bottom, isWide ? Spacing.xxxl : 120)
            }
            .readsWidth($width)
            .scrollContentClearsWindowControls()
            .background(Color.favsCanvas)
            .favsRootBar(isWide: isWide)
            .navigationDestination(for: Guide.self) { GuideDetailView(guide: $0) }
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .onAppear { location.request() }
            .onChange(of: location.location, initial: true) { startInUserCity() }
            .onChange(of: catalog.cities.count) { startInUserCity() }
            .onChange(of: homeRequests) { path = NavigationPath() }
        }
    }

    /// Until a city is picked, the app opens in the one the user is in, the same 60 km as on the map.
    private func startInUserCity() {
        guard cityID.isEmpty, let here = location.location,
              let c = catalog.nearestCity(to: here, within: 60_000) else { return }
        cityID = c.id
    }

    /// iPad (design iPad 01 and 09): search beside the title, moods beside the event when there is
    /// room, guides and places as grids.
    @ViewBuilder private var wideContent: some View {
        HStack(alignment: .bottom, spacing: Spacing.xl) {
            header
            searchField.frame(width: 320)
        }
        if let event = events.first {
            if width >= 820 {
                HStack(alignment: .top, spacing: Spacing.lg) {
                    eventSection(event)
                    moodSection.frame(width: 260)
                }
            } else {
                eventSection(event)
                moodSection
            }
        } else {
            moodSection
        }
        if !cityGuides.isEmpty { guidesSection }
        if !nearby.isEmpty { nearbySection }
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
            // On iPad Profile is always in view in the bar at the top.
            if !isWide {
                Button { tab = "profile" } label: {
                    Circle()
                        .fill(LinearGradient(colors: [.favsLime, .favsCobalt], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 40, height: 40)
                        .overlay(Image(systemName: "person.fill").foregroundStyle(.white).font(.system(size: 17)))
                }
                .accessibilityLabel("Profile")
            }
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
                           tone: .lime, height: isWide ? 280 : 240, illustration: true)
            }
            .buttonStyle(.plain)
        }
    }

    private var guidesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FavsSectionHeader(title: city.map { String(localized: "Guides to \($0.name)") } ?? String(localized: "Guides"))
            if isWide {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: Spacing.md)], spacing: Spacing.md) {
                    ForEach(cityGuides) { guide in
                        NavigationLink(value: guide) { guideTile(guide, width: nil, height: 200) }
                            .buttonStyle(.plain)
                            .hoverEffect(.lift)
                    }
                }
            } else {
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
    }

    /// 200 × 250 tile: title in display caps on top, places and author at the bottom.
    /// Without a width it fills its grid cell.
    private func guideTile(_ guide: Guide, width: CGFloat? = 200, height: CGFloat = 250) -> some View {
        let tone = GuideCover.tone(for: guide.id)
        return VStack(alignment: .leading, spacing: 2) {
            Text(guide.title.uppercased())
                .font(.favsDisplay(24)).lineLimit(4).minimumScaleFactor(0.7)
                .multilineTextAlignment(.leading)
            Spacer(minLength: Spacing.xs)
            Text("\(catalog.places(for: guide).count) places").font(.footnote)
            if let author = guide.author { Text(author).font(.subheadline.weight(.semibold)).lineLimit(1) }
        }
        .foregroundStyle(guide.coverURL == nil ? tone.foreground : .white)
        .padding(Spacing.md)
        .frame(maxWidth: width ?? .infinity, alignment: .leading)
        .frame(width: width, height: height, alignment: .topLeading)
        .background { GuideBackground(tone: tone, photo: guide.coverURL) }
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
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
            if isWide {
                HStack(spacing: Spacing.md) {
                    ForEach(nearby) { place in
                        NavigationLink(value: place) { PlaceTile(place: place) }.buttonStyle(.plain)
                    }
                    // One or two places keep the size of three.
                    ForEach(nearby.count..<3, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                }
                .padding(.top, Spacing.xs)
            } else {
                ForEach(nearby) { place in
                    NavigationLink(value: place) { PlaceRow(place: place) }.buttonStyle(.plain)
                }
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
                   tone: GuideCover.tone(for: guide.id), photo: guide.coverURL)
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
        f.setLocalizedDateFormatFromTemplate(pattern)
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
    /// Dated guides open as an event page (design 02) unless the full list was asked for.
    var showsEventPage = true
    @Environment(CatalogStore.self) private var catalog
    @Environment(VisitsStore.self) private var visits
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    enum Mode: Hashable { case list, map, route }
    @State private var mode: Mode = .list
    /// iPad window buttons: the title and the buttons above it move down by this much.
    @State private var controlsHeight: CGFloat = 0
    /// iPad: the bars above the page; the title starts below them.
    @State private var topInset: CGFloat = 120

    @State private var width = FavsWidth.initial
    private var isWide: Bool { width >= FavsWidth.twoColumns }
    /// iPad: the place picked on the map, marked in the list too.
    @State private var selection: String?

    private var places: [Place] { catalog.places(for: guide) }
    private var tone: GuideCover.Tone { GuideCover.tone(for: guide.id) }

    private struct Stop: Identifiable {
        var number: Int
        var place: Place
        var id: String { place.id }
    }

    /// One day of a "3 days in Paris" guide; numbers run on through the days, as on the map.
    private struct DaySection: Identifiable {
        var id: Int
        var title: String?
        var stops: [Stop]
    }

    /// The guide's days, or the whole guide as one untitled section.
    private var sections: [DaySection] {
        let places = places
        let numbers = Dictionary(places.enumerated().map { ($0.element.id, $0.offset + 1) }, uniquingKeysWith: { first, _ in first })
        let days = (guide.days ?? []).enumerated().compactMap { i, day -> DaySection? in
            let stops = day.placeIDs.compactMap { id in numbers[id].map { Stop(number: $0, place: places[$0 - 1]) } }
            guard !stops.isEmpty else { return nil }
            return DaySection(id: i, title: String(localized: "Day \(i + 1)") + " · " + day.title, stops: stops)
        }
        // Days that leave out some of the places would hide them: show the plain list then.
        guard days.reduce(0, { $0 + $1.stops.count }) == places.count, !days.isEmpty else {
            return [DaySection(id: 0, title: nil, stops: places.enumerated().map { Stop(number: $0.offset + 1, place: $0.element) })]
        }
        return days
    }

    var body: some View {
        if showsEventPage && guide.startDate != nil {
            EventDetailView(guide: guide)
        } else {
            listPage
        }
    }

    private var listPage: some View {
        Group {
            if isWide { columns } else { page }
        }
        .readsWidth($width)
        .readsTopInset($topInset)
        .background(Color.favsCanvas)
        .favsDetailBar(systemBar: isWide) {
            shareLink { Image(systemName: "square.and.arrow.up") }
            Button { visits.toggleSaved(guide) } label: {
                Image(systemName: visits.isSaved(guide) ? "bookmark.fill" : "bookmark")
            }
            .accessibilityLabel(visits.isSaved(guide) ? "Remove from saved" : "Save guide")
        }
    }

    private var page: some View {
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
        .ignoresSafeArea(edges: .top)
        .overlay(alignment: .top) {
            navButtons.padding(.top, controlsHeight).onWindowControlsHeight { controlsHeight = $0 }
        }
    }

    /// iPad (design iPad 04): the guide on the left, its places with the same numbers on the map.
    private var columns: some View {
        HStack(spacing: 0) {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.lg) {
                        hero
                        if guide.author != nil || guide.subtitle != nil || guide.body != nil { about }
                        FavsSegmented(options: [Mode.list, .route], selection: wideMode) { m in
                            m == .route ? "Route" : "List"
                        }
                        .frame(maxWidth: 320)
                        .padding(.horizontal, Spacing.md)
                        if mode == .route { route } else { list }
                    }
                    .padding(.bottom, Spacing.xxxl)
                }
                .ignoresSafeArea(edges: .top)
                .onChange(of: selection) { _, id in
                    if let id { withAnimation { scroll.scrollTo(id, anchor: .center) } }
                }
            }
            .frame(width: width * 0.58)
            GuideMap(places: places, selection: $selection, showsRoute: mode == .route)
        }
    }

    /// The map is always there in two columns, so "Map" counts as the list.
    private var wideMode: Binding<Mode> {
        Binding { mode == .route ? .route : .list } set: { mode = $0 }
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
                .font(.favsDisplay(FavsTitle.size(for: guide.title, in: (isWide ? width * 0.58 : width) - Spacing.lg * 2)))
                .lineSpacing(-6)
                .minimumScaleFactor(0.5)
                .lineLimit(4)
                .accessibilityAddTraits(.isHeader)
        }
        .foregroundStyle(guide.coverURL == nil ? tone.foreground : .white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.lg)
        // A photo needs more room above the title to be seen.
        .padding(.top, (isWide ? topInset + Spacing.md : 130 + controlsHeight) + (guide.coverURL == nil ? 0 : 110))
        .padding(.bottom, 28)
        .background { GuideBackground(tone: tone, photo: guide.coverURL, titleEdge: .bottom) }
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: isWide ? 0 : 40,
                                          bottomTrailingRadius: isWide ? 0 : 40, style: .continuous))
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
            shareLink {
                Image(systemName: "square.and.arrow.up")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.favsTextPrimary)
                    .frame(width: 44, height: 44)
                    .favsGlass(in: Circle())
            }
            FavsIconButton(systemImage: visits.isSaved(guide) ? "bookmark.fill" : "bookmark",
                           label: visits.isSaved(guide) ? "Remove from saved" : "Save guide") {
                visits.toggleSaved(guide)
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private func shareLink<Icon: View>(@ViewBuilder icon: () -> Icon) -> some View {
        ShareLink(item: SharedList(name: guide.title, cityID: guide.city, placeIDs: guide.placeIDs).url,
                  subject: Text(guide.title), label: icon)
            .accessibilityLabel("Share")
    }

    /// Numbered place; on iPad the one picked on the map is highlighted.
    private func placeLink(_ place: Place, number: Int) -> some View {
        NavigationLink(value: place) {
            HStack(spacing: Spacing.sm) {
                NumberBadge(number: number)
                PlaceRow(place: place)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, isWide ? Spacing.xs : 0)
            .background {
                if isWide && selection == place.id {
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.favsSurfaceSecondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(place.id)
    }

    @ViewBuilder private func dayHeader(_ section: DaySection) -> some View {
        if let title = section.title {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.favsTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, section.id == 0 ? 0 : Spacing.lg)
                .padding(.bottom, Spacing.xxs)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(sections) { section in
                dayHeader(section)
                ForEach(section.stops) { stop in
                    placeLink(stop.place, number: stop.number)
                }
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

    /// Places in guide order with the walk between each pair, and the whole walk in Google Maps:
    /// one walk per day when the guide has days.
    private var route: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(sections) { section in
                dayHeader(section)
                ForEach(Array(section.stops.enumerated()), id: \.element.id) { i, stop in
                    if i > 0 {
                        let meters = section.stops[i - 1].place.coordinates.location.distance(from: stop.place.coordinates.location)
                        Label(walk(meters), systemImage: "figure.walk")
                            .font(.footnote)
                            .foregroundStyle(Color.favsTextTertiary)
                            .padding(.leading, 6)
                            .padding(.vertical, 2)
                    }
                    placeLink(stop.place, number: stop.number)
                }
                if let url = walkingRouteURL(section.stops.map(\.place)) {
                    Button { openURL(url) } label: {
                        Label("Open walking route", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.favsPrimary)
                    .padding(.top, Spacing.md)
                }
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private func walk(_ meters: CLLocationDistance) -> String {
        // ~80 m a minute on foot, straight-line distance times 1.3 for streets.
        let minutes = max(1, Int((meters * 1.3 / 80).rounded()))
        return String(localized: "\(minutes) min walk")
    }
}

/// Event page per Figma "02 Событие": lime hero with dates, title and the map walker, a ready
/// N-day trip and an all-day calendar event, the event's districts, day routes and its places.
struct EventDetailView: View {
    let guide: Guide
    @Environment(CatalogStore.self) private var catalog
    @Environment(VisitsStore.self) private var visits
    @Environment(TripsStore.self) private var trips
    @Environment(PreferencesStore.self) private var preferences
    @Environment(\.dismiss) private var dismiss

    @State private var trip: TripRoute?
    @State private var calendarResult: String?
    /// iPad window buttons: the title and the buttons above it move down by this much.
    @State private var controlsHeight: CGFloat = 0
    /// iPad: the bars above the page; the title starts below them.
    @State private var topInset: CGFloat = 120

    @State private var width = FavsWidth.initial
    private var isWide: Bool { width >= FavsWidth.twoColumns }
    /// iPad: the day whose walk is on the map, and the pin picked there.
    @State private var selectedDay = 0
    @State private var selection: String?
    @Environment(\.openURL) private var openURL

    private var places: [Place] { catalog.places(for: guide) }
    private var tone: GuideCover.Tone { .lime }

    private var start: Date? { guide.startDate.flatMap(Self.parse) }
    private var end: Date? { guide.endDate.flatMap(Self.parse) ?? start }
    /// Days of the event, 1–7 (a trip can't be longer).
    private var dayCount: Int {
        guard let start, let end else { return 1 }
        let days = (Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0) + 1
        return min(max(days, 1), 7)
    }

    var body: some View {
        Group {
            if isWide { columns } else { page }
        }
        .readsWidth($width)
        .readsTopInset($topInset)
        .background(Color.favsCanvas)
        .favsDetailBar(systemBar: isWide) {
            shareLink { Image(systemName: "square.and.arrow.up") }
            Button { visits.toggleSaved(guide) } label: {
                Image(systemName: visits.isSaved(guide) ? "heart.fill" : "heart")
            }
            .accessibilityLabel(visits.isSaved(guide) ? "Remove from saved" : "Save guide")
        }
        .sheet(item: $trip) { route in
            NavigationStack { TripView(tripID: route.id) }
        }
        .alert(calendarResult ?? "", isPresented: .init(get: { calendarResult != nil }, set: { if !$0 { calendarResult = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) { content }
                .padding(.bottom, 120)
        }
        .ignoresSafeArea(edges: .top)
        .overlay(alignment: .top) {
            navButtons.padding(.top, controlsHeight).onWindowControlsHeight { controlsHeight = $0 }
        }
    }

    @ViewBuilder private var content: some View {
        hero
        actions
        if let districts = guide.districts, !districts.isEmpty { districtsSection(districts) }
        if let days = guide.days, !days.isEmpty { routesSection(days) }
        placesSection
    }

    /// iPad (design iPad 03): the event on the left, the chosen day's walk on the map.
    private var columns: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) { content }
                    .padding(.bottom, Spacing.xxxl)
            }
            .ignoresSafeArea(edges: .top)
            .frame(width: width * 0.58)
            GuideMap(places: mapPlaces, selection: $selection, showsRoute: day != nil)
                .safeAreaInset(edge: .bottom) {
                    if let day { dayBar(day) }
                }
        }
    }

    private var day: Guide.Day? {
        guard let days = guide.days, days.indices.contains(selectedDay) else { return nil }
        return days[selectedDay]
    }

    private var mapPlaces: [Place] { day.map { $0.placeIDs.compactMap(catalog.place(id:)) } ?? places }

    /// Glass bar on the map: the chosen day and its walk in Google Maps.
    private func dayBar(_ day: Guide.Day) -> some View {
        HStack(spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "Day \(selectedDay + 1)") + " · " + day.title)
                    .font(.headline).foregroundStyle(Color.favsTextPrimary).lineLimit(1)
                Text(routeSummary(mapPlaces)).font(.footnote).foregroundStyle(Color.favsTextSecondary)
            }
            Spacer(minLength: 0)
            if let url = walkingRouteURL(mapPlaces) {
                Button("Route") { openURL(url) }.buttonStyle(.favsPrimary)
            }
        }
        .padding(.leading, Spacing.lg).padding(.trailing, Spacing.sm).padding(.vertical, Spacing.sm)
        .favsGlass()
        .padding(Spacing.md)
    }

    /// The title keeps clear of the picture at its right.
    private var titleWidth: CGFloat {
        isWide ? width * 0.58 - 120 - Spacing.lg * 2 : width - 148 - Spacing.lg
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let kicker = guide.kicker(city: guide.city.flatMap(catalog.city(id:))) {
                Text(kicker.uppercased()).font(.caption2.weight(.semibold))
            }
            Text(guide.title.uppercased())
                .font(.favsDisplay(FavsTitle.size(for: guide.title, in: titleWidth)))
                .lineSpacing(-6)
                .minimumScaleFactor(0.5)
                .lineLimit(4)
                .frame(maxWidth: max(titleWidth, 120), alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let text = guide.subtitle ?? guide.body {
                Text(text).font(.callout).frame(maxWidth: isWide ? max(width * 0.58 - 230, 180) : 225, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(tone.foreground)
        // On iPhone tall enough for the picture to stay below the buttons.
        .frame(maxWidth: .infinity, minHeight: isWide ? nil : 192, alignment: .topLeading)
        .padding(.horizontal, Spacing.lg)
        .padding(.top, isWide ? topInset + Spacing.md : 116 + controlsHeight)
        .padding(.bottom, 28)
        .background(alignment: .bottomTrailing) {
            Image("MapWalker").resizable().scaledToFit().frame(height: isWide ? 170 : 228)
                .padding(.trailing, 4).padding(.bottom, 24)
                .accessibilityHidden(true)
        }
        .background(tone.background, in: UnevenRoundedRectangle(bottomLeadingRadius: isWide ? 0 : 40,
                                                               bottomTrailingRadius: isWide ? 0 : 40, style: .continuous))
    }

    private var navButtons: some View {
        HStack {
            FavsIconButton(systemImage: "chevron.left", label: "Back") { dismiss() }
            Spacer()
            shareLink {
                Image(systemName: "square.and.arrow.up")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.favsTextPrimary)
                    .frame(width: 44, height: 44)
                    .favsGlass(in: Circle())
            }
            FavsIconButton(systemImage: visits.isSaved(guide) ? "heart.fill" : "heart",
                           label: visits.isSaved(guide) ? "Remove from saved" : "Save guide") {
                visits.toggleSaved(guide)
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private func shareLink<Icon: View>(@ViewBuilder icon: () -> Icon) -> some View {
        ShareLink(item: SharedList(name: guide.title, cityID: guide.city, placeIDs: guide.placeIDs).url,
                  subject: Text(guide.title), label: icon)
            .accessibilityLabel("Share")
    }

    private var actions: some View {
        HStack(spacing: Spacing.xs) {
            Button { planTrip() } label: {
                Label(String(localized: "Route for \(dayCount) days"), systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.favsPrimary)
            .disabled(places.isEmpty || guide.city == nil)
            Button("Add to calendar") { Task { await addToCalendar() } }
                .buttonStyle(.favsTinted)
        }
        .padding(.horizontal, Spacing.md)
    }

    private func districtsSection(_ districts: [String]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FavsSectionHeader(title: String(localized: "Districts")).padding(.horizontal, Spacing.md)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.xs) {
                    ForEach(districts, id: \.self) { d in
                        Text(d)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.favsTextPrimary)
                            .padding(.horizontal, Spacing.sm).padding(.vertical, Spacing.xs)
                            .background(Capsule().fill(Color.favsSurface).overlay(Capsule().strokeBorder(Color.favsBorder)))
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    private func routesSection(_ days: [Guide.Day]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FavsSectionHeader(title: String(localized: "Ready routes")).padding(.horizontal, Spacing.md)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                        if isWide {
                            // The day's walk is right there on the map.
                            Button { withAnimation(.snappy) { selectedDay = i; selection = nil } } label: {
                                routeCard(index: i, day: day, isOn: i == selectedDay)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(i == selectedDay ? .isSelected : [])
                        } else {
                            NavigationLink {
                                GuideDetailView(guide: Guide(id: "\(guide.id)-day\(i + 1)", title: day.title, city: guide.city,
                                                             placeIDs: day.placeIDs), showsEventPage: false)
                            } label: {
                                routeCard(index: i, day: day)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    /// "8 places · 6 km".
    private func routeSummary(_ stops: [Place]) -> String {
        let meters = zip(stops, stops.dropFirst()).reduce(0.0) { $0 + $1.0.coordinates.location.distance(from: $1.1.coordinates.location) }
        let km = meters * 1.3 / 1000
        return km >= 0.5
            ? String(localized: "\(stops.count) places") + " · " + String(localized: "\(km.formatted(.number.precision(.fractionLength(0)))) km")
            : String(localized: "\(stops.count) places")
    }

    private func routeCard(index: Int, day: Guide.Day, isOn: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(String(localized: "Day \(index + 1)").uppercased())
                .font(.caption2.weight(.semibold)).foregroundStyle(Color.favsAccent)
            Text(day.title).font(.title3.weight(.semibold)).foregroundStyle(Color.favsTextPrimary)
                .lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
            Text(routeSummary(day.placeIDs.compactMap(catalog.place(id:))))
                .font(.footnote).foregroundStyle(Color.favsTextSecondary)
        }
        .padding(Spacing.md)
        .frame(width: 220, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).fill(Color.favsSurface)
            .overlay(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(isOn ? Color.favsAccent : Color.favsBorder, lineWidth: isOn ? 2 : 1)))
    }

    private var placesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            HStack(alignment: .firstTextBaseline) {
                Text("Places").font(.title2.bold()).foregroundStyle(Color.favsTextPrimary)
                Spacer()
                NavigationLink(String(localized: "All \(places.count)")) {
                    GuideDetailView(guide: guide, showsEventPage: false)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.favsAccent)
            }
            if isWide {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: Spacing.lg)], spacing: 0) {
                    placeRows(8)
                }
            } else {
                placeRows(3)
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private func placeRows(_ count: Int) -> some View {
        ForEach(places.prefix(count)) { place in
            NavigationLink(value: place) { PlaceRow(place: place).padding(.vertical, 6) }
                .buttonStyle(.plain)
        }
    }

    /// The guide's places spread over the event's days, saved as a trip and opened.
    private func planTrip() {
        guard let city = guide.city else { return }
        let first = max(start ?? .now, Calendar.current.startOfDay(for: .now))
        let plan = TripPlanner.plan(places: places, cityID: city, firstDay: first, dayCount: dayCount,
                                    preferences: preferences.preferences)
        trips.save(plan)
        trip = TripRoute(id: plan.id)
    }

    /// One all-day event spanning the event's dates.
    private func addToCalendar() async {
        guard let start else { return }
        let store = EKEventStore()
        do {
            guard try await store.requestWriteOnlyAccessToEvents() else {
                calendarResult = String(localized: "Favs can't add events: allow calendar access in Settings.")
                return
            }
            let event = EKEvent(eventStore: store)
            event.title = guide.title
            event.isAllDay = true
            event.startDate = start
            event.endDate = end ?? start
            event.notes = guide.subtitle
            event.calendar = store.defaultCalendarForNewEvents
            try store.save(event, span: .thisEvent)
            calendarResult = String(localized: "Added to your calendar.")
        } catch {
            calendarResult = error.localizedDescription
        }
    }

    private static func parse(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)
    }
}

extension TripRoute: Identifiable {}
