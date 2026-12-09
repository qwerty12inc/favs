import SwiftUI

struct SavedView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites

    private var places: [Place] { favorites.ids.compactMap(catalog.place(id:)) }

    var body: some View {
        NavigationStack {
            List {
                ForEach(places) { place in
                    NavigationLink(value: place) { PlaceRow(place: place) }
                        .swipeActions { Button("Remove", role: .destructive) { favorites.toggle(place) } }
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
