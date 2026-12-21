package website.favs.app.ui.guides

import android.content.Intent
import android.provider.CalendarContract
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.DirectionsWalk
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.Button
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.google.android.gms.maps.model.CameraPosition
import com.google.android.gms.maps.model.LatLng
import com.google.android.gms.maps.model.LatLngBounds
import com.google.maps.android.compose.GoogleMap
import com.google.maps.android.compose.MapUiSettings
import com.google.maps.android.compose.MarkerComposable
import com.google.maps.android.compose.rememberCameraPositionState
import com.google.maps.android.compose.rememberUpdatedMarkerState
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.model.Guide
import website.favs.app.model.Place
import website.favs.app.ui.PlaceRow
import website.favs.app.ui.appLanguage
import website.favs.app.ui.components.AuthorRow
import website.favs.app.ui.components.CoverTone
import website.favs.app.ui.components.FavsIconButton
import website.favs.app.ui.components.FavsSegmented
import website.favs.app.ui.components.GuideCover
import website.favs.app.ui.components.SectionHeader
import website.favs.app.ui.openUrl
import website.favs.app.ui.theme.DisplayStyle
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Radius
import website.favs.app.ui.theme.Spacing
import website.favs.app.ui.theme.categoryColor
import java.time.ZoneId

/**
 * Home tab per Figma "01 Гиды": city and title, the next event, the city's guides and places
 * nearby. (The search field and mood chips lead to Ask on iPhone; Android gets them with Ask.)
 */
@Composable
fun GuidesScreen(modifier: Modifier = Modifier, onOpenGuide: (String) -> Unit, onOpenPlace: (String) -> Unit, onOpenMap: () -> Unit, onOpenProfile: () -> Unit) {
    val app = FavsApplication.instance
    val catalog by app.catalog.catalog.collectAsStateWithLifecycle()
    val cityId by app.state.cityId.collectAsStateWithLifecycle()
    val lang = appLanguage()
    val city = catalog.cities.firstOrNull { it.id == cityId } ?: catalog.cities.firstOrNull { it.id == "paris" } ?: catalog.cities.firstOrNull()
    val guides = remember(catalog, lang) { catalog.guides.map { it.localizedFor(lang) } }
    val byId = remember(catalog) { catalog.places.associateBy { it.id } }
    val events = guides.filter { it.isUpcoming() }.sortedBy { it.startDate.orEmpty() }
    val cityGuides = guides.filter { it.startDate == null && (it.city == null || it.city == city?.id) }
    val nearby = remember(catalog, city) {
        city?.let { c -> catalog.places.filter { it.city == c.id }.sortedBy { distanceMeters(it.coordinates, c.center) }.take(3) }.orEmpty()
    }
    var cityMenu by remember { mutableStateOf(false) }
    val c = Favs.colors

    LazyColumn(
        modifier.fillMaxSize().background(c.canvas),
        contentPadding = PaddingValues(start = Spacing.md, end = Spacing.md, bottom = Spacing.xxl),
        verticalArrangement = Arrangement.spacedBy(Spacing.xl),
    ) {
        item {
            Row(Modifier.statusBarsPadding().padding(top = Spacing.xs), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Box {
                        Row(
                            Modifier.clip(CircleShape).clickable { cityMenu = true }.padding(vertical = 2.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(city?.name.orEmpty().uppercase(), style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold), color = c.accent)
                            Icon(Icons.Filled.KeyboardArrowDown, null, tint = c.accent, modifier = Modifier.size(14.dp))
                        }
                        DropdownMenu(cityMenu, onDismissRequest = { cityMenu = false }) {
                            catalog.cities.sortedBy { it.name }.forEach { option ->
                                DropdownMenuItem(text = { Text(option.name) }, onClick = { cityMenu = false; app.state.selectCity(option.id) })
                            }
                        }
                    }
                    Text(stringResource(R.string.tab_guides), style = MaterialTheme.typography.headlineLarge, color = c.textPrimary)
                }
                Box(
                    Modifier.size(40.dp).clip(CircleShape).background(Brush.linearGradient(listOf(c.lime, c.cobalt))).clickable(onClick = onOpenProfile),
                    contentAlignment = Alignment.Center,
                ) { Icon(Icons.Filled.Person, stringResource(R.string.tab_profile), tint = Color.White) }
            }
        }

        events.firstOrNull()?.let { event ->
            item {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                    SectionHeader(stringResource(R.string.coming_up))
                    GuideCover(
                        title = event.title,
                        kicker = event.kicker(catalog.cities.firstOrNull { it.id == event.city }),
                        meta = pluralStringResource(R.plurals.places_count, event.placeIDs.count { it in byId }, event.placeIDs.count { it in byId }),
                        tone = CoverTone.Lime,
                        illustration = true,
                        modifier = Modifier.clip(RoundedCornerShape(Radius.xl)).clickable { onOpenGuide(event.id) },
                    )
                }
            }
        }

        if (cityGuides.isNotEmpty()) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                    SectionHeader(city?.let { stringResource(R.string.guides_to, it.name) } ?: stringResource(R.string.tab_guides))
                    LazyRow(horizontalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                        items(cityGuides, key = { it.id }) { g -> GuideTileLarge(g, g.placeIDs.count { it in byId }) { onOpenGuide(g.id) } }
                    }
                }
            }
        }

        if (nearby.isNotEmpty()) {
            item {
                Column {
                    SectionHeader(stringResource(R.string.nearby), action = stringResource(R.string.on_map), onAction = onOpenMap)
                    nearby.forEach { PlaceRow(it, { onOpenPlace(it.id) }, Modifier.fillMaxWidth(), horizontalPadding = 0.dp) }
                }
            }
        }
    }
}

