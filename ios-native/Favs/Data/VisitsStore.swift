import Foundation
import Observation

/// "Been" places and saved guides for the My places tab. Kept on this device only.
@Observable
final class VisitsStore {
    private let visitedKey = "visits.placeIDs"
    private let guidesKey = "saved.guideIDs"
    private(set) var visited: [String]
    private(set) var savedGuides: [String]

    init() {
        visited = UserDefaults.standard.stringArray(forKey: visitedKey) ?? []
        savedGuides = UserDefaults.standard.stringArray(forKey: guidesKey) ?? []
    }

    func hasVisited(_ place: Place) -> Bool { visited.contains(place.id) }
    func isSaved(_ guide: Guide) -> Bool { savedGuides.contains(guide.id) }

    func toggleVisited(_ place: Place) {
        toggle(place.id, in: &visited)
        UserDefaults.standard.set(visited, forKey: visitedKey)
    }

    func toggleSaved(_ guide: Guide) {
        toggle(guide.id, in: &savedGuides)
        UserDefaults.standard.set(savedGuides, forKey: guidesKey)
    }

    private func toggle(_ id: String, in list: inout [String]) {
        if let i = list.firstIndex(of: id) { list.remove(at: i) } else { list.insert(id, at: 0) }
    }
}
