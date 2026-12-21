package website.favs.app.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// Favs design system v0.1 (Figma hLluM6ROgHHAPc65aUOOMm), mapped onto Material 3 roles so system
// components (navigation bar, sheets, chips) look native on Android and still carry the Favs palette.

@Immutable
data class FavsColors(
    val canvas: Color,
    val surface: Color,
    val surfaceSecondary: Color,
    val inverse: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val textTertiary: Color,
    val textInverse: Color,
    val accent: Color,
    val accentSoft: Color,
    val border: Color,
    val lime: Color = Color(0xFF9FDB6A),
    val sun: Color = Color(0xFFFFC83D),
    val cobalt: Color = Color(0xFF3D3DF0),
    val cream: Color,
    val dark: Boolean,
)

private val Light = FavsColors(
    canvas = Color(0xFFFFFAF0), surface = Color(0xFFFFFFFF), surfaceSecondary = Color(0xFFECE5DA),
    inverse = Color(0xFF1C1712), textPrimary = Color(0xFF1C1712), textSecondary = Color(0xFF4A423A),
    textTertiary = Color(0xFF7A7067), textInverse = Color(0xFFFFFAF0), accent = Color(0xFFFF5A1F),
    accentSoft = Color(0xFFFFE4D6), border = Color(0xFFECE5DA), cream = Color(0xFFFFF4DA), dark = false,
)

private val Dark = FavsColors(
    canvas = Color(0xFF0F0D0B), surface = Color(0xFF1C1916), surfaceSecondary = Color(0xFF2A2622),
    inverse = Color(0xFFFFFAF0), textPrimary = Color(0xFFFFFAF0), textSecondary = Color(0xFFB8AEA3),
    textTertiary = Color(0xFF7A7067), textInverse = Color(0xFF1C1712), accent = Color(0xFFFF7A47),
    accentSoft = Color(0xFF3D1A0C), border = Color(0xFF3A352F), cream = Color(0xFF2A2622), dark = true,
)

val LocalFavsColors = staticCompositionLocalOf { Light }

object Spacing {
    val xxs = 4.dp; val xs = 8.dp; val sm = 12.dp; val md = 16.dp
    val lg = 20.dp; val xl = 24.dp; val xxl = 32.dp; val xxxl = 40.dp
}

object Radius {
    val sm = 10.dp; val md = 16.dp; val lg = 24.dp; val xl = 32.dp
}

/** Category colour for pins, dots and chips. */
fun categoryColor(category: String, dark: Boolean): Color = when (category.lowercase()) {
    "food" -> if (dark) Color(0xFFFF7A47) else Color(0xFFFF5A1F)
    "drinks" -> if (dark) Color(0xFFFFC83D) else Color(0xFF9A5B2B)
    "stay" -> if (dark) Color(0xFF9B87FF) else Color(0xFF3D3DF0)
    "culture" -> Color(0xFF9B87FF)
    "shop" -> if (dark) Color(0xFF9FDB6A) else Color(0xFF3F8A2E)
    else -> if (dark) Color(0xFFFF7A47) else Color(0xFFFF5A1F)
}

/** Wise-like display headline: heaviest weight, caps on covers and event titles. */
val DisplayStyle = TextStyle(fontWeight = FontWeight.Black, fontSize = 40.sp, lineHeight = 40.sp, letterSpacing = (-0.5).sp)

private val base = Typography()
private val FavsTypography = base.copy(
    displayLarge = base.displayLarge.copy(fontWeight = FontWeight.Black),
    displayMedium = base.displayMedium.copy(fontWeight = FontWeight.Black),
    displaySmall = base.displaySmall.copy(fontWeight = FontWeight.Black),
    headlineLarge = base.headlineLarge.copy(fontWeight = FontWeight.Black),
    headlineMedium = base.headlineMedium.copy(fontWeight = FontWeight.ExtraBold),
    headlineSmall = base.headlineSmall.copy(fontWeight = FontWeight.Bold),
    titleLarge = base.titleLarge.copy(fontWeight = FontWeight.Bold),
)

@Composable
fun FavsTheme(dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    val c = if (dark) Dark else Light
    val scheme = if (dark) {
        darkColorScheme(
            primary = c.accent, onPrimary = Color.White, primaryContainer = c.accentSoft, onPrimaryContainer = c.textPrimary,
            secondaryContainer = c.surfaceSecondary, onSecondaryContainer = c.textPrimary,
            background = c.canvas, onBackground = c.textPrimary, surface = c.canvas, onSurface = c.textPrimary,
            surfaceVariant = c.surfaceSecondary, onSurfaceVariant = c.textSecondary, outline = c.border,
            outlineVariant = c.border, surfaceContainer = c.surface, surfaceContainerLow = c.surface,
            surfaceContainerHigh = c.surface, inverseSurface = c.inverse, inverseOnSurface = c.textInverse,
        )
    } else {
        lightColorScheme(
            primary = c.accent, onPrimary = Color.White, primaryContainer = c.accentSoft, onPrimaryContainer = c.textPrimary,
            secondaryContainer = c.surfaceSecondary, onSecondaryContainer = c.textPrimary,
            background = c.canvas, onBackground = c.textPrimary, surface = c.canvas, onSurface = c.textPrimary,
            surfaceVariant = c.surfaceSecondary, onSurfaceVariant = c.textSecondary, outline = c.border,
            outlineVariant = c.border, surfaceContainer = c.surface, surfaceContainerLow = c.surface,
            surfaceContainerHigh = c.surface, inverseSurface = c.inverse, inverseOnSurface = c.textInverse,
        )
    }
    androidx.compose.runtime.CompositionLocalProvider(LocalFavsColors provides c) {
        MaterialTheme(colorScheme = scheme, typography = FavsTypography, content = content)
    }
}

object Favs {
    val colors: FavsColors @Composable get() = LocalFavsColors.current
}
