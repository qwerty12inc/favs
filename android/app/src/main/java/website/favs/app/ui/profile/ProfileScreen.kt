package website.favs.app.ui.profile

import android.app.Activity
import android.content.Intent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.outlined.AddCircleOutline
import androidx.compose.material.icons.outlined.MailOutline
import androidx.compose.material.icons.outlined.Place
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import kotlinx.coroutines.launch
import website.favs.app.BuildConfig
import website.favs.app.FavsApplication
import website.favs.app.R
import website.favs.app.ui.components.FavsListDivider
import website.favs.app.ui.components.FavsListGroup
import website.favs.app.ui.components.FavsListRow
import website.favs.app.ui.openUrl
import website.favs.app.ui.theme.DisplayStyle
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Spacing

/** Profile per Figma "07 Профиль": sign-in card on lime (or the account), settings, about line. */
@Composable
fun ProfileScreen(modifier: Modifier = Modifier) {
    val app = FavsApplication.instance
    val user by app.auth.user.collectAsStateWithLifecycle()
    val working by app.auth.working.collectAsStateWithLifecycle()
    val error by app.auth.error.collectAsStateWithLifecycle()
    val c = Favs.colors

    Box(modifier.fillMaxSize().background(c.canvas)) {
        Column(
            Modifier.fillMaxSize().statusBarsPadding().verticalScroll(rememberScrollState())
                .padding(horizontal = Spacing.md).padding(top = Spacing.xs, bottom = Spacing.xxl),
            verticalArrangement = Arrangement.spacedBy(Spacing.xl),
        ) {
            Text(stringResource(R.string.tab_profile), style = MaterialTheme.typography.headlineLarge.copy(fontWeight = FontWeight.Bold), color = c.textPrimary)
            if (app.auth.isAvailable) {
                val u = user
                if (u == null) LoginCard() else AccountCard(u)
            }
            Settings()
            About()
        }
        if (working) CircularProgressIndicator(Modifier.align(Alignment.Center))
    }
    error?.let { message ->
        AlertDialog(
            onDismissRequest = app.auth::clearError,
            confirmButton = { TextButton(onClick = app.auth::clearError) { Text("OK") } },
            title = { Text(stringResource(R.string.something_wrong)) },
            text = { Text(message) },
        )
    }
}

@Composable
private fun LoginCard() {
    val app = FavsApplication.instance
    val activity = LocalContext.current as Activity
    val scope = rememberCoroutineScope()
    val ink = Color(0xFF1C1712)
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Favs.colors.lime).padding(Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Box(Modifier.fillMaxWidth()) {
            Image(
                painterResource(R.drawable.map_walker), null,
                Modifier.align(Alignment.TopEnd).height(200.dp).offset(x = 12.dp, y = (-8).dp),
            )
            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Text(stringResource(R.string.save_everywhere).uppercase(), style = DisplayStyle.copy(fontSize = 32.sp, lineHeight = 32.sp), color = ink, modifier = Modifier.widthIn(max = 210.dp))
                Text(stringResource(R.string.sign_in_why), style = MaterialTheme.typography.bodyMedium, color = ink, modifier = Modifier.widthIn(max = 200.dp))
            }
        }
        Button(
            onClick = { scope.launch { app.auth.signInWithGoogle(activity) } },
            modifier = Modifier.fillMaxWidth().height(54.dp),
            colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = Color.Black),
        ) {
            GoogleLogo(Modifier.size(18.dp)); Spacer(Modifier.size(8.dp))
            Text(stringResource(R.string.sign_in_google), style = MaterialTheme.typography.titleMedium)
        }
        Button(
            onClick = { scope.launch { app.auth.signInWithApple(activity) } },
            modifier = Modifier.fillMaxWidth().height(54.dp),
            colors = ButtonDefaults.buttonColors(containerColor = Color.Black, contentColor = Color.White),
        ) {
            Text(stringResource(R.string.sign_in_apple), style = MaterialTheme.typography.titleMedium)
        }
    }
}

