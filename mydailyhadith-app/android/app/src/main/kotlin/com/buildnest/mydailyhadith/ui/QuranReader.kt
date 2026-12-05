package com.buildnest.mydailyhadith.ui

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.rememberTransformableState
import androidx.compose.foundation.gestures.transformable
import androidx.compose.foundation.interaction.DragInteraction
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.IntSize
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.QuranEdition
import com.buildnest.mydailyhadith.core.QuranPaging
import com.buildnest.mydailyhadith.data.AppRepository
import com.buildnest.mydailyhadith.data.QuranAssets
import com.buildnest.mydailyhadith.data.QuranProgress
import java.io.IOException
import java.text.NumberFormat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext

private enum class QuranPanel { contents, options }

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
internal fun QuranReader(
    repository: AppRepository, language: ContentLanguage, controls: Boolean, setControls: (Boolean) -> Unit,
    fullScreen: Boolean, setFullScreen: (Boolean) -> Unit,
) {
    val context = LocalContext.current
    val progress by repository.quranProgress.collectAsStateWithLifecycle()
    val source by produceState<Result<QuranEdition>?>(null, repository) {
        value = withContext(Dispatchers.IO) {
            try {
                Result.success(repository.quran.edition)
            } catch (error: IOException) {
                Result.failure(error)
            } catch (error: IllegalArgumentException) {
                Result.failure(error)
            }
        }
    }
    val edition = source?.getOrNull()
    if (edition == null) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            if (source == null) CircularProgressIndicator()
            else Label(stringResource(R.string.the_qur_an_could_not_be_loaded), modifier = Modifier.padding(Spacing.space4))
        }
        return
    }

    fun update(transform: (QuranProgress) -> QuranProgress) {
        try {
            repository.changeQuranProgress(transform)
        } catch (_: IOException) {
            Toast.makeText(context, R.string.save_failed, Toast.LENGTH_SHORT).show()
        }
    }
    fun open(position: Int) = update { it.copy(position = position) }

    val accessibility = remember(context) { context.getSystemService(AccessibilityManager::class.java) }
    var screenReader by remember { mutableStateOf(accessibility.isTouchExplorationEnabled) }
    DisposableEffect(accessibility) {
        val listener = AccessibilityManager.TouchExplorationStateChangeListener { screenReader = it }
        accessibility.addTouchExplorationStateChangeListener(listener)
        onDispose { accessibility.removeTouchExplorationStateChangeListener(listener) }
    }
    val reduceMotion = Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    var panel by rememberSaveable { mutableStateOf<QuranPanel?>(null) }
    val printed = progress.printed && !screenReader
    val showControls = controls || screenReader
    val position = progress.position.coerceIn(edition.ayahs.indices)
    val page = edition.pageAt(position)
    val showControlsLabel = stringResource(R.string.show_reading_controls)
    val previousLabel = stringResource(R.string.previous)
    val nextLabel = stringResource(R.string.next)

    BackHandler(fullScreen && panel == null) { setFullScreen(false) }
    LaunchedEffect(screenReader) { if (screenReader) setControls(true) }

    BoxWithConstraints(Modifier.fillMaxSize().background(colors.paper)) {
        val fontScale = LocalDensity.current.fontScale
        val portrait = maxHeight >= maxWidth
        val wide = maxWidth >= ReadingMeasure.minimumPassage * 2 + Spacing.space3
        val paging = QuranPaging(edition.pages.size, wide && !portrait && fontScale < 1.6f && !screenReader)
        val coversPortraitPage = printed && portrait && wide
        val group = paging.groupFor(page)
        Column(Modifier.fillMaxSize()) {
            if (showControls) {
                FlowRow(
                    Modifier.fillMaxWidth().padding(horizontal = Spacing.space4),
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Column(Modifier.padding(vertical = Spacing.space2)) {
                        Heading(stringResource(R.string.quran))
                        Label(stringResource(R.string.quran_page_progress, page + 1, edition.pages.size), Type.caption, color = colors.inkMuted)
                    }
                    FlowRow {
                        Quiet(stringResource(R.string.contents), { panel = QuranPanel.contents })
                        Quiet(stringResource(R.string.reading_options), { panel = QuranPanel.options })
                        Quiet(stringResource(if (fullScreen) R.string.exit_full_screen else R.string.full_screen),
                            { setFullScreen(!fullScreen) })
                    }
                }
            }
            QuranBook(
                edition, repository.quran, paging, progress, printed, reduceMotion, ::open,
                tap = { if (!screenReader) setControls(!controls) },
                modifier = Modifier.weight(1f).fillMaxWidth()
                    .semantics {
                        customActions = buildList {
                            add(CustomAccessibilityAction(showControlsLabel) { setControls(true); true })
                            if (group > 0) add(CustomAccessibilityAction(previousLabel) {
                                open(edition.pages[paging.pagesIn(group - 1).first]); true
                            })
                            if (group + 1 < paging.count) add(CustomAccessibilityAction(nextLabel) {
                                open(edition.pages[paging.pagesIn(group + 1).first]); true
                            })
                        }
                    },
            )
        }
        if (fullScreen && !showControls && !coversPortraitPage) {
            Surface(
                Modifier.align(Alignment.TopEnd).padding(Spacing.space3),
                shape = RoundedCornerShape(Radius.radiusSm), color = colors.paper,
            ) {
                IconButton({ setFullScreen(false) }) {
                    Icon(Icons.Outlined.Close, stringResource(R.string.exit_full_screen), tint = colors.lapis)
                }
            }
        }
    }

    when (panel) {
        QuranPanel.contents -> ModalBottomSheet(onDismissRequest = { panel = null }) {
            QuranContents(edition, language, onDone = { panel = null }) { position -> open(position); panel = null }
        }
        QuranPanel.options -> ModalBottomSheet(onDismissRequest = { panel = null }) {
            Column(
                Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(Spacing.space4),
                verticalArrangement = Arrangement.spacedBy(Spacing.space3),
            ) {
                QuranPanelHeader(R.string.reading_options) { panel = null }
                FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                    FilterChip(!progress.printed, { update { it.copy(printed = false) } }, { Text(stringResource(R.string.reading_view)) })
                    FilterChip(progress.printed, { update { it.copy(printed = true) } }, { Text(stringResource(R.string.printed_madani)) })
                }
                if (!printed) {
                    Label(stringResource(R.string.text_size), Type.caption)
                    var scale by remember(progress.textScale) { mutableFloatStateOf(progress.textScale) }
                    Slider(scale, { scale = it }, valueRange = .8f..2f, steps = 11,
                        onValueChangeFinished = { update { it.copy(textScale = scale) } })
                }
                Heading(stringResource(R.string.qur_an_sources))
                Quiet(stringResource(R.string.uthmani_text_from_tanzil), {
                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://tanzil.net/docs/uthmani")))
                })
                Quiet(stringResource(R.string.madani_pages_from_the_king_fahd_complex), {
                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://qurancomplex.gov.sa/mushaf-printing")))
                })
            }
        }
        null -> Unit
    }
}

