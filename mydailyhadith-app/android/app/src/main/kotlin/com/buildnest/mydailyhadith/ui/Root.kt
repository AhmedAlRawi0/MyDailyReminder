package com.buildnest.mydailyhadith.ui

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.buildnest.mydailyhadith.MainActivity
import com.buildnest.mydailyhadith.OpenHadith
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.*
import com.buildnest.mydailyhadith.daily.DailyJobs
import com.buildnest.mydailyhadith.data.*
import java.io.IOException
import java.time.Duration
import java.time.LocalDate
import java.time.ZonedDateTime
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable

private enum class Tab(val title: Int) {
    today(R.string.today), quran(R.string.quran), search(R.string.search), saved(R.string.saved), settings(R.string.settings),
}

@Serializable
internal sealed interface Detail {
    @Serializable data class Reader(val ids: List<Int>, val index: Int) : Detail
    @Serializable data class Topic(val id: Int) : Detail
    @Serializable data class Folder(val id: String) : Detail
    @Serializable data object About : Detail
    @Serializable data object Widget : Detail
    @Serializable data class License(val name: String, val asset: String) : Detail
}

private val routesSaver = Saver<Map<String, List<Detail>>, String>(
    save = { localJson.encodeToString(it) },
    restore = { localJson.decodeFromString(it) },
)

private val filtersSaver = Saver<SearchFilters, String>(
    save = { localJson.encodeToString(it) },
    restore = { localJson.decodeFromString(it) },
)

internal object ReadingMeasure {
    val single = 640.dp
    val spread = 1080.dp
    val minimumPassage = 324.dp
}

