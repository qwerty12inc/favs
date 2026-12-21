package website.favs.app.data

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import website.favs.app.model.Catalog
import website.favs.app.model.City
import website.favs.app.model.Exhibition
import website.favs.app.model.ExhibitionFeed
import website.favs.app.model.Guide
import website.favs.app.model.Place
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * Catalog of places, cities and guides. Reads the cached copy (or the bundled seed) off the main
 * thread, then refreshes from Firebase Storage and keeps whichever has the higher version.
 */
class CatalogRepository(private val context: Context) {
    private val _catalog = MutableStateFlow(Catalog.Empty)
    val catalog: StateFlow<Catalog> = _catalog.asStateFlow()

    private val _loaded = MutableStateFlow(false)
    val loaded: StateFlow<Boolean> = _loaded.asStateFlow()

    private val _exhibitions = MutableStateFlow<Map<String, List<Exhibition>>>(emptyMap())
    /** Current and upcoming exhibitions by place id. */
    val exhibitions: StateFlow<Map<String, List<Exhibition>>> = _exhibitions.asStateFlow()

    private val cacheFile get() = File(context.cacheDir, "catalog.json")
    private val exhibitionsCacheFile get() = File(context.cacheDir, "exhibitions.json")

    suspend fun loadLocal() = withContext(Dispatchers.IO) {
        val local = cacheFile.takeIf { it.exists() }?.let { decode(it.readText()) }
            ?: runCatching { context.assets.open("catalog.json").bufferedReader().use { decode(it.readText()) } }.getOrNull()
        if (local != null && local.version >= _catalog.value.version) _catalog.value = withTestGuides(local)
        exhibitionsCacheFile.takeIf { it.exists() }?.let { decodeExhibitions(it.readText()) }?.let { feed ->
            if (_exhibitions.value.isEmpty()) _exhibitions.value = feed.exhibitions.groupBy { it.placeId }
        }
        _loaded.value = true
    }

    suspend fun refresh() = withContext(Dispatchers.IO) {
        runCatching { download(REMOTE_URL) }.getOrNull()?.let { text ->
            val remote = decode(text) ?: return@let
            if (remote.version >= _catalog.value.version) {
                _catalog.value = withTestGuides(remote)
                cacheFile.writeText(text)
            }
        }
        runCatching { download(EXHIBITIONS_URL) }.getOrNull()?.let { text ->
            val feed = decodeExhibitions(text) ?: return@let
            _exhibitions.value = feed.exhibitions.groupBy { it.placeId }
            exhibitionsCacheFile.writeText(text)
        }
    }

    /** Sample guides (same file as iOS TestFlight) in debug builds only, so guide screens can be tried. */
    private val testGuides: List<Guide> by lazy {
        if (!website.favs.app.BuildConfig.DEBUG) return@lazy emptyList()
        runCatching {
            context.assets.open("test-guides.json").bufferedReader().use { json.decodeFromString<List<Guide>>(it.readText()) }
        }.getOrDefault(emptyList())
    }

    private fun withTestGuides(c: Catalog) = if (testGuides.isEmpty()) c else c.copy(guides = c.guides + testGuides)

    fun place(id: String): Place? = _catalog.value.places.firstOrNull { it.id == id }
    fun city(id: String): City? = _catalog.value.cities.firstOrNull { it.id == id }
    fun guide(id: String): Guide? = _catalog.value.guides.firstOrNull { it.id == id }
    fun places(cityId: String): List<Place> = _catalog.value.places.filter { it.city == cityId }

    private fun download(url: String): String {
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.connectTimeout = 15_000
        conn.readTimeout = 30_000
        try {
            check(conn.responseCode == 200) { "HTTP ${conn.responseCode}" }
            return conn.inputStream.bufferedReader().use { it.readText() }
        } finally {
            conn.disconnect()
        }
    }

    companion object {
        const val REMOTE_URL =
            "https://firebasestorage.googleapis.com/v0/b/favs-85f44.appspot.com/o/catalog%2Fcatalog.json?alt=media"
        const val EXHIBITIONS_URL = "https://storage.googleapis.com/favs-85f44-events/exhibitions.json"

        val json = Json {
            ignoreUnknownKeys = true
            coerceInputValues = true
            isLenient = true
            explicitNulls = false
        }

        fun decode(text: String): Catalog? = runCatching { json.decodeFromString<Catalog>(text) }.getOrNull()
        fun decodeExhibitions(text: String): ExhibitionFeed? =
            runCatching { json.decodeFromString<ExhibitionFeed>(text) }.getOrNull()
    }
}