@Composable
private fun QuranBook(
    edition: QuranEdition, assets: QuranAssets, paging: QuranPaging, progress: QuranProgress,
    printed: Boolean, reduceMotion: Boolean, open: (Int) -> Unit, tap: () -> Unit, modifier: Modifier,
) = CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
    val position = progress.position.coerceIn(edition.ayahs.indices)
    val page = edition.pageAt(position)
    key(paging.spreads) {
        val target = paging.groupFor(page)
        val pager = rememberPagerState(initialPage = target) { paging.count }
        val currentPosition by rememberUpdatedState(position)
        val onOpen by rememberUpdatedState(open)
        val onTap by rememberUpdatedState(tap)
        var zoomedPage by remember(printed, target) { mutableStateOf<Int?>(null) }
        var zoomReset by remember { mutableIntStateOf(0) }
        val isZoomed = zoomedPage != null
        val paper = colors.paper
        val ink = colors.ink
        val singlePrintedPage = printed && !paging.spreads
        val width = if (paging.spreads) ReadingMeasure.spread else ReadingMeasure.single
        val pageLayout = if (singlePrintedPage) Modifier.fillMaxSize()
            else Modifier.widthIn(max = width).fillMaxSize().padding(horizontal = Spacing.space3)

        LaunchedEffect(target) {
            if (target != pager.settledPage) pager.scrollToPage(target)
        }
        LaunchedEffect(pager) {
            snapshotFlow { pager.settledPage }.drop(1).collect { group ->
                if (paging.groupFor(edition.pageAt(currentPosition)) != group) {
                    onOpen(edition.pages[paging.pagesIn(group).first])
                }
            }
        }

        HorizontalPager(
            pager, modifier.pointerInput(isZoomed) {
                detectTapGestures(onTap = { onTap() }, onDoubleTap = if (isZoomed) {
                    { zoomReset++; zoomedPage = null }
                } else null)
            }, userScrollEnabled = !isZoomed, verticalAlignment = Alignment.Top,
        ) { group ->
            Box(
                Modifier.fillMaxSize().quranPageTurn(paper, ink) {
                    if (reduceMotion || group != pager.settledPage) 0f
                    else pager.currentPage - group + pager.currentPageOffsetFraction
                }.background(paper),
                contentAlignment = Alignment.TopCenter,
            ) {
                Row(
                    pageLayout,
                    horizontalArrangement = Arrangement.spacedBy(Spacing.space2),
                ) {
                    for (index in paging.pagesIn(group)) {
                        val cell = Modifier.weight(1f).fillMaxHeight()
                        if (printed) PrintedPage(assets, index, group == pager.settledPage, cell, zoomReset) { zoomed ->
                            if (zoomed) zoomedPage = index
                            else if (zoomedPage == index) zoomedPage = null
                        }
                        else QuranTextPage(edition, index, progress.textScale, position,
                            group == pager.settledPage, open, cell)
                    }
                }
            }
        }
    }
}

