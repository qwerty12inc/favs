package website.favs.app.ui.components

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import website.favs.app.R
import website.favs.app.ui.theme.DisplayStyle
import website.favs.app.ui.theme.Favs
import website.favs.app.ui.theme.Radius
import website.favs.app.ui.theme.Spacing

// Favs design system v0.1 components (Figma page Components), Compose versions of the SwiftUI ones.

/** Filter chip. Selected = dark ink capsule. */
@Composable
fun FavsChip(title: String, selected: Boolean = false, dot: Color? = null, onClick: () -> Unit) {
    val c = Favs.colors
    Row(
        Modifier
            .clip(CircleShape)
            .background(if (selected) c.inverse else c.surface)
            .then(if (selected) Modifier else Modifier.border(1.dp, c.border, CircleShape))
            .clickable(role = Role.Checkbox, onClick = onClick)
            .padding(horizontal = Spacing.sm, vertical = Spacing.xs),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (dot != null) {
            Box(Modifier.size(8.dp).clip(CircleShape).background(dot))
            Spacer(Modifier.width(6.dp))
        }
        Text(
            title,
            style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
            color = if (selected) c.textInverse else c.textPrimary,
        )
    }
}

enum class BadgeTone { Accent, Lime, Sun, Ink }

@Composable
fun FavsBadge(title: String, tone: BadgeTone = BadgeTone.Sun) {
    val c = Favs.colors
    val (bg, fg) = when (tone) {
        BadgeTone.Accent -> c.accentSoft to c.accent
        BadgeTone.Lime -> c.lime to Color(0xFF1C1712)
        BadgeTone.Sun -> c.sun to Color(0xFF1C1712)
        BadgeTone.Ink -> c.inverse to c.textInverse
    }
    Text(
        title.uppercase(),
        style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
        color = fg,
        modifier = Modifier.clip(CircleShape).background(bg).padding(horizontal = Spacing.xs, vertical = Spacing.xxs),
    )
}

@Composable
fun SectionHeader(title: String, action: String? = null, onAction: (() -> Unit)? = null, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(title, style = MaterialTheme.typography.titleLarge, color = Favs.colors.textPrimary, modifier = Modifier.weight(1f))
        if (action != null && onAction != null) {
            Text(
                action,
                style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
                color = Favs.colors.accent,
                modifier = Modifier.clip(CircleShape).clickable(onClick = onAction).padding(Spacing.xxs),
            )
        }
    }
}

/** Bright cover colours for guides and events. */
enum class CoverTone(val background: Color, val foreground: Color) {
    Lime(Color(0xFF9FDB6A), Color(0xFF1C1712)),
    Sun(Color(0xFFFFC83D), Color(0xFF1C1712)),
    Cobalt(Color(0xFF3D3DF0), Color.White),
    Tomato(Color(0xFFFF5A1F), Color.White),
    Ink(Color(0xFF1C1712), Color(0xFFFFFAF0));

    companion object {
        /** Stable tone for a guide id (same formula as iOS), so a guide keeps its colour on both apps. */
        fun forId(id: String): CoverTone {
            val sum = id.codePoints().toArray().sum()
            return entries[sum % entries.size]
        }
    }
}

/** Wise-like guide/event cover: huge caps headline on a bright colour, optional illustration. */
@Composable
fun GuideCover(
    title: String,
    kicker: String? = null,
    meta: String? = null,
    tone: CoverTone = CoverTone.Lime,
    height: Dp = 240.dp,
    illustration: Boolean = false,
    modifier: Modifier = Modifier,
) {
    Box(
        modifier
            .fillMaxWidth()
            .height(height)
            .clip(RoundedCornerShape(Radius.xl))
            .background(tone.background),
    ) {
        if (illustration) {
            Box(
                Modifier
                    .align(Alignment.BottomEnd)
                    .offset(x = 40.dp, y = 30.dp)
                    .size(200.dp)
                    .clip(CircleShape)
                    .background(Color.White.copy(alpha = 0.25f)),
            )
            Image(
                painterResource(R.drawable.map_walker),
                contentDescription = null,
                modifier = Modifier.align(Alignment.BottomEnd).fillMaxHeight().offset(x = (-8).dp, y = 14.dp),
            )
        }
        Column(
            Modifier
                .fillMaxHeight()
                .padding(Spacing.xl)
                .padding(end = if (illustration) 110.dp else 0.dp),
            verticalArrangement = Arrangement.spacedBy(Spacing.xs),
        ) {
            kicker?.let {
                Text(it.uppercase(), style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold), color = tone.foreground.copy(alpha = 0.75f))
            }
            Text(
                title.uppercase(),
                style = DisplayStyle.copy(fontSize = 36.sp, lineHeight = 34.sp),
                color = tone.foreground,
                maxLines = 3,
                overflow = TextOverflow.Ellipsis,
            )
            Spacer(Modifier.weight(1f))
            meta?.let { Text(it, style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold), color = tone.foreground) }
        }
    }
}