/** 200 × 250 tile: title in display caps, then places and author at the bottom. */
@Composable
private fun GuideTileLarge(guide: Guide, count: Int, onClick: () -> Unit) {
    val tone = CoverTone.forId(guide.id)
    Column(
        Modifier
            .size(200.dp, 250.dp)
            .clip(RoundedCornerShape(Radius.lg))
            .background(tone.background)
            .clickable(onClick = onClick)
            .padding(Spacing.md),
    ) {
        Text(guide.title.uppercase(), style = DisplayStyle.copy(fontSize = 24.sp, lineHeight = 24.sp), color = tone.foreground, maxLines = 4, overflow = TextOverflow.Ellipsis)
        Spacer(Modifier.weight(1f))
        Text(pluralStringResource(R.plurals.places_count, count, count), style = MaterialTheme.typography.bodySmall, color = tone.foreground)
        guide.author?.let { Text(it, style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold), color = tone.foreground, maxLines = 1) }
    }
}

private enum class GuideMode { List, Map, Route }

/** Guide page per Figma "03 Подборка"; dated guides open as the event page (design 02). */
@Composable
fun GuideScreen(guideId: String, onBack: () -> Unit, onOpenPlace: (String) -> Unit, onOpenGuide: (String) -> Unit, forceList: Boolean = false) {
    val catalog by FavsApplication.instance.catalog.catalog.collectAsStateWithLifecycle()
    val lang = appLanguage()
    val guide = remember(catalog, guideId, lang) { resolveGuide(catalog.guides, guideId)?.localizedFor(lang) } ?: return
    val byId = remember(catalog) { catalog.places.associateBy { it.id } }
    val places = guide.placeIDs.mapNotNull { byId[it] }
    val city = catalog.cities.firstOrNull { it.id == guide.city }
    if (guide.startDate != null && !forceList) {
        EventPage(guide, places, city?.name, byId, onBack, onOpenPlace, onOpenGuide)
        return
    }
    val tone = CoverTone.forId(guide.id)
    var mode by rememberSaveable { mutableStateOf(GuideMode.List) }
    val c = Favs.colors
    val context = LocalContext.current

    Box(Modifier.fillMaxSize().background(c.canvas)) {
        LazyColumn(contentPadding = PaddingValues(bottom = Spacing.xxl), verticalArrangement = Arrangement.spacedBy(Spacing.lg)) {
            item {
                Hero(tone) {
                    val count = pluralStringResource(R.plurals.places_count, places.size, places.size)
                    Text(
                        (listOfNotNull(guide.kicker(city), count).joinToString(" · ")).uppercase(),
                        style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
                        color = tone.foreground,
                    )
                    Text(guide.title.uppercase(), style = DisplayStyle.copy(fontSize = 48.sp, lineHeight = 46.sp), color = tone.foreground, maxLines = 4)
                }
            }
            if (guide.author != null || guide.subtitle != null || guide.body != null) {
                item {
                    Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                        guide.author?.let { AuthorRow(it, guide.authorBio) }
                        guide.subtitle?.let { Text(it, style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = c.textPrimary) }
                        guide.body?.let { Text(it, style = MaterialTheme.typography.bodyLarge, color = c.textPrimary) }
                    }
                }
            }
            item {
                FavsSegmented(
                    options = GuideMode.entries,
                    selected = mode,
                    title = {
                        when (it) {
                            GuideMode.List -> stringResource(R.string.mode_list)
                            GuideMode.Map -> stringResource(R.string.mode_map)
                            GuideMode.Route -> stringResource(R.string.mode_route)
                        }
                    },
                    onSelect = { mode = it },
                    modifier = Modifier.padding(horizontal = Spacing.md),
                )
            }
            when (mode) {
                GuideMode.List -> itemsIndexed(places, key = { _, p -> p.id }) { i, p -> NumberedRow(i + 1, p) { onOpenPlace(p.id) } }
                GuideMode.Map -> item { GuideMap(places, onOpenPlace) }
                GuideMode.Route -> {
                    itemsIndexed(places, key = { _, p -> p.id }) { i, p ->
                        Column {
                            if (i > 0) WalkLabel(distanceMeters(places[i - 1].coordinates, p.coordinates))
                            NumberedRow(i + 1, p) { onOpenPlace(p.id) }
                        }
                    }
                    if (places.size >= 2) {
                        item {
                            Button(onClick = { context.openUrl(walkingRouteUrl(places)) }, modifier = Modifier.fillMaxWidth().padding(horizontal = Spacing.md)) {
                                Text(stringResource(R.string.open_walking_route))
                            }
                        }
                    }
                }
            }
        }
        NavButtons(onBack = onBack, onShare = { context.shareGuide(guide) })
    }
}

