import FirebaseFirestore
import FirebaseStorage
import Foundation
import Observation
import Photos
import UIKit

/// A photo a user published from "Where I've been". Visible to everyone only after a moderator approves it.
struct CommunityPhoto: Identifiable, Hashable {
    enum Status: String { case pending, approved, rejected, removed }

    let id: String
    let uid: String
    let placeID: String
    let cityID: String
    let comment: String
    let authorName: String
    let status: Status
    let createdAt: Date
    /// Favs the author got for it (set on approval).
    let points: Int

    var storagePath: String { "ugc/\(uid)/\(id).jpg" }

    init(id: String, uid: String, placeID: String, cityID: String, comment: String, authorName: String,
         status: Status, createdAt: Date, points: Int) {
        self.id = id
        self.uid = uid
        self.placeID = placeID
        self.cityID = cityID
        self.comment = comment
        self.authorName = authorName
        self.status = status
        self.createdAt = createdAt
        self.points = points
    }

    init?(_ document: DocumentSnapshot) {
        guard let data = document.data(), let uid = data["uid"] as? String,
              let placeID = data["placeID"] as? String else { return nil }
        self.init(id: document.documentID, uid: uid, placeID: placeID,
                  cityID: data["cityID"] as? String ?? "",
                  comment: data["comment"] as? String ?? "",
                  authorName: data["authorName"] as? String ?? "",
                  status: Status(rawValue: data["status"] as? String ?? "") ?? .pending,
                  createdAt: (data["createdAt"] as? Timestamp)?.dateValue() ?? .distantPast,
                  points: (data["points"] as? NSNumber)?.intValue ?? 0)
    }
}

struct LeaderboardEntry: Identifiable, Hashable {
    let id: String
    let name: String
    let favs: Int
}

struct CommunityReport: Identifiable, Hashable {
    let id: String
    let photoID: String
    let reason: String
}

enum CommunityError: LocalizedError {
    case signedOut, photoUnavailable, comment

    var errorDescription: String? {
        switch self {
        case .signedOut: String(localized: "Sign in to publish photos.")
        case .photoUnavailable: String(localized: "Couldn't load this photo from your library.")
        case .comment: String(localized: "The comment has words or links that aren't allowed. Please change it.")
        }
    }
}

/// Published photos, favs (points) and the leaderboard, in Firestore and Firebase Storage.
///
/// Firestore: photos/{id} (status pending → approved/rejected/removed), profiles/{uid} (name, favs, photos,
/// cityFavs), reports/{id}, moderators/{uid}, banned/{uid}. Storage: ugc/{uid}/{id}.jpg.
/// Only moderators approve photos and give favs (see docs/firestore.rules), so favs can't be faked from the app.
@MainActor
@Observable
final class CommunityStore {
    static let photoPoints = 10
    static let firstPhotoBonus = 15
    static let commentLimit = 280
    static let nameLimit = 40

    private(set) var uid: String?
    private(set) var isModerator = false
    private(set) var favs = 0
    /// The signed-in user's own published photos, any status.
    private(set) var mine: [CommunityPhoto] = []
    /// Photos sent from this phone: library asset id → published photo id.
    private(set) var publishedAssets: [String: String]
    /// "Hide this author" and reported photos: never shown again on this phone.
    private(set) var blockedAuthors: Set<String>
    private(set) var hiddenPhotos: Set<String>

    @ObservationIgnored private let imageCache = NSCache<NSString, UIImage>()
    // Firebase is configured in FavsApp.init, after stored properties are created, so reach it lazily.
    private var db: Firestore { Firestore.firestore() }
    private var storage: Storage { Storage.storage() }

    private enum Key {
        static let published = "community.publishedAssets"
        static let blocked = "community.blockedAuthors"
        static let hidden = "community.hiddenPhotos"
    }

    init() {
        let defaults = UserDefaults.standard
        publishedAssets = defaults.dictionary(forKey: Key.published) as? [String: String] ?? [:]
        blockedAuthors = Set(defaults.stringArray(forKey: Key.blocked) ?? [])
        hiddenPhotos = Set(defaults.stringArray(forKey: Key.hidden) ?? [])
    }

    // MARK: Account

    /// Called when the signed-in user changes (nil when signed out).
    func bind(uid newUID: String?) async {
        uid = newUID
        isModerator = false
        favs = 0
        mine = []
        guard let newUID else { return }
        isModerator = (try? await db.collection("moderators").document(newUID).getDocument().exists) ?? false
        await refreshMine()
    }

    func refreshMine() async {
        guard let uid else { return }
        if let snapshot = try? await db.collection("photos").whereField("uid", isEqualTo: uid).getDocuments() {
            mine = snapshot.documents.compactMap { CommunityPhoto($0) }.sorted { $0.createdAt > $1.createdAt }
        }
        if let profile = try? await db.collection("profiles").document(uid).getDocument() {
            favs = (profile.data()?["favs"] as? NSNumber)?.intValue ?? 0
        }
    }

    func defaultName(_ displayName: String?) -> String {
        if let first = displayName?.split(separator: " ").first { return String(first.prefix(Self.nameLimit)) }
        return String(localized: "Favs guest")
    }

