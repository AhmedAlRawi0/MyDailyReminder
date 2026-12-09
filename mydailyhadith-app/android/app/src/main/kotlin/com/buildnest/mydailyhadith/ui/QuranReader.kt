package com.buildnest.mydailyhadith.ui

import android.content.Intent
import android.net.Uri
import android.provider.Settings as AndroidSettings
import android.view.accessibility.AccessibilityManager
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.zIndex
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.QuranAyahSearch
import com.buildnest.mydailyhadith.core.QuranEdition
import com.buildnest.mydailyhadith.core.QuranPaging
import com.buildnest.mydailyhadith.core.Settings
import com.buildnest.mydailyhadith.data.AppRepository
import com.buildnest.mydailyhadith.data.QuranProgress
import com.buildnest.mydailyhadith.data.QuranVectorStore
import java.io.IOException
import kotlin.math.abs
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.withContext

private enum class QuranPanel { contents, options }

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
internal fun QuranReader(
    repository: AppRepository, language: ContentLanguage, progress: QuranProgress,
    fullScreen: Boolean, setFullScreen: (Boolean) -> Unit,
) {
    val context = LocalContext.current
    val source by produceState<Result<Pair<QuranEdition, QuranVectorStore>>?>(null, repository) {
        value = withContext(Dispatchers.IO) {
            try {
                Result.success(repository.quran.edition to repository.quran.vectors)
            } catch (error: IOException) {
                Result.failure(error)
            } catch (error: IllegalArgumentException) {
                Result.failure(error)
            }
        }
    }
    val reading = source?.getOrNull()
    if (reading == null) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            if (source == null) CircularProgressIndicator()
            else Label(stringResource(R.string.the_qur_an_could_not_be_loaded), modifier = Modifier.padding(Spacing.space4))
        }
        return
    }

    val (edition, vectors) = reading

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
    val reduceMotion = AndroidSettings.Global.getFloat(
        context.contentResolver, AndroidSettings.Global.ANIMATOR_DURATION_SCALE, 1f,
    ) == 0f
    var panel by rememberSaveable { mutableStateOf<QuranPanel?>(null) }
    val position = progress.position.coerceIn(edition.ayahs.indices)
    val page = edition.pageAt(position)
    val fullScreenLabel = stringResource(if (fullScreen) R.string.exit_full_screen else R.string.full_screen)
    val previousLabel = stringResource(R.string.previous)
    val nextLabel = stringResource(R.string.next)

    fun toggleFullScreen() = setFullScreen(!fullScreen)
    BackHandler(fullScreen) { setFullScreen(false) }

    BoxWithConstraints(Modifier.fillMaxSize().background(colors.paper)) {
        val fontScale = LocalDensity.current.fontScale
        val portrait = maxHeight >= maxWidth
        val wide = maxWidth >= ReadingMeasure.minimumPassage * 2 + Spacing.space3
        val paging = QuranPaging(edition.pages.size, wide && !portrait && fontScale < 1.6f && !screenReader)
        val group = paging.groupFor(page)
        Column(Modifier.fillMaxSize()) {
            if (!fullScreen) {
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
                    }
                }
            }
            QuranBook(
                edition, vectors, paging, position, screenReader, reduceMotion || screenReader,
                fullScreen, !wide, ::open,
                tap = { if (!screenReader) toggleFullScreen() },
                modifier = Modifier.weight(1f).fillMaxWidth()
                    .semantics {
                        customActions = buildList {
                            add(CustomAccessibilityAction(fullScreenLabel) { toggleFullScreen(); true })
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
                Heading(stringResource(R.string.appearance))
                FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                    for (appearance in Settings.Appearance.entries) {
                        val label = when (appearance) {
                            Settings.Appearance.system -> R.string.match_app
                            Settings.Appearance.day -> R.string.day
                            Settings.Appearance.night -> R.string.night
                        }
                        FilterChip(progress.appearance == appearance, { update { it.copy(appearance = appearance) } },
                            { Text(stringResource(label)) })
                    }
                }
                Heading(stringResource(R.string.qur_an_sources))
                Quiet(stringResource(R.string.uthmani_text_from_tanzil), {
                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://tanzil.net/docs/uthmani")))
                })
                Quiet(stringResource(R.string.madani_page_layout_from_quran_ws), {
                    context.startActivity(Intent(Intent.ACTION_VIEW,
                        Uri.parse("https://github.com/quran-ws/quran-svg-elements/releases/tag/v2.0.0")))
                })
                Quiet(stringResource(R.string.madani_artwork_from_the_king_fahd_complex), {
                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://qurancomplex.gov.sa/mushaf-printing")))
                })
            }
        }
        null -> Unit
    }
}

