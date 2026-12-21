package website.favs.app.ui.guides

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LargeTopAppBar
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import coil3.compose.AsyncImage
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.model.Guide
import website.favs.app.ui.PlaceRow
import website.favs.app.ui.appLanguage
import website.favs.app.ui.theme.DisplayStyle
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Radius
import website.favs.app.ui.theme.Spacing

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GuidesScreen(modifier: Modifier = Modifier, onOpenGuide: (String) -> Unit) {
    val catalog by FavsApplication.instance.catalog.catalog.collectAsStateWithLifecycle()
    val lang = appLanguage()
    val guides = catalog.guides.map { it.localizedFor(lang) }
    val scroll = TopAppBarDefaults.exitUntilCollapsedScrollBehavior()

    Scaffold(
        modifier = modifier.nestedScroll(scroll.nestedScrollConnection),
        topBar = { LargeTopAppBar(title = { Text(stringResource(R.string.tab_guides)) }, scrollBehavior = scroll) },
    ) { padding ->
        if (guides.isEmpty()) {
            Box(Modifier.fillMaxSize().padding(padding).padding(Spacing.xl), contentAlignment = Alignment.Center) {
                Text(stringResource(R.string.guides_empty), style = MaterialTheme.typography.bodyLarge, color = Favs.colors.textSecondary)
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(start = Spacing.md, end = Spacing.md, top = padding.calculateTopPadding(), bottom = Spacing.xl),
                verticalArrangement = Arrangement.spacedBy(Spacing.md),
            ) {
                items(guides, key = { it.id }) { GuideCard(it, onClick = { onOpenGuide(it.id) }) }
            }
        }
    }
}

@Composable
private fun GuideCard(guide: Guide, onClick: () -> Unit) {
    val colors = Favs.colors
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Radius.lg))
            .background(colors.lime)
            .clickable(onClick = onClick),
    ) {
        guide.coverURL?.let {
            AsyncImage(it, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxWidth().aspectRatio(16f / 9f))
        }
        Column(Modifier.padding(Spacing.lg), verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
            Text(guide.title.uppercase(), style = DisplayStyle.copy(fontSize = DisplayStyle.fontSize * 0.7f), color = androidx.compose.ui.graphics.Color(0xFF1C1712))
            guide.subtitle?.let { Text(it, style = MaterialTheme.typography.bodyLarge, color = androidx.compose.ui.graphics.Color(0xFF1C1712)) }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GuideScreen(guideId: String, onBack: () -> Unit, onOpenPlace: (String) -> Unit) {
    val catalog by FavsApplication.instance.catalog.catalog.collectAsStateWithLifecycle()
    val guide = catalog.guides.firstOrNull { it.id == guideId }?.localizedFor(appLanguage())
    val scroll = TopAppBarDefaults.exitUntilCollapsedScrollBehavior()
    Scaffold(
        modifier = Modifier.nestedScroll(scroll.nestedScrollConnection),
        topBar = {
            LargeTopAppBar(
                title = { Text(guide?.title.orEmpty()) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.back)) } },
                scrollBehavior = scroll,
            )
        },
    ) { padding ->
        if (guide == null) return@Scaffold
        val byId = catalog.places.associateBy { it.id }
        LazyColumn(contentPadding = padding) {
            guide.body?.let { body ->
                item { Text(body, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(Spacing.md)) }
            }
            val days = guide.days.orEmpty()
            if (days.isEmpty()) {
                items(guide.placeIDs.mapNotNull { byId[it] }, key = { it.id }) { PlaceRow(it, { onOpenPlace(it.id) }, Modifier.fillMaxWidth()) }
            } else {
                days.forEach { day ->
                    item { Text(day.title, style = MaterialTheme.typography.titleLarge, modifier = Modifier.padding(Spacing.md)) }
                    items(day.placeIDs.mapNotNull { byId[it] }, key = { day.title + it.id }) {
                        PlaceRow(it, { onOpenPlace(it.id) }, Modifier.fillMaxWidth())
                    }
                }
            }
            item { Box(Modifier.padding(bottom = 24.dp)) }
        }
    }
}
