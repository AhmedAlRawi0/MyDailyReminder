package com.buildnest.mydailyhadith.ui

import android.content.ClipData
import android.content.ClipboardManager
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculateCentroid
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChanged
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.intl.LocaleList
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.QuranEdition
import com.buildnest.mydailyhadith.data.QuranVectorPage
import com.buildnest.mydailyhadith.data.QuranVectorStore
import java.io.IOException
import java.text.NumberFormat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private val amiri = FontFamily(Font(R.font.amiri_regular))
private val arabicLine = TextStyle(
    fontFamily = amiri,
    textDirection = TextDirection.Rtl,
    localeList = LocaleList("ar"),
    platformStyle = PlatformTextStyle(includeFontPadding = false),
)

@Composable
internal fun QuranTextPage(
    edition: QuranEdition, vectors: QuranVectorStore, page: Int, active: Boolean, screenReader: Boolean,
    fullScreen: Boolean, showsLeafEdge: Boolean, modifier: Modifier, onTap: () -> Unit,
    onZoomChanged: (Boolean) -> Unit,
) {
    val label = stringResource(R.string.quran_page_number, page + 1)
    val transcript = if (screenReader) remember(edition, page, label) {
        buildAnnotatedString {
            append(label)
            withStyle(SpanStyle(localeList = LocaleList("ar"))) {
                for (index in edition.ayahsOn(page)) {
                    val ayah = edition.ayahs[index]
                    if (ayah.number == 1) append("\n" + edition.chapters[ayah.chapter - 1].arabic)
                    ayah.bismillah?.let { append("\n" + it) }
                    append("\n" + ayah.text)
                }
            }
        }
    } else null
    val artwork by produceState<Result<QuranVectorPage>?>(null, vectors, page) {
        value = withContext(Dispatchers.Default) {
            try {
                Result.success(vectors.page(page))
            } catch (error: IOException) {
                Result.failure(error)
            }
        }
    }
    BoxWithConstraints(modifier) {
        val fit = minOf(
            (maxWidth - Spacing.space2 * 2).coerceAtLeast(1.dp).value / QuranVectorPage.WIDTH,
            (maxHeight - Size.targetMin * 2).coerceAtLeast(1.dp).value / QuranVectorPage.HEIGHT,
        )
        ZoomableTextPage(edition, page, label, transcript, active, fullScreen, showsLeafEdge,
            (QuranVectorPage.WIDTH * fit).dp, (QuranVectorPage.HEIGHT * fit).dp,
            artwork, onTap, onZoomChanged)
    }
}

