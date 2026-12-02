package com.buildnest.mydailyhadith.ui

import android.Manifest
import android.app.LocaleManager
import android.app.TimePickerDialog
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.LocaleList
import android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS
import android.provider.Settings.EXTRA_APP_PACKAGE
import android.text.format.DateFormat
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.core.app.NotificationManagerCompat
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.buildnest.mydailyhadith.BuildConfig
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.*
import com.buildnest.mydailyhadith.daily.DailyJobs
import com.buildnest.mydailyhadith.data.HadithDatabase
import com.buildnest.mydailyhadith.data.interfaceLocale
import java.text.NumberFormat
import java.time.LocalDate
import java.util.Calendar
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
internal fun Onboarding(
    db: HadithDatabase, language: ContentLanguage, today: LocalDate, settings: Settings,
    change: ((Settings) -> Settings) -> Unit,
) {
    val order = remember(db, language) { db.dailyOrder(language) }
    val id = DailyOrder.index(DailyOrder.dayNumber(today), order.size)?.let(order::get)
    val record by loadRecord(db, id)
    Page {
        Heading(stringResource(R.string.app_name), display = true)
        Label(stringResource(R.string.onboarding_intro))
        record?.fields?.get(language)?.title?.let { title ->
            CardPanel {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                    Dara()
                    Label(stringResource(R.string.today_s_hadith), Type.caption, color = colors.inkMuted)
                }
                Source(title, language, if (language == ContentLanguage.ar) Type.hadithArCompact else Type.hadithCompact)
            }
        }
        Section(stringResource(R.string.language)) { LanguageControls(language) }
        Section(stringResource(R.string.daily_reminder)) { ReminderControls(settings, change) }
        Section(stringResource(R.string.widget)) { Label(stringResource(R.string.onboarding_widget)) }
        Button({ change { it.copy(onboardingCompleted = true) } }, Modifier.heightIn(min = Size.buttonHeight)) {
            Text(stringResource(R.string.start))
        }
    }
}

@Composable
internal fun SettingsScreen(
    language: ContentLanguage, settings: Settings, change: ((Settings) -> Settings) -> Unit, navigate: (Detail) -> Unit,
) = Page {
    Heading(stringResource(R.string.settings), display = true)
    Section(stringResource(R.string.language)) { LanguageControls(language) }
    Section(stringResource(R.string.reading)) {
        if (language != ContentLanguage.ar) {
            SettingToggle(stringResource(R.string.show_the_arabic), settings.showArabic) { shown ->
                change { it.copy(showArabic = shown) }
            }
            SettingToggle(stringResource(R.string.translated_hadiths_only), settings.translatedHadithsOnly) { translatedOnly ->
                change { it.copy(translatedHadithsOnly = translatedOnly) }
            }
            Label(stringResource(R.string.translated_hadiths_only_help), Type.caption, color = colors.inkMuted)
        }
        TextSize(settings, change)
    }
    Section(stringResource(R.string.appearance)) {
        AppearanceChoices(settings, change)
    }
    Section(stringResource(R.string.daily_reminder)) { ReminderControls(settings, change) }
    Section(stringResource(R.string.widget)) {
        Quiet(stringResource(R.string.add_the_widget), { navigate(Detail.Widget) })
    }
    Quiet(stringResource(R.string.about_mydailyhadith), { navigate(Detail.About) })
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun AppearanceChoices(settings: Settings, change: ((Settings) -> Settings) -> Unit) {
    val choices = listOf(R.string.system, R.string.day, R.string.night)
    FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
        for ((index, appearance) in Settings.Appearance.entries.withIndex()) {
            FilterChip(
                selected = settings.appearance == appearance,
                onClick = { change { it.copy(appearance = appearance) } },
                label = { Text(stringResource(choices[index])) },
            )
        }
    }
}

@Composable
internal fun TextSize(settings: Settings, change: ((Settings) -> Settings) -> Unit) {
    val context = LocalContext.current
    var scale by remember(settings.textScale) { mutableFloatStateOf(settings.textScale) }
    val percent = NumberFormat.getPercentInstance(interfaceLocale(context)).format(scale.toDouble())
    Column {
        Label(stringResource(R.string.text_size_value, percent), Type.caption)
        Slider(
            value = scale, onValueChange = { scale = it }, valueRange = 0.8f..2f, steps = 11,
            onValueChangeFinished = { change { it.copy(textScale = scale) } },
        )
    }
}

