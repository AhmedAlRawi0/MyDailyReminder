package com.buildnest.mydailyhadith.data

import android.app.Application
import android.app.LocaleManager
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import java.util.Locale
import android.util.AtomicFile
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.SavedLibrary
import com.buildnest.mydailyhadith.core.Settings
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json

internal val localJson = Json { ignoreUnknownKeys = true; encodeDefaults = true; coerceInputValues = true }

internal fun interfaceLocale(context: Context): Locale {
    val deviceLocales = context.resources.configuration.locales
    val locales = if (Build.VERSION.SDK_INT >= 33) {
        val manager = context.getSystemService(LocaleManager::class.java)
        val app = manager.applicationLocales
        val system = manager.systemLocales
        if (app.isEmpty) system else {
            val chosen = app[0]
            return if (chosen.country.isEmpty()) {
                (0 until system.size()).map(system::get)
                    .firstOrNull { it.language == chosen.language && it.country.isNotEmpty() } ?: chosen
            } else chosen
        }
    } else deviceLocales
    return (0 until locales.size()).map(locales::get).firstOrNull { it.language in setOf("ar", "en", "fr") }
        ?: Locale.ENGLISH
}

internal fun localizedContext(context: Context): Context {
    val config = Configuration(context.resources.configuration)
    config.setLocale(interfaceLocale(context))
    return context.createConfigurationContext(config)
}

internal fun contentLanguage(context: Context) = ContentLanguage.fromLanguageTag(interfaceLocale(context).language)

internal class AppRepository private constructor(context: Application) {
    val database by lazy { HadithDatabase.open(context) }
    val quran by lazy { QuranAssets(context) }
    private val quranFile = AtomicFile(File(context.noBackupFilesDir, "quran-progress.json"))
    private val mutableQuran by lazy { MutableStateFlow(quranFile.load(QuranProgress())) }
    val quranProgress by lazy { mutableQuran.asStateFlow() }

    @Synchronized
    fun changeQuranProgress(change: (QuranProgress) -> QuranProgress) {
        val next = change(mutableQuran.value)
        if (next != mutableQuran.value) {
            quranFile.save(next)
            mutableQuran.value = next
        }
    }
    private val settingsFile = AtomicFile(File(context.noBackupFilesDir, "settings.json"))
    private val savedFile = AtomicFile(File(context.noBackupFilesDir, "saved.json"))
    private val mutableSettings = MutableStateFlow(settingsFile.load(Settings()).normalized())
    val settings = mutableSettings.asStateFlow()
    private val mutableSaved by lazy { MutableStateFlow(savedFile.load(SavedLibrary())) }
    val saved by lazy { mutableSaved.asStateFlow() }

    @Synchronized
    fun changeSettings(change: (Settings) -> Settings) {
        val state = change(settings.value).normalized()
        if (state != settings.value) {
            settingsFile.save(state)
            mutableSettings.value = state
        }
    }

    @Synchronized
    fun changeSaved(change: (SavedLibrary) -> SavedLibrary) {
        val state = change(saved.value)
        if (state != saved.value) {
            savedFile.save(state)
            mutableSaved.value = state
        }
    }

    companion object {
        @Volatile private var instance: AppRepository? = null
        fun get(context: Context) = instance ?: synchronized(this) {
            instance ?: AppRepository(context.applicationContext as Application).also { instance = it }
        }
    }
}

private inline fun <reified T> AtomicFile.load(default: T): T = try {
    localJson.decodeFromString<T>(readFully().decodeToString())
} catch (_: FileNotFoundException) {
    default
} catch (_: SerializationException) {
    default
} catch (_: IOException) {
    default
}

private inline fun <reified T> AtomicFile.save(value: T) {
    val bytes = localJson.encodeToString(value).encodeToByteArray()
    val stream = startWrite()
    try {
        stream.write(bytes)
        finishWrite(stream)
    } catch (error: IOException) {
        failWrite(stream)
        throw error
    }
}
