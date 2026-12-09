import FirebaseFirestore
import Foundation
import Observation

/// Saved places. Always kept on the device; when the user is signed in they are also
/// stored in Firestore at users/{uid} and kept in sync between devices.
@MainActor
@Observable
final class FavoritesStore {
    private let key = "favorites.placeIDs"
    private(set) var ids: [String]

    @ObservationIgnored private var uid: String?
    @ObservationIgnored private var listener: ListenerRegistration?

    init() {
        ids = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    func contains(_ place: Place) -> Bool { ids.contains(place.id) }

    func toggle(_ place: Place) {
        if let index = ids.firstIndex(of: place.id) {
            ids.remove(at: index)
        } else {
            ids.insert(place.id, at: 0)
        }
        saveLocally()
        upload()
    }

    /// Called when the signed-in user changes (nil when signed out).
    func bind(uid newUID: String?) {
        guard newUID != uid else { return }
        listener?.remove()
        listener = nil
        let wasSignedIn = uid != nil
        uid = newUID

        guard let newUID else {
            // Signed out: the list belongs to the account, so don't leave it on a shared phone.
            if wasSignedIn {
                ids = []
                saveLocally()
            }
            return
        }

        var isFirstSnapshot = true
        listener = document(newUID).addSnapshotListener { [weak self] snapshot, _ in
            MainActor.assumeIsolated {
                guard let self, let snapshot, self.uid == newUID else { return }
                let remote = snapshot.data()?["favorites"] as? [String] ?? []
                if isFirstSnapshot {
                    // First sync after sign-in: keep what was saved on this phone and add what's in the account.
                    isFirstSnapshot = false
                    let merged = self.ids + remote.filter { !self.ids.contains($0) }
                    self.ids = merged
                    self.saveLocally()
                    if merged != remote { self.upload() }
                } else if !snapshot.metadata.hasPendingWrites {
                    self.ids = remote
                    self.saveLocally()
                }
            }
        }
    }

    /// Removes the account's saved places from Firestore (used when deleting the account).
    func deleteRemote(uid: String) async throws {
        listener?.remove()
        listener = nil
        try await document(uid).delete()
    }

    private func document(_ uid: String) -> DocumentReference {
        Firestore.firestore().collection("users").document(uid)
    }

    private func saveLocally() {
        UserDefaults.standard.set(ids, forKey: key)
    }

    private func upload() {
        guard let uid else { return }
        document(uid).setData(["favorites": ids, "updatedAt": FieldValue.serverTimestamp()])
    }
}
