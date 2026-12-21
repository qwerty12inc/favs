package website.favs.app.data

import android.content.Context
import com.google.firebase.FirebaseApp
import com.google.firebase.firestore.FieldValue
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.ListenerRegistration
import com.google.firebase.firestore.SetOptions
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.tasks.await

/**
 * Saved places, newest first. Kept on the device; when signed in, also in Firestore at users/{uid}
 * {favorites, updatedAt}, the same document the iOS app uses.
 */
class FavoritesStore(context: Context) {
    private val prefs = context.getSharedPreferences("favorites", Context.MODE_PRIVATE)
    private val _ids = MutableStateFlow(load())
    val ids: StateFlow<Set<String>> = _ids.asStateFlow()
    private var uid: String? = null
    private var listener: ListenerRegistration? = null

    fun isSaved(id: String) = id in _ids.value

    fun toggle(id: String) {
        _ids.value = if (id in _ids.value) _ids.value - id else linkedSetOf(id) + _ids.value
        save()
        upload()
    }

    /** Called when the signed-in user changes (null when signed out). */
    fun bind(newUid: String?) {
        if (newUid == uid) return
        listener?.remove()
        listener = null
        val wasSignedIn = uid != null
        uid = newUid
        if (newUid == null) {
            // Signed out: the list belongs to the account, so don't leave it on a shared phone.
            if (wasSignedIn) { _ids.value = emptySet(); save() }
            return
        }
        var first = true
        listener = document(newUid)?.addSnapshotListener { snapshot, _ ->
            if (snapshot == null || uid != newUid) return@addSnapshotListener
            @Suppress("UNCHECKED_CAST")
            val remote = (snapshot.get("favorites") as? List<String>).orEmpty()
            if (first) {
                // First sync after sign-in: keep what was saved on this phone and add what's in the account.
                first = false
                val merged = _ids.value.toList() + remote.filter { it !in _ids.value }
                _ids.value = LinkedHashSet(merged)
                save()
                if (merged != remote) upload()
            } else if (!snapshot.metadata.hasPendingWrites()) {
                _ids.value = LinkedHashSet(remote)
                save()
            }
        }
    }

    /** Removes the account's saved places from Firestore (used when deleting the account). */
    suspend fun deleteRemote(uid: String) {
        listener?.remove()
        listener = null
        document(uid)?.delete()?.await()
    }

    private fun document(uid: String) =
        if (FirebaseApp.getApps(prefsContext).isEmpty()) null else FirebaseFirestore.getInstance().collection("users").document(uid)

    private val prefsContext = context.applicationContext

    private fun upload() {
        val uid = uid ?: return
        document(uid)?.set(mapOf("favorites" to _ids.value.toList(), "updatedAt" to FieldValue.serverTimestamp()), SetOptions.merge())
    }

    private fun load(): Set<String> {
        prefs.getString(KEY_LIST, null)?.let { return LinkedHashSet(it.split('\n').filter(String::isNotBlank)) }
        return prefs.getStringSet(KEY, emptySet())!!.toSet()
    }

    private fun save() {
        prefs.edit().putString(KEY_LIST, _ids.value.joinToString("\n")).apply()
    }

    private companion object {
        const val KEY = "ids"
        const val KEY_LIST = "list"
    }
}