private val languageNames = mapOf(ContentLanguage.en to "English", ContentLanguage.fr to "Français", ContentLanguage.ar to "العربية")

@Composable
private fun LanguageControls(language: ContentLanguage) {
    val context = LocalContext.current
    var choose by rememberSaveable { mutableStateOf(false) }
    val title = stringResource(R.string.change_language)
    Row(verticalAlignment = Alignment.CenterVertically) {
        Source(
            languageNames.getValue(language), language, Type.headline,
            modifier = Modifier.weight(1f),
        )
        if (Build.VERSION.SDK_INT >= 33) Quiet(title, { choose = true }, Modifier.widthIn(max = Spacing.space7 * 5))
    }
    if (Build.VERSION.SDK_INT < 33) Label(stringResource(R.string.language_help), Type.caption, color = colors.inkMuted)

    if (choose && Build.VERSION.SDK_INT >= 33) {
        val localeManager = context.getSystemService(LocaleManager::class.java)
        AlertDialog(
            onDismissRequest = { choose = false },
            title = { Heading(title) },
            text = {
                Column(Modifier.fillMaxWidth()) {
                    for ((lang, label) in languageNames) {
                        Quiet(label, {
                            choose = false
                            localeManager.applicationLocales = LocaleList.forLanguageTags(lang.name)
                            DailyJobs.refresh(context)
                        })
                    }
                    Quiet(stringResource(R.string.follow_device_language), {
                        choose = false
                        localeManager.applicationLocales = LocaleList.getEmptyLocaleList()
                        DailyJobs.refresh(context)
                    })
                }
            },
            confirmButton = { Quiet(stringResource(R.string.cancel), { choose = false }) },
        )
    }
}

@Composable
private fun ReminderControls(settings: Settings, change: ((Settings) -> Settings) -> Unit) {
    val context = LocalContext.current
    val notifications = remember(context) { NotificationManagerCompat.from(context) }
    var allowed by remember { mutableStateOf(notifications.areNotificationsEnabled()) }
    var requested by rememberSaveable { mutableStateOf(false) }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        requested = true
        allowed = granted
        if (granted) change { it.copy(reminderEnabled = true) }
    }
    LifecycleResumeEffect(notifications) {
        allowed = notifications.areNotificationsEnabled()
        onPauseOrDispose {}
    }
    val night = colors == Palettes.night
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.space2)) {
        SettingToggle(stringResource(R.string.remind_me_each_day), settings.reminderEnabled) { enable ->
            when {
                !enable -> change { it.copy(reminderEnabled = false) }
                allowed -> change { it.copy(reminderEnabled = true) }
                Build.VERSION.SDK_INT >= 33 -> permission.launch(Manifest.permission.POST_NOTIFICATIONS)
                else -> requested = true
            }
        }
        if (settings.reminderEnabled) {
            val locale = interfaceLocale(context)
            val time = remember(settings.reminderMinutes, locale) {
                val calendar = Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, settings.reminderMinutes / 60)
                    set(Calendar.MINUTE, settings.reminderMinutes % 60)
                }
                val localized = com.buildnest.mydailyhadith.data.localizedContext(context)
                DateFormat.getTimeFormat(localized).format(calendar.time)
            }
            OutlinedButton(
                onClick = {
                    TimePickerDialog(
                        context, if (night) android.R.style.Theme_Material_Dialog_Alert else android.R.style.Theme_Material_Light_Dialog_Alert,
                        { _, hour, minute -> change { it.copy(reminderMinutes = hour * 60 + minute) } },
                        settings.reminderMinutes / 60, settings.reminderMinutes % 60, DateFormat.is24HourFormat(context),
                    ).show()
                },
            ) {
                Label(stringResource(R.string.time), Type.label, color = colors.lapis)
                Spacer(Modifier.width(Spacing.space2))
                Label(time, Type.label)
            }
            Label(stringResource(R.string.reminder_description), Type.caption, color = colors.inkMuted)
        }
        if (!allowed && (settings.reminderEnabled || requested)) {
            Label(stringResource(R.string.notification_permission_help), Type.caption, color = colors.inkMuted)
            Quiet(stringResource(R.string.open_settings), {
                context.startActivity(Intent(ACTION_APP_NOTIFICATION_SETTINGS).putExtra(EXTRA_APP_PACKAGE, context.packageName))
            })
        }
    }
}

