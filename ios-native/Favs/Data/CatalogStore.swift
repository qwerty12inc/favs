import Foundation
import Observation

@MainActor
@Observable
final class CatalogStore {
    /// Published catalog. Replace with the real location once the Firebase export is hosted.
    static let remoteURL = URL(string: "https://firebasestorage.googleapis.com/v0/b/favs-85f44.appspot.com/o/catalog%2Fcatalog.json?alt=media")!

    private(set) var catalog: Catalog = .empty
    private(set) var isRefreshing = false

    private let cacheURL: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("catalog.json")
    }()

    init() {
        catalog = Self.load(from: cacheURL) ?? Self.loadBundled() ?? .empty
    }

    var cities: [City] { catalog.cities }
    var guides: [Guide] { catalog.guides }
    var allPlaces: [Place] { catalog.places }

    func places(in cityID: String) -> [Place] {
        catalog.places.filter { $0.city == cityID }
    }

    func place(id: String) -> Place? {
        catalog.places.first { $0.id == id }
    }

    func places(for guide: Guide) -> [Place] {
        guide.placeIDs.compactMap(place(id:))
    }

    func city(id: String) -> City? {
        catalog.cities.first { $0.id == id }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            var request = URLRequest(url: Self.remoteURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 15
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }
            let fresh = try JSONDecoder().decode(Catalog.self, from: data)
            guard fresh.version >= catalog.version, !fresh.places.isEmpty else { return }
            catalog = fresh
            try? data.write(to: cacheURL, options: .atomic)
        } catch {
            // Offline or not published yet: keep what we have.
        }
    }

    private static func loadBundled() -> Catalog? {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json") else { return nil }
        return load(from: url)
    }

    private static func load(from url: URL) -> Catalog? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Catalog.self, from: data)
    }
}
