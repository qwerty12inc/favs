import Foundation
import CoreLocation

/// Whole content of the app. Comes from a JSON file: bundled seed first,
/// then a fresher copy downloaded from `CatalogStore.remoteURL` and cached on disk.
struct Catalog: Codable {
    var version: Int
    var updatedAt: String?
    var cities: [City]
    var places: [Place]
    var guides: [Guide]

    static let empty = Catalog(version: 0, updatedAt: nil, cities: [], places: [], guides: [])
}

struct Coordinate: Codable, Hashable {
    var latitude: Double
    var longitude: Double

    var clLocation: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
}

struct City: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var country: String?
    var center: Coordinate
    var imageURL: URL?
    var categories: [Category]
}

struct Category: Codable, Hashable, Identifiable {
    var name: String
    var labels: [String]
    var id: String { name }
}

struct Place: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var city: String
    var category: String
    /// Google place type: coffee_shop, cafe, restaurant, bakery, bar, other. Absent on older entries.
    var kind: String?
    var labels: [String]
    var description: String?
    var address: String?
    var coordinates: Coordinate
    var website: URL?
    var instagram: String?
    var googleMapsURL: URL?
    var openingHours: [String]?
    var photos: [URL]?

    var instagramURL: URL? {
        guard var handle = instagram?.trimmingCharacters(in: .whitespaces), !handle.isEmpty else { return nil }
        if handle.hasPrefix("http") { return URL(string: handle) }
        handle = handle.replacingOccurrences(of: "@", with: "")
        return URL(string: "https://instagram.com/\(handle)")
    }
}

/// A curated collection: an event guide (Milan Design Week), a theme ("Laptop friendly"), a local's picks.
struct Guide: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var subtitle: String?
    var city: String?
    var coverURL: URL?
    var startDate: String?
    var endDate: String?
    var body: String?
    var placeIDs: [String]
}
