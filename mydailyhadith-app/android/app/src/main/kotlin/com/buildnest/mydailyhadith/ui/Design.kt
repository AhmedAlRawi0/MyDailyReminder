package com.buildnest.mydailyhadith.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.intl.LocaleList
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.DisplayText
import com.buildnest.mydailyhadith.core.Highlighter
import com.buildnest.mydailyhadith.core.SearchQuery
import com.buildnest.mydailyhadith.core.Settings

internal data class TypefaceToken(val font: Int, val size: Float, val line: Float, val tracking: Float) {
    private val family = FontFamily(Font(font))

    fun style(scale: Float = 1f, language: ContentLanguage? = null, rtl: Boolean = false): TextStyle {
        val arabic = language == ContentLanguage.ar || (language == null && rtl)
        return TextStyle(
            fontFamily = family,
            fontSize = (size * scale).sp,
            lineHeight = (line * scale).sp,
            letterSpacing = (if (arabic) 0f else tracking).em,
            localeList = language?.let { LocaleList(it.name) },
            textAlign = when (language) {
                ContentLanguage.ar -> TextAlign.Right
                ContentLanguage.en, ContentLanguage.fr -> TextAlign.Left
                null -> TextAlign.Start
            },
            textDirection = when (language) {
                ContentLanguage.ar -> TextDirection.Rtl
                ContentLanguage.en, ContentLanguage.fr -> TextDirection.Ltr
                null -> TextDirection.Content
            },
            platformStyle = PlatformTextStyle(includeFontPadding = true),
        )
    }
}

internal val LocalPalette = staticCompositionLocalOf { Palettes.day }
internal val colors: Palette @Composable get() = LocalPalette.current

@Composable
internal fun HadithTheme(appearance: Settings.Appearance, content: @Composable () -> Unit) {
    val night = appearance == Settings.Appearance.night ||
        (appearance == Settings.Appearance.system && isSystemInDarkTheme())
    val palette = if (night) Palettes.night else Palettes.day
    val base = if (night) darkColorScheme() else lightColorScheme()
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val typography = Typography(
        titleLarge = Type.title.style(rtl = rtl),
        titleMedium = Type.headline.style(rtl = rtl),
        bodyLarge = Type.body.style(rtl = rtl),
        bodyMedium = Type.body.style(rtl = rtl),
        bodySmall = Type.caption.style(rtl = rtl),
        labelLarge = Type.label.style(rtl = rtl),
        labelMedium = Type.label.style(rtl = rtl),
        labelSmall = Type.caption.style(rtl = rtl),
    )
    CompositionLocalProvider(LocalPalette provides palette) {
        MaterialTheme(
            colorScheme = base.copy(
                primary = palette.lapis, onPrimary = palette.onLapis, primaryContainer = palette.lapisTint,
                onPrimaryContainer = palette.lapis, secondaryContainer = palette.lapisTint,
                onSecondaryContainer = palette.lapis, background = palette.paper, surface = palette.surface,
                surfaceVariant = palette.surfaceSunk, onBackground = palette.ink, onSurface = palette.ink,
                onSurfaceVariant = palette.inkMuted, surfaceContainer = palette.surface,
                surfaceContainerHigh = palette.surface, outline = palette.edge, outlineVariant = palette.hairline,
                error = palette.danger,
            ),
            typography = typography,
            content = content,
        )
    }
}

@Composable
internal fun Label(
    text: String,
    type: TypefaceToken = Type.body,
    modifier: Modifier = Modifier,
    color: Color = colors.ink,
) = Text(text, modifier, color = color, style = type.style(rtl = LocalLayoutDirection.current == LayoutDirection.Rtl))

@Composable
internal fun Source(
    text: String,
    language: ContentLanguage,
    type: TypefaceToken,
    scale: Float = 1f,
    color: Color = colors.ink,
    query: SearchQuery? = null,
    modifier: Modifier = Modifier.fillMaxWidth(),
) {
    val highlight = colors.goldTint
    val styled = remember(text, query, highlight) {
        if (query == null) AnnotatedString(text) else buildAnnotatedString {
            append(text)
            for (range in Highlighter.ranges(text, query)) {
                addStyle(
                    SpanStyle(background = highlight),
                    text.offsetByCodePoints(0, range.first), text.offsetByCodePoints(0, range.last + 1),
                )
            }
        }
    }
    val tagged = remember(styled, language) {
        buildAnnotatedString {
            withStyle(SpanStyle(localeList = LocaleList(language.name))) { append(styled) }
        }
    }
    Text(tagged, modifier, color = color, style = type.style(scale, language))
}

@Composable
internal fun Heading(text: String, display: Boolean = false) =
    Label(text, if (display) Type.display else Type.title, Modifier.semantics { heading() })

@Composable
internal fun Dara(small: Boolean = false) {
    val gold = colors.gold
    Canvas(Modifier.size(if (small) Size.daraSm else Size.daraMd)) {
        val stroke = size.minDimension * 0.08f
        val radius = size.minDimension / 2f
        drawCircle(gold, radius - stroke / 2f, center = Offset(radius, radius), style = Stroke(stroke))
        drawCircle(gold, radius * 0.30f, center = Offset(radius, radius))
    }
}

@Composable
internal fun CardPanel(
    modifier: Modifier = Modifier,
    compact: Boolean = false,
    selected: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
    val shape = RoundedCornerShape(if (compact) Radius.radiusMd else Radius.radiusLg)
    Column(
        modifier.fillMaxWidth().background(colors.surface, shape)
            .border(1.dp, if (selected) colors.lapis else colors.hairline, shape)
            .padding(if (compact) Spacing.space4 else Spacing.space5),
        verticalArrangement = Arrangement.spacedBy(if (compact) Spacing.space2 else Spacing.space4),
        content = content,
    )
}

@Composable
internal fun SourceLine(grade: String, takhrij: String, language: ContentLanguage) {
    val shownGrade = DisplayText.unwrapped(grade)
    val shownTakhrij = DisplayText.unwrapped(takhrij)
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.space1)) {
        if (DisplayText.hasContent(shownGrade)) {
            if (DisplayText.isLongGrade(grade)) {
                Source(shownGrade, language, Type.caption, color = colors.inkMuted)
            } else {
                Source(
                    shownGrade, language, Type.label, color = colors.lapis,
                    modifier = Modifier.background(colors.lapisTint, RoundedCornerShape(Radius.radiusSm))
                        .padding(horizontal = Spacing.space2, vertical = Spacing.space1),
                )
            }
        }
        if (DisplayText.hasContent(shownTakhrij)) Source(shownTakhrij, language, Type.caption, color = colors.inkMuted)
    }
}

@Composable
internal fun Quiet(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, danger: Boolean = false) {
    TextButton(onClick, modifier.heightIn(min = Size.targetMin)) {
        Label(text, Type.label, color = if (danger) colors.danger else colors.lapis)
    }
}

@Composable
internal fun Link(onClick: () -> Unit) = Quiet(stringResource(R.string.open_on_hadeethenc), onClick)

@Composable
internal fun Divider() = HorizontalDivider(color = colors.hairline)