/** Ready day routes are addressed as "<guideId>-day<N>". */
private fun resolveGuide(guides: List<Guide>, id: String): Guide? {
    guides.firstOrNull { it.id == id }?.let { return it }
    val m = Regex("^(.*)-day(\\d+)$").find(id) ?: return null
    val parent = guides.firstOrNull { it.id == m.groupValues[1] } ?: return null
    val n = m.groupValues[2].toInt()
    val day = parent.days?.getOrNull(n - 1) ?: return null
    return Guide(id = id, title = day.localized?.get(appLanguage()) ?: day.title, city = parent.city, placeIDs = day.placeIDs)
}

private fun android.content.Context.shareGuide(guide: Guide) {
    val url = website.favs.app.data.SharedList(guide.title, guide.city, guide.placeIDs).url()
    val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_SUBJECT, guide.title).putExtra(Intent.EXTRA_TEXT, url)
    startActivity(Intent.createChooser(send, null))
}

fun walkingRouteUrl(places: List<Place>): String {
    fun ll(p: Place) = "${p.coordinates.latitude},${p.coordinates.longitude}"
    val stops = places.take(11)
    val waypoints = stops.drop(1).dropLast(1).joinToString("|") { ll(it) }
    return "https://www.google.com/maps/dir/?api=1&origin=${ll(stops.first())}&destination=${ll(stops.last())}" +
        (if (waypoints.isNotEmpty()) "&waypoints=" + java.net.URLEncoder.encode(waypoints, "UTF-8") else "") + "&travelmode=walking"
}

@Composable
private fun Hero(tone: CoverTone, illustration: Boolean = false, content: @Composable () -> Unit) {
    Box(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(bottomStart = 40.dp, bottomEnd = 40.dp))
            .background(tone.background),
    ) {
        if (illustration) {
            Image(
                painterResource(R.drawable.map_walker), null,
                modifier = Modifier.align(Alignment.BottomEnd).height(228.dp).padding(end = 4.dp, bottom = 24.dp),
            )
        }
        Column(
            Modifier.statusBarsPadding().padding(start = Spacing.lg, end = Spacing.lg, top = 72.dp, bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(Spacing.xs),
        ) { content() }
    }
}

