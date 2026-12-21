package website.favs.app.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/** The city the user is looking at, shared by the Guides header and the map. */
class AppState(context: Context) {
    private val prefs = context.getSharedPreferences("app", Context.MODE_PRIVATE)
    private val _cityId = MutableStateFlow(prefs.getString("cityId", null))
    val cityId: StateFlow<String?> = _cityId.asStateFlow()

    /** Set from the Guides header: the map flies there next time it shows. */
    private val _jumpCityId = MutableStateFlow<String?>(null)
    val jumpCityId: StateFlow<String?> = _jumpCityId.asStateFlow()

    fun selectCity(id: String, jump: Boolean = true) {
        _cityId.value = id
        if (jump) _jumpCityId.value = id
        prefs.edit().putString("cityId", id).apply()
    }

    fun consumeJump() { _jumpCityId.value = null }
}
