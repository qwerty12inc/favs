import Foundation

/// Latest Instagram posts of the places' own accounts, published daily by the bot
/// (favs-85f44-events/instagram.json). Loaded on first use and kept for an hour.
struct InstagramFeed: Decodable {
    struct Account: Decodable {
        var username: String
        var placeIds: [String]
        var posts: [Post]

        var profileURL: URL? { URL(string: "https://www.instagram.com/\(username)/") }
        /// Posted in the last week: the header shows the story ring.
        var isFresh: Bool { posts.contains { ($0.date ?? .distantPast) > .now.addingTimeInterval(-7 * 86_400) } }
        /// The newest post the bot marked important (new hours, closure, event, opening), if from the last two weeks.
        var important: Post? {
            posts.first { $0.important == true && ($0.date ?? .distantPast) > .now.addingTimeInterval(-14 * 86_400) }
        }
    }

    struct Post: Decodable, Identifiable {
        var id: String
        var permalink: URL?
        var timestamp: String?
        var mediaType: String?
        var imageURL: URL?
        var caption: String?
        var important: Bool?
        var importantKind: String?

        var date: Date? {
            guard let timestamp else { return nil }
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
            return f.date(from: timestamp)
        }
        var isCarousel: Bool { mediaType == "CAROUSEL_ALBUM" }
        var isVideo: Bool { mediaType == "VIDEO" }
        /// First two lines of the caption (design 04a), without hashtags.
        var shortCaption: String? {
            guard let caption, !caption.isEmpty else { return nil }
            let lines = caption.split(separator: "\n").map { line in
                line.split(separator: " ").prefix { !$0.hasPrefix("#") }.joined(separator: " ")
            }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            let text = lines.prefix(2).joined(separator: "\n")
            return text.isEmpty ? nil : text
        }
    }

    var accounts: [Account]

    static let url = URL(string: "https://storage.googleapis.com/favs-85f44-events/instagram.json")!

    @MainActor private static var cached: (feed: InstagramFeed, at: Date)?

    /// The account for a place, if the bot follows one.
    @MainActor static func account(for placeID: String) async -> Account? {
        if cached == nil || cached!.at < .now.addingTimeInterval(-3600) {
            var request = URLRequest(url: url)
            request.timeoutInterval = 15
            if let (data, response) = try? await URLSession.shared.data(for: request),
               (response as? HTTPURLResponse)?.statusCode == 200,
               let feed = try? JSONDecoder().decode(InstagramFeed.self, from: data) {
                cached = (feed, .now)
            }
        }
        // Hidden when the place hasn't posted for two months.
        let cutoff = Date.now.addingTimeInterval(-60 * 86_400)
        return cached?.feed.accounts.first { account in
            account.placeIds.contains(placeID) && account.posts.contains { ($0.date ?? .distantPast) > cutoff }
        }
    }
}
