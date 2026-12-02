package com.buildnest.mydailyhadith.data

import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.util.AtomicFile
import com.buildnest.mydailyhadith.core.*
import java.io.File
import kotlinx.serialization.Serializable

internal data class Topic(
    val id: Int,
    val parentId: Int?,
    val titles: Map<ContentLanguage, String>,
    val count: Int,
    val englishCount: Int,
    val frenchCount: Int,
) {
    fun count(requiring: ContentLanguage?) = when (requiring) {
        ContentLanguage.en -> englishCount
        ContentLanguage.fr -> frenchCount
        else -> count
    }

    fun title(language: ContentLanguage): Pair<String, ContentLanguage>? =
        sequenceOf(language, ContentLanguage.en, ContentLanguage.ar).firstNotNullOfOrNull { l ->
            titles[l]?.takeIf(DisplayText::hasContent)?.let { it to l }
        }
}

internal data class Summary(val title: String, val grade: String, val takhrij: String)
@Serializable
internal data class SearchFilters(
    val grades: Set<GradeClass> = emptySet(),
    val collections: Set<HadithCollection> = emptySet(),
    val topicId: Int? = null,
) {
    val active get() = grades.isNotEmpty() || collections.isNotEmpty() || topicId != null
}

internal class HadithDatabase private constructor(private val db: SQLiteDatabase) {
    val order = rows("SELECT hadith_id FROM daily_order ORDER BY position") { getInt(0) }
    private val positions = order.withIndex().associate { it.value to it.index }
    private val english by lazy { rows("SELECT id FROM hadith WHERE has_en = 1") { getInt(0) }.toSet() }
    private val french = rows("SELECT id FROM hadith WHERE has_fr = 1") { getInt(0) }.toSet()
    val topics = rows(
        """SELECT t.id, t.parent_id, t.title_ar, t.title_en, t.title_fr, COUNT(*), SUM(h.has_en), SUM(h.has_fr)
           FROM topic t JOIN hadith_topic ht ON ht.topic_id = t.id
           JOIN hadith h ON h.id = ht.hadith_id GROUP BY t.id ORDER BY t.id""",
    ) {
        Topic(getInt(0), if (isNull(1)) null else getInt(1), topicTitles(), getInt(5), getInt(6), getInt(7))
    }

    fun dailyOrder(language: ContentLanguage) = if (language == ContentLanguage.fr) order.filter(french::contains) else order

    fun hadith(id: Int): HadithRecord? {
        val fields = rows(
            """SELECT lang, title, hadith_text, explanation, benefits, grade, takhrij, link
               FROM hadith_text WHERE hadith_id = ?""",
            id.toString(),
        ) {
            ContentLanguage.valueOf(getString(0)) to HadithFields(
                getString(1), getString(2), getString(3), getString(4), getString(5), getString(6), getString(7),
            )
        }.toMap()
        return if (fields.isEmpty()) null else HadithRecord(id, fields)
    }

    fun allIDs() = rows("SELECT id FROM hadith ORDER BY id") { getInt(0) }

    fun meta(key: String) = rows("SELECT value FROM meta WHERE key = ?", key) { getString(0) }.firstOrNull()

    fun summaries(ids: List<Int>): Map<Int, Map<ContentLanguage, Summary>> {
        val result = mutableMapOf<Int, MutableMap<ContentLanguage, Summary>>()
        for (batch in ids.chunked(400)) {
            val placeholders = batch.joinToString(",") { "?" }
            rows(
                "SELECT hadith_id, lang, title, grade, takhrij FROM hadith_text WHERE hadith_id IN ($placeholders)",
                *batch.map(Int::toString).toTypedArray(),
            ) {
                result.getOrPut(getInt(0), ::mutableMapOf)[ContentLanguage.valueOf(getString(1))] =
                    Summary(getString(2), getString(3), getString(4))
            }
        }
        return result
    }

    fun topicIds(topic: Int) = rows(
        "SELECT hadith_id FROM hadith_topic WHERE topic_id = ? ORDER BY hadith_id", topic.toString(),
    ) { getInt(0) }

    fun translationMatches(ordered: List<Int>, requiring: ContentLanguage?) = TranslationMatches.filter(
        ordered, when (requiring) {
            ContentLanguage.en -> english
            ContentLanguage.fr -> french
            else -> null
        },
    )

