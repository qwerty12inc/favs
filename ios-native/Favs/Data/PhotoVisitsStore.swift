import CoreLocation
import Foundation
import Observation
import Photos

/// "Where I've been" from the user's own photos: geotags matched to catalog places.
/// Everything happens on the phone; photos and their locations never leave it.
@MainActor
@Observable
final class PhotoVisitsStore {
    struct Match: Codable, Hashable {
        /// Photo library ids, newest first (at most `maxPhotos`).
        var assetIDs: [String]
        var photoCount: Int
        var lastVisit: Date
        /// Closest photo was taken a little away from the place (shown as "near here").
        var isApproximate: Bool
    }

    enum Access { case notAsked, denied, limited, full }

    /// A photo counts for a place within this distance of it.
    nonisolated static let radius: CLLocationDistance = 40
    /// Closer than this, we're sure it's that place and not the one next door.
    nonisolated static let exactRadius: CLLocationDistance = 20
    nonisolated private static let maxPhotos = 12
    private static let key = "photoVisits.v1"

    private(set) var matches: [String: Match] = [:]
    /// Places the user said they haven't been to, though a photo was near.
    private(set) var hidden: Set<String> = []
    private(set) var lastScan: Date?
    private(set) var isScanning = false
    private(set) var access: Access = PhotoVisitsStore.currentAccess()

    init() { load() }

    func match(for place: Place) -> Match? {
        hidden.contains(place.id) ? nil : matches[place.id]
    }

    var placeIDs: [String] {
        matches.filter { !hidden.contains($0.key) }
            .sorted { $0.value.lastVisit > $1.value.lastVisit }
            .map(\.key)
    }

    func hide(_ place: Place) {
        hidden.insert(place.id)
        save()
    }

    /// Asks for photo access if needed, then scans the whole library. Safe to call again: it starts over.
    func findVisits(in places: [Place]) async {
        if access == .notAsked || access == .denied {
            let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            access = Self.access(for: status)
        }
        guard access == .full || access == .limited, !isScanning else { return }
        await scan(places)
    }

    /// On launch: quietly rescan if the user already allowed it and the last scan is older than a day.
    func refreshIfAllowed(places: [Place]) async {
        access = Self.currentAccess()
        guard access == .full || access == .limited, !places.isEmpty, !isScanning else { return }
        if let lastScan, Date.now.timeIntervalSince(lastScan) < 24 * 3600 { return }
        await scan(places)
    }

    private func scan(_ places: [Place]) async {
        isScanning = true
        defer { isScanning = false }
        let index = PlaceIndex(places)
        let found = await Task.detached(priority: .utility) { Self.matchLibrary(index) }.value
        matches = found
        lastScan = .now
        save()
    }

    // MARK: Matching (off the main thread)

    nonisolated private static func matchLibrary(_ index: PlaceIndex) -> [String: Match] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        let assets = PHAsset.fetchAssets(with: options)

        var result: [String: Match] = [:]
        assets.enumerateObjects { asset, _, _ in
            guard let location = asset.location,
                  location.horizontalAccuracy < 200,
                  let date = asset.creationDate,
                  let (placeID, distance) = index.nearest(to: location.coordinate, within: radius)
            else { return }
            var match = result[placeID] ?? Match(assetIDs: [], photoCount: 0, lastVisit: date, isApproximate: true)
            match.photoCount += 1
            if match.assetIDs.count < maxPhotos { match.assetIDs.append(asset.localIdentifier) }
            if distance <= exactRadius { match.isApproximate = false }
            result[placeID] = match
        }
        return result
    }

    // MARK: Access and storage

    private static func currentAccess() -> Access {
        access(for: PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    private static func access(for status: PHAuthorizationStatus) -> Access {
        switch status {
        case .authorized: .full
        case .limited: .limited
        case .denied, .restricted: .denied
        default: .notAsked
        }
    }

    private struct Saved: Codable {
        var matches: [String: Match]
        var hidden: Set<String>
        var lastScan: Date?
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        matches = saved.matches
        hidden = saved.hidden
        lastScan = saved.lastScan
    }

    private func save() {
        let saved = Saved(matches: matches, hidden: hidden, lastScan: lastScan)
        if let data = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(data, forKey: Self.key) }
    }
}

/// Places bucketed into ~100 m cells so each photo only checks its neighbourhood.
struct PlaceIndex: Sendable {
    private struct Entry: Sendable { let id: String; let lat: Double; let lon: Double }
    private struct Cell: Hashable, Sendable { let x: Int; let y: Int }
    private static let cellDegrees = 0.001
    private let cells: [Cell: [Entry]]

    init(_ places: [Place]) {
        var cells: [Cell: [Entry]] = [:]
        for p in places {
            let e = Entry(id: p.id, lat: p.coordinates.latitude, lon: p.coordinates.longitude)
            cells[Self.cell(e.lat, e.lon), default: []].append(e)
        }
        self.cells = cells
    }

    func nearest(to c: CLLocationCoordinate2D, within radius: CLLocationDistance) -> (String, CLLocationDistance)? {
        let center = Self.cell(c.latitude, c.longitude)
        var best: (String, CLLocationDistance)?
        for dx in -1...1 {
            for dy in -1...1 {
                for e in cells[Cell(x: center.x + dx, y: center.y + dy)] ?? [] {
                    let d = Self.meters(c.latitude, c.longitude, e.lat, e.lon)
                    if d <= radius, d < (best?.1 ?? .infinity) { best = (e.id, d) }
                }
            }
        }
        return best
    }

    private static func cell(_ lat: Double, _ lon: Double) -> Cell {
        Cell(x: Int((lon / cellDegrees).rounded(.down)), y: Int((lat / cellDegrees).rounded(.down)))
    }

    /// Flat approximation, accurate to centimetres at these distances.
    private static func meters(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let dLat = (lat2 - lat1) * 111_320
        let dLon = (lon2 - lon1) * 111_320 * cos(lat1 * .pi / 180)
        return (dLat * dLat + dLon * dLon).squareRoot()
    }
}
