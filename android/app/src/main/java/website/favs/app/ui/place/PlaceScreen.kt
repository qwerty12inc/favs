package website.favs.app.ui.place

import android.content.Intent
import android.provider.CalendarContract
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Bookmark
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Directions
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.BookmarkBorder
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Collections
import androidx.compose.material.icons.outlined.EventNote
import androidx.compose.material.icons.outlined.Language
import androidx.compose.material.icons.outlined.Place
import androidx.compose.material.icons.outlined.Schedule
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import coil3.compose.AsyncImage
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.data.GooglePlaces
import website.favs.app.data.InstagramFeed
import website.favs.app.data.OpenState
import website.favs.app.data.OpeningHours
import website.favs.app.model.Place
import website.favs.app.ui.appLanguage
import website.favs.app.ui.categoryTitle
import website.favs.app.ui.components.BadgeTone
import website.favs.app.ui.components.CoverTone
import website.favs.app.ui.components.FavsBadge
import website.favs.app.ui.components.FavsIconButton
import website.favs.app.ui.components.FavsListDivider
import website.favs.app.ui.components.FavsListGroup
import website.favs.app.ui.components.FavsListRow
import website.favs.app.ui.components.GuideTile
import website.favs.app.ui.components.SectionHeader
import website.favs.app.ui.openRoute
import website.favs.app.ui.openUrl
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Radius
import website.favs.app.ui.theme.Spacing
import website.favs.app.ui.theme.categoryColor
import java.text.NumberFormat

/**
 * Place card per Figma "04 Место": full-bleed photo with round buttons, badges and name, actions,
 * "Why go", Instagram, exhibitions, an info group (hours, address, website) and the guides it is in.
 */
@Composable
fun PlaceScreen(placeId: String, onBack: () -> Unit, onOpenGuide: (String) -> Unit) {
    val app = FavsApplication.instance
    val catalog by app.catalog.catalog.collectAsStateWithLifecycle()
    val saved by app.favorites.ids.collectAsStateWithLifecycle()
    val visited by app.visits.visited.collectAsStateWithLifecycle()
    val exhibitions by app.catalog.exhibitions.collectAsStateWithLifecycle()
    val place = catalog.places.firstOrNull { it.id == placeId } ?: return
    val context = LocalContext.current
    val c = Favs.colors
    val lang = appLanguage()

    val google by produceState<GooglePlaces.Info?>(null, place.id) {
        val id = place.googlePlaceId
        value = if (!id.isNullOrBlank() && GooglePlaces.isAvailable) GooglePlaces.info(context, id, withPhotos = place.photos.isNullOrEmpty()) else null
    }
    val instagram by produceState<InstagramFeed.Account?>(null, place.id) { value = InstagramFeed.account(place.id) }
    val guides = remember(catalog, place.id, lang) { catalog.guides.filter { place.id in it.placeIDs }.map { it.localizedFor(lang) } }

    Box(Modifier.fillMaxSize().background(c.canvas)) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = Spacing.xxl), verticalArrangement = Arrangement.spacedBy(Spacing.lg)) {
            Hero(place, google)
            Head(place, google)
            Actions(place, google, place.id in visited, onToggleVisited = { app.visits.toggleVisited(place.id) })
            Why(place, guides.firstOrNull { it.author != null }?.let { it.author!! to it.title })
            instagram?.let { InstagramBlock(it) }
            val shows = exhibitions[place.id].orEmpty().filter { it.isOn() || it.isUpcoming() }
            if (shows.isNotEmpty()) {
                Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text(stringResource(R.string.now_on), style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold))
                    shows.forEach { e ->
                        Column(Modifier.fillMaxWidth().clickable(enabled = e.url != null) { e.url?.let(context::openUrl) }) {
                            Text(e.displayTitle, style = MaterialTheme.typography.bodyLarge.copy(fontWeight = FontWeight.Medium))
                            val prefix = if (e.isUpcoming()) stringResource(R.string.coming) + " · " else ""
                            Text(prefix + e.dates() + (e.venueNote?.takeIf { it.isNotBlank() }?.let { " · $it" } ?: ""),
                                style = MaterialTheme.typography.bodySmall, color = c.textSecondary)
                        }
                    }
                }
            }
            Info(place)
            if (guides.isNotEmpty()) {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                    SectionHeader(stringResource(R.string.in_guides), modifier = Modifier.padding(horizontal = Spacing.md))
                    Row(Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = Spacing.md), horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                        guides.forEach { g -> GuideTile(g.title, CoverTone.forId(g.id), onClick = { onOpenGuide(g.id) }) }
                    }
                }
            }
        }
        Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = Spacing.md, vertical = Spacing.xs), horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
            FavsIconButton(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.back), onBack)
            Spacer(Modifier.weight(1f))
            FavsIconButton(Icons.Outlined.Share, stringResource(R.string.share), {
                val text = place.name + " — Favs" + (place.googleMapsURL?.let { "\n$it" } ?: "")
                context.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null))
            })
            val isSaved = place.id in saved
            FavsIconButton(
                if (isSaved) Icons.Filled.Bookmark else Icons.Outlined.BookmarkBorder,
                stringResource(if (isSaved) R.string.unsave else R.string.save),
                { app.favorites.toggle(place.id) },
                tint = if (isSaved) c.accent else c.textPrimary,
            )
        }
    }
}

