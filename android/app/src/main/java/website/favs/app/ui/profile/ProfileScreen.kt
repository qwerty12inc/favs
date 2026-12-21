package website.favs.app.ui.profile

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LargeTopAppBar
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import website.favs.app.BuildConfig
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.ui.openUrl
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Spacing

/** About Favs for now; sign-in with Google and Apple comes next. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProfileScreen(modifier: Modifier = Modifier) {
    val catalog by FavsApplication.instance.catalog.catalog.collectAsStateWithLifecycle()
    val context = LocalContext.current
    Scaffold(
        modifier = modifier,
        topBar = { LargeTopAppBar(title = { Text(stringResource(R.string.tab_profile)) }) },
    ) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(Spacing.xs),
        ) {
            Text(
                stringResource(R.string.about_text),
                style = MaterialTheme.typography.bodyLarge,
                modifier = Modifier.padding(horizontal = Spacing.md),
            )
            ListItem(
                headlineContent = { Text("favs.website") },
                modifier = Modifier.clickable { context.openUrl("https://favs.website") },
                supportingContent = { Text(stringResource(R.string.about_site)) },
            )
            Text(
                stringResource(R.string.cities_count, catalog.cities.size, catalog.places.size),
                style = MaterialTheme.typography.bodyMedium,
                color = Favs.colors.textSecondary,
                modifier = Modifier.padding(horizontal = Spacing.md),
            )
            Text(
                stringResource(R.string.version, BuildConfig.VERSION_NAME, BuildConfig.VERSION_CODE),
                style = MaterialTheme.typography.bodySmall,
                color = Favs.colors.textTertiary,
                modifier = Modifier.padding(Spacing.md),
            )
        }
    }
}
