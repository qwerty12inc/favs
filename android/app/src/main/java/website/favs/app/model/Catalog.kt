package website.favs.app.model

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.intOrNull

/**
 * Whole content of the app: the same catalog.json the iOS app reads
 * (bundled seed first, then a fresher copy from Firebase Storage cached on disk).
 */
@Serializable
data class Catalog(
    val version: Int = 0,
    val updatedAt: String? = null,
    val cities: List<City> = emptyList(),
    val places: List<Place> = emptyList(),
    val guides: List<Guide> = emptyList(),
) {
    companion object {
        val Empty = Catalog()
    }
}

@Serializable
data class Coordinate(val latitude: Double, val longitude: Double)

@Serializable
data class City(
    val id: String,
    val name: String,
    val country: String? = null,
    val center: Coordinate,
    val imageURL: String? = null,
    val categories: List<Category> = emptyList(),
)

@Serializable
data class Category(val name: String, val labels: List<String> = emptyList())

@Serializable
data class Place(
    val id: String,
    val name: String,
    val city: String,
    val category: String = "food",
    val labels: List<String> = emptyList(),
    val description: String? = null,
    val address: String? = null,
    val coordinates: Coordinate,
    val website: String? = null,
    val instagram: String? = null,
    val googleMapsURL: String? = null,
    val openingHours: List<String>? = null,
    val photos: List<String>? = null,
    /** Where `photos` came from ("website", "wikimedia") and the credit to show under them. */
    val photoSource: String? = null,
    val photoCredit: String? = null,
    /** Google place id: live Google photos and rating when the place has none of its own. */
    val googlePlaceId: String? = null,
    /** Finer type inside the category: "wine bar", "bookshop", "coffee_shop". */
    val kind: String? = null,
    val cuisines: List<String>? = null,
    val badges: List<Badge>? = null,
    /** 1 (cheap) to 4 (expensive). */
    val priceLevel: Int? = null,
    val telegram: String? = null,
) {
    /** "coffee_shop" → "Coffee shop"; nothing for "other". */
    val kindTitle: String?
        get() {
            val k = kind?.trim().orEmpty()
            if (k.isEmpty() || k == "other") return null
            val words = k.replace('_', ' ')
            return words.replaceFirstChar { it.uppercase() }
        }

    val instagramURL: String?
        get() {
            val handle = instagram?.trim().orEmpty()
            if (handle.isEmpty()) return null
            if (handle.startsWith("http")) return handle
            return "https://instagram.com/" + handle.removePrefix("@")
        }

    val isMuseum: Boolean get() = kind?.lowercase() == "museum"
}

/** An outside recognition: Michelin, Slow, 100 Best Coffee Shops. */
@Serializable
data class Badge(
    val source: String = "",
    val value: String? = null,
    /** Some entries carry the year as a string. */
    val year: JsonPrimitive? = null,
    val via: String? = null,
) {
    val yearValue: Int? get() = year?.intOrNull ?: year?.content?.toIntOrNull()

    val title: String
        get() = listOfNotNull(source.replaceFirstChar { it.uppercase() }, value, yearValue?.toString())
            .joinToString(" · ")
}

/** A curated collection: an event guide (Milan Design Week), a theme, a local's picks. */
@Serializable
data class Guide(
    val id: String,
    val title: String,
    val subtitle: String? = null,
    val city: String? = null,
    val coverURL: String? = null,
    val startDate: String? = null,
    val endDate: String? = null,
    val body: String? = null,
    val placeIDs: List<String> = emptyList(),
    val author: String? = null,
    val authorBio: String? = null,
    /** Texts in other languages by language code: {"ru": {"title": …}}. */
    val localized: Map<String, Texts>? = null,
    val days: List<Day>? = null,
    val districts: List<String>? = null,
) {
    @Serializable
    data class Texts(
        val title: String? = null,
        val subtitle: String? = null,
        val body: String? = null,
        val authorBio: String? = null,
    )

    @Serializable
    data class Day(
        val title: String,
        val placeIDs: List<String> = emptyList(),
        val localized: Map<String, String>? = null,
    )

    /** The guide in the app's language, falling back to English per field. */
    fun localizedFor(lang: String): Guide {
        val t = localized?.get(lang)
        return copy(
            title = t?.title ?: title,
            subtitle = t?.subtitle ?: subtitle,
            body = t?.body ?: body,
            authorBio = t?.authorBio ?: authorBio,
            days = days?.map { d -> d.copy(title = d.localized?.get(lang) ?: d.title) },
        )
    }
}

/** Exhibitions file published weekly next to the catalog (events/exhibitions.json). */
@Serializable
data class ExhibitionFeed(
    val version: Int = 0,
    val updatedAt: String? = null,
    val exhibitions: List<Exhibition> = emptyList(),
)

@Serializable
data class Exhibition(
    val id: String,
    val placeId: String,
    val title: String,
    val titleEn: String? = null,
    val startDate: String? = null,
    val endDate: String? = null,
    val permanent: Boolean? = null,
    val url: String? = null,
    val venueNote: String? = null,
) {
    val displayTitle: String get() = titleEn ?: title

    private val start get() = startDate?.let { runCatching { java.time.LocalDate.parse(it) }.getOrNull() }
    private val end get() = endDate?.let { runCatching { java.time.LocalDate.parse(it) }.getOrNull() }
    val isPermanent get() = permanent == true

    fun isOn(today: java.time.LocalDate = java.time.LocalDate.now()): Boolean {
        val s = start
        if (s != null && s.isAfter(today)) return false
        val e = end ?: return isPermanent || s != null
        return !today.isAfter(e)
    }

    fun isUpcoming(today: java.time.LocalDate = java.time.LocalDate.now(), withinDays: Long = 60): Boolean {
        val s = start ?: return false
        return s.isAfter(today) && !s.isAfter(today.plusDays(withinDays))
    }

    /** "Until 10 Jan", "3 Feb – 1 Mar", "Permanent collection" in the app's language. */
    fun dates(locale: java.util.Locale = java.util.Locale.getDefault()): String {
        val ru = locale.language == "ru"
        if (isPermanent) return if (ru) "Постоянная экспозиция" else "Permanent collection"
        val f = java.time.format.DateTimeFormatter.ofPattern("d MMM", locale)
        val s = start; val e = end
        if (s != null && s.isAfter(java.time.LocalDate.now())) {
            return if (e != null) "${s.format(f)} – ${e.format(f)}" else (if (ru) "С ${s.format(f)}" else "From ${s.format(f)}")
        }
        if (e != null) return if (ru) "До ${e.format(f)}" else "Until ${e.format(f)}"
        return if (ru) "Идёт сейчас" else "On now"
    }
}

/** Category order used for chips and lists. */
object PlaceCategories {
    val order = listOf("food", "drinks", "stay", "culture", "shop")
}
