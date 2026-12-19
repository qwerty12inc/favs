import SwiftUI

struct SavedView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites
    @Environment(TripsStore.self) private var trips

    @State private var path = NavigationPath()
    @State private var planning = false

    private var places: [Place] { favorites.ids.compactMap(catalog.place(id:)) }

    /// Saved places grouped by city, cities in alphabetical order.
    private var groups: [(name: String, places: [Place])] {
        Dictionary(grouping: places) { catalog.city(id: $0.city)?.name ?? $0.city.capitalized }
            .map { (name: $0.key, places: $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.name < $1.name }
    }

    private func share(_ group: (name: String, places: [Place])) -> SharedList {
        SharedList(name: "\(group.name) favourites", cityID: group.places.first?.city,
                   placeIDs: group.places.map(\.id))
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if !trips.trips.isEmpty {
                    Section("Trips") {
                        ForEach(trips.trips) { trip in
                            NavigationLink(value: TripRoute(id: trip.id)) { TripRow(trip: trip) }
                                .swipeActions { Button("Delete", role: .destructive) { trips.delete(trip) } }
                        }
                    }
                }
                ForEach(groups, id: \.name) { group in
                    Section {
                        ForEach(group.places) { place in
                            NavigationLink(value: place) { PlaceRow(place: place) }
                                .swipeActions { Button("Remove", role: .destructive) { favorites.toggle(place) } }
                        }
                    } header: {
                        HStack {
                            Text("\(group.name) · \(group.places.count)")
                            Spacer()
                            ShareLink(item: share(group).url,
                                      subject: Text(share(group).name)) {
                                Label("Share", systemImage: "square.and.arrow.up").labelStyle(.iconOnly)
                            }
                            .accessibilityLabel("Share \(group.name) list")
                        }
                    }
                }
            }
            .listStyle(.plain)
            .favsCanvasBackground()
            .navigationTitle("Saved")
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .navigationDestination(for: TripRoute.self) { TripView(tripID: $0.id) }
            .toolbar {
                if !places.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { planning = true } label: { Label("Plan a trip", systemImage: "suitcase") }
                    }
                }
            }
            .sheet(isPresented: $planning) {
                TripSetupView { trip in path.append(TripRoute(id: trip.id)) }
            }
            .overlay {
                if places.isEmpty && trips.trips.isEmpty {
                    ContentUnavailableView("Nothing saved yet", systemImage: "bookmark",
                                           description: Text("Tap the bookmark on a place to keep it here. Then plan a trip with your saved places."))
                }
            }
        }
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
                    .font(.favsDisplay(20))
            }
            .foregroundStyle(Color.favsTextOnHighlight)
            .frame(width: 48, height: 48)
            .background(Color.favsLime, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(catalog.city(id: trip.cityID)?.name ?? trip.cityID.capitalized).font(.headline)
                Text(dates).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var dates: String {
        guard let first = trip.date(ofDay: 0), let last = trip.date(ofDay: trip.dayCount - 1) else { return "" }
        let range = trip.dayCount == 1
            ? first.formatted(.dateTime.day().month(.abbreviated))
            : (first..<last.addingTimeInterval(1)).formatted(.interval.day().month(.abbreviated))
        return "\(range) · \(trip.stops.count) places"
    }
}
