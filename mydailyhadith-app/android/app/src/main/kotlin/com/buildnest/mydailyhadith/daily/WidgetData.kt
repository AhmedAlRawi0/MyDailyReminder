package com.buildnest.mydailyhadith.daily

import android.content.Context
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.data.localJson
import kotlinx.serialization.Serializable

@Serializable
internal data class PoolEntry(val id: Int)

@Serializable
internal data class LanguagePool(val order: List<Int>, val pools: Map<String, List<PoolEntry>>)

@Serializable
internal data class WidgetRecord(val title: String, val grade: String, val takhrij: String)

@Serializable
internal data class WidgetData(
    val languages: Map<ContentLanguage, LanguagePool>,
    val records: Map<Int, Map<ContentLanguage, WidgetRecord>>,
) {
    companion object {
        @Volatile private var cached: WidgetData? = null

        fun get(context: Context): WidgetData = cached ?: synchronized(this) {
            cached ?: context.assets.open("widget-pool.json").bufferedReader().use {
                localJson.decodeFromString<WidgetData>(it.readText())
            }.also { cached = it }
        }
    }
}
