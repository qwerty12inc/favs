package website.favs.app.data

import android.net.Uri
import android.util.Base64
import java.nio.ByteBuffer
import java.util.UUID

/**
 * A list of places sent as a link: https://favs.website/l?n=Paris%20favourites&c=paris&p=<ids>
 * Same format as the iOS app: place UUIDs packed as base64url, 16 bytes each.
 */
data class SharedList(val name: String, val cityId: String?, val placeIds: List<String>) {
    fun url(): String {
        val b = Uri.Builder().scheme("https").authority(HOST).path(PATH).appendQueryParameter("n", name)
        cityId?.let { b.appendQueryParameter("c", it) }
        val packed = pack(placeIds)
        if (packed != null) b.appendQueryParameter("p", packed) else b.appendQueryParameter("ids", placeIds.joinToString(","))
        return b.build().toString()
    }

    companion object {
        const val HOST = "favs.website"
        const val PATH = "/l"

        fun from(uri: Uri): SharedList? {
            val web = (uri.scheme == "https" || uri.scheme == "http") && uri.host?.endsWith(HOST) == true && uri.path == PATH
            val app = uri.scheme == "favs" && (uri.host == "l" || uri.path == PATH)
            if (!web && !app) return null
            val ids = uri.getQueryParameter("p")?.let(::unpack).orEmpty() +
                uri.getQueryParameter("ids")?.split(",")?.filter { it.isNotBlank() }.orEmpty()
            if (ids.isEmpty()) return null
            return SharedList(uri.getQueryParameter("n") ?: "Places", uri.getQueryParameter("c"), ids)
        }

        private fun pack(ids: List<String>): String? {
            val buf = ByteBuffer.allocate(ids.size * 16)
            for (id in ids) {
                val uuid = runCatching { UUID.fromString(id) }.getOrNull() ?: return null
                buf.putLong(uuid.mostSignificantBits).putLong(uuid.leastSignificantBits)
            }
            return Base64.encodeToString(buf.array(), Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP)
        }

        private fun unpack(text: String): List<String> {
            val data = runCatching { Base64.decode(text, Base64.URL_SAFE or Base64.NO_PADDING) }.getOrNull() ?: return emptyList()
            if (data.size % 16 != 0) return emptyList()
            val buf = ByteBuffer.wrap(data)
            return List(data.size / 16) { UUID(buf.getLong(), buf.getLong()).toString().lowercase() }
        }
    }
}
