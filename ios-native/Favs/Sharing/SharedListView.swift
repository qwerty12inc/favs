import SwiftUI

/// What a friend sent: their places, with "Save all".
struct SharedListView: View {
    let list: SharedList
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites
    @Environment(\.dismiss) private var dismiss
    var onSavedAll: () -> Void = {}

    private var places: [Place] { list.placeIDs.compactMap(catalog.place(id:)) }
    private var unsaved: [Place] { places.filter { !favorites.contains($0) } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(places) { place in
                        NavigationLink(value: place) { PlaceRow(place: place) }
                            .swipeActions {
                                Button(LocalizedStringKey(favorites.contains(place) ? "Unsave" : "Save")) { favorites.toggle(place) }
                                    .tint(.accentColor)
                            }
                    }
                } header: {
                    Text(subtitle)
                } footer: {
                    if places.count < list.placeIDs.count {
                        Text("\(list.placeIDs.count - places.count) places from this list aren't in Favs anymore.")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(list.name)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .overlay {
                if places.isEmpty {
                    ContentUnavailableView("Nothing to show", systemImage: "link",
                                           description: Text("These places aren't in Favs anymore, or the app needs an update."))
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey(unsaved.isEmpty ? "All saved" : "Save all")) {
                        for place in unsaved.reversed() { favorites.toggle(place) }
                        dismiss()
                        onSavedAll()
                    }
                    .disabled(unsaved.isEmpty)
                }
            }
        }
    }

    private var subtitle: String {
        var parts = [String(localized: "Shared with you")]
        if let id = list.cityID, let city = catalog.city(id: id) { parts.append(city.name) }
        parts.append(String(localized: "\(places.count) places"))
        return parts.joined(separator: " · ")
    }
}