@Composable
private fun SettingToggle(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = Size.buttonHeight).toggleable(checked, role = Role.Switch, onValueChange = onChange),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.space2),
    ) {
        Label(label, modifier = Modifier.weight(1f))
        Switch(checked, onCheckedChange = null)
    }
}

@Composable
internal fun WidgetHelp() {
    val context = LocalContext.current
    val manager = remember(context) { android.appwidget.AppWidgetManager.getInstance(context) }
    Page {
        Heading(stringResource(R.string.widget), display = true)
        Label(stringResource(R.string.widget_instructions))
        Label(stringResource(R.string.widget_behavior))
        if (manager.isRequestPinAppWidgetSupported) {
            Button({
                manager.requestPinAppWidget(android.content.ComponentName(context, com.buildnest.mydailyhadith.daily.HadithWidgetReceiver::class.java), null, null)
            }) { Text(stringResource(R.string.add_the_widget)) }
        }
    }
}

@Composable
internal fun AboutScreen(db: HadithDatabase, onLicense: (String, String) -> Unit) {
    val context = LocalContext.current
    var showNotice by rememberSaveable { mutableStateOf(false) }
    val metadata by produceState(emptyMap(), db) {
        value = withContext(Dispatchers.IO) {
            listOf("ar", "en", "fr").associateWith { lang ->
                listOf("version", "updated", "header").map { db.meta("source.$lang.$it").orEmpty() }
            }
        }
    }
    Page {
        Heading(stringResource(R.string.app_name), display = true)
        Label(stringResource(R.string.about_intro))
        Section(stringResource(R.string.source)) {
            Label(stringResource(R.string.about_source))
            Quiet("HadeethEnc.com", { openExternal(context, "https://hadeethenc.com") })
            for ((lang, values) in metadata) {
                val (version, updated, _) = values
                val resource = when (lang) {
                    "ar" -> R.string.arabic_data_updated
                    "en" -> R.string.english_data_updated
                    else -> R.string.french_data_updated
                }
                Label(stringResource(resource, version, updated), Type.caption, color = colors.inkMuted)
            }
            Quiet(stringResource(R.string.hadeethenc_s_notice), { showNotice = !showNotice })
            if (showNotice) SelectionContainer {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                    for ((_, values) in metadata) Source(values[2], ContentLanguage.en, Type.caption)
                }
            }
        }
        Section(stringResource(R.string.made_with_the_mydailyreminder_team)) {
            Label(stringResource(R.string.about_team))
            Quiet("mydailyreminder.ca", { openExternal(context, "https://mydailyreminder.ca") })
        }
        Section(stringResource(R.string.privacy_policy)) { Label(stringResource(R.string.about_privacy)) }
        Section(stringResource(R.string.fonts)) {
            val fonts = listOf(
                "Amiri" to "Amiri-OFL.txt", "Literata" to "Literata-OFL.txt",
                "Readex Pro" to "ReadexPro-OFL.txt", "Aref Ruqaa" to "ArefRuqaa-OFL.txt",
            )
            for ((name, file) in fonts) Quiet(name, { onLicense(name, file) })
            Label(stringResource(R.string.icon_font_credit), Type.caption, color = colors.inkMuted)
        }
        Label(stringResource(R.string.version, BuildConfig.VERSION_NAME), Type.caption, color = colors.inkMuted)
    }
}

@Composable
internal fun LicenseScreen(name: String, asset: String) {
    val context = LocalContext.current
    val license by produceState("", asset) {
        value = withContext(Dispatchers.IO) { context.assets.open(asset).bufferedReader().use { it.readText() } }
    }
    Page {
        Heading(name, display = true)
        Heading(stringResource(R.string.sil_open_font_license))
        SelectionContainer { Source(license, ContentLanguage.en, Type.caption) }
    }
}

@Composable
private fun Section(title: String, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(Spacing.space2)) {
        Heading(title)
        content()
    }
}
