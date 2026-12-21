package website.favs.app.ui.saved

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LargeTopAppBar
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.ui.PlaceRow
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Spacing

/** Saved places grouped by city. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SavedScreen(modifier: Modifier = Modifier, onOpenPlace: (String) -> Unit) {
    val app = FavsApplication.instance
    val catalog by app.catalog.catalog.collectAsStateWithLifecycle()
    val ids by app.favorites.ids.collectAsStateWithLifecycle()
    val cities = catalog.cities.associateBy { it.id }
    val byCity = catalog.places.filter { it.id in ids }.groupBy { it.city }.toSortedMap(compareBy { cities[it]?.name ?: it })
    val scroll = TopAppBarDefaults.exitUntilCollapsedScrollBehavior()

    Scaffold(
        modifier = modifier.nestedScroll(scroll.nestedScrollConnection),
        topBar = { LargeTopAppBar(title = { Text(stringResource(R.string.tab_saved)) }, scrollBehavior = scroll) },
    ) { padding ->
        if (byCity.isEmpty()) {
            Box(Modifier.fillMaxSize().padding(padding).padding(Spacing.xl), contentAlignment = Alignment.Center) {
                Text(
                    stringResource(R.string.saved_empty),
                    style = MaterialTheme.typography.bodyLarge,
                    color = Favs.colors.textSecondary,
                    textAlign = TextAlign.Center,
                )
            }
        } else {
            LazyColumn(contentPadding = padding) {
                byCity.forEach { (cityId, places) ->
                    item(key = "h-$cityId") {
                        Text(
                            cities[cityId]?.name ?: cityId,
                            style = MaterialTheme.typography.titleLarge,
                            modifier = Modifier.padding(horizontal = Spacing.md, vertical = Spacing.sm),
                        )
                    }
                    items(places, key = { it.id }) { PlaceRow(it, { onOpenPlace(it.id) }, Modifier.fillMaxWidth()) }
                }
            }
        }
    }
}
