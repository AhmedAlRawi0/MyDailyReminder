package com.buildnest.mydailyhadith.ui

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.interaction.DragInteraction
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.ArrowForward
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.LayoutDirection
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.QuranEdition
import com.buildnest.mydailyhadith.core.QuranPaging
import com.buildnest.mydailyhadith.data.AppRepository
import com.buildnest.mydailyhadith.data.QuranAssets
import com.buildnest.mydailyhadith.data.QuranProgress
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext
import kotlin.math.abs

private enum class QuranPanel { contents, options }

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
internal fun QuranReader(
    repository: AppRepository, language: ContentLanguage, controls: Boolean, setControls: (Boolean) -> Unit,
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
    var zoomed by rememberSaveable { mutableStateOf(false) }
    val printed = progress.printed && !screenReader
    val showControls = controls || screenReader
    val position = progress.position.coerceIn(edition.ayahs.indices)
    val page = edition.pageAt(position)
    val showControlsLabel = stringResource(R.string.show_reading_controls)

    LaunchedEffect(printed) { if (!printed) zoomed = false }
    LaunchedEffect(screenReader) { if (screenReader) setControls(true) }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val fontScale = LocalDensity.current.fontScale
        val wide = maxWidth >= ReadingMeasure.minimumPassage * 2 + Spacing.space3
        val paging = QuranPaging(edition.pages.size, wide && fontScale < 1.6f && !screenReader && !zoomed)
        val group = paging.groupFor(page)
        Column(Modifier.fillMaxSize()) {
            if (showControls) {
                FlowRow(
                    Modifier.fillMaxWidth().background(colors.surface).padding(horizontal = Spacing.space4),
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Column(Modifier.padding(vertical = Spacing.space2)) {
                        Heading(stringResource(R.string.quran))
                        Label(stringResource(R.string.quran_page_progress, page + 1, edition.pages.size), Type.caption, color = colors.inkMuted)
                    }
                    Row {
                        Quiet(stringResource(R.string.contents), { panel = QuranPanel.contents })
                        Quiet(stringResource(R.string.reading_options), { panel = QuranPanel.options })
                    }
                }
            }
            QuranBook(
                edition, repository.quran, paging, progress, printed, zoomed, reduceMotion, ::open,
                modifier = Modifier.weight(1f).fillMaxWidth()
                    .pointerInput(controls, screenReader) {
                        detectTapGestures { if (!screenReader) setControls(!controls) }
                    }
                    .semantics {
                        customActions = listOf(CustomAccessibilityAction(showControlsLabel) {
                            setControls(true)
                            true
                        })
                    },
            )
            if (showControls) CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
                Row(
                    Modifier.fillMaxWidth().background(colors.surface).padding(horizontal = Spacing.space4),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    IconButton({ open(edition.pages[paging.pagesIn(group - 1).first]) }, enabled = group > 0) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, stringResource(R.string.previous), tint = colors.lapis)
                    }
                    if (printed) Quiet(stringResource(if (zoomed) R.string.zoom_out else R.string.zoom_in), { zoomed = !zoomed })
                    IconButton({ open(edition.pages[paging.pagesIn(group + 1).first]) }, enabled = group < paging.count - 1) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowForward, stringResource(R.string.next), tint = colors.lapis)
                    }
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
    printed: Boolean, zoomed: Boolean, reduceMotion: Boolean, open: (Int) -> Unit, modifier: Modifier,
) = CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
    val position = progress.position.coerceIn(edition.ayahs.indices)
    val page = edition.pageAt(position)
    if (printed && zoomed) {
        BoxWithConstraints(modifier) {
            val width = maxWidth
            val height = maxHeight
            key(page) {
                PrintedPage(assets, page, Modifier.horizontalScroll(rememberScrollState()).verticalScroll(rememberScrollState())
                    .requiredSize(width * 1.65f, height * 1.65f))
            }
        }
    } else key(paging.spreads) {
        val target = paging.groupFor(page)
        val pager = rememberPagerState(initialPage = target) { paging.count }
        val currentPosition by rememberUpdatedState(position)
        val onOpen by rememberUpdatedState(open)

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

        HorizontalPager(pager, modifier, verticalAlignment = Alignment.Top) { group ->
            Box(
                Modifier.fillMaxSize().graphicsLayer {
                    if (!reduceMotion) {
                        val offset = (pager.currentPage - group + pager.currentPageOffsetFraction).coerceIn(-1f, 1f)
                        rotationY = offset * 10
                        shadowElevation = abs(offset) * Spacing.space2.toPx()
                    }
                }.background(colors.paper),
                contentAlignment = Alignment.TopCenter,
            ) {
                Row(
                    Modifier.widthIn(max = if (paging.spreads) ReadingMeasure.spread else ReadingMeasure.single)
                        .fillMaxSize().padding(horizontal = Spacing.space3),
                    horizontalArrangement = Arrangement.spacedBy(Spacing.space2),
                ) {
                    for (index in paging.pagesIn(group)) {
                        val cell = Modifier.weight(1f).fillMaxHeight()
                        if (printed) PrintedPage(assets, index, cell)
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
private fun PrintedPage(assets: QuranAssets, page: Int, modifier: Modifier) {
    var loaded by remember(page) { mutableStateOf(false) }
    val image by produceState<ImageBitmap?>(null, assets, page) {
        value = withContext(Dispatchers.IO) { assets.image(page)?.asImageBitmap() }
        loaded = true
    }
    Box(modifier, contentAlignment = Alignment.Center) {
        val bitmap = image
        if (bitmap != null) {
            Image(bitmap, stringResource(R.string.quran_page_number, page + 1),
                Modifier.fillMaxSize(), contentScale = ContentScale.Fit)
        } else if (loaded) {
            Label(stringResource(R.string.the_printed_page_could_not_be_loaded))
        } else CircularProgressIndicator()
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