@Composable
private fun AccountCard(user: website.favs.app.data.AuthStore.User) {
    val app = FavsApplication.instance
    val activity = LocalContext.current as Activity
    val scope = rememberCoroutineScope()
    val saved by app.favorites.ids.collectAsStateWithLifecycle()
    val c = Favs.colors
    var confirmDelete by remember { mutableStateOf(false) }
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(c.surface).padding(Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Spacing.sm),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.sm)) {
            Box(Modifier.size(52.dp).clip(CircleShape).background(Brush.linearGradient(listOf(c.lime, c.cobalt))), contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.Person, null, tint = Color.White)
            }
            Column {
                Text(user.name ?: user.email ?: stringResource(R.string.signed_in), style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold))
                user.provider?.let { Text(stringResource(R.string.signed_in_with, it), style = MaterialTheme.typography.bodySmall, color = c.textSecondary) }
                Text(stringResource(R.string.saved_synced, saved.size), style = MaterialTheme.typography.bodySmall, color = c.textSecondary)
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            FilledTonalButton(onClick = { scope.launch { app.auth.signOut() } }, colors = ButtonDefaults.filledTonalButtonColors(containerColor = c.accentSoft, contentColor = c.accent)) {
                Text(stringResource(R.string.sign_out))
            }
            Spacer(Modifier.weight(1f))
            TextButton(onClick = { confirmDelete = true }) { Text(stringResource(R.string.delete_account), color = Color(0xFFD93025)) }
        }
    }
    if (confirmDelete) {
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            title = { Text(stringResource(R.string.delete_account_q)) },
            text = { Text(stringResource(R.string.delete_account_text)) },
            confirmButton = {
                TextButton(onClick = {
                    confirmDelete = false
                    scope.launch { app.auth.deleteAccount(activity) { uid -> app.favorites.deleteRemote(uid) } }
                }) { Text(stringResource(R.string.delete_account), color = Color(0xFFD93025)) }
            },
            dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text(stringResource(R.string.cancel)) } },
        )
    }
}

@Composable
private fun Settings() {
    val app = FavsApplication.instance
    val context = LocalContext.current
    val catalog by app.catalog.catalog.collectAsStateWithLifecycle()
    val cityId by app.state.cityId.collectAsStateWithLifecycle()
    var cityMenu by remember { mutableStateOf(false) }
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
        Text(stringResource(R.string.settings).uppercase(), style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold), color = Favs.colors.textTertiary)
        FavsListGroup {
            Box {
                FavsListRow(Icons.Outlined.Place, stringResource(R.string.my_city), catalog.cities.firstOrNull { it.id == cityId }?.name, onClick = { cityMenu = true })
                DropdownMenu(cityMenu, onDismissRequest = { cityMenu = false }) {
                    catalog.cities.sortedBy { it.name }.forEach { city ->
                        DropdownMenuItem(text = { Text(city.name) }, onClick = { cityMenu = false; app.state.selectCity(city.id, jump = true) })
                    }
                }
            }
            FavsListDivider()
            FavsListRow(Icons.Outlined.Share, stringResource(R.string.invite_friend), onClick = {
                val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, context.getString(R.string.invite_text) + " https://favs.website")
                context.startActivity(Intent.createChooser(send, null))
            })
            FavsListDivider()
            FavsListRow(Icons.Outlined.AddCircleOutline, stringResource(R.string.suggest_place), onClick = { context.openUrl("mailto:info@favs.club?subject=New%20place%20for%20Favs") })
            FavsListDivider()
            FavsListRow(Icons.Outlined.MailOutline, stringResource(R.string.send_feedback), onClick = { context.openUrl("mailto:info@favs.club?subject=Favs%20feedback") })
        }
    }
}

@Composable
private fun About() {
    val context = LocalContext.current
    val c = Favs.colors
    val style = MaterialTheme.typography.bodySmall
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Favs ${BuildConfig.VERSION_NAME} ·", style = style, color = c.textTertiary)
        Text("favs.website", style = style, color = c.textTertiary, modifier = Modifier.clickable { context.openUrl("https://favs.website") })
        Text("·", style = style, color = c.textTertiary)
        Text(stringResource(R.string.privacy_policy), style = style, color = c.textTertiary, modifier = Modifier.clickable { context.openUrl("https://favs.website/privacy") })
    }
}

/** The multicolour Google "G", drawn so the button needs no image asset. */
@Composable
private fun GoogleLogo(modifier: Modifier) {
    Canvas(modifier) {
        val w = size.minDimension
        val line = w * 0.2f
        val blue = Color(0xFF4285F4)
        val inset = line / 2
        val arcSize = Size(w - line, w - line)
        fun arc(from: Float, to: Float, color: Color) =
            drawArc(color, from * 360f, (to - from) * 360f, false, Offset(inset, inset), arcSize, style = Stroke(line))
        arc(0f, 0.13f, blue)
        arc(0.13f, 0.38f, Color(0xFF34A853))
        arc(0.38f, 0.56f, Color(0xFFFBBC05))
        arc(0.56f, 0.875f, Color(0xFFEA4335))
        drawRect(blue, Offset(w * 0.5f, w * 0.5f - line / 2), Size(w * 0.5f, line))
    }
}
