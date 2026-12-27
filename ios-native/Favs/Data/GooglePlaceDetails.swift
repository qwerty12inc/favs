import Foundation

/// Live Google data for a place: rating, phone and (for places without their own) photos.
/// Places API (New), one Place Details call per card. Google's terms allow no storage beyond caching,
/// so nothing goes into the catalog and results live in memory for this launch only.
@MainActor
enum GooglePlaceDetails {
    struct Photo: Hashable {
        let url: URL
        /// Who took it, as Google requires it to be shown next to the photo.
        let author: String?
        let authorURL: URL?
    }

    struct Info {
        var rating: Double?
        var ratingCount: Int?
        var phone: String?
        var mapsURL: URL?
        var photos: [Photo] = []

        /// "tel:" link; the international number dials from anywhere.
        var phoneURL: URL? {
            guard let phone else { return nil }
            let digits = phone.filter { $0.isNumber || $0 == "+" }
            return digits.isEmpty ? nil : URL(string: "tel:\(digits)")
        }
    }

    /// Key restricted to the app's bundle id and the Places API; set GOOGLE_PLACES_API_KEY in the build settings.
    static var apiKey: String? {
        let key = (Bundle.main.object(forInfoDictionaryKey: "GooglePlacesAPIKey") as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return key.isEmpty || key.hasPrefix("$(") ? nil : key
    }

    static var isAvailable: Bool { apiKey != nil }

    private static var cache: [String: Info] = [:]
    /// Each photo is a billed request: show a few, not the whole gallery.
    private static let photoLimit = 3

    static func info(for placeID: String, withPhotos: Bool) async -> Info? {
        if let hit = cache[placeID], !withPhotos || !hit.photos.isEmpty { return hit }
        guard let key = apiKey, let url = URL(string: "https://places.googleapis.com/v1/places/\(placeID)") else { return nil }

        var request = URLRequest(url: url)
        request.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
        var fields = "rating,userRatingCount,internationalPhoneNumber,nationalPhoneNumber,googleMapsUri"
        if withPhotos { fields += ",photos" }
        request.setValue(fields, forHTTPHeaderField: "X-Goog-FieldMask")
        authorize(&request)
        guard let d: Details = await fetch(request) else { return nil }

        var info = Info(rating: d.rating, ratingCount: d.userRatingCount,
                        phone: d.internationalPhoneNumber ?? d.nationalPhoneNumber,
                        mapsURL: d.googleMapsUri.flatMap(URL.init(string:)))
        for photo in (d.photos ?? []).prefix(withPhotos ? photoLimit : 0) {
            guard var media = URLComponents(string: "https://places.googleapis.com/v1/\(photo.name)/media") else { continue }
            media.queryItems = [.init(name: "maxWidthPx", value: "1200"), .init(name: "skipHttpRedirect", value: "true")]
            guard let mediaURL = media.url else { continue }
            var r = URLRequest(url: mediaURL)
            r.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
            authorize(&r)
            guard let m: Media = await fetch(r), let uri = m.photoUri, let url = URL(string: uri) else { continue }
            let author = photo.authorAttributions?.first
            info.photos.append(Photo(url: url, author: author?.displayName, authorURL: author?.uri.flatMap(URL.init(string:))))
        }
        cache[placeID] = info
        return info
    }

    /// The key is restricted to iOS apps: Google checks this header against the allowed bundle id.
    private static func authorize(_ request: inout URLRequest) {
        if let bundle = Bundle.main.bundleIdentifier {
            request.setValue(bundle, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        }
        request.timeoutInterval = 15
    }

    private static func fetch<T: Decodable>(_ request: URLRequest) async -> T? {
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private struct Details: Decodable {
        let rating: Double?
        let userRatingCount: Int?
        let internationalPhoneNumber: String?
        let nationalPhoneNumber: String?
        let googleMapsUri: String?
        let photos: [PhotoRef]?
    }
    private struct PhotoRef: Decodable {
        let name: String
        let authorAttributions: [Attribution]?
    }
    private struct Attribution: Decodable { let displayName: String?; let uri: String? }
    private struct Media: Decodable { let photoUri: String? }
}
