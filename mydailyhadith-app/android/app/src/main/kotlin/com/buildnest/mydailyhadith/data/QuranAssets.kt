package com.buildnest.mydailyhadith.data

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import com.buildnest.mydailyhadith.core.QuranEdition
import java.io.DataInputStream
import java.io.IOException
import java.nio.ByteBuffer
import kotlinx.serialization.Serializable

@Serializable
internal data class QuranProgress(
    val position: Int = 0,
    val printed: Boolean = false,
    val textScale: Float = 1f,
)

internal class QuranAssets(private val context: Context) {
    val edition: QuranEdition by lazy {
        context.assets.open("quran.json").bufferedReader().use {
            localJson.decodeFromString<QuranEdition>(it.readText())
        }
    }

    private val offsets: IntArray? by lazy {
        context.assets.open("madani.mushaf").use { stream ->
            val input = DataInputStream(stream)
            IntArray(edition.pages.size + 1) { input.readInt() }
        }.takeIf { table ->
            table.first() == 0 && (1 until table.size).all { table[it] > table[it - 1] }
        }
    }

    fun image(page: Int): Bitmap? = try {
        val asset = context.assets.openFd("madani.mushaf")
        asset.createInputStream().use { stream ->
            val offsets = offsets ?: return@use null
            if (page !in 0 until offsets.lastIndex) return@use null
            val start = offsets[page]
            val size = offsets[page + 1] - start
            val header = offsets.size * Int.SIZE_BYTES
            if (header.toLong() + offsets.last() != asset.length) return@use null
            val buffer = ByteBuffer.allocate(size)
            val position = asset.startOffset + header + start
            while (buffer.hasRemaining()) {
                if (stream.channel.read(buffer, position + buffer.position()) <= 0) return@use null
            }
            BitmapFactory.decodeByteArray(buffer.array(), 0, size)
        }
    } catch (_: IOException) {
        null
    }
}