@Composable
private fun Hero(place: Place, google: GooglePlaces.Info?) {
    val c = Favs.colors
    val own = place.photos.orEmpty()
    val photos = own.ifEmpty { google?.photos.orEmpty().map { it.url } }
    val pager = rememberPagerState { photos.size }
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.xxs)) {
        Box(
            Modifier.fillMaxWidth().height(380.dp)
                .background(Brush.linearGradient(listOf(Color(0xFFF5D49E), Color(0xFF9E6138)))),
        ) {
            if (photos.isNotEmpty()) {
                HorizontalPager(pager, Modifier.fillMaxSize()) { i ->
                    AsyncImage(photos[i], null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                }
                if (photos.size > 1) {
                    Row(Modifier.align(Alignment.BottomCenter).padding(bottom = Spacing.sm), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        repeat(photos.size) { i ->
                            Box(Modifier.size(6.dp).clip(CircleShape).background(Color.White.copy(alpha = if (i == pager.currentPage) 1f else 0.5f)))
                        }
                    }
                }
            }
        }
        val credit = if (own.isNotEmpty()) place.photoCredit?.takeIf { it.isNotBlank() }?.let { stringResource(R.string.photo_credit, it) }
        else google?.photos?.getOrNull(pager.currentPage)?.let { p -> listOfNotNull(p.author?.let { stringResource(R.string.photo_credit, it) }, "Google").joinToString(" · ") }
        credit?.let {
            Text(it, style = MaterialTheme.typography.labelSmall, color = c.textTertiary, maxLines = 2, modifier = Modifier.padding(horizontal = Spacing.md))
        }
    }
}

@Composable
private fun Head(place: Place, google: GooglePlaces.Info?) {
    val c = Favs.colors
    val context = LocalContext.current
    Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
        val badges = place.badges.orEmpty().filter { it.source.isNotBlank() }
        val state = remember(place.id) { OpeningHours.state(place.openingHours) }
        if (badges.isNotEmpty() || state != OpenState.Unknown) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                badges.forEach { FavsBadge(it.title, BadgeTone.Sun) }
                when (state) {
                    is OpenState.Open -> FavsBadge(stringResource(R.string.open_until, state.closes), BadgeTone.Ink)
                    is OpenState.Closed -> FavsBadge(
                        when {
                            state.opens == null -> stringResource(R.string.closed_today)
                            state.tomorrow -> stringResource(R.string.closed_opens_tomorrow, state.opens)
                            else -> stringResource(R.string.closed_opens, state.opens)
                        },
                        BadgeTone.Accent,
                    )
                    OpenState.Unknown -> {}
                }
            }
        }
        Text(place.name, style = MaterialTheme.typography.headlineMedium, color = c.textPrimary)
        val parts = (listOfNotNull(place.kindTitle) + place.cuisines.orEmpty()).ifEmpty { place.labels.take(2) }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(8.dp).clip(CircleShape).background(categoryColor(place.category, c.dark)))
            Spacer(Modifier.width(6.dp))
            Text(parts.ifEmpty { listOf(categoryTitle(place.category)) }.joinToString(" · "), style = MaterialTheme.typography.bodyMedium, color = c.textSecondary)
        }
        google?.rating?.let { rating ->
            val nf = remember { NumberFormat.getNumberInstance().apply { maximumFractionDigits = 1; minimumFractionDigits = 1 } }
            Row(
                Modifier.clickable(enabled = google.mapsUrl != null) { google.mapsUrl?.let(context::openUrl) },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                Icon(Icons.Filled.Star, null, tint = c.sun, modifier = Modifier.size(16.dp))
                Text(nf.format(rating), style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold), color = c.textPrimary)
                google.ratingCount?.let { Text("(${NumberFormat.getIntegerInstance().format(it)})", style = MaterialTheme.typography.bodyMedium, color = c.textSecondary) }
                Text("· Google Maps", style = MaterialTheme.typography.bodyMedium, color = c.textSecondary)
            }
        }
    }
}