@Composable
private fun QuranTextPage(
    edition: QuranEdition, page: Int, scale: Float, position: Int, active: Boolean, open: (Int) -> Unit, modifier: Modifier,
) {
    val range = edition.ayahsOn(page)
    val state = rememberLazyListState(initialFirstVisibleItemIndex = (position - range.first).takeIf { position in range } ?: 0)
    val currentPosition by rememberUpdatedState(position)
    val onOpen by rememberUpdatedState(open)
    LaunchedEffect(position, active) {
        if (active && position in range && state.firstVisibleItemIndex != position - range.first) {
            state.scrollToItem(position - range.first)
        }
    }
    LaunchedEffect(state, active) {
        if (active) state.interactionSource.interactions.collectLatest { interaction ->
            if (interaction is DragInteraction.Stop) {
                val positionAtRelease = currentPosition
                snapshotFlow { state.isScrollInProgress }.first { !it }
                val index = state.firstVisibleItemIndex + range.first
                if (currentPosition == positionAtRelease && index != currentPosition) onOpen(index)
            }
        }
    }
    LazyColumn(
        modifier, state, contentPadding = PaddingValues(vertical = Spacing.space4),
        verticalArrangement = Arrangement.spacedBy(Spacing.space3),
    ) {
        items(range.count(), key = { range.first + it }) { offset ->
            val ayah = edition.ayahs[range.first + offset]
            Column(verticalArrangement = Arrangement.spacedBy(Spacing.space1)) {
                if (ayah.number == 1) Source(edition.chapters[ayah.chapter - 1].arabic, ContentLanguage.ar, Type.title)
                ayah.bismillah?.let { Source(it, ContentLanguage.ar, Type.hadithAr, scale) }
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                    Source(ayah.text, ContentLanguage.ar, Type.hadithAr, scale, modifier = Modifier.weight(1f))
                    Label(ayah.number.toString(), Type.caption, color = colors.inkMuted)
                }
            }
        }
    }
}

@Composable
private fun PrintedPage(
    assets: QuranAssets, page: Int, active: Boolean, modifier: Modifier, zoomReset: Int, onZoomChanged: (Boolean) -> Unit,
) {
    var loaded by remember(page) { mutableStateOf(false) }
    val image by produceState<ImageBitmap?>(null, assets, page) {
        value = withContext(Dispatchers.IO) { assets.image(page)?.asImageBitmap() }
        loaded = true
    }
    Box(modifier, contentAlignment = Alignment.Center) {
        val bitmap = image
        if (bitmap != null) {
            key(zoomReset) { ZoomablePrintedPage(bitmap, page, active, onZoomChanged) }
        } else if (loaded) {
            Label(stringResource(R.string.the_printed_page_could_not_be_loaded))
        } else CircularProgressIndicator()
    }
}

