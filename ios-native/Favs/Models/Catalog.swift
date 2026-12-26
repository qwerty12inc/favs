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
    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
}

struct City: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var country: String?
    var center: Coordinate
    var imageURL: URL?
    var categories: [Category]

    private enum CodingKeys: String, CodingKey { case id, name, country, center, imageURL, categories }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        // City names are translated in Localizable.xcstrings ("Paris" → "Париж"); the raw JSON is what gets cached.
        name = String(localized: String.LocalizationValue(try c.decode(String.self, forKey: .name)))
        country = try c.decodeIfPresent(String.self, forKey: .country)
        center = try c.decode(Coordinate.self, forKey: .center)
        imageURL = try c.decodeIfPresent(URL.self, forKey: .imageURL)
        categories = try c.decode([Category].self, forKey: .categories)
    }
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
    /// Where `photos` came from ("website", "wikimedia") and the credit to show under them ("author, licence").
    var photoSource: String?
    var photoCredit: String?
    /// Google place id: used for live Google photos when the place has none of its own.
    var googlePlaceId: String?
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
        // Known kinds are translated in Localizable.xcstrings ("Coffee shop" → "Кофейня"); others stay as they are.
        return String(localized: String.LocalizationValue(words.prefix(1).uppercased() + words.dropFirst()))
    }

    /// Labels from the catalog ("Outdoor Seating") in the app's language where there is a translation.
    var localizedLabels: [String] { labels.map { String(localized: String.LocalizationValue($0)) } }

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

/// Display name and map icon for a place category ("food", "drinks", "stay", "culture", "shop").
enum PlaceCategory {
    /// Map icon for a place: its kind first (museum), then its category.
    static func icon(for place: Place) -> String {
        if place.kind?.lowercased() == "museum" { return "building.columns.fill" }
        return icon(place.category)
    }

    static func icon(_ category: String) -> String {
        switch category.lowercased() {
        case "drinks": "wineglass.fill"
        case "stay": "bed.double.fill"
        case "culture": "book.fill"
        case "shop": "bag.fill"
        default: "cup.and.saucer.fill"
        }
    }

    static func title(_ category: String) -> String {
        switch category.lowercased() {
        case "food": String(localized: "Food & coffee")
        case "drinks": String(localized: "Drinks")
        case "stay": String(localized: "Stay")
        case "culture": String(localized: "Culture")
        case "shop": String(localized: "Shops")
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
    /// The local who put the guide together ("Anna Lefèvre") and a line about them ("Barista, Le Marais").
    var author: String?
    var authorBio: String?

    /// Texts in other languages, by language code: {"ru": {"title": …, "subtitle": …, "body": …, "authorBio": …}}.
    /// Applied when the guide is decoded, so the rest of the app just reads title/subtitle/body.
    struct Texts: Codable, Hashable {
        var title: String?
        var subtitle: String?
        var body: String?
        var authorBio: String?
    }
    var localized: [String: Texts]?

    /// Ready-made day routes for an event guide (design 02): "Day 1 · Brera and design showrooms".
    struct Day: Codable, Hashable {
        var title: String
        var placeIDs: [String]
        var localized: [String: String]?
    }
    var days: [Day]?
    /// Neighbourhoods worth knowing for an event ("Brera", "Tortona").
    var districts: [String]?

    private enum CodingKeys: String, CodingKey {
        case id, title, subtitle, city, coverURL, startDate, endDate, body, placeIDs, author, authorBio, localized, days, districts
    }

    init(id: String, title: String, subtitle: String? = nil, city: String? = nil, startDate: String? = nil,
         endDate: String? = nil, body: String? = nil, placeIDs: [String], author: String? = nil, authorBio: String? = nil) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.city = city
        self.startDate = startDate; self.endDate = endDate; self.body = body; self.placeIDs = placeIDs
        self.author = author; self.authorBio = authorBio
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle)
        city = try c.decodeIfPresent(String.self, forKey: .city)
        coverURL = try c.decodeIfPresent(URL.self, forKey: .coverURL)
        startDate = try c.decodeIfPresent(String.self, forKey: .startDate)
        endDate = try c.decodeIfPresent(String.self, forKey: .endDate)
        body = try c.decodeIfPresent(String.self, forKey: .body)
        placeIDs = try c.decode([String].self, forKey: .placeIDs)
        author = try c.decodeIfPresent(String.self, forKey: .author)
        authorBio = try c.decodeIfPresent(String.self, forKey: .authorBio)
        localized = try c.decodeIfPresent([String: Texts].self, forKey: .localized)
        districts = try c.decodeIfPresent([String].self, forKey: .districts)
        days = try c.decodeIfPresent([Day].self, forKey: .days)
        // The app's language (the one it shows its UI in), e.g. "ru".
        if let lang = Bundle.main.preferredLocalizations.first?.prefix(2), let t = localized?[String(lang)] {
            title = t.title ?? title
            subtitle = t.subtitle ?? subtitle
            body = t.body ?? body
            authorBio = t.authorBio ?? authorBio
        }
        if let lang = Bundle.main.preferredLocalizations.first?.prefix(2) {
            days = days?.map { d in var d = d; d.title = d.localized?[String(lang)] ?? d.title; return d }
        }
    }
}

/// Exhibitions file published weekly next to the catalog (events/exhibitions.json).
struct ExhibitionFeed: Decodable {
    var version: Int
    var updatedAt: String?
    var exhibitions: [Exhibition]

    enum CodingKeys: String, CodingKey { case version, updatedAt, exhibitions }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? c.decode(Int.self, forKey: .version)) ?? 0
        updatedAt = try? c.decode(String.self, forKey: .updatedAt)
        // Skip any malformed entry instead of losing the whole feed.
        exhibitions = ((try? c.decode([Lenient<Exhibition>].self, forKey: .exhibitions)) ?? []).compactMap(\.value)
    }
}

struct Lenient<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

struct Exhibition: Decodable, Identifiable, Hashable {
    var id: String
    var placeId: String
    var title: String
    var titleEn: String?
    /// Missing when the museum only gives an end date: treated as already open.
    var startDate: String?
    var endDate: String?
    var permanent: Bool?
    var url: URL?
    var venueNote: String?

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    var start: Date? { startDate.flatMap(Self.day.date(from:)) }
    var end: Date? { endDate.flatMap(Self.day.date(from:)) }
    var isPermanent: Bool { permanent == true }

    /// Display title: English when the feed has it, otherwise the original.
    var displayTitle: String { titleEn ?? title }

    func isOn(_ today: Date) -> Bool {
        if let start, start > today { return false }
        guard let end else { return isPermanent || start != nil }
        return Calendar.current.startOfDay(for: today) <= end
    }

    func isUpcoming(_ today: Date, within days: Int = 60) -> Bool {
        guard let start, start > today else { return false }
        return start <= Calendar.current.date(byAdding: .day, value: days, to: today)!
    }

    /// "Until 10 Jan", "From 3 Feb to 1 Mar", "Permanent".
    var dates: String {
        if isPermanent { return String(localized: "Permanent collection") }
        let f = Date.FormatStyle().day().month(.abbreviated)
        let today = Date.now
        if let start, start > today {
            if let end { return "\(start.formatted(f)) – \(end.formatted(f))" }
            return String(localized: "From \(start.formatted(f))")
        }
        if let end { return String(localized: "Until \(end.formatted(f))") }
        return String(localized: "On now")
    }
}
