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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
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
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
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
    today(R.string.today), search(R.string.search), saved(R.string.saved), settings(R.string.settings);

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

private val detailSaver = Saver<List<Detail>, String>(
    save = { localJson.encodeToString(it) },
    restore = { localJson.decodeFromString(it) },
)

@Composable
internal fun Root(repository: AppRepository, resumedDate: LocalDate, open: OpenHadith?, consume: (OpenHadith) -> Unit) {
    val context = LocalContext.current
    val configuration = LocalConfiguration.current
    val locale = remember(configuration) { interfaceLocale(context) }
    val language = ContentLanguage.fromLanguageTag(locale.language)
    val settings by repository.settings.collectAsStateWithLifecycle()
    val saved by repository.saved.collectAsStateWithLifecycle()
    var tab by rememberSaveable { mutableStateOf(Tab.today) }
    var details by rememberSaveable(stateSaver = detailSaver) { mutableStateOf(emptyList<Detail>()) }
    var text by rememberSaveable { mutableStateOf("") }
    var filters by remember { mutableStateOf(SearchFilters()) }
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

    LaunchedEffect(open, database) {
        if (open != null && database != null) {
            val record = withContext(Dispatchers.IO) { database.hadith(open.id) }
            if (record != null) details = listOf(Detail.Reader(listOf(open.id), 0))
            consume(open)
        }
    }

    fun navigate(detail: Detail) { details = details + detail }
    fun back() { details = details.dropLast(1) }
    fun reader(ids: List<Int>, index: Int) { navigate(Detail.Reader(ids, index)) }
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
        RootTheme(settings.appearance) {
            val detail = details.lastOrNull()
            Scaffold(
                containerColor = colors.paper,
                bottomBar = {
                    if (detail == null && settings.onboardingCompleted) {
                        NavigationBar(containerColor = colors.surface, tonalElevation = androidx.compose.ui.unit.Dp.Hairline) {
                            for (item in Tab.entries) {
                                NavigationBarItem(
                                    selected = tab == item, onClick = { tab = item },
                                    icon = {
                                        when (item) {
                                            Tab.today -> Icon(painterResource(R.drawable.ic_today), null)
                                            Tab.search -> Icon(Icons.Outlined.Search, null)
                                            Tab.saved -> Icon(painterResource(R.drawable.ic_bookmark), null)
                                            Tab.settings -> Icon(Icons.Outlined.Settings, null)
                                        }
                                    },
                                    label = { Label(stringResource(item.title), Type.caption, color = if (tab == item) colors.lapis else colors.inkMuted) },
                                    colors = NavigationBarItemDefaults.colors(
                                        selectedIconColor = colors.lapis, unselectedIconColor = colors.inkMuted,
                                        indicatorColor = colors.lapisTint,
                                    ),
                                )
                            }
                        }
                    }
                },
            ) { padding ->
                Column(Modifier.fillMaxSize().padding(padding).imePadding()) {
                    if (database == null) {
                        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                            if (openedDatabase?.isFailure == true) {
                                Label(stringResource(R.string.the_hadiths_could_not_be_loaded), modifier = Modifier.padding(Spacing.space4))
                            } else CircularProgressIndicator()
                        }
                    } else {
                        if (detail != null) {
                            Row(Modifier.fillMaxWidth().padding(horizontal = Spacing.space2), verticalAlignment = Alignment.CenterVertically) {
                                IconButton(::back) {
                                    Icon(Icons.AutoMirrored.Outlined.ArrowBack, stringResource(R.string.back), tint = colors.lapis)
                                }
                            }
                        }
                        when (detail) {
                            is Detail.Reader -> ReaderScreen(
                                database, detail.ids.getOrNull(detail.index), language, settings, saved, ::setSaved, ::setSettings,
                                onTopics = { navigate(Detail.Topic(it)) }, canPrevious = detail.index > 0,
                                canNext = detail.index < detail.ids.lastIndex,
                                onStep = { step ->
                                    val index = detail.index + step
                                    if (index in detail.ids.indices) details = details.dropLast(1) + detail.copy(index = index)
                                },
                            )
                            is Detail.Topic -> TopicScreen(
                                database, detail.id, language, onTopic = { navigate(Detail.Topic(it)) }, onReader = ::reader,
                                onSearch = {
                                    filters = filters.copy(topicId = detail.id)
                                    details = emptyList()
                                    tab = Tab.search
                                },
                            )
                            is Detail.Folder -> SavedScreen(
                                database, language, saved, detail.id, ::setSaved, { navigate(Detail.Folder(it)) }, ::reader,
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
                                    database, language, text, { text = it }, filters, { filters = it },
                                    { navigate(Detail.Topic(it)) }, ::reader,
                                )
                                Tab.saved -> SavedScreen(database, language, saved, null, ::setSaved, { navigate(Detail.Folder(it)) }, ::reader)
                                Tab.settings -> SettingsScreen(language, settings, ::setSettings, ::navigate)
                            }
                        }
                    }
                }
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
internal fun Page(content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Column(
            Modifier.widthIn(max = androidx.compose.ui.unit.Dp(640f)).fillMaxWidth().padding(Spacing.space4),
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
