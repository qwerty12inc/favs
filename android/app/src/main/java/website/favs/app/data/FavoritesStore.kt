package website.favs.app.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/** Saved places, kept on the device. Syncing with Firestore users/{uid} comes with sign-in. */
class FavoritesStore(context: Context) {
    private val prefs = context.getSharedPreferences("favorites", Context.MODE_PRIVATE)
    private val _ids = MutableStateFlow(prefs.getStringSet(KEY, emptySet())!!.toSet())
    val ids: StateFlow<Set<String>> = _ids.asStateFlow()

    fun isSaved(id: String) = id in _ids.value

    fun toggle(id: String) {
        val next = if (id in _ids.value) _ids.value - id else _ids.value + id
        _ids.value = next
        prefs.edit().putStringSet(KEY, next).apply()
    }

    private companion object {
        const val KEY = "ids"
    }
}