@Composable
private fun QuranBook(
    edition: QuranEdition, vectors: QuranVectorStore, paging: QuranPaging, position: Int,
    screenReader: Boolean, reduceMotion: Boolean, fullScreen: Boolean, showsLeafEdge: Boolean,
    open: (Int) -> Unit, tap: () -> Unit, modifier: Modifier,
) = CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
    val page = edition.pageAt(position)
    key(paging.spreads) {
        val target = paging.groupFor(page)
        val pager = rememberPagerState(initialPage = target) { paging.count }
        val currentPosition by rememberUpdatedState(position)
        val onOpen by rememberUpdatedState(open)
        val onTap by rememberUpdatedState(tap)
        var zoomedPage by remember(target) { mutableStateOf<Int?>(null) }
        val isZoomed = zoomedPage != null
        val paper = colors.paper
        val layers = remember { mutableMapOf<Int, GraphicsLayer>() }
        var startHeight by remember { mutableFloatStateOf(.5f) }
        val pageLayout = if (paging.spreads) {
            Modifier.widthIn(max = ReadingMeasure.spread).fillMaxSize().padding(horizontal = Spacing.space3)
        } else Modifier.fillMaxSize()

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

        fun curlPhase(): Float {
            if (reduceMotion || isZoomed) return 0f
            val from = pager.settledPage
            val phase = (pager.currentPage - from + pager.currentPageOffsetFraction).coerceIn(-1f, 1f)
            if (abs(phase) < .002f) return 0f
            val to = from + if (phase > 0f) 1 else -1
            if (to !in 0 until paging.count || (!paging.spreads && from / 2 == to / 2)) return 0f
            return phase
        }

        HorizontalPager(
            pager, modifier.clipToBounds().pointerInput(Unit) {
                awaitEachGesture {
                    val first = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                    startHeight = (first.position.y / size.height.coerceAtLeast(1)).coerceIn(0f, 1f)
                }
            }, userScrollEnabled = !isZoomed, verticalAlignment = Alignment.Top,
            beyondViewportPageCount = if (reduceMotion) 0 else 1,
        ) { group ->
            val sheet = rememberGraphicsLayer()
            DisposableEffect(group, sheet) {
                layers[group] = sheet
                onDispose { layers.remove(group) }
            }
            val settled = pager.settledPage
            Box(
                Modifier.fillMaxSize()
                    .zIndex(if (group == settled) 1f else 0f)
                    .graphicsLayer {
                        val phase = curlPhase()
                        val from = pager.settledPage
                        val to = from + if (phase > 0f) 1 else -1
                        // Cancel the pager's RTL slide for both sheets during a curl.
                        translationX = if (phase != 0f && (group == from || group == to)) {
                            (group - from - phase) * size.width
                        } else 0f
                    }
                    .quranPageTurn(sheet, paper, paging.spreads, {
                        if (group == pager.settledPage) curlPhase() else 0f
                    }, { startHeight }, {
                        layers[group + if (curlPhase() > 0f) 1 else -1]
                    })
                    .background(paper)
                    .pointerInput(group == settled) {
                        // Taps on the outer margins and gutter are outside the leaves.
                        if (group == settled) detectTapGestures(onTap = { onTap() })
                    },
                contentAlignment = Alignment.TopCenter,
            ) {
                Row(
                    pageLayout,
                    horizontalArrangement = Arrangement.spacedBy(Spacing.space2),
                ) {
                    for (index in paging.pagesIn(group)) {
                        val cell = Modifier.weight(1f).fillMaxHeight()
                        QuranTextPage(edition, vectors, index, group == pager.settledPage,
                            screenReader, fullScreen, showsLeafEdge, cell, tap) { zoomed ->
                            if (zoomed) zoomedPage = index
                            else if (zoomedPage == index) zoomedPage = null
                        }
                    }
                }
            }
        }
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
    var hizbQuery by rememberSaveable { mutableStateOf("") }
    var ayahQuery by rememberSaveable { mutableStateOf("") }
    val search by produceState<QuranAyahSearch?>(null, edition, selection == 4) {
        if (selection == 4 && value == null) {
            value = withContext(Dispatchers.Default) { QuranAyahSearch(edition) }
        }
    }
    val matches = remember(search, ayahQuery) { search?.matches(ayahQuery).orEmpty() }
    Column(Modifier.padding(horizontal = Spacing.space4)) {
        QuranPanelHeader(R.string.contents, onDone)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
            listOf(R.string.surahs, R.string.juz, R.string.hizbs, R.string.pages, R.string.ayahs).forEachIndexed { index, title ->
                FilterChip(selection == index, { selection = index }, { Text(stringResource(title)) })
            }
        }
        if (selection == 2) {
            OutlinedTextField(
                value = hizbQuery, onValueChange = { hizbQuery = it },
                label = { Text(stringResource(R.string.hizb_number)) },
                singleLine = true, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                modifier = Modifier.fillMaxWidth(),
            )
        }
        if (selection == 4) {
            OutlinedTextField(
                value = ayahQuery, onValueChange = { ayahQuery = it },
                label = { Text(stringResource(R.string.arabic_text_or_ayah_reference)) },
                singleLine = true, modifier = Modifier.fillMaxWidth(),
            )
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
                    2 -> {
                        val digits = hizbQuery.mapNotNull(Char::digitToIntOrNull).joinToString("")
                        val matches = edition.hizbs.indices.filter { digits.isEmpty() || (it + 1).toString().startsWith(digits) }
                        if (matches.isEmpty()) item { Label(stringResource(R.string.no_matching_hizbs)) }
                        items(matches) { index ->
                            Quiet(stringResource(R.string.quran_hizb_number, index + 1), { open(edition.hizbs[index]) }, Modifier.fillMaxWidth())
                        }
                    }
                    4 -> {
                        if (search != null && ayahQuery.isNotBlank() && matches.isEmpty()) {
                            item { Label(stringResource(R.string.no_matching_ayahs)) }
                        }
                        items(matches, key = { it }) { index ->
                            val ayah = edition.ayahs[index]
                            Column(Modifier.fillMaxWidth().clickable { open(index) }.padding(vertical = Spacing.space2)) {
                                Source(ayah.text, ContentLanguage.ar, Type.body)
                                Label("${ayah.chapter}:${ayah.number}", Type.caption, color = colors.inkMuted)
                            }
                        }
                    }
                    else -> items(edition.pages.size) { index ->
                        Quiet(stringResource(R.string.quran_page_number, index + 1), { open(edition.pages[index]) }, Modifier.fillMaxWidth())
                    }
                }
            }
        }
    }
}