/** Small guide tile (140 × 84) for "In guides" and saved guides rows. */
@Composable
fun GuideTile(title: String, tone: CoverTone, onClick: () -> Unit, width: Dp = 140.dp, height: Dp = 84.dp) {
    Box(
        Modifier
            .size(width, height)
            .clip(RoundedCornerShape(Radius.md))
            .background(tone.background)
            .clickable(onClick = onClick)
            .padding(12.dp),
        contentAlignment = Alignment.BottomStart,
    ) {
        Text(title.uppercase(), fontSize = 15.sp, fontWeight = FontWeight.Black, lineHeight = 16.sp, color = tone.foreground, maxLines = 2, overflow = TextOverflow.Ellipsis)
    }
}

/** 44 dp round button over photos and maps (back, share, bookmark). */
@Composable
fun FavsIconButton(icon: ImageVector, label: String, onClick: () -> Unit, tint: Color = Favs.colors.textPrimary) {
    Surface(
        onClick = onClick,
        shape = CircleShape,
        color = Favs.colors.surface.copy(alpha = 0.85f),
        shadowElevation = 2.dp,
        modifier = Modifier.size(44.dp),
    ) {
        Box(contentAlignment = Alignment.Center) { Icon(icon, contentDescription = label, tint = tint) }
    }
}

/** Row of a grouped list: icon, title, value, chevron. */
@Composable
fun FavsListRow(icon: ImageVector, title: String, value: String? = null, chevron: Boolean = true, iconTint: Color = Favs.colors.accent, onClick: (() -> Unit)? = null) {
    val c = Favs.colors
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 52.dp)
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(horizontal = Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Spacing.sm),
    ) {
        Icon(icon, null, tint = iconTint, modifier = Modifier.size(22.dp))
        Text(title, style = MaterialTheme.typography.bodyLarge, color = c.textPrimary, modifier = Modifier.weight(1f).padding(vertical = Spacing.sm))
        value?.let { Text(it, style = MaterialTheme.typography.bodyLarge, color = c.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.widthIn(max = 200.dp)) }
        if (chevron) Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = c.textTertiary)
    }
}

/** White rounded group holding list rows. */
@Composable
fun FavsListGroup(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Column(modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Favs.colors.surface)) { content() }
}

@Composable
fun FavsListDivider() = HorizontalDivider(Modifier.padding(start = 52.dp), color = Favs.colors.border)

/** Capsule segmented control (Хочу / Был / Списки, Список / Карта / Маршрут). */
@Composable
fun <T> FavsSegmented(options: List<T>, selected: T, title: @Composable (T) -> String, onSelect: (T) -> Unit, modifier: Modifier = Modifier) {
    val c = Favs.colors
    Row(
        modifier
            .fillMaxWidth()
            .height(36.dp)
            .clip(CircleShape)
            .background(c.surfaceSecondary)
            .padding(3.dp),
    ) {
        options.forEach { option ->
            val on = option == selected
            Box(
                Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .then(if (on) Modifier.shadow(2.dp, CircleShape).clip(CircleShape).background(c.surface) else Modifier.clip(CircleShape))
                    .clickable(role = Role.Tab) { onSelect(option) },
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    title(option),
                    style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
                    color = if (on) c.textPrimary else c.textSecondary,
                )
            }
        }
    }
}

/** The local who made a guide: avatar, name, a line about them. */
@Composable
fun AuthorRow(name: String, bio: String?) {
    val c = Favs.colors
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Box(
            Modifier.size(36.dp).clip(CircleShape).background(Brush.linearGradient(listOf(c.sun, c.accent))),
            contentAlignment = Alignment.Center,
        ) { Text(name.take(1), color = Color.White, fontWeight = FontWeight.Bold) }
        Column {
            Text(name, style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold), color = c.textPrimary)
            bio?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = c.textSecondary) }
        }
    }
}
