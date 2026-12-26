import SwiftUI

/// "My places" tab per Figma "06 Моё": Want / Been / Lists, city chips, trips, saved guides.
struct SavedView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites
    @Environment(VisitsStore.self) private var visits
    @Environment(PhotoVisitsStore.self) private var photoVisits
    @Environment(TripsStore.self) private var trips
    @AppStorage("root.tab") private var tab = "guides"
    @AppStorage("explore.jumpCityID") private var jumpCityID = ""

    enum Segment: String, CaseIterable, Identifiable {
        case want, been, lists
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self { case .want: "Want"; case .been: "Been"; case .lists: "Lists" }
        }
    }

    @State private var path = NavigationPath()
    @State private var planning = false
    @State private var segment: Segment = .want
    /// City chip; nil is "All".
    @State private var cityFilter: String?

    private var wanted: [Place] { favorites.ids.compactMap(catalog.place(id:)) }
    /// Marked by hand first, then found in the user's photos (newest visit first).
    private var been: [Place] {
        let ids = visits.visited + photoVisits.placeIDs.filter { !visits.visited.contains($0) }
        return ids.compactMap(catalog.place(id:))
    }
    private var segmentPlaces: [Place] { segment == .been ? been : wanted }
    private var shownPlaces: [Place] { segmentPlaces.filter { cityFilter == nil || $0.city == cityFilter } }
    private var savedGuides: [Guide] { visits.savedGuides.compactMap { id in catalog.guides.first { $0.id == id } } }

    /// City chips with counts, biggest first.
    private var cityCounts: [(id: String, name: String, count: Int)] {
        Dictionary(grouping: segmentPlaces, by: \.city)
            .map { (id: $0.key, name: catalog.city(id: $0.key)?.name ?? $0.key.capitalized, count: $0.value.count) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
    }

    /// Saved places grouped by city, cities in alphabetical order (the Lists segment).
    private var groups: [(name: String, places: [Place])] {
        Dictionary(grouping: wanted) { catalog.city(id: $0.city)?.name ?? $0.city.capitalized }
            .map { (name: $0.key, places: $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.name < $1.name }
    }

    private func share(_ group: (name: String, places: [Place])) -> SharedList {
        SharedList(name: String(localized: "\(group.name) favourites"), cityID: group.places.first?.city,
                   placeIDs: group.places.map(\.id))
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    Text("My places").font(.largeTitle.bold()).foregroundStyle(Color.favsTextPrimary)
                        .padding(.horizontal, Spacing.md)
                    segmentPicker.padding(.horizontal, Spacing.md)
                    switch segment {
                    case .want, .been:
                        if !cityCounts.isEmpty { cityChips }
                        if segment == .want {
                            tripsSection
                            if !savedGuides.isEmpty { guidesSection }
                        }
                        placesSection
                    case .lists:
                        listsSection
                    }
                }
                .padding(.top, Spacing.xs)
                .padding(.bottom, 120)
            }
            .scrollContentClearsWindowControls()
            .background(Color.favsCanvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .navigationDestination(for: Guide.self) { GuideDetailView(guide: $0) }
            .navigationDestination(for: TripRoute.self) { TripView(tripID: $0.id) }
            .sheet(isPresented: $planning) {
                TripSetupView { trip in path.append(TripRoute(id: trip.id)) }
            }
            .onChange(of: segment) { cityFilter = nil }
        }
    }

    private var segmentPicker: some View {
        FavsSegmented(options: Segment.allCases, selection: $segment) { $0.title }
    }

    private var cityChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xs) {
                FavsChip(title: String(localized: "All · \(segmentPlaces.count)"), isOn: cityFilter == nil) { cityFilter = nil }
                ForEach(cityCounts, id: \.id) { c in
                    FavsChip(title: "\(c.name) · \(c.count)", isOn: cityFilter == c.id) { cityFilter = c.id }
                }
            }
            .padding(.horizontal, Spacing.md)
        }
    }

    private var tripsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FavsSectionHeader(title: String(localized: "Trips"), action: String(localized: "New")) { planning = true }
            if trips.trips.isEmpty {
                Button { planning = true } label: {
                    Label("Plan a trip from your saved places", systemImage: "suitcase")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Spacing.md)
                        .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.favsAccent)
            }
            ForEach(trips.trips) { trip in
                NavigationLink(value: TripRoute(id: trip.id)) { TripRow(trip: trip) }
                    .buttonStyle(.plain)
                    .contextMenu { Button("Delete", systemImage: "trash", role: .destructive) { trips.delete(trip) } }
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private var guidesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FavsSectionHeader(title: String(localized: "Saved guides")).padding(.horizontal, Spacing.md)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.xs) {
                    ForEach(savedGuides) { guide in
                        NavigationLink(value: guide) {
                            GuideTile(title: guide.title, tone: GuideCover.tone(for: guide.id), width: 140, height: 120)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    @ViewBuilder private var placesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            FavsSectionHeader(title: segment == .been ? String(localized: "Been there") : String(localized: "Want to go"),
                              action: shownPlaces.isEmpty ? nil : String(localized: "On map")) {
                if let city = cityFilter ?? shownPlaces.first?.city { jumpCityID = city }
                tab = "explore"
            }
            if shownPlaces.isEmpty {
                Text(LocalizedStringKey(segment == .been
                     ? "Mark places you've been to on their page, and they'll gather here."
                     : "Tap the bookmark on a place to keep it here. Then plan a trip with your saved places."))
                    .font(.subheadline).foregroundStyle(Color.favsTextSecondary)
                    .padding(.vertical, Spacing.sm)
            }
            if segment == .been, photoVisits.access == .notAsked || photoVisits.isScanning {
                Button {
                    Task { await photoVisits.findVisits(in: catalog.allPlaces) }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Find places I've been in my photos", systemImage: "photo.on.rectangle.angled")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.favsAccent)
                        PhotoVisitsStatus().font(.footnote).foregroundStyle(Color.favsTextSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Spacing.md)
                    .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(photoVisits.isScanning)
            }
            ForEach(shownPlaces) { place in
                NavigationLink(value: place) { PlaceRow(place: place).padding(.vertical, 6) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if segment == .been {
                            Button("Not been", systemImage: "xmark") {
                                if visits.hasVisited(place) { visits.toggleVisited(place) }
                                if photoVisits.match(for: place) != nil { photoVisits.hide(place) }
                            }
                        } else {
                            Button("Remove", systemImage: "bookmark.slash", role: .destructive) { favorites.toggle(place) }
                        }
                    }
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    /// Saved places as a list per city, each one shareable as a link.
    @ViewBuilder private var listsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if groups.isEmpty {
                Text("Save places and they'll make a list for each city, ready to share.")
                    .font(.subheadline).foregroundStyle(Color.favsTextSecondary)
            }
            ForEach(groups, id: \.name) { group in
                HStack(spacing: Spacing.sm) {
                    GuideTile(title: group.name, tone: GuideCover.tone(for: group.name), width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "\(group.name) favourites")).font(.headline)
                        Text("\(group.places.count) places").font(.subheadline).foregroundStyle(Color.favsTextSecondary)
                    }
                    Spacer()
                    ShareLink(item: share(group).url, subject: Text(share(group).name)) {
                        Image(systemName: "square.and.arrow.up").font(.body.weight(.semibold))
                            .foregroundStyle(Color.favsAccent)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Share \(group.name) list")
                }
                .padding(Spacing.sm)
                .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            }
        }
        .padding(.horizontal, Spacing.md)
    }
}

private struct TripRow: View {
    let trip: Trip
    @Environment(CatalogStore.self) private var catalog

    var body: some View {
        HStack(spacing: 12) {
            // Date tile on lime, like the trip card in the design system.
            VStack(spacing: 0) {
                Text(trip.date(ofDay: 0)?.formatted(.dateTime.month(.abbreviated)).uppercased() ?? "")
                    .font(.caption2.weight(.semibold))
                Text(trip.date(ofDay: 0)?.formatted(.dateTime.day()) ?? "")
                    .font(.favsDisplay(22))
            }
            .foregroundStyle(Color.favsTextOnHighlight)
            .frame(width: 56, height: 56)
            .background(Color.favsLime, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(catalog.city(id: trip.cityID)?.name ?? trip.cityID.capitalized).font(.headline)
                Text(dates).font(.subheadline).opacity(0.8)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.body.weight(.semibold))
        }
        .foregroundStyle(Color.favsTextInverse)
        .padding(Spacing.md)
        .background(Color.favsInverse, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
    }

    private var dates: String {
        guard let first = trip.date(ofDay: 0), let last = trip.date(ofDay: trip.dayCount - 1) else { return "" }
        let range = trip.dayCount == 1
            ? first.formatted(.dateTime.day().month(.abbreviated))
            : (first..<last.addingTimeInterval(1)).formatted(.interval.day().month(.abbreviated))
        return String(localized: "\(range) · \(trip.stops.count) places")
    }
}
