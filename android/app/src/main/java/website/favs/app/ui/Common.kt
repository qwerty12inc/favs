package website.favs.app.ui

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import coil3.compose.AsyncImage
import website.favs.app.R
import website.favs.app.model.Place
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Radius
import website.favs.app.ui.theme.Spacing
import website.favs.app.ui.theme.categoryColor
import java.util.Locale

/** Language the UI is shown in: "ru" or "en". */
fun appLanguage(): String = if (Locale.getDefault().language == "ru") "ru" else "en"

@Composable
fun categoryTitle(category: String): String = when (category.lowercase()) {
    "food" -> stringResource(R.string.category_food)
    "drinks" -> stringResource(R.string.category_drinks)
    "stay" -> stringResource(R.string.category_stay)
    "culture" -> stringResource(R.string.category_culture)
    "shop" -> stringResource(R.string.category_shop)
    else -> category.replaceFirstChar { it.uppercase() }
}

fun Context.openUrl(url: String) {
    runCatching { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
}

/** Route to a place: its Google Maps link when known, otherwise its coordinates and name. */
fun Context.openRoute(place: Place) {
    val url = place.googleMapsURL ?: ("https://www.google.com/maps/dir/?api=1&destination=" +
        "${place.coordinates.latitude},${place.coordinates.longitude}" +
        (place.googlePlaceId?.let { "&destination_place_id=$it" } ?: ""))
    openUrl(url)
}

/** One row in a list of places: photo, name, kind and city colour dot. */
@Composable
fun PlaceRow(place: Place, onClick: () -> Unit, modifier: Modifier = Modifier, horizontalPadding: androidx.compose.ui.unit.Dp = Spacing.md) {
    val colors = Favs.colors
    Row(
        modifier = modifier
            .clickable(onClick = onClick)
            .padding(horizontal = horizontalPadding, vertical = Spacing.xs),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier
                .size(56.dp)
                .clip(RoundedCornerShape(Radius.sm))
                .background(colors.surfaceSecondary),
        ) {
            place.photos?.firstOrNull()?.let {
                AsyncImage(model = it, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.size(56.dp))
            }
        }
        Spacer(Modifier.width(Spacing.sm))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(place.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(8.dp).clip(CircleShape).background(categoryColor(place.category, colors.dark)))
                Spacer(Modifier.width(6.dp))
                Text(
                    place.kindTitle ?: categoryTitle(place.category),
                    style = MaterialTheme.typography.bodyMedium,
                    color = colors.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}