@Composable
private fun Actions(place: Place, google: GooglePlaces.Info?, visited: Boolean, onToggleVisited: () -> Unit) {
    val context = LocalContext.current
    val c = Favs.colors
    val tonal = ButtonDefaults.filledTonalButtonColors(containerColor = c.accentSoft, contentColor = c.accent)
    Row(Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = Spacing.md), horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
        Button(onClick = { context.openRoute(place) }) {
            Icon(Icons.Filled.Directions, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text(stringResource(R.string.route))
        }
        google?.phoneUri?.let { tel ->
            FilledTonalButton(onClick = { context.openUrl(tel) }, colors = tonal) {
                Icon(Icons.Filled.Phone, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text(stringResource(R.string.call))
            }
        }
        place.instagramURL?.let { url ->
            FilledTonalButton(onClick = { context.openUrl(url) }, colors = tonal) {
                Icon(painterResource(R.drawable.instagram_glyph), null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text("Instagram")
            }
        }
        FilledTonalButton(onClick = {
            val intent = Intent(Intent.ACTION_INSERT, CalendarContract.Events.CONTENT_URI)
                .putExtra(CalendarContract.Events.TITLE, place.name)
                .putExtra(CalendarContract.Events.EVENT_LOCATION, place.address ?: place.name)
                .putExtra(CalendarContract.Events.DESCRIPTION, place.googleMapsURL)
            runCatching { context.startActivity(intent) }
        }, colors = tonal) {
            Icon(Icons.Outlined.CalendarMonth, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text(stringResource(R.string.add_to_calendar))
        }
        FilledTonalButton(onClick = onToggleVisited, colors = tonal) {
            Icon(if (visited) Icons.Filled.CheckCircle else Icons.Outlined.CheckCircle, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp))
            Text(stringResource(if (visited) R.string.been_here else R.string.ive_been))
        }
    }
}

@Composable
private fun Why(place: Place, author: Pair<String, String>?) {
    val text = place.description?.takeIf { it.isNotBlank() } ?: return
    val c = Favs.colors
    Column(
        Modifier.padding(horizontal = Spacing.md).fillMaxWidth().clip(RoundedCornerShape(Radius.lg)).background(c.accentSoft).padding(Spacing.md),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text(stringResource(R.string.why_go).uppercase(), style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold), color = c.accent)
        Text(text, style = MaterialTheme.typography.bodyMedium, color = c.textPrimary)
        author?.let { (name, guide) ->
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Box(Modifier.size(36.dp).clip(CircleShape).background(Brush.linearGradient(listOf(c.sun, c.accent))))
                Column {
                    Text(name, style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold), color = c.textPrimary)
                    Text(stringResource(R.string.author_of, guide), style = MaterialTheme.typography.bodySmall, color = c.textSecondary)
                }
            }
        }
    }
}

