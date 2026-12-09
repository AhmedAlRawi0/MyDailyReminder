package com.buildnest.mydailyhadith.data

import android.content.res.AssetManager
import android.graphics.Path
import android.util.LruCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.asComposePath
import java.io.ByteArrayInputStream
import java.io.DataInputStream
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.channels.FileChannel
import java.util.zip.InflaterInputStream
import kotlin.math.abs

internal class QuranVectorPage(
    val paths: List<androidx.compose.ui.graphics.Path>,
    val regions: List<Region>,
) {
    data class Region(val ayah: Int, val bounds: Rect) {
        fun distanceSquared(point: Offset): Float {
            val x = maxOf(bounds.left - point.x, 0f, point.x - bounds.right)
            val y = maxOf(bounds.top - point.y, 0f, point.y - bounds.bottom)
            return x * x + y * y
        }
    }

    fun ayahAt(point: Offset): Int? = regions.minWithOrNull(
        compareBy<Region> { it.distanceSquared(point) }.thenBy { abs(it.bounds.center.y - point.y) }
    )?.takeIf { it.distanceSquared(point) <= 36f }?.ayah

    companion object {
        const val WIDTH = 345f
        const val HEIGHT = 550f
    }
}

/** Random access to the same offline 1441H page artwork used on iOS. */
internal class QuranVectorStore(assets: AssetManager) {
    private val data: ByteBuffer = assets.openFd("madani.vector").use { asset ->
        asset.createInputStream().use { stream ->
            stream.channel.map(FileChannel.MapMode.READ_ONLY, asset.startOffset, asset.length)
        }
    }
    private val offsets: IntArray
    private val cache = LruCache<Int, QuranVectorPage>(8)

    init {
        val buffer = data.duplicate()
        val magic = ByteArray(8)
        valid(buffer.capacity() >= HEADER_SIZE)
        buffer.get(magic)
        valid(magic.contentEquals("MDHVEC01".encodeToByteArray()))
        offsets = IntArray(PAGE_COUNT + 1) { buffer.int }
        valid(offsets.first() == 0 && offsets.last() == data.capacity() - HEADER_SIZE &&
            (0 until PAGE_COUNT).all { offsets[it + 1] - offsets[it] > 4 })
    }

    fun page(index: Int): QuranVectorPage {
        valid(index in 0 until PAGE_COUNT)
        cache.get(index)?.let { return it }
        val buffer = data.duplicate()
        buffer.position(HEADER_SIZE + offsets[index])
        val length = buffer.int
        valid(length in 1..2_000_000)
        val compressed = ByteArray(offsets[index + 1] - offsets[index] - 4)
        buffer.get(compressed)
        val body = ByteArray(length)
        DataInputStream(InflaterInputStream(ByteArrayInputStream(compressed))).use { input ->
            input.readFully(body)
            valid(input.read() == -1)
        }
        return decode(ByteBuffer.wrap(body)).also { cache.put(index, it) }
    }

    private fun decode(input: ByteBuffer): QuranVectorPage {
        val count = input.uint16()
        val pathCount = input.uint16()
        val regions = List(count) {
            val ayah = input.uint16()
            val box = Rect(input.uint16() / 100f, input.uint16() / 100f,
                input.uint16() / 100f, input.uint16() / 100f)
            QuranVectorPage.Region(ayah, box)
        }
        val paths = List(pathCount) { path(input).asComposePath() }
        valid(regions.isNotEmpty() && paths.isNotEmpty() && !input.hasRemaining())
        return QuranVectorPage(paths, regions)
    }

    private fun path(input: ByteBuffer): Path {
        val count = input.int
        valid(count in 1..input.remaining())
        val path = Path().apply { fillType = Path.FillType.EVEN_ODD }
        var x = 0
        var y = 0
        fun point(): Offset {
            x += input.delta()
            y += input.delta()
            return Offset(x / 1000f, y / 1000f)
        }
        repeat(count) {
            when (input.get().toInt()) {
                0 -> point().let { path.moveTo(it.x, it.y) }
                1 -> point().let { path.lineTo(it.x, it.y) }
                2 -> {
                    val control = point()
                    val end = point()
                    path.quadTo(control.x, control.y, end.x, end.y)
                }
                3 -> {
                    val a = point()
                    val b = point()
                    val end = point()
                    path.cubicTo(a.x, a.y, b.x, b.y, end.x, end.y)
                }
                4 -> path.close()
                else -> throw IOException("Unknown Madani vector command")
            }
        }
        return path
    }

    private fun ByteBuffer.uint16(): Int = short.toInt() and 0xffff

    private fun ByteBuffer.delta(): Int {
        var value = 0
        for (shift in 0..21 step 7) {
            val byte = get().toInt() and 255
            value = value or ((byte and 127) shl shift)
            if (byte < 128) return (value ushr 1) xor -(value and 1)
        }
        throw IOException("Invalid Madani vector coordinate")
    }

    private fun valid(test: Boolean) {
        if (!test) throw IOException("Invalid Madani vector pack")
    }

    private companion object {
        const val PAGE_COUNT = 604
        const val HEADER_SIZE = 8 + (PAGE_COUNT + 1) * 4
    }
}