    fun topicsFor(id: Int): List<Topic> {
        val ids = rows(
            """SELECT ht.topic_id FROM hadith_topic ht
               WHERE ht.hadith_id = ?1 AND NOT EXISTS (
                 SELECT 1 FROM topic c JOIN hadith_topic hc ON hc.topic_id = c.id AND hc.hadith_id = ?1
                 WHERE c.parent_id = ht.topic_id
               )""",
            id.toString(),
        ) { getInt(0) }.toSet()
        return topics.filter { it.id in ids }
    }

    fun search(query: SearchQuery, language: ContentLanguage, filters: SearchFilters): List<Int> {
        val ranks = mutableMapOf<Int, Int>()
        val expression = query.matchExpression()
        if (expression != null) {
            val matches = matches(expression, language)
            for (id in matches) ranks[id] = 4
            for ((rank, column) in listOf("title", "body", "notes", "takhrij").withIndex().reversed()) {
                for (id in matches(checkNotNull(query.matchExpression(column)), language)) {
                    if (id in ranks) ranks[id] = rank
                }
            }
        } else if (filters.active) {
            for (id in rows("SELECT id FROM hadith") { getInt(0) }) ranks[id] = 0
        }

        if (filters.grades.isNotEmpty()) {
            val grades = filters.grades.map(GradeClass::name)
            ranks.keys.retainAll(filtered("SELECT id FROM hadith WHERE grade_class", grades))
        }
        if (filters.collections.isNotEmpty()) {
            val collections = filters.collections.map(HadithCollection::name)
            ranks.keys.retainAll(filtered("SELECT hadith_id FROM hadith_collection WHERE collection", collections))
        }
        filters.topicId?.let { ranks.keys.retainAll(topicIds(it).toSet()) }
        val ordered = SearchRanking.ordered(ranks, positions)
        val number = query.hadithNumber?.takeIf { id ->
            rows("SELECT 1 FROM hadith WHERE id = ?", id.toString()) { getInt(0) }.isNotEmpty()
        }
        return if (number == null) ordered else listOf(number) + (ordered - number)
    }

    // Android rawQuery binds selection arguments as text. The docid expression has no affinity.
    private fun matches(expression: String, language: ContentLanguage): Set<Int> = rows(
        "SELECT docid FROM search WHERE search MATCH ? AND docid % 4 IN (0, CAST(? AS INTEGER))",
        expression, language.indexCode.toString(),
    ) { getInt(0) / 4 }.toSet()

    private fun filtered(sql: String, args: List<String>): Set<Int> {
        val placeholders = args.joinToString(",") { "?" }
        return rows("$sql IN ($placeholders)", *args.toTypedArray()) { getInt(0) }.toSet()
    }

    private fun Cursor.topicTitles() = buildMap {
        ContentLanguage.entries.forEachIndexed { index, language -> getString(index + 2)?.let { put(language, it) } }
    }

    private fun <T> rows(sql: String, vararg arguments: String, read: Cursor.() -> T): List<T> =
        db.rawQuery(sql, arguments).use { cursor -> buildList { while (cursor.moveToNext()) add(cursor.read()) } }

    companion object {
        fun open(context: Context): HadithDatabase {
            val manifest = context.assets.open("MANIFEST.json").bufferedReader().use { it.readText() }
            val version = org.json.JSONObject(manifest).getString("databaseSHA256")
            require(version.length == 64 && version.all { it in '0'..'9' || it in 'a'..'f' })
            val directory = File(context.noBackupFilesDir, "source").apply { mkdirs() }
            val installed = File(directory, "$version.sqlite")
            if (!installed.exists()) {
                val file = AtomicFile(installed)
                val output = file.startWrite()
                try {
                    context.assets.open("hadith.sqlite").use { it.copyTo(output) }
                    file.finishWrite(output)
                } catch (error: Exception) {
                    file.failWrite(output)
                    throw error
                }
            }
            val db = SQLiteDatabase.openDatabase(installed.path, null, SQLiteDatabase.OPEN_READONLY)
            return try {
                HadithDatabase(db).also {
                    directory.listFiles()?.filter { path -> path != installed && path.extension == "sqlite" }
                        ?.forEach(File::delete)
                }
            } catch (error: Exception) {
                db.close()
                throw error
            }
        }
    }
}
