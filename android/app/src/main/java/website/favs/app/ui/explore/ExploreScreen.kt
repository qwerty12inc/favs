package website.favs.app.ui.explore

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material3.AssistChip
import androidx.compose.material3.BottomSheetScaffold
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.rememberBottomSheetScaffoldState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.google.android.gms.maps.CameraUpdateFactory
import com.google.android.gms.maps.model.CameraPosition
import com.google.android.gms.maps.model.LatLng
import com.google.android.gms.maps.model.LatLngBounds
import com.google.maps.android.clustering.ClusterItem
import com.google.maps.android.compose.GoogleMap
import com.google.maps.android.compose.MapUiSettings
import com.google.maps.android.compose.clustering.Clustering
import com.google.maps.android.compose.rememberCameraPositionState
import kotlinx.coroutines.launch
import androidx.compose.runtime.rememberCoroutineScope
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.model.Place
import website.favs.app.model.PlaceCategories
import website.favs.app.ui.PlaceRow
import website.favs.app.ui.categoryTitle
import website.favs.app.ui.theme.Spacing

/** A place as a map pin, grouped into clusters where pins overlap. */
private class PlacePin(val place: Place) : ClusterItem {
    override fun getPosition() = LatLng(place.coordinates.latitude, place.coordinates.longitude)
    override fun getTitle() = place.name
    override fun getSnippet() = place.kindTitle
    override fun getZIndex(): Float? = null
}

/**
 * Design 05: the map runs full screen, city and category chips float above it, and a bottom sheet
 * lists the places in view. Places come from the visible map area, not from a chosen city.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ExploreScreen(contentPadding: PaddingValues, onOpenPlace: (String) -> Unit) {
    val repo = FavsApplication.instance.catalog
    val catalog by repo.catalog.collectAsStateWithLifecycle()
    var cityId by rememberSaveable { mutableStateOf("paris") }
    var category by rememberSaveable { mutableStateOf<String?>(null) }
    var bounds by remember { mutableStateOf<LatLngBounds?>(null) }
    var cityMenu by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    val city = catalog.cities.firstOrNull { it.id == cityId } ?: catalog.cities.firstOrNull()
    val camera = rememberCameraPositionState {
        position = CameraPosition.fromLatLngZoom(LatLng(48.8566, 2.3522), 12.5f)
    }

    // Once the catalog arrives, put the map on the chosen city.
    LaunchedEffect(city?.id) {
        city?.let { camera.move(CameraUpdateFactory.newLatLngZoom(LatLng(it.center.latitude, it.center.longitude), 12.5f)) }
    }
    LaunchedEffect(camera) {
        snapshotFlow { camera.isMoving }.collect { moving ->
            if (!moving) bounds = camera.projection?.visibleRegion?.latLngBounds
        }
    }

    val zoomedOut = camera.position.zoom < 9f
    val inView = remember(catalog, bounds, zoomedOut) {
        val b = bounds
        when {
            zoomedOut -> emptyList()
            b == null -> catalog.places.filter { it.city == city?.id }
            else -> catalog.places.filter { b.contains(LatLng(it.coordinates.latitude, it.coordinates.longitude)) }
        }
    }
    val categories = inView.map { it.category }.distinct()
        .sortedBy { PlaceCategories.order.indexOf(it).let { i -> if (i < 0) 99 else i } }
    val shown = inView.filter { category == null || it.category == category }
    val pins = remember(shown) { shown.map(::PlacePin) }

    val sheet = rememberBottomSheetScaffoldState()
    BottomSheetScaffold(
        scaffoldState = sheet,
        sheetPeekHeight = 140.dp + contentPadding.calculateBottomPadding(),
        sheetContent = {
            Text(
                if (zoomedOut) stringResource(R.string.explore_zoom_in)
                else pluralStringResource(R.plurals.places_count, shown.size, shown.size),
                style = MaterialTheme.typography.titleMedium,
                modifier = Modifier.padding(horizontal = Spacing.md, vertical = Spacing.xs),
            )
            LazyColumn(contentPadding = PaddingValues(bottom = contentPadding.calculateBottomPadding())) {
                items(shown, key = { it.id }) { place ->
                    PlaceRow(place, onClick = { onOpenPlace(place.id) }, modifier = Modifier.fillMaxWidth())
                }
            }
        },
    ) { inner ->
        Box(Modifier.fillMaxSize().padding(bottom = inner.calculateBottomPadding())) {
            GoogleMap(
                modifier = Modifier.fillMaxSize(),
                cameraPositionState = camera,
                uiSettings = MapUiSettings(zoomControlsEnabled = false, mapToolbarEnabled = false),
                contentPadding = PaddingValues(top = 120.dp),
            ) {
                Clustering(
                    items = pins,
                    onClusterClick = { cluster ->
                        scope.launch {
                            camera.animate(CameraUpdateFactory.newLatLngZoom(cluster.position, camera.position.zoom + 2f))
                        }
                        true
                    },
                    onClusterItemClick = { pin -> onOpenPlace(pin.place.id); true },
                )
            }

            Column(
                Modifier.statusBarsPadding().padding(top = Spacing.xs),
                verticalArrangement = Arrangement.spacedBy(Spacing.xs),
            ) {
                Row(Modifier.padding(horizontal = Spacing.md)) {
                    Box {
                        AssistChip(
                            onClick = { cityMenu = true },
                            label = { Text(city?.name ?: stringResource(R.string.app_name)) },
                            trailingIcon = { Icon(Icons.Filled.ArrowDropDown, contentDescription = null) },
                        )
                        DropdownMenu(expanded = cityMenu, onDismissRequest = { cityMenu = false }) {
                            catalog.cities.sortedBy { it.name }.forEach { c ->
                                DropdownMenuItem(
                                    text = { Text(c.name) },
                                    onClick = {
                                        cityMenu = false
                                        cityId = c.id
                                        scope.launch {
                                            camera.animate(CameraUpdateFactory.newLatLngZoom(LatLng(c.center.latitude, c.center.longitude), 12.5f))
                                        }
                                    },
                                )
                            }
                        }
                    }
                }
                if (categories.size > 1) {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = Spacing.md),
                        horizontalArrangement = Arrangement.spacedBy(Spacing.xs),
                    ) {
                        items(categories) { c ->
                            FilterChip(
                                selected = category == c,
                                onClick = { category = if (category == c) null else c },
                                label = { Text(categoryTitle(c)) },
                            )
                        }
                    }
                }
            }
        }
    }
}