@Composable
private fun Info(place: Place) {
    val context = LocalContext.current
    val c = Favs.colors
    var showsHours by rememberSaveable { mutableStateOf(false) }
    FavsListGroup(Modifier.padding(horizontal = Spacing.md)) {
        OpeningHours.today(place.openingHours)?.let { today ->
            FavsListRow(Icons.Outlined.Schedule, stringResource(R.string.hours), today.ifEmpty { stringResource(R.string.closed) }, iconTint = c.textPrimary, onClick = { showsHours = !showsHours })
            if (showsHours) {
                Column(Modifier.padding(start = 52.dp, end = Spacing.md, bottom = Spacing.sm), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    place.openingHours.orEmpty().forEach { Text(it, style = MaterialTheme.typography.bodySmall, color = c.textSecondary) }
                }
            }
            FavsListDivider()
        }
        place.address?.takeIf { it.isNotBlank() }?.let {
            FavsListRow(Icons.Outlined.Place, it, null, onClick = { context.openRoute(place) })
            FavsListDivider()
        }
        place.website?.let { site ->
            FavsListRow(Icons.Outlined.Language, stringResource(R.string.website), android.net.Uri.parse(site).host?.removePrefix("www."), iconTint = c.textPrimary, onClick = { context.openUrl(site) })
        }
    }
}

/** "New on Instagram" (design 04a, variant A). */
@Composable
private fun InstagramBlock(account: InstagramFeed.Account) {
    val context = LocalContext.current
    val c = Favs.colors
    Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
            Image(painterResource(R.drawable.instagram_glyph), null, Modifier.size(22.dp))
            Text(stringResource(R.string.new_on_instagram), style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold), modifier = Modifier.weight(1f))
            if (account.isFresh) {
                Row(
                    Modifier.clip(CircleShape).background(c.surface).border(1.dp, c.border, CircleShape)
                        .clickable { context.openUrl(account.profileUrl) }.padding(start = 4.dp, end = 12.dp, top = 4.dp, bottom = 4.dp),
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Box(
                        Modifier.size(24.dp).clip(CircleShape)
                            .background(Brush.sweepGradient(listOf(Color(0xFFFFD600), Color(0xFFFF7A00), Color(0xFFFF0069), Color(0xFFD300C5), Color(0xFFFFD600))))
                            .padding(3.dp).clip(CircleShape).background(c.inverse),
                    )
                    Text(stringResource(R.string.stories), style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold))
                }
            }
        }
        account.important?.let { post ->
            val kind = when (post.importantKind) {
                "hours" -> R.string.important_hours
                "closed" -> R.string.important_closed
                "event" -> R.string.important_event
                "new" -> R.string.important_new
                else -> R.string.important
            }
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(Radius.md)).background(c.sun)
                    .clickable { post.permalink?.let(context::openUrl) }.padding(horizontal = 14.dp, vertical = Spacing.sm),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Icon(Icons.Outlined.EventNote, null, tint = Color(0xFF1C1712))
                Column(Modifier.weight(1f)) {
                    Text(stringResource(kind).uppercase(), style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold), color = Color(0xFF1C1712))
                    Text(post.shortCaption.orEmpty(), style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold), color = Color(0xFF1C1712), maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Color(0xFF1C1712))
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
            account.posts.take(3).forEach { post ->
                Box(Modifier.weight(1f).aspectRatio(1f).clip(RoundedCornerShape(Radius.md)).background(c.surfaceSecondary).clickable { post.permalink?.let(context::openUrl) }) {
                    AsyncImage(post.imageURL, post.shortCaption, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                    if (post.isVideo || post.isCarousel) {
                        Icon(if (post.isVideo) Icons.Filled.PlayArrow else Icons.Outlined.Collections, null, tint = Color.White,
                            modifier = Modifier.align(Alignment.TopEnd).padding(6.dp).size(16.dp))
                    }
                }
            }
        }
        account.posts.firstOrNull()?.let { latest ->
            latest.shortCaption?.let { Text(it, style = MaterialTheme.typography.bodyMedium, maxLines = 2, overflow = TextOverflow.Ellipsis) }
            Text("@${account.username}", style = MaterialTheme.typography.bodySmall, color = c.textTertiary)
        }
    }
}
