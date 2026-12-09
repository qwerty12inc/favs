import Foundation
import Observation

/// Saved places, stored on device. No account needed.
@MainActor
@Observable
final class FavoritesStore {
    private let key = "favorites.placeIDs"
    private(set) var ids: [String]

    init() {
        ids = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    func contains(_ place: Place) -> Bool { ids.contains(place.id) }

    func toggle(_ place: Place) {
        if let index = ids.firstIndex(of: place.id) {
            ids.remove(at: index)
        } else {
            ids.insert(place.id, at: 0)
        }
        UserDefaults.standard.set(ids, forKey: key)
    }
}