@Composable
internal fun Root(repository: AppRepository, resumedDate: LocalDate, open: OpenHadith?, consume: (OpenHadith) -> Unit) {
    val context = LocalContext.current
    val configuration = LocalConfiguration.current
    val locale = remember(configuration) { interfaceLocale(context) }
    val language = ContentLanguage.fromLanguageTag(locale.language)
    val settings by repository.settings.collectAsStateWithLifecycle()
    val saved by repository.saved.collectAsStateWithLifecycle()
    val quranProgress = repository.quranProgress.collectAsStateWithLifecycle()
    val quranAppearance by remember(quranProgress) { derivedStateOf { quranProgress.value.appearance } }
    var tab by rememberSaveable { mutableStateOf(Tab.today) }
    var quranFullScreen by rememberSaveable { mutableStateOf(false) }
    val readingFullScreen = tab == Tab.quran && quranFullScreen
    val appearance = if (tab == Tab.quran && settings.onboardingCompleted && quranAppearance != Settings.Appearance.system) {
        quranAppearance
    } else settings.appearance
    val window = (context as? MainActivity)?.window
    if (readingFullScreen && window != null) {
        DisposableEffect(window) {
            val controller = WindowCompat.getInsetsController(window, window.decorView)
            val previousBehavior = controller.systemBarsBehavior
            controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            controller.hide(WindowInsetsCompat.Type.systemBars())
            onDispose {
                controller.show(WindowInsetsCompat.Type.systemBars())
                controller.systemBarsBehavior = previousBehavior
            }
        }
    }
    var routes by rememberSaveable(stateSaver = routesSaver) { mutableStateOf(emptyMap<String, List<Detail>>()) }
    val details = routes[tab.name].orEmpty()
    fun setDetails(value: List<Detail>, destination: Tab = tab) {
        routes = routes + (destination.name to value)
    }
    var text by rememberSaveable { mutableStateOf("") }
    var filters by rememberSaveable(stateSaver = filtersSaver) { mutableStateOf(SearchFilters()) }
    val searchScroll = rememberLazyListState()
    val savedScroll = rememberLazyListState()
    var date by remember(resumedDate) { mutableStateOf(resumedDate) }
    var offset by rememberSaveable { mutableIntStateOf(0) }
    var offsetDate by rememberSaveable { mutableLongStateOf(resumedDate.toEpochDay()) }
    val openedDatabase by produceState<Result<HadithDatabase>?>(null, repository) {
        value = withContext(Dispatchers.IO) {
            try {
                Result.success(repository.database)
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                android.util.Log.e("MyDailyHadith", "Cannot open bundled data", error)
                Result.failure(error)
            }
        }
    }
    val database = openedDatabase?.getOrNull()
    val today = date

    LaunchedEffect(resumedDate) {
        while (true) {
            val now = ZonedDateTime.now()
            date = now.toLocalDate()
            val midnight = date.plusDays(1).atStartOfDay(now.zone)
            delay(Duration.between(now, midnight).toMillis().coerceAtLeast(1))
        }
    }

    LaunchedEffect(tab) { if (tab != Tab.quran) quranFullScreen = false }

    LaunchedEffect(open, database) {
        if (open != null && database != null) {
            val record = withContext(Dispatchers.IO) { database.hadith(open.id) }
            if (record != null) {
                setDetails(listOf(Detail.Reader(listOf(open.id), 0)), Tab.today)
                tab = Tab.today
            }
            consume(open)
        }
    }

    fun back() { setDetails(details.dropLast(1)) }
    fun setSettings(change: (Settings) -> Settings) {
        try {
            val previous = repository.settings.value
            repository.changeSettings(change)
            val current = repository.settings.value
            if (previous.reminderEnabled != current.reminderEnabled || previous.reminderMinutes != current.reminderMinutes) {
                DailyJobs.scheduleReminder(context, current)
            }
            if (previous.appearance != current.appearance) DailyJobs.refresh(context)
        } catch (_: IOException) {
            Toast.makeText(context, R.string.save_failed, Toast.LENGTH_SHORT).show()
        }
    }
    fun setSaved(change: (SavedLibrary) -> SavedLibrary) {
        try {
            repository.changeSaved(change)
        } catch (_: IOException) {
            Toast.makeText(context, R.string.save_failed, Toast.LENGTH_SHORT).show()
        }
    }

    LaunchedEffect(today) {
        if (today.toEpochDay() != offsetDate) {
            offset = 0
            offsetDate = today.toEpochDay()
        }
    }
    BackHandler(details.isNotEmpty(), onBack = ::back)
    val layout = if (language == ContentLanguage.ar) LayoutDirection.Rtl else LayoutDirection.Ltr
    CompositionLocalProvider(LocalLayoutDirection provides layout) {
        RootTheme(appearance) {
            BoxWithConstraints(Modifier.fillMaxSize()) {
                val fontScale = LocalDensity.current.fontScale
                val rail = maxWidth >= 600.dp && maxHeight >= 320.dp && settings.onboardingCompleted
                val split = rail && maxWidth >= 840.dp && fontScale < 1.6f &&
                    (tab == Tab.search || tab == Tab.saved)
                val readerStart = if (split) details.indexOfFirst { it is Detail.Reader } else -1
                val leading = if (readerStart >= 0) details.take(readerStart) else details
                val leadingWidth = (maxWidth * 0.38f).coerceIn(300.dp, 400.dp)
                val displayedHadith = (details.lastOrNull() as? Detail.Reader)?.let { it.ids.getOrNull(it.index) }

                Scaffold(
                    containerColor = colors.paper,
                    bottomBar = {
                        if (!rail && details.isEmpty() && settings.onboardingCompleted && !readingFullScreen) {
                            BottomNavigation(tab) { tab = it }
                        }
                    },
                ) { padding ->
                    Row(Modifier.fillMaxSize().padding(padding).consumeWindowInsets(padding).imePadding()) {
                        if (rail && !readingFullScreen) SideNavigation(tab) { tab = it }
                        if (tab == Tab.quran && settings.onboardingCompleted) {
                            Box(Modifier.weight(1f).fillMaxSize()) {
                                QuranReader(repository, language, quranProgress.value, readingFullScreen) {
                                    quranFullScreen = it
                                }
                            }
                        } else if (database == null) {
                            Box(Modifier.weight(1f).fillMaxHeight(), contentAlignment = Alignment.Center) {
                                if (openedDatabase?.isFailure == true) {
                                    Label(stringResource(R.string.the_hadiths_could_not_be_loaded), modifier = Modifier.padding(Spacing.space4))
                                } else CircularProgressIndicator()
                            }
                        } else {
                            val pane: @Composable (Detail?, Int?, () -> Unit, (Detail) -> Unit) -> Unit =
                                { detail, selection, backAction, navigate ->
                                    fun reader(ids: List<Int>, index: Int) = navigate(Detail.Reader(ids, index))
                                    Column(Modifier.fillMaxSize()) {
                                        if (detail != null) BackControl(backAction, closeReader = split && detail is Detail.Reader && details.size == readerStart + 1)
                                        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
                                            when (detail) {
                                                is Detail.Reader -> ReaderScreen(
                                                    database, detail.ids.getOrNull(detail.index), language, settings, saved, ::setSaved, ::setSettings,
                                                    onTopics = { navigate(Detail.Topic(it)) }, canPrevious = detail.index > 0,
                                                    canNext = detail.index < detail.ids.lastIndex,
                                                    onStep = { step ->
                                                        val index = detail.index + step
                                                        if (index in detail.ids.indices) setDetails(details.dropLast(1) + detail.copy(index = index))
                                                    },
                                                )
                                                is Detail.Topic -> TopicScreen(
                                                    database, detail.id, language, settings.requiredTranslation(language), onTopic = { navigate(Detail.Topic(it)) }, onReader = ::reader,
                                                    onSearch = {
                                                        filters = filters.copy(topicId = detail.id)
                                                        setDetails(emptyList(), Tab.search)
                                                        tab = Tab.search
                                                    },
                                                    selectedHadith = selection,
                                                )
                                                is Detail.Folder -> SavedScreen(
                                                    database, language, saved, detail.id, ::setSaved, { navigate(Detail.Folder(it)) }, ::reader,
                                                    selectedHadith = selection,
                                                )
                                                Detail.About -> AboutScreen(database) { name, file -> navigate(Detail.License(name, file)) }
                                                Detail.Widget -> WidgetHelp()
                                                is Detail.License -> LicenseScreen(detail.name, detail.asset)
                                                null -> if (!settings.onboardingCompleted) {
                                                    Onboarding(database, language, today, settings, ::setSettings)
                                                } else when (tab) {
                                                    Tab.today -> TodayScreen(
                                                        database, today, offset, language, locale, settings, saved, ::setSaved, ::reader,
                                                        step = { offset += it }, reset = { offset = 0 },
                                                    )
                                                    Tab.search -> SearchScreen(
                                                        database, language, text, { text = it }, filters, { filters = it }, settings.requiredTranslation(language),
                                                        { navigate(Detail.Topic(it)) }, ::reader, scroll = searchScroll,
                                                        selectedHadith = selection,
                                                    )
                                                    Tab.saved -> SavedScreen(
                                                        database, language, saved, null, ::setSaved, { navigate(Detail.Folder(it)) }, ::reader,
                                                        scroll = savedScroll, selectedHadith = selection,
                                                    )
                                                    Tab.quran -> Unit // The book fills the available pane above.
                                                    Tab.settings -> SettingsScreen(language, settings, ::setSettings, navigate)
                                                }
                                            }
                                        }
                                    }
                                }
                            Box(if (split) Modifier.width(leadingWidth) else Modifier.weight(1f)) {
                                pane(leading.lastOrNull(), displayedHadith.takeIf { split }, { setDetails(leading.dropLast(1)) }) {
                                    setDetails(leading + it)
                                }
                            }
                            if (split) {
                                VerticalDivider(color = colors.hairline)
                                Box(Modifier.weight(1f).fillMaxHeight(), contentAlignment = Alignment.Center) {
                                    if (readerStart >= 0) {
                                        pane(details.last(), null, ::back) { setDetails(details + it) }
                                    } else {
                                        Label(
                                            stringResource(R.string.select_a_hadith_to_read), modifier = Modifier.padding(Spacing.space6),
                                            color = colors.inkMuted,
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun BottomNavigation(tab: Tab, select: (Tab) -> Unit) {
    NavigationBar(containerColor = colors.surface, tonalElevation = Dp.Hairline) {
        for (item in Tab.entries) {
            NavigationBarItem(
                selected = tab == item, onClick = { select(item) },
                icon = { TabIcon(item) }, label = { TabLabel(item, tab) },
                colors = NavigationBarItemDefaults.colors(
                    selectedIconColor = colors.lapis, unselectedIconColor = colors.inkMuted,
                    indicatorColor = colors.lapisTint,
                ),
            )
        }
    }
}

@Composable
private fun SideNavigation(tab: Tab, select: (Tab) -> Unit) {
    NavigationRail(containerColor = colors.surface, windowInsets = WindowInsets(0, 0, 0, 0)) {
        for (item in Tab.entries) {
            NavigationRailItem(
                selected = tab == item, onClick = { select(item) },
                icon = { TabIcon(item) }, label = { TabLabel(item, tab) },
                colors = NavigationRailItemDefaults.colors(
                    selectedIconColor = colors.lapis, unselectedIconColor = colors.inkMuted,
                    indicatorColor = colors.lapisTint,
                ),
            )
        }
    }
}

@Composable
private fun TabIcon(item: Tab) {
    when (item) {
        Tab.today -> Icon(painterResource(R.drawable.ic_today), null)
        Tab.quran -> Icon(painterResource(R.drawable.ic_quran), null)
        Tab.search -> Icon(Icons.Outlined.Search, null)
        Tab.saved -> Icon(painterResource(R.drawable.ic_bookmark), null)
        Tab.settings -> Icon(Icons.Outlined.Settings, null)
    }
}

@Composable
private fun TabLabel(item: Tab, selected: Tab) {
    Label(stringResource(item.title), Type.caption, color = if (item == selected) colors.lapis else colors.inkMuted)
}

@Composable
private fun BackControl(back: () -> Unit, closeReader: Boolean) {
    Row(Modifier.fillMaxWidth().padding(horizontal = Spacing.space2)) {
        IconButton(back) {
            if (closeReader) {
                Icon(Icons.Outlined.Close, stringResource(R.string.close_reader), tint = colors.lapis)
            } else {
                Icon(Icons.AutoMirrored.Outlined.ArrowBack, stringResource(R.string.back), tint = colors.lapis)
            }
        }
    }
}

@Composable
private fun RootTheme(appearance: Settings.Appearance, content: @Composable () -> Unit) {
    val context = LocalContext.current
    HadithTheme(appearance) {
        val palette = colors
        LaunchedEffect(palette, context) {
            val bar = if (palette == Palettes.night) SystemBarStyle.dark(palette.paper.toArgb())
            else SystemBarStyle.light(palette.paper.toArgb(), palette.ink.toArgb())
            (context as? MainActivity)?.enableEdgeToEdge(statusBarStyle = bar, navigationBarStyle = bar)
        }
        content()
    }
}

@Composable
internal fun Page(maxWidth: Dp = ReadingMeasure.single, content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Column(
            Modifier.widthIn(max = maxWidth).fillMaxWidth().padding(Spacing.space4),
            verticalArrangement = Arrangement.spacedBy(Spacing.space5),
            content = content,
        )
    }
}

internal fun openExternal(context: Context, url: String) {
    val uri = Uri.parse(url)
    if (uri.scheme != "https") return
    try {
        context.startActivity(Intent(Intent.ACTION_VIEW, uri))
    } catch (_: android.content.ActivityNotFoundException) {
        // Android has no browser registered for this link.
    }
}
