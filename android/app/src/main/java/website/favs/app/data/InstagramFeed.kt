package website.favs.app.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.time.OffsetDateTime
import java.time.format.DateTimeFormatter

/**
 * Latest Instagram posts of the places' own accounts, published daily by the bot
 * (favs-85f44-events/instagram.json). Loaded on first use and kept for an hour.
 */
object InstagramFeed {
    @Serializable
    data class Feed(val accounts: List<Account> = emptyList())

    @Serializable
    data class Account(val username: String, val placeIds: List<String> = emptyList(), val posts: List<Post> = emptyList()) {
        val profileUrl get() = "https://www.instagram.com/$username/"
        /** Posted in the last week: the header shows the story ring. */
        val isFresh get() = posts.any { (it.instant ?: Instant.EPOCH).isAfter(Instant.now().minusSeconds(7 * 86_400)) }
        /** Newest post marked important (hours, closure, event, opening), if from the last two weeks. */
        val important get() = posts.firstOrNull { it.important == true && (it.instant ?: Instant.EPOCH).isAfter(Instant.now().minusSeconds(14 * 86_400)) }
    }

    @Serializable
    data class Post(
        val id: String,
        val permalink: String? = null,
        val timestamp: String? = null,
        val mediaType: String? = null,
        val imageURL: String? = null,
        val caption: String? = null,
        val important: Boolean? = null,
        val importantKind: String? = null,
    ) {
        val instant: Instant? get() = timestamp?.let {
            runCatching { OffsetDateTime.parse(it, DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ssZ")).toInstant() }.getOrNull()
        }
        val isCarousel get() = mediaType == "CAROUSEL_ALBUM"
        val isVideo get() = mediaType == "VIDEO"
        /** First line of the caption without trailing hashtags. */
        val shortCaption: String? get() {
            val line = caption?.lineSequence()?.firstOrNull()?.takeIf { it.isNotBlank() } ?: return null
            return line.split(" ").takeWhile { !it.startsWith("#") }.joinToString(" ").takeIf { it.isNotBlank() }
        }
    }

    private const val URL_FEED = "https://storage.googleapis.com/favs-85f44-events/instagram.json"
    private var cached: Pair<Feed, Long>? = null

    suspend fun account(placeId: String): Account? = withContext(Dispatchers.IO) {
        val c = cached
        if (c == null || System.currentTimeMillis() - c.second > 3_600_000) {
            runCatching {
                val conn = URL(URL_FEED).openConnection() as HttpURLConnection
                conn.connectTimeout = 15_000
                try {
                    if (conn.responseCode == 200) {
                        val feed = CatalogRepository.json.decodeFromString<Feed>(conn.inputStream.bufferedReader().use { it.readText() })
                        cached = feed to System.currentTimeMillis()
                    }
                } finally { conn.disconnect() }
            }
        }
        cached?.first?.accounts?.firstOrNull { placeId in it.placeIds && it.posts.isNotEmpty() }
    }
}
