package website.favs.app.ui.place

import androidx.compose.foundation.ExperimentalLayoutApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Bookmark
import androidx.compose.material.icons.outlined.BookmarkBorder
import androidx.compose.material.icons.outlined.Directions
import androidx.compose.material.icons.outlined.Language
import androidx.compose.material.icons.outlined.PhotoCamera
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SuggestionChip
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import coil3.compose.AsyncImage
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.ui.categoryTitle
import website.favs.app.ui.openRoute
import website.favs.app.ui.openUrl
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Spacing

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun PlaceScreen(placeId: String, onBack: () -> Unit) {
    val app = FavsApplication.instance
    val catalog by app.catalog.catalog.collectAsStateWithLifecycle()
    val saved by app.favorites.ids.collectAsStateWithLifecycle()
    val exhibitions by app.catalog.exhibitions.collectAsStateWithLifecycle()
    val place = catalog.places.firstOrNull { it.id == placeId }
    val context = LocalContext.current
    val colors = Favs.colors

    Scaffold(
        topBar = {
            TopAppBar(
                title = {},
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.back)) }
                },
                actions = {
                    if (place != null) {
                        IconButton(onClick = { app.favorites.toggle(place.id) }) {
                            if (place.id in saved) Icon(Icons.Filled.Bookmark, stringResource(R.string.unsave), tint = colors.accent)
                            else Icon(Icons.Outlined.BookmarkBorder, stringResource(R.string.save))
                        }
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.Transparent),
            )
        },
    ) { padding ->
        if (place == null) return@Scaffold
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(bottom = padding.calculateBottomPadding()),
        ) {
            val photos = place.photos.orEmpty()
            if (photos.isNotEmpty()) {
                val pager = rememberPagerState { photos.size }
                HorizontalPager(pager, Modifier.fillMaxWidth().aspectRatio(4f / 3f)) { i ->
                    AsyncImage(
                        model = photos[i],
                        contentDescription = null,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize().background(colors.surfaceSecondary),
                    )
                }
                place.photoCredit?.let {
                    Text(
                        it,
                        style = MaterialTheme.typography.labelSmall,
                        color = colors.textTertiary,
                        modifier = Modifier.padding(horizontal = Spacing.md, vertical = Spacing.xxs),
                    )
                }
            } else {
                Spacer(Modifier.height(padding.calculateTopPadding()))
            }

            Column(Modifier.padding(Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
                Text(place.name, style = MaterialTheme.typography.headlineLarge)
                Text(
                    listOfNotNull(place.kindTitle ?: categoryTitle(place.category), place.priceLevel?.let { "€".repeat(it) })
                        .joinToString(" · "),
                    style = MaterialTheme.typography.bodyLarge,
                    color = colors.textSecondary,
                )

                Row(horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                    Button(onClick = { context.openRoute(place) }) {
                        Icon(Icons.Outlined.Directions, null)
                        Spacer(Modifier.padding(start = Spacing.xxs))
                        Text(stringResource(R.string.route))
                    }
                    place.website?.let { url ->
                        FilledTonalButton(onClick = { context.openUrl(url) }) {
                            Icon(Icons.Outlined.Language, null)
                            Spacer(Modifier.padding(start = Spacing.xxs))
                            Text(stringResource(R.string.website))
                        }
                    }
                    place.instagramURL?.let { url ->
                        FilledTonalButton(onClick = { context.openUrl(url) }) {
                            Icon(Icons.Outlined.PhotoCamera, null)
                            Spacer(Modifier.padding(start = Spacing.xxs))
                            Text("Instagram")
                        }
                    }
                }

                val chips = place.badges.orEmpty().map { it.title } + place.labels
                if (chips.isNotEmpty()) {
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                        chips.forEach { SuggestionChip(onClick = {}, label = { Text(it) }) }
                    }
                }

                place.description?.let { Text(it, style = MaterialTheme.typography.bodyLarge) }

                exhibitions[place.id]?.takeIf { it.isNotEmpty() }?.let { shows ->
                    HorizontalDivider()
                    Text(stringResource(R.string.now_on), style = MaterialTheme.typography.titleLarge)
                    shows.forEach { show ->
                        Column(Modifier.fillMaxWidth()) {
                            Text(show.displayTitle, style = MaterialTheme.typography.titleMedium)
                            Text(
                                listOfNotNull(show.startDate, show.endDate).joinToString(" – "),
                                style = MaterialTheme.typography.bodyMedium,
                                color = colors.textSecondary,
                            )
                        }
                    }
                }

                place.address?.let {
                    HorizontalDivider()
                    Text(stringResource(R.string.address), style = MaterialTheme.typography.titleMedium)
                    Text(it, style = MaterialTheme.typography.bodyLarge, color = colors.textSecondary)
                }

                place.openingHours?.takeIf { it.isNotEmpty() }?.let { hours ->
                    HorizontalDivider()
                    Text(stringResource(R.string.hours), style = MaterialTheme.typography.titleMedium)
                    hours.forEach { Text(it, style = MaterialTheme.typography.bodyMedium, color = colors.textSecondary) }
                }
                Box(Modifier.height(Spacing.xxl))
            }
        }
    }
}
