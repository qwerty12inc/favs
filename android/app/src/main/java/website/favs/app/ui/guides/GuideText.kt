package website.favs.app.ui.guides

import android.location.Location
import website.favs.app.model.City
import website.favs.app.model.Coordinate
import website.favs.app.model.Guide
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

fun parseDay(s: String?): LocalDate? = s?.let { runCatching { LocalDate.parse(it) }.getOrNull() }

/** "Apr 20", "Apr 20–25" or "Apr 28–May 2", in the app's language. */
fun Guide.dateRange(): String? {
    val start = parseDay(startDate) ?: return startDate
    val end = parseDay(endDate) ?: start
    val locale = Locale.getDefault()
    val monthDay = DateTimeFormatter.ofPattern(if (locale.language == "ru") "d MMM" else "MMM d", locale)
    if (start == end) return start.format(monthDay)
    return if (start.month == end.month && start.year == end.year) {
        if (locale.language == "ru") "${start.dayOfMonth}–${end.format(monthDay)}" else "${start.format(monthDay)}–${end.dayOfMonth}"
    } else {
        "${start.format(monthDay)}–${end.format(monthDay)}"
    }
}

/** "20–25 Apr · Milan": dates (if any) and the city name. */
fun Guide.kicker(city: City?): String? =
    listOfNotNull(dateRange(), city?.name).takeIf { it.isNotEmpty() }?.joinToString(" · ")

fun Guide.isUpcoming(today: LocalDate = LocalDate.now()): Boolean {
    val last = parseDay(endDate) ?: parseDay(startDate) ?: return false
    return !last.isBefore(today)
}

/** Event length in days, 1–7. */
fun Guide.dayCount(): Int {
    val start = parseDay(startDate) ?: return 1
    val end = parseDay(endDate) ?: start
    return (java.time.temporal.ChronoUnit.DAYS.between(start, end).toInt() + 1).coerceIn(1, 7)
}

fun distanceMeters(a: Coordinate, b: Coordinate): Float {
    val out = FloatArray(1)
    Location.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude, out)
    return out[0]
}

@Suppress("unused")
