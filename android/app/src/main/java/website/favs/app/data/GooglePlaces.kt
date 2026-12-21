package website.favs.app.data

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import website.favs.app.BuildConfig
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.security.MessageDigest

/**
 * Live Google data for a place: rating, phone and (for places without their own) photos.
 * Places API (New), one Place Details call per card; nothing is stored beyond memory (Google's terms).
 * The key is restricted to this Android app, which Google checks through the package and cert headers.
 */
object GooglePlaces {
    data class Photo(val url: String, val author: String?, val authorUrl: String?)
    data class Info(val rating: Double?, val ratingCount: Int?, val phone: String?, val mapsUrl: String?, val photos: List<Photo>) {
        val phoneUri: String? get() = phone?.filter { it.isDigit() || it == '+' }?.takeIf { it.isNotEmpty() }?.let { "tel:$it" }
    }

    val isAvailable: Boolean get() = BuildConfig.PLACES_API_KEY.isNotBlank()

    private val cache = mutableMapOf<String, Info>()
    /** Each photo is a billed request: a few, not the whole gallery. */
    private const val PHOTO_LIMIT = 3

    @Serializable private data class Details(
        val rating: Double? = null,
        val userRatingCount: Int? = null,
        val internationalPhoneNumber: String? = null,
        val nationalPhoneNumber: String? = null,
        val googleMapsUri: String? = null,
        val photos: List<PhotoRef>? = null,
    )
    @Serializable private data class PhotoRef(val name: String, val authorAttributions: List<Attribution>? = null)
    @Serializable private data class Attribution(val displayName: String? = null, val uri: String? = null)
    @Serializable private data class Media(val photoUri: String? = null)

    suspend fun info(context: Context, placeId: String, withPhotos: Boolean): Info? = withContext(Dispatchers.IO) {
        cache[placeId]?.let { hit -> if (!withPhotos || hit.photos.isNotEmpty()) return@withContext hit }
        if (!isAvailable) return@withContext null
        var fields = "rating,userRatingCount,internationalPhoneNumber,nationalPhoneNumber,googleMapsUri"
        if (withPhotos) fields += ",photos"
        val d = get<Details>(context, "https://places.googleapis.com/v1/places/" + URLEncoder.encode(placeId, "UTF-8"), fields)
            ?: return@withContext null
        val photos = d.photos.orEmpty().take(if (withPhotos) PHOTO_LIMIT else 0).mapNotNull { ref ->
            val media = get<Media>(context, "https://places.googleapis.com/v1/${ref.name}/media?maxWidthPx=1200&skipHttpRedirect=true", null)
            val uri = media?.photoUri ?: return@mapNotNull null
            val a = ref.authorAttributions?.firstOrNull()
            Photo(uri, a?.displayName, a?.uri)
        }
        Info(d.rating, d.userRatingCount, d.internationalPhoneNumber ?: d.nationalPhoneNumber, d.googleMapsUri, photos)
            .also { cache[placeId] = it }
    }

    private inline fun <reified T> get(context: Context, url: String, fieldMask: String?): T? = runCatching {
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.connectTimeout = 15_000
        conn.readTimeout = 15_000
        conn.setRequestProperty("X-Goog-Api-Key", BuildConfig.PLACES_API_KEY)
        fieldMask?.let { conn.setRequestProperty("X-Goog-FieldMask", it) }
        conn.setRequestProperty("X-Android-Package", context.packageName)
        signingSha1(context)?.let { conn.setRequestProperty("X-Android-Cert", it) }
        try {
            if (conn.responseCode != 200) return null
            CatalogRepository.json.decodeFromString<T>(conn.inputStream.bufferedReader().use { it.readText() })
        } finally {
            conn.disconnect()
        }
    }.getOrNull()

    private var sha1: String? = null

    /** SHA-1 of the certificate the installed app is signed with (Play signing key in the store build). */
    @Suppress("DEPRECATION")
    private fun signingSha1(context: Context): String? {
        sha1?.let { return it }
        val pm = context.packageManager
        val signatures = if (Build.VERSION.SDK_INT >= 28) {
            pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNING_CERTIFICATES).signingInfo?.apkContentsSigners
        } else {
            pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNATURES).signatures
        } ?: return null
        val cert = signatures.firstOrNull() ?: return null
        return MessageDigest.getInstance("SHA-1").digest(cert.toByteArray())
            .joinToString("") { "%02X".format(it) }.also { sha1 = it }
    }
}
