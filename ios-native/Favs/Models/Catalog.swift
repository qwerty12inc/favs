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
    var labels: [String]
    var description: String?
    var address: String?
    var coordinates: Coordinate
    var website: URL?
    var instagram: String?
    var googleMapsURL: URL?
    var openingHours: [String]?
    var photos: [URL]?
    /// Finer type inside the category, e.g. "wine bar", "bookshop", "coffee_shop".
    var kind: String?
    /// Cuisines, e.g. "italian", "uzbek". Optional.
    var cuisines: [String]?
    var badges: [Badge]?
    /// 1 (cheap) to 4 (expensive). Optional.
    var priceLevel: Int?

    /// `kind` as a reader sees it: "coffee_shop" → "Coffee shop"; nothing for "other".
    var kindTitle: String? {
        guard let k = kind?.trimmingCharacters(in: .whitespaces), !k.isEmpty, k != "other" else { return nil }
        let words = k.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    var instagramURL: URL? {
        guard var handle = instagram?.trimmingCharacters(in: .whitespaces), !handle.isEmpty else { return nil }
        if handle.hasPrefix("http") { return URL(string: handle) }
        handle = handle.replacingOccurrences(of: "@", with: "")
        return URL(string: "https://instagram.com/\(handle)")
    }
}

/// An outside recognition: Michelin, Slow, etc. Decoded leniently so one odd badge never breaks the catalog.
struct Badge: Codable, Hashable {
    var source: String
    var value: String?
    var year: Int?
    var via: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = (try? c.decode(String.self, forKey: .source)) ?? ""
        value = try? c.decode(String.self, forKey: .value)
        year = (try? c.decode(Int.self, forKey: .year)) ?? (try? c.decode(String.self, forKey: .year)).flatMap(Int.init)
        via = try? c.decode(String.self, forKey: .via)
    }

    var title: String {
        let name = source.prefix(1).uppercased() + source.dropFirst()
        return [name, value, year.map(String.init)].compactMap { $0 }.joined(separator: " · ")
    }
}

/// Display name and map icon for a place category ("food", "drinks", "stay", "culture").
enum PlaceCategory {
    static func icon(_ category: String) -> String {
        switch category.lowercased() {
        case "drinks": "wineglass.fill"
        case "stay": "bed.double.fill"
        case "culture": "book.fill"
        default: "cup.and.saucer.fill"
        }
    }

    static func title(_ category: String) -> String {
        switch category.lowercased() {
        case "food": "Food & coffee"
        case "drinks": "Drinks"
        case "stay": "Stay"
        case "culture": "Culture"
        default: category.prefix(1).uppercased() + category.dropFirst()
        }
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