    /// Status of a library photo if it was published from this phone.
    func status(ofAsset assetID: String) -> CommunityPhoto.Status? {
        guard let id = publishedAssets[assetID] else { return nil }
        return mine.first { $0.id == id }?.status ?? .pending
    }

    // MARK: Publish

    func publish(assetID: String, place: Place, comment rawComment: String, name rawName: String) async throws {
        guard let uid else { throw CommunityError.signedOut }
        let comment = String(rawComment.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.commentLimit))
        let name = String(rawName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.nameLimit))
        if Self.isInappropriate(comment) || Self.isInappropriate(name) { throw CommunityError.comment }
        guard let image = await Self.exportJPEG(assetID: assetID) else { throw CommunityError.photoUnavailable }

        let id = db.collection("photos").document().documentID
        let photo = CommunityPhoto(id: id, uid: uid, placeID: place.id, cityID: place.city, comment: comment,
                                   authorName: name.isEmpty ? defaultName(nil) : name,
                                   status: .pending, createdAt: .now, points: 0)
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        let file = storage.reference(withPath: photo.storagePath)
        _ = try await file.putDataAsync(image.data, metadata: metadata)
        do {
            try await db.collection("profiles").document(uid).setData(["name": photo.authorName], merge: true)
            try await db.collection("photos").document(id).setData([
                "uid": uid, "placeID": photo.placeID, "cityID": photo.cityID, "comment": comment,
                "authorName": photo.authorName, "status": "pending",
                "width": image.width, "height": image.height,
                "createdAt": FieldValue.serverTimestamp(),
            ])
        } catch {
            try? await file.delete()
            throw error
        }
        publishedAssets[assetID] = id
        UserDefaults.standard.set(publishedAssets, forKey: Key.published)
        mine.insert(photo, at: 0)
    }

    /// The photo, at most 1600 px, re-encoded as JPEG: the original's EXIF data with the GPS location is not copied.
    nonisolated private static func exportJPEG(assetID: String) async -> (data: Data, width: Int, height: Int)? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.resizeMode = .exact
        let image: UIImage? = await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: 1600, height: 1600),
                                                  contentMode: .aspectFit, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
        guard let image else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        guard let data = rendered.jpegData(compressionQuality: 0.82) else { return nil }
        return (data, Int(image.size.width), Int(image.size.height))
    }

    /// A first, rough filter on the device; moderators read every comment anyway.
    static func isInappropriate(_ text: String) -> Bool {
        let patterns = [
            #"https?://"#, #"www\."#, #"t\.me/"#, #"\b[\w.-]+\.(com|ru|net|org|io)\b"#,
            #"\b(х[уy]й|ху[её]|пизд|[её]б[аеиуоё]|бля|сук[аи]|муда|пидор|шлюх)"#,
            #"\b(fuck|shit|cunt|bitch|nigg|fag|whore|dick)"#,
        ]
        let lower = text.lowercased()
        return patterns.contains { lower.range(of: $0, options: .regularExpression) != nil }
    }

    // MARK: Reading

    func approvedPhotos(placeID: String) async throws -> [CommunityPhoto] {
        let snapshot = try await db.collection("photos")
            .whereField("placeID", isEqualTo: placeID)
            .whereField("status", isEqualTo: CommunityPhoto.Status.approved.rawValue)
            .getDocuments()
        return snapshot.documents.compactMap { CommunityPhoto($0) }.sorted { $0.createdAt > $1.createdAt }
    }

    func isVisible(_ photo: CommunityPhoto) -> Bool {
        !blockedAuthors.contains(photo.uid) && !hiddenPhotos.contains(photo.id)
    }

    func image(for photo: CommunityPhoto) async -> UIImage? {
        let key = photo.storagePath as NSString
        if let cached = imageCache.object(forKey: key) { return cached }
        guard let data = try? await storage.reference(withPath: photo.storagePath).data(maxSize: 4 * 1024 * 1024),
              let image = UIImage(data: data) else { return nil }
        imageCache.setObject(image, forKey: key)
        return image
    }

    /// Top 50 by favs: in one city, or overall when `cityID` is nil.
    func leaderboard(cityID: String?) async throws -> [LeaderboardEntry] {
        let field = cityID.map { FieldPath(["cityFavs", $0]) } ?? FieldPath(["favs"])
        let snapshot = try await db.collection("profiles").order(by: field, descending: true).limit(to: 50).getDocuments()
        return snapshot.documents.compactMap { document in
            let data = document.data()
            let value: Any?
            if let cityID {
                value = (data["cityFavs"] as? [String: Any])?[cityID]
            } else {
                value = data["favs"]
            }
            guard let favs = (value as? NSNumber)?.intValue, favs > 0 else { return nil }
            return LeaderboardEntry(id: document.documentID, name: data["name"] as? String ?? "", favs: favs)
        }
    }

    // MARK: Report, hide, delete

    func report(_ photo: CommunityPhoto, reason: String) async {
        hide(photo)
        guard let uid else { return }
        try? await db.collection("reports").addDocument(data: [
            "photoID": photo.id, "reporter": uid, "reason": reason, "createdAt": FieldValue.serverTimestamp(),
        ])
    }

    func hide(_ photo: CommunityPhoto) {
        hiddenPhotos.insert(photo.id)
        UserDefaults.standard.set(Array(hiddenPhotos), forKey: Key.hidden)
    }

    func block(authorOf photo: CommunityPhoto) {
        blockedAuthors.insert(photo.uid)
        UserDefaults.standard.set(Array(blockedAuthors), forKey: Key.blocked)
    }

    func delete(_ photo: CommunityPhoto) async throws {
        try await db.collection("photos").document(photo.id).delete()
        try? await storage.reference(withPath: photo.storagePath).delete()
        mine.removeAll { $0.id == photo.id }
    }

    /// Everything the account published (used when deleting the account).
    func deleteAll(uid: String) async throws {
        let snapshot = try await db.collection("photos").whereField("uid", isEqualTo: uid).getDocuments()
        for document in snapshot.documents {
            try await document.reference.delete()
            try? await storage.reference(withPath: "ugc/\(uid)/\(document.documentID).jpg").delete()
        }
        try await db.collection("profiles").document(uid).delete()
        mine = []
        favs = 0
        publishedAssets = [:]
        UserDefaults.standard.removeObject(forKey: Key.published)
    }

    // MARK: Moderation (moderators/{uid} exists)

    func pending() async throws -> [CommunityPhoto] {
        let snapshot = try await db.collection("photos")
            .whereField("status", isEqualTo: CommunityPhoto.Status.pending.rawValue).getDocuments()
        return snapshot.documents.compactMap { CommunityPhoto($0) }.sorted { $0.createdAt < $1.createdAt }
    }

    func reports() async throws -> [CommunityReport] {
        let snapshot = try await db.collection("reports").getDocuments()
        return snapshot.documents.compactMap { document in
            guard let photoID = document.data()["photoID"] as? String else { return nil }
            return CommunityReport(id: document.documentID, photoID: photoID,
                                   reason: document.data()["reason"] as? String ?? "")
        }
    }

    func photo(id: String) async -> CommunityPhoto? {
        guard let document = try? await db.collection("photos").document(id).getDocument() else { return nil }
        return CommunityPhoto(document)
    }

    /// Approves the photo and gives its author favs: more for the first photo of a place.
    @discardableResult
    func approve(_ photo: CommunityPhoto) async throws -> Int {
        let others = try await db.collection("photos")
            .whereField("placeID", isEqualTo: photo.placeID)
            .whereField("status", isEqualTo: CommunityPhoto.Status.approved.rawValue)
            .limit(to: 1).getDocuments()
        let points = Self.photoPoints + (others.isEmpty ? Self.firstPhotoBonus : 0)
        let batch = db.batch()
        batch.updateData(["status": CommunityPhoto.Status.approved.rawValue, "points": points,
                          "reviewedAt": FieldValue.serverTimestamp()],
                         forDocument: db.collection("photos").document(photo.id))
        batch.setData(Self.favsChange(points, photos: 1, cityID: photo.cityID),
                      forDocument: db.collection("profiles").document(photo.uid), merge: true)
        try await batch.commit()
        return points
    }

    func reject(_ photo: CommunityPhoto) async throws {
        try await db.collection("photos").document(photo.id).updateData([
            "status": CommunityPhoto.Status.rejected.rawValue, "reviewedAt": FieldValue.serverTimestamp(),
        ])
        try? await storage.reference(withPath: photo.storagePath).delete()
    }

    /// Takes down a reported photo, takes back its favs and closes all reports about it.
    func remove(_ photo: CommunityPhoto) async throws {
        let batch = db.batch()
        batch.updateData(["status": CommunityPhoto.Status.removed.rawValue, "reviewedAt": FieldValue.serverTimestamp()],
                         forDocument: db.collection("photos").document(photo.id))
        if photo.status == .approved, photo.points > 0 {
            batch.setData(Self.favsChange(-photo.points, photos: -1, cityID: photo.cityID),
                          forDocument: db.collection("profiles").document(photo.uid), merge: true)
        }
        let reports = try await db.collection("reports").whereField("photoID", isEqualTo: photo.id).getDocuments()
        reports.documents.forEach { batch.deleteDocument($0.reference) }
        try await batch.commit()
        try? await storage.reference(withPath: photo.storagePath).delete()
    }

    func dismiss(_ report: CommunityReport) async throws {
        try await db.collection("reports").document(report.id).delete()
    }

    /// Bans the author: Firestore rules refuse their new photos.
    func ban(authorOf photo: CommunityPhoto) async throws {
        try await db.collection("banned").document(photo.uid).setData(["at": FieldValue.serverTimestamp()])
    }

    private static func favsChange(_ points: Int, photos: Int, cityID: String) -> [String: Any] {
        var change: [String: Any] = [
            "favs": FieldValue.increment(Int64(points)),
            "photos": FieldValue.increment(Int64(photos)),
        ]
        if !cityID.isEmpty { change["cityFavs"] = [cityID: FieldValue.increment(Int64(points))] }
        return change
    }
}
