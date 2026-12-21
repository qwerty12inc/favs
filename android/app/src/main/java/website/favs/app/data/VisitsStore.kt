package website.favs.app.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/** Places the user marked "I've been" and guides they saved, kept on the device. */
class VisitsStore(context: Context) {
    private val prefs = context.getSharedPreferences("visits", Context.MODE_PRIVATE)
    private val _visited = MutableStateFlow(prefs.getStringSet("visited", emptySet())!!.toSet())
    val visited: StateFlow<Set<String>> = _visited.asStateFlow()
    private val _guides = MutableStateFlow(prefs.getStringSet("guides", emptySet())!!.toSet())
    val savedGuides: StateFlow<Set<String>> = _guides.asStateFlow()

    fun toggleVisited(id: String) {
        _visited.value = _visited.value.let { if (id in it) it - id else it + id }
        prefs.edit().putStringSet("visited", _visited.value).apply()
    }

    fun toggleGuide(id: String) {
        _guides.value = _guides.value.let { if (id in it) it - id else it + id }
        prefs.edit().putStringSet("guides", _guides.value).apply()
    }
}
