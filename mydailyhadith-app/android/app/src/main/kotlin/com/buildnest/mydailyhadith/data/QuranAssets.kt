package com.buildnest.mydailyhadith.data

import android.content.Context
import com.buildnest.mydailyhadith.core.QuranEdition
import com.buildnest.mydailyhadith.core.Settings
import kotlinx.serialization.Serializable

@Serializable
internal data class QuranProgress(
    val position: Int = 0,
    val appearance: Settings.Appearance = Settings.Appearance.system,
)

internal class QuranAssets(private val context: Context) {
    val vectors by lazy { QuranVectorStore(context.assets) }

    val edition: QuranEdition by lazy {
        context.assets.open("quran.json").bufferedReader().use {
            localJson.decodeFromString<QuranEdition>(it.readText())
        }.also { require(it.pages.size == 604 && it.layout.size == it.pages.size) }
    }
}
