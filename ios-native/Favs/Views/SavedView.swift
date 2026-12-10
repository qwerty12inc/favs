import SwiftUI

struct SavedView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites

    private var places: [Place] { favorites.ids.compactMap(catalog.place(id:)) }

    /// Saved places grouped by city, cities in alphabetical order.
    private var groups: [(name: String, places: [Place])] {
        Dictionary(grouping: places) { catalog.city(id: $0.city)?.name ?? $0.city.capitalized }
            .map { (name: $0.key, places: $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups, id: \.name) { group in
                    Section {
                        ForEach(group.places) { place in
                            NavigationLink(value: place) { PlaceRow(place: place) }
                                .swipeActions { Button("Remove", role: .destructive) { favorites.toggle(place) } }
                        }
                    } header: {
                        Text("\(group.name) · \(group.places.count)")
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Saved")
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .overlay {
                if places.isEmpty {
                    ContentUnavailableView("Nothing saved yet", systemImage: "heart",
                                           description: Text("Tap the heart on a place to keep it here."))
                }
            }
        }
    }
}
