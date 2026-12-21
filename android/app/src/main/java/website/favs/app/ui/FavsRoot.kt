package website.favs.app.ui

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoStories
import androidx.compose.material.icons.outlined.BookmarkBorder
import androidx.compose.material.icons.outlined.Map
import androidx.compose.material.icons.outlined.PersonOutline
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.ui.explore.ExploreScreen
import website.favs.app.ui.guides.GuideScreen
import website.favs.app.ui.guides.GuidesScreen
import website.favs.app.ui.place.PlaceScreen
import website.favs.app.ui.profile.ProfileScreen
import website.favs.app.ui.saved.SavedScreen

private enum class Tab(val route: String, val title: Int, val icon: ImageVector) {
    Guides("guides", R.string.tab_guides, Icons.Outlined.AutoStories),
    Explore("explore", R.string.tab_explore, Icons.Outlined.Map),
    Saved("saved", R.string.tab_saved, Icons.Outlined.BookmarkBorder),
    Profile("profile", R.string.tab_profile, Icons.Outlined.PersonOutline),
}

@Composable
fun FavsRoot() {
    val app = FavsApplication.instance
    LaunchedEffect(Unit) {
        app.catalog.loadLocal()
        app.catalog.refresh()
    }

    val nav = rememberNavController()
    val entry by nav.currentBackStackEntryAsState()
    val route = entry?.destination?.route
    val onTab = Tab.entries.any { it.route == route }
    val openPlace: (String) -> Unit = { nav.navigate("place/$it") }
    val openGuide: (String) -> Unit = { id ->
        if (id.endsWith("?list")) nav.navigate("guidelist/${id.removeSuffix("?list")}") else nav.navigate("guide/$id")
    }
    val openTab: (Tab) -> Unit = { tab ->
        nav.navigate(tab.route) {
            popUpTo(nav.graph.findStartDestination().id) { saveState = true }
            launchSingleTop = true
            restoreState = true
        }
    }

    Scaffold(
        bottomBar = {
            if (onTab) {
                NavigationBar {
                    Tab.entries.forEach { tab ->
                        NavigationBarItem(
                            selected = route == tab.route,
                            onClick = { openTab(tab) },
                            icon = { Icon(tab.icon, contentDescription = null) },
                            label = { Text(stringResource(tab.title)) },
                        )
                    }
                }
            }
        },
    ) { padding ->
        NavHost(nav, startDestination = Tab.Guides.route) {
            composable(Tab.Explore.route) {
                ExploreScreen(contentPadding = padding, onOpenPlace = openPlace)
            }
            composable(Tab.Guides.route) {
                GuidesScreen(
                    modifier = Modifier.padding(bottom = padding.calculateBottomPadding()),
                    onOpenGuide = openGuide,
                    onOpenPlace = openPlace,
                    onOpenMap = { openTab(Tab.Explore) },
                    onOpenProfile = { openTab(Tab.Profile) },
                )
            }
            composable(Tab.Saved.route) {
                SavedScreen(
                    modifier = Modifier.padding(bottom = padding.calculateBottomPadding()),
                    onOpenPlace = openPlace,
                    onOpenGuide = openGuide,
                    onShowOnMap = { city -> city?.let { app.state.selectCity(it, jump = true) }; openTab(Tab.Explore) },
                )
            }
            composable(Tab.Profile.route) {
                ProfileScreen(modifier = Modifier.padding(padding))
            }
            composable("place/{id}", arguments = listOf(navArgument("id") { type = NavType.StringType })) {
                PlaceScreen(placeId = it.arguments?.getString("id").orEmpty(), onBack = { nav.popBackStack() }, onOpenGuide = openGuide)
            }
            composable("guide/{id}", arguments = listOf(navArgument("id") { type = NavType.StringType })) {
                GuideScreen(
                    guideId = it.arguments?.getString("id").orEmpty(),
                    onBack = { nav.popBackStack() },
                    onOpenPlace = openPlace,
                    onOpenGuide = openGuide,
                )
            }
            composable("guidelist/{id}", arguments = listOf(navArgument("id") { type = NavType.StringType })) {
                GuideScreen(
                    guideId = it.arguments?.getString("id").orEmpty(),
                    onBack = { nav.popBackStack() },
                    onOpenPlace = openPlace,
                    onOpenGuide = openGuide,
                    forceList = true,
                )
            }
        }
    }
}
