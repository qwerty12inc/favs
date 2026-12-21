package website.favs.app.data

import java.time.DayOfWeek
import java.time.LocalDateTime

/** Opening state from catalog hours ("Monday: 08:00-18:00", "Monday: Closed", "Monday: 08:00-12:00, 14:00-18:00"). */
sealed interface OpenState {
    data object Unknown : OpenState
    data class Open(val closes: String) : OpenState
    data class Closed(val opens: String?, val tomorrow: Boolean = false) : OpenState
}

object OpeningHours {
    private val names = mapOf(
        DayOfWeek.MONDAY to "Monday", DayOfWeek.TUESDAY to "Tuesday", DayOfWeek.WEDNESDAY to "Wednesday",
        DayOfWeek.THURSDAY to "Thursday", DayOfWeek.FRIDAY to "Friday", DayOfWeek.SATURDAY to "Saturday", DayOfWeek.SUNDAY to "Sunday",
    )

    /** Intervals in minutes from midnight; the end can pass 24:00. Null if the day isn't listed. */
    fun intervals(hours: List<String>, day: DayOfWeek): List<Pair<Int, Int>>? {
        val line = hours.firstOrNull { it.startsWith(names.getValue(day)) } ?: return null
        val value = line.split(":", limit = 2).getOrNull(1)?.trim() ?: return null
        if (value.lowercase().contains("closed")) return emptyList()
        if (value.lowercase().contains("24 hours")) return listOf(0 to 24 * 60)
        return value.split(",").mapNotNull { part ->
            val bounds = part.split("-", "–").map { it.trim() }
            if (bounds.size != 2) return@mapNotNull null
            val open = minutes(bounds[0]) ?: return@mapNotNull null
            var close = minutes(bounds[1]) ?: return@mapNotNull null
            if (close <= open) close += 24 * 60
            open to close
        }
    }

    fun state(hours: List<String>?, at: LocalDateTime = LocalDateTime.now()): OpenState {
        if (hours.isNullOrEmpty()) return OpenState.Unknown
        val now = at.hour * 60 + at.minute
        // Late-night hours that started yesterday.
        intervals(hours, at.dayOfWeek.minus(1))?.firstOrNull { it.second > 24 * 60 && now < it.second - 24 * 60 }?.let {
            return OpenState.Open(clock(it.second))
        }
        val today = intervals(hours, at.dayOfWeek) ?: return OpenState.Unknown
        today.firstOrNull { now >= it.first && now < it.second }?.let { return OpenState.Open(clock(it.second)) }
        today.firstOrNull { it.first > now }?.let { return OpenState.Closed(clock(it.first)) }
        if (today.isEmpty()) return OpenState.Closed(null)
        val next = intervals(hours, at.dayOfWeek.plus(1))?.firstOrNull() ?: return OpenState.Closed(null)
        return OpenState.Closed(clock(next.first), tomorrow = true)
    }

    /** Today's hours, e.g. "08:00–21:00", "" for closed, or null when unknown. */
    fun today(hours: List<String>?, at: LocalDateTime = LocalDateTime.now()): String? {
        val today = hours?.let { intervals(it, at.dayOfWeek) } ?: return null
        return today.joinToString(", ") { "${clock(it.first)}–${clock(it.second)}" }
    }

    private fun minutes(text: String): Int? {
        val p = text.split(":").mapNotNull { it.trim().toIntOrNull() }
        return if (p.size == 2) p[0] * 60 + p[1] else null
    }

    fun clock(m: Int) = "%02d:%02d".format((m / 60) % 24, m % 60)
}