@Composable
private fun ZoomableTextPage(
    edition: QuranEdition, page: Int, label: String, transcript: AnnotatedString?, active: Boolean,
    fullScreen: Boolean, showsLeafEdge: Boolean, width: Dp, height: Dp,
    artwork: Result<QuranVectorPage>?, onTap: () -> Unit, onZoomChanged: (Boolean) -> Unit,
) {
    var selected by remember(page, active) { mutableStateOf<Int?>(null) }
    val context = LocalContext.current
    val tap by rememberUpdatedState(onTap)
    var zoom by remember(page, active) { mutableFloatStateOf(1f) }
    var pan by remember(page, active) { mutableStateOf(Offset.Zero) }
    val onZoom by rememberUpdatedState(onZoomChanged)
    val locale = LocalConfiguration.current.locales[0]
    val zoomFormat = remember(locale) { NumberFormat.getPercentInstance(locale) }
    val edgeTrack = colors.hairline
    val edgeAccent = colors.lapis.copy(alpha = .7f)
    DisposableEffect(page, active) { onDispose { onZoom(false) } }
    val density = LocalDensity.current
    val fittedPixels = with(density) { Offset(width.toPx(), height.toPx()) }
    val leaf = artwork?.getOrNull()
    val isZoomed = zoom > 1f
    fun origin(center: Offset) = center - fittedPixels * (zoom / 2f) + pan
    Box(
        Modifier.fillMaxSize().clipToBounds().drawWithContent {
            drawContent()
            if (showsLeafEdge) {
                val stroke = Spacing.space1.toPx() / 2
                val x = if (page % 2 == 0) size.width - stroke / 2 else stroke / 2
                val y = size.height / 2
                val track = (Size.targetMin.toPx() - stroke) / 2
                val accent = (Spacing.space3.toPx() - stroke) / 2
                drawLine(edgeTrack, Offset(x, y - track), Offset(x, y + track), stroke, StrokeCap.Round)
                drawLine(edgeAccent, Offset(x, y - accent), Offset(x, y + accent), stroke, StrokeCap.Round)
            }
        }.pointerInput(page, active, fittedPixels) {
            if (!active) return@pointerInput
            awaitEachGesture {
                awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                var transforming = false
                var travel = Offset.Zero
                do {
                    // Claim a pinch before the pager handles horizontal movement.
                    val event = awaitPointerEvent(PointerEventPass.Initial)
                    val drag = event.calculatePan()
                    val fingers = event.changes.count { it.pressed }
                    travel += drag
                    transforming = transforming || fingers > 1 ||
                        (zoom > 1f && travel.getDistance() > viewConfiguration.touchSlop)
                    if (transforming && fingers > 0) {
                        val next = (zoom * event.calculateZoom()).coerceIn(1f, 4f)
                        val ratio = next / zoom
                        val center = Offset(size.width / 2f, size.height / 2f)
                        val centroid = event.calculateCentroid(useCurrent = false)
                        val anchor = if (centroid == Offset.Unspecified) center else centroid
                        val position = pan * ratio + (anchor - center) * (1 - ratio) + drag
                        val x = ((fittedPixels.x * next - size.width) / 2f).coerceAtLeast(0f)
                        val y = ((fittedPixels.y * next - size.height) / 2f).coerceAtLeast(0f)
                        pan = Offset(position.x.coerceIn(-x, x), position.y.coerceIn(-y, y))
                        zoom = next
                        event.changes.forEach { if (it.positionChanged()) it.consume() }
                    }
                } while (fingers > 0)
                if (transforming) {
                    if (zoom < 1.2f) {
                        zoom = 1f
                        pan = Offset.Zero
                    }
                    onZoom(zoom > 1f)
                }
            }
        }.pointerInput(page, active, leaf, isZoomed, fittedPixels) {
            if (!active) return@pointerInput
            detectTapGestures(
                onTap = { tap() },
                onDoubleTap = if (isZoomed) {
                    {
                        zoom = 1f
                        pan = Offset.Zero
                        onZoom(false)
                    }
                } else null,
                onLongPress = { position ->
                    val translated = position - origin(Offset(size.width / 2f, size.height / 2f))
                    val factor = fittedPixels.x * zoom / QuranVectorPage.WIDTH
                    selected = leaf?.ayahAt(translated / factor)?.takeIf { it in edition.ayahs.indices }
                },
            )
        },
        contentAlignment = Alignment.Center,
    ) {
        val semantics = if (transcript == null) Modifier.semantics {
            contentDescription = label
            stateDescription = zoomFormat.format(zoom.toDouble())
        } else Modifier.clearAndSetSemantics {
            text = transcript
            stateDescription = zoomFormat.format(zoom.toDouble())
        }

        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            BoxWithConstraints(Modifier.fillMaxSize().then(semantics), contentAlignment = Alignment.Center) {
                if (zoom == 1f) {
                    val band = if (fullScreen) 0.dp else
                        ((maxHeight - height) / 2 - Size.targetMin).coerceAtLeast(0.dp)
                    val start = edition.pages[page]
                    val chapter = edition.chapters[edition.ayahs[start].chapter - 1]
                    val juz = edition.juzs.indexOfLast { it <= start } + 1
                    Row(
                        Modifier.align(Alignment.TopCenter).padding(top = band).width(width).height(Size.targetMin),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Label(stringResource(R.string.quran_juz_number, juz), Type.caption, color = colors.inkMuted)
                        Text(chapter.arabic, style = arabicLine, fontSize = 19.sp,
                            color = colors.inkMuted, maxLines = 1)
                    }
                    Box(Modifier.align(Alignment.BottomCenter).padding(bottom = band).height(Size.targetMin),
                        contentAlignment = Alignment.Center) {
                        Text(QuranEdition.arabicNumber(page + 1), fontFamily = amiri, fontSize = 19.sp,
                            color = colors.inkMuted)
                    }
                }
                if (leaf != null) {
                    val ink = colors.ink
                    Canvas(Modifier.fillMaxSize()) {
                        val topLeft = origin(center)
                        val factor = fittedPixels.x * zoom / QuranVectorPage.WIDTH
                        withTransform({
                            translate(topLeft.x, topLeft.y)
                            scale(factor, factor, Offset.Zero)
                        }) {
                            for (path in leaf.paths) drawPath(path, ink)
                        }
                    }
                } else if (artwork?.isFailure == true) {
                    Label(stringResource(R.string.the_qur_an_could_not_be_loaded), modifier = Modifier.padding(Spacing.space4))
                }
            }
        }
    }
    selected?.let { index ->
        val ayah = edition.ayahs[index].text
        val title = stringResource(R.string.copy)
        AlertDialog(
            onDismissRequest = { selected = null },
            text = { Text(ayah, style = arabicLine, fontSize = 20.sp) },
            confirmButton = {
                TextButton(onClick = {
                    context.getSystemService(ClipboardManager::class.java)
                        .setPrimaryClip(ClipData.newPlainText(title, ayah))
                    selected = null
                }) { Text(title) }
            },
            dismissButton = { TextButton(onClick = { selected = null }) { Text(stringResource(R.string.cancel)) } },
        )
    }
}