@Composable
private fun ZoomablePrintedPage(image: ImageBitmap, page: Int, active: Boolean, onZoomChanged: (Boolean) -> Unit) {
    var viewport by remember { mutableStateOf(IntSize.Zero) }
    var zoom by remember(page, active) { mutableFloatStateOf(1f) }
    var pan by remember(page, active) { mutableStateOf(Offset.Zero) }
    val onZoom by rememberUpdatedState(onZoomChanged)
    val locale = LocalConfiguration.current.locales[0]
    val zoomFormat = remember(locale) { NumberFormat.getPercentInstance(locale) }
    val transform = rememberTransformableState { centroid, pinch, drag, _ ->
        val next = (zoom * pinch).coerceIn(1f, 4f)
        val ratio = next / zoom
        val center = Offset(viewport.width / 2f, viewport.height / 2f)
        val anchor = if (centroid == Offset.Unspecified) center else centroid
        val position = pan * ratio + (anchor - center) * (1 - ratio) + drag
        val fit = minOf(viewport.width.toFloat() / image.width, viewport.height.toFloat() / image.height)
        val x = ((image.width * fit * next - viewport.width) / 2f).coerceAtLeast(0f)
        val y = ((image.height * fit * next - viewport.height) / 2f).coerceAtLeast(0f)
        pan = Offset(position.x.coerceIn(-x, x), position.y.coerceIn(-y, y))
        zoom = next
    }
    LaunchedEffect(transform.isTransformInProgress, active) {
        if (!transform.isTransformInProgress) {
            if (zoom < 1.2f) {
                zoom = 1f
                pan = Offset.Zero
            }
            onZoom(active && zoom > 1f)
        }
    }
    DisposableEffect(page, active) { onDispose { onZoom(false) } }
    Box(
        Modifier.fillMaxSize().clipToBounds().onSizeChanged { viewport = it }
            .transformable(transform, canPan = { zoom > 1f }, lockRotationOnZoomPan = true, enabled = active),
    ) {
        Image(image, stringResource(R.string.quran_page_number, page + 1),
            Modifier.fillMaxSize().semantics { stateDescription = zoomFormat.format(zoom.toDouble()) }.graphicsLayer {
                scaleX = zoom
                scaleY = zoom
                translationX = pan.x
                translationY = pan.y
            }, contentScale = ContentScale.Fit)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun QuranPanelHeader(title: Int, onDone: () -> Unit) {
    FlowRow(
        Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Box(Modifier.align(Alignment.CenterVertically)) { Heading(stringResource(title)) }
        Quiet(stringResource(R.string.done), onDone)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun QuranContents(edition: QuranEdition, language: ContentLanguage, onDone: () -> Unit, open: (Int) -> Unit) {
    var selection by rememberSaveable { mutableIntStateOf(0) }
    Column(Modifier.padding(horizontal = Spacing.space4)) {
        QuranPanelHeader(R.string.contents, onDone)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
            listOf(R.string.surahs, R.string.juz, R.string.pages).forEachIndexed { index, title ->
                FilterChip(selection == index, { selection = index }, { Text(stringResource(title)) })
            }
        }
        key(selection) {
            LazyColumn(
                Modifier.fillMaxWidth().heightIn(max = ReadingMeasure.single),
                contentPadding = PaddingValues(bottom = Spacing.space5),
            ) {
                when (selection) {
                    0 -> items(edition.chapters, key = { it.number }) { chapter ->
                        Row(
                            Modifier.fillMaxWidth().heightIn(min = Size.targetMin).clickable { open(chapter.start) },
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Source(chapter.arabic, ContentLanguage.ar, Type.headline, modifier = Modifier.weight(1f))
                            if (language != ContentLanguage.ar) Label(chapter.transliteration, Type.caption, color = colors.inkMuted)
                        }
                    }
                    1 -> items(edition.juzs.size) { index ->
                        Quiet(stringResource(R.string.quran_juz_number, index + 1), { open(edition.juzs[index]) }, Modifier.fillMaxWidth())
                    }
                    else -> items(edition.pages.size) { index ->
                        Quiet(stringResource(R.string.quran_page_number, index + 1), { open(edition.pages[index]) }, Modifier.fillMaxWidth())
                    }
                }
            }
        }
    }
}
