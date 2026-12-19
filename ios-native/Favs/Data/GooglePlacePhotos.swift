import Foundation

/// Live Google photos for places that have no photos of their own (Places API (New), Place Photos).
/// Google's terms allow no storage beyond caching, so results live in memory for this launch only.
@MainActor
enum GooglePlacePhotos {
    struct Photo: Hashable {
        let url: URL
        /// Who took it, as Google requires it to be shown next to the photo.
        let author: String?
        let authorURL: URL?
    }

    /// Key restricted to the app's bundle id and the Places API; set GOOGLE_PLACES_API_KEY in the build settings.
    static var apiKey: String? {
        let key = (Bundle.main.object(forInfoDictionaryKey: "GooglePlacesAPIKey") as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return key.isEmpty || key.hasPrefix("$(") ? nil : key
    }

    static var isAvailable: Bool { apiKey != nil }

    private static var cache: [String: [Photo]] = [:]
    /// Each photo is a billed request: show a few, not the whole gallery.
    private static let limit = 3

    static func photos(for placeID: String) async -> [Photo] {
        if let hit = cache[placeID] { return hit }
        guard let key = apiKey, let detailsURL = URL(string: "https://places.googleapis.com/v1/places/\(placeID)") else { return [] }

        var request = URLRequest(url: detailsURL)
        request.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue("photos", forHTTPHeaderField: "X-Goog-FieldMask")
        authorize(&request)
        guard let details: Details = await fetch(request) else { return [] }

        var result: [Photo] = []
        for photo in (details.photos ?? []).prefix(limit) {
            guard var media = URLComponents(string: "https://places.googleapis.com/v1/\(photo.name)/media") else { continue }
            media.queryItems = [.init(name: "maxWidthPx", value: "1200"), .init(name: "skipHttpRedirect", value: "true")]
            guard let mediaURL = media.url else { continue }
            var r = URLRequest(url: mediaURL)
            r.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
            authorize(&r)
            guard let m: Media = await fetch(r), let uri = m.photoUri, let url = URL(string: uri) else { continue }
            let author = photo.authorAttributions?.first
            result.append(Photo(url: url, author: author?.displayName, authorURL: author?.uri.flatMap(URL.init(string:))))
        }
        cache[placeID] = result
        return result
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

    private struct Details: Decodable { let photos: [PhotoRef]? }
    private struct PhotoRef: Decodable {
        let name: String
        let authorAttributions: [Attribution]?
    }
    private struct Attribution: Decodable { let displayName: String?; let uri: String? }
    private struct Media: Decodable { let photoUri: String? }
}