@Composable
private fun NavButtons(onBack: () -> Unit, onShare: () -> Unit) {
    Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = Spacing.md, vertical = Spacing.xs), horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
        FavsIconButton(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.back), onBack)
        Spacer(Modifier.weight(1f))
        FavsIconButton(Icons.Outlined.Share, stringResource(R.string.share), onShare)
    }
}

@Composable
private fun NumberedRow(n: Int, place: Place, onClick: () -> Unit) {
    val c = Favs.colors
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = Spacing.md), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(28.dp).clip(CircleShape).background(c.inverse), contentAlignment = Alignment.Center) {
            Text("$n", color = c.textInverse, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        }
        PlaceRow(place, onClick, Modifier.weight(1f), horizontalPadding = Spacing.sm)
    }
}

@Composable
private fun WalkLabel(meters: Float) {
    // ~80 m a minute on foot, straight line × 1.3 for streets.
    val minutes = maxOf(1, Math.round(meters * 1.3f / 80f))
    Row(Modifier.padding(start = Spacing.md + 6.dp, top = 2.dp, bottom = 2.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.AutoMirrored.Outlined.DirectionsWalk, null, tint = Favs.colors.textTertiary, modifier = Modifier.size(16.dp))
        Spacer(Modifier.width(4.dp))
        Text(stringResource(R.string.min_walk, minutes), style = MaterialTheme.typography.bodySmall, color = Favs.colors.textTertiary)
    }
}

@Composable
private fun GuideMap(places: List<Place>, onOpenPlace: (String) -> Unit) {
    if (places.isEmpty()) return
    val c = Favs.colors
    val camera = rememberCameraPositionState {
        val b = LatLngBounds.builder().apply { places.forEach { include(LatLng(it.coordinates.latitude, it.coordinates.longitude)) } }.build()
        position = CameraPosition.fromLatLngZoom(b.center, 13f)
    }
    Box(Modifier.padding(horizontal = Spacing.md).fillMaxWidth().height(420.dp).clip(RoundedCornerShape(Radius.lg))) {
        GoogleMap(
            cameraPositionState = camera,
            uiSettings = MapUiSettings(zoomControlsEnabled = false, mapToolbarEnabled = false),
            onMapLoaded = {
                val b = LatLngBounds.builder().apply { places.forEach { include(LatLng(it.coordinates.latitude, it.coordinates.longitude)) } }.build()
                camera.move(com.google.android.gms.maps.CameraUpdateFactory.newLatLngBounds(b, 120))
            },
        ) {
            places.forEachIndexed { i, p ->
                MarkerComposable(
                    keys = arrayOf<Any>(p.id, c.dark),
                    state = rememberUpdatedMarkerState(LatLng(p.coordinates.latitude, p.coordinates.longitude)),
                    onClick = { onOpenPlace(p.id); true },
                ) {
                    Box(
                        Modifier.size(32.dp).clip(CircleShape).background(Color.White).padding(3.dp).clip(CircleShape)
                            .background(categoryColor(p.category, c.dark)),
                        contentAlignment = Alignment.Center,
                    ) { Text("${i + 1}", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp) }
                }
            }
        }
    }
}

