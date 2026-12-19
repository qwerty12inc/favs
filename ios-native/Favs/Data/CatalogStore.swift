import Foundation
import Observation

@MainActor
@Observable
final class CatalogStore {
    /// Published catalog. Replace with the real location once the Firebase export is hosted.
    static let remoteURL = URL(string: "https://firebasestorage.googleapis.com/v0/b/favs-85f44.appspot.com/o/catalog%2Fcatalog.json?alt=media")!

    private(set) var catalog: Catalog = .empty
    private(set) var isRefreshing = false
    /// Current and upcoming exhibitions, by place id. Empty until the feed loads.
    private(set) var exhibitionsByPlace: [String: [Exhibition]] = [:]

    static let exhibitionsURL = URL(string: "https://storage.googleapis.com/favs-85f44-events/exhibitions.json")!
    private let exhibitionsCacheURL: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("exhibitions.json")
    }()

    private let cacheURL: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("catalog.json")
    }()

    init() {
        catalog = Self.withRatings(Self.load(from: cacheURL) ?? Self.loadBundled() ?? .empty)
        if let data = try? Data(contentsOf: exhibitionsCacheURL) { applyExhibitions(data) }
    }

    var cities: [City] { catalog.cities }
    var guides: [Guide] { catalog.guides + Self.testGuides }

    /// Sample guides shown only in TestFlight and debug builds, so the Guides tab can be
    /// tried before real guides are published. App Store builds never load them.
    static let testGuides: [Guide] = {
        guard isTestBuild,
              let url = Bundle.main.url(forResource: "test-guides", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Guide].self, from: data)) ?? []
    }()

    static var isTestBuild: Bool {
        #if DEBUG
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }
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

    /// Exhibitions on now first (ending soonest first), then upcoming ones by start date.
    func exhibitions(for placeID: String, today: Date = .now) -> [Exhibition] {
        let all = exhibitionsByPlace[placeID] ?? []
        let on = all.filter { $0.isOn(today) }
            .sorted { ($0.end ?? .distantFuture, $0.displayTitle) < ($1.end ?? .distantFuture, $1.displayTitle) }
        let next = all.filter { $0.isUpcoming(today) }.sorted { ($0.start ?? .distantFuture) < ($1.start ?? .distantFuture) }
        return on + next
    }

    func refreshExhibitions() async {
        var request = URLRequest(url: Self.exhibitionsURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              applyExhibitions(data) else { return }
        try? data.write(to: exhibitionsCacheURL, options: .atomic)
    }

    @discardableResult
    private func applyExhibitions(_ data: Data) -> Bool {
        guard let feed = try? JSONDecoder().decode(ExhibitionFeed.self, from: data) else { return false }
        exhibitionsByPlace = Dictionary(grouping: feed.exhibitions, by: \.placeId)
        return true
    }

    func refresh() async {
        Task { await refreshExhibitions() }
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
            catalog = Self.withRatings(fresh)
            try? data.write(to: cacheURL, options: .atomic)
        } catch {
            // Offline or not published yet: keep what we have.
        }
    }

    /// Google ratings bundled in `ratings.json` (place id → rating), for places the catalog gives none.
    /// Lets the app show ratings before the published catalog carries them.
    private static let bundledRatings: [String: BundledRating] = {
        guard let url = Bundle.main.url(forResource: "ratings", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(RatingsFile.self, from: data) else { return [:] }
        return file.ratings
    }()

    private struct RatingsFile: Decodable { var ratings: [String: BundledRating] }
    private struct BundledRating: Decodable { var rating: Double; var ratingCount: Int? }

    private static func withRatings(_ catalog: Catalog) -> Catalog {
        var catalog = catalog
        for i in catalog.places.indices where catalog.places[i].rating == nil {
            guard let r = bundledRatings[catalog.places[i].id] else { continue }
            catalog.places[i].rating = r.rating
            catalog.places[i].ratingCount = r.ratingCount
        }
        return catalog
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
