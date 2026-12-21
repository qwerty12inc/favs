package website.favs.app.ui.saved

import android.content.Intent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.background
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.data.SharedList
import website.favs.app.model.Place
import website.favs.app.ui.PlaceRow
import website.favs.app.ui.components.CoverTone
import website.favs.app.ui.components.FavsChip
import website.favs.app.ui.components.FavsSegmented
import website.favs.app.ui.components.GuideTile
import website.favs.app.ui.components.SectionHeader
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Spacing

private enum class Segment { Want, Been, Lists }

/** "My places" per Figma "06 Моё": Want / Been / Lists, city chips, saved guides, lists to share. */
@Composable
fun SavedScreen(modifier: Modifier = Modifier, onOpenPlace: (String) -> Unit, onOpenGuide: (String) -> Unit, onShowOnMap: (String?) -> Unit) {
    val app = FavsApplication.instance
    val catalog by app.catalog.catalog.collectAsStateWithLifecycle()
    val saved by app.favorites.ids.collectAsStateWithLifecycle()
    val visited by app.visits.visited.collectAsStateWithLifecycle()
    val savedGuideIds by app.visits.savedGuides.collectAsStateWithLifecycle()
    val c = Favs.colors
    val context = LocalContext.current

    var segment by rememberSaveable { mutableStateOf(Segment.Want) }
    var cityFilter by rememberSaveable { mutableStateOf<String?>(null) }

    val byId = catalog.places.associateBy { it.id }
    val cityName: (String) -> String = { id -> catalog.cities.firstOrNull { it.id == id }?.name ?: id.replaceFirstChar { it.uppercase() } }
    val wanted = saved.mapNotNull { byId[it] }
    val been = visited.mapNotNull { byId[it] }
    val segmentPlaces = if (segment == Segment.Been) been else wanted
    val shown = segmentPlaces.filter { cityFilter == null || it.city == cityFilter }.sortedBy { it.name }
    val cityCounts = segmentPlaces.groupBy { it.city }.map { (id, list) -> Triple(id, cityName(id), list.size) }
        .sortedWith(compareByDescending<Triple<String, String, Int>> { it.third }.thenBy { it.second })
    val savedGuides = savedGuideIds.mapNotNull { id -> catalog.guides.firstOrNull { it.id == id } }

    Column(
        modifier.fillMaxSize().background(c.canvas).statusBarsPadding().verticalScroll(rememberScrollState()).padding(top = Spacing.xs, bottom = Spacing.xxl),
        verticalArrangement = Arrangement.spacedBy(Spacing.xl),
    ) {
        Text(stringResource(R.string.tab_saved), style = MaterialTheme.typography.headlineLarge.copy(fontWeight = FontWeight.Bold), color = c.textPrimary,
            modifier = Modifier.padding(horizontal = Spacing.md))
        FavsSegmented(
            Segment.entries.toList(), segment,
            title = { stringResource(when (it) { Segment.Want -> R.string.seg_want; Segment.Been -> R.string.seg_been; Segment.Lists -> R.string.seg_lists }) },
            onSelect = { segment = it; cityFilter = null },
            modifier = Modifier.padding(horizontal = Spacing.md),
        )
        if (segment != Segment.Lists) {
            if (cityCounts.isNotEmpty()) {
                Row(Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = Spacing.md), horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                    FavsChip(stringResource(R.string.all_n, segmentPlaces.size), selected = cityFilter == null) { cityFilter = null }
                    cityCounts.forEach { (id, name, n) -> FavsChip("$name · $n", selected = cityFilter == id) { cityFilter = id } }
                }
            }
            if (segment == Segment.Want && savedGuides.isNotEmpty()) {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                    SectionHeader(stringResource(R.string.saved_guides), modifier = Modifier.padding(horizontal = Spacing.md))
                    Row(Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = Spacing.md), horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                        savedGuides.forEach { g -> GuideTile(g.title, CoverTone.forId(g.id), onClick = { onOpenGuide(g.id) }, height = 120.dp) }
                    }
                }
            }
            Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.xxs)) {
                SectionHeader(
                    stringResource(if (segment == Segment.Been) R.string.been_there else R.string.want_to_go),
                    action = if (shown.isEmpty()) null else stringResource(R.string.on_map),
                    onAction = { onShowOnMap(cityFilter ?: shown.firstOrNull()?.city) },
                )
                if (shown.isEmpty()) {
                    Text(stringResource(if (segment == Segment.Been) R.string.been_empty else R.string.saved_empty),
                        style = MaterialTheme.typography.bodyMedium, color = c.textSecondary, modifier = Modifier.padding(vertical = Spacing.sm))
                }
                shown.forEach { p -> PlaceRow(p, { onOpenPlace(p.id) }, Modifier.fillMaxWidth(), horizontalPadding = 0.dp) }
            }
        } else {
            val groups = wanted.groupBy { it.city }.map { (id, list) -> Triple(id, cityName(id), list.sortedBy(Place::name)) }.sortedBy { it.second }
            Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.lg)) {
                if (groups.isEmpty()) {
                    Text(stringResource(R.string.lists_empty), style = MaterialTheme.typography.bodyMedium, color = c.textSecondary)
                }
                groups.forEach { (cityId, name, places) ->
                    val title = stringResource(R.string.city_favourites, name)
                    Column {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f).clickable { onShowOnMap(cityId) }) {
                                Text(title, style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold), color = c.textPrimary)
                                Text(pluralStringResource(R.plurals.places_count, places.size, places.size), style = MaterialTheme.typography.bodySmall, color = c.textSecondary)
                            }
                            IconButton(onClick = {
                                val url = SharedList(title, cityId, places.map { it.id }).url()
                                val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_SUBJECT, title).putExtra(Intent.EXTRA_TEXT, url)
                                context.startActivity(Intent.createChooser(send, null))
                            }) { Icon(Icons.Outlined.Share, stringResource(R.string.share), tint = c.accent) }
                        }
                        places.take(3).forEach { p -> PlaceRow(p, { onOpenPlace(p.id) }, Modifier.fillMaxWidth(), horizontalPadding = 0.dp) }
                        if (places.size > 3) {
                            Text(stringResource(R.string.all_n, places.size), style = MaterialTheme.typography.labelLarge, color = c.accent,
                                modifier = Modifier.clickable { cityFilter = cityId; segment = Segment.Want }.padding(vertical = Spacing.xs))
                        }
                    }
                }
            }
        }
    }
}