/** Event page per Figma "02 Событие": lime hero with the map walker, calendar, districts, day routes, places. */
@Composable
private fun EventPage(
    guide: Guide,
    places: List<Place>,
    cityName: String?,
    byId: Map<String, Place>,
    onBack: () -> Unit,
    onOpenPlace: (String) -> Unit,
    onOpenGuide: (String) -> Unit,
) {
    val c = Favs.colors
    val context = LocalContext.current
    val tone = CoverTone.Lime
    Box(Modifier.fillMaxSize().background(c.canvas)) {
        LazyColumn(contentPadding = PaddingValues(bottom = Spacing.xxl), verticalArrangement = Arrangement.spacedBy(Spacing.lg)) {
            item {
                Hero(tone, illustration = true) {
                    listOfNotNull(guide.dateRange(), cityName).takeIf { it.isNotEmpty() }?.let {
                        Text(it.joinToString(" · ").uppercase(), style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold), color = tone.foreground)
                    }
                    Text(guide.title.uppercase(), style = DisplayStyle.copy(fontSize = 48.sp, lineHeight = 46.sp), color = tone.foreground, maxLines = 4, modifier = Modifier.padding(end = 96.dp))
                    (guide.subtitle ?: guide.body)?.let {
                        Text(it, style = MaterialTheme.typography.bodyMedium, color = tone.foreground, modifier = Modifier.widthIn(max = 225.dp))
                    }
                }
            }
            item {
                Row(Modifier.padding(horizontal = Spacing.md), horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                    FilledTonalButton(onClick = {
                        val start = parseDay(guide.startDate) ?: return@FilledTonalButton
                        val end = parseDay(guide.endDate) ?: start
                        val zone = ZoneId.of("UTC")
                        val intent = Intent(Intent.ACTION_INSERT, CalendarContract.Events.CONTENT_URI)
                            .putExtra(CalendarContract.Events.TITLE, guide.title)
                            .putExtra(CalendarContract.Events.DESCRIPTION, guide.subtitle)
                            .putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, true)
                            .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, start.atStartOfDay(zone).toInstant().toEpochMilli())
                            .putExtra(CalendarContract.EXTRA_EVENT_END_TIME, end.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli())
                        runCatching { context.startActivity(intent) }
                    }) { Text(stringResource(R.string.add_to_calendar)) }
                }
            }
            guide.districts?.takeIf { it.isNotEmpty() }?.let { districts ->
                item {
                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                        SectionHeader(stringResource(R.string.districts), modifier = Modifier.padding(horizontal = Spacing.md))
                        LazyRow(contentPadding = PaddingValues(horizontal = Spacing.md), horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                            items(districts) { d ->
                                Text(
                                    d,
                                    style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
                                    modifier = Modifier.clip(CircleShape).background(c.surface).border(1.dp, c.border, CircleShape)
                                        .padding(horizontal = Spacing.sm, vertical = Spacing.xs),
                                )
                            }
                        }
                    }
                }
            }
            guide.days?.takeIf { it.isNotEmpty() }?.let { days ->
                item {
                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                        SectionHeader(stringResource(R.string.ready_routes), modifier = Modifier.padding(horizontal = Spacing.md))
                        LazyRow(contentPadding = PaddingValues(horizontal = Spacing.md), horizontalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                            itemsIndexed(days) { i, day ->
                                val stops = day.placeIDs.mapNotNull { byId[it] }
                                val km = stops.zipWithNext { a, b -> distanceMeters(a.coordinates, b.coordinates) }.sum() * 1.3f / 1000f
                                Column(
                                    Modifier.width(220.dp).clip(RoundedCornerShape(Radius.lg)).background(c.surface)
                                        .border(1.dp, c.border, RoundedCornerShape(Radius.lg))
                                        .clickable { onOpenGuide("${guide.id}-day${i + 1}") }
                                        .padding(Spacing.md),
                                    verticalArrangement = Arrangement.spacedBy(Spacing.xs),
                                ) {
                                    Text(stringResource(R.string.day_n, i + 1).uppercase(), style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold), color = c.accent)
                                    Text(day.title, style = MaterialTheme.typography.titleMedium, color = c.textPrimary, maxLines = 2, minLines = 2)
                                    val count = pluralStringResource(R.plurals.places_count, stops.size, stops.size)
                                    Text(if (km >= 0.5f) "$count · ${Math.round(km)} km" else count, style = MaterialTheme.typography.bodySmall, color = c.textSecondary)
                                }
                            }
                        }
                    }
                }
            }
            item {
                SectionHeader(
                    stringResource(R.string.places),
                    action = stringResource(R.string.all_n, places.size),
                    onAction = { onOpenGuide("${guide.id}?list") },
                    modifier = Modifier.padding(horizontal = Spacing.md),
                )
            }
            items(places.take(3), key = { it.id }) { PlaceRow(it, { onOpenPlace(it.id) }, Modifier.fillMaxWidth()) }
        }
        NavButtons(onBack = onBack, onShare = { context.shareGuide(guide) })
    }
}
