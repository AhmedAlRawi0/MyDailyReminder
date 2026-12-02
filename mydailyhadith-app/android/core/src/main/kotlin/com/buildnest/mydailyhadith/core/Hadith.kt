package com.buildnest.mydailyhadith.core

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

enum class ContentLanguage(val indexCode: Int) {
    ar(0), en(1), fr(2);

    companion object {
        fun fromLanguageTag(language: String) = entries.firstOrNull { it.name == language } ?: en
    }
}

@Serializable
enum class GradeClass { authentic, good, detailed }

class GradeClassTable(json: String) {
    @Serializable
    private data class Entry(@SerialName("grade_ar") val grade: String, @SerialName("class") val value: GradeClass)
    @Serializable
    private data class File(val classes: List<Entry>)

    private val classes = format.decodeFromString<File>(json)
        .classes.asReversed().associate { it.grade to it.value }

    fun gradeClass(grade: String) = classes.getValue(grade)

    private companion object {
        val format = Json { ignoreUnknownKeys = true }
    }
}

@Serializable
data class HadithFields(
    val title: String,
    @SerialName("hadith_text") val text: String,
    val explanation: String,
    val benefits: String,
    val grade: String,
    val takhrij: String,
    val link: String? = null,
)

data class Translation<T>(val fields: T, val language: ContentLanguage, val isFallback: Boolean)

fun <T> Map<ContentLanguage, T>.translation(language: ContentLanguage): Translation<T>? {
    if (language == ContentLanguage.ar) return null
    return get(language)?.let { Translation(it, language, false) }
        ?: get(ContentLanguage.en)?.let { Translation(it, ContentLanguage.en, language == ContentLanguage.fr) }
}

data class HadithRecord(val id: Int, val fields: Map<ContentLanguage, HadithFields>) {
    val arabic get() = fields[ContentLanguage.ar]
    fun translation(language: ContentLanguage) = fields.translation(language)
    fun showsArabic(language: ContentLanguage, preference: Boolean) =
        language == ContentLanguage.ar || preference || translation(language) == null

    fun source(language: ContentLanguage) = translation(language)?.fields ?: arabic
    fun link(language: ContentLanguage) = source(language)?.link ?: fields[ContentLanguage.en]?.link

    fun reference(language: ContentLanguage) = ReferenceText.copy(
        arabic?.text, translation(language)?.fields?.text,
        source(language)?.grade.orEmpty(), source(language)?.takhrij.orEmpty(), link(language),
    )
}

enum class HadithCollection(val ar: String, val en: String, val fr: String) {
    bukhari("البخاري", "Bukhari", "Al-Bukhârî"),
    muslim("مسلم", "Muslim", "Muslim"),
    abuDawud("أبو داود", "Abu Daoud", "Abû Dâwud"),
    tirmidhi("الترمذي", "At-Termedhy", "At-Tirmidhî"),
    nasai("النسائي", "An-Nasaa’i", "An-Nassâ'î"),
    ibnMajah("ابن ماجه", "Ibn Majah", "Ibn Mâjah"),
    ahmad("أحمد", "Ahmad", "Aḥmad"),
    malik("مالك", "Maalik", "Mâlik"),
    darimi("الدارمي", "Ad-Daarimi", "Ad-Dârimî");

    fun label(language: ContentLanguage) = when (language) {
        ContentLanguage.ar -> ar
        ContentLanguage.en -> en
        ContentLanguage.fr -> fr
    }

    companion object {
        private val singles = entries.filterNot { ' ' in it.ar }.associateBy { TextNormalizer.normalize(it.ar) }
        private val doubles = mapOf(
            "متفق عليه" to listOf(bukhari, muslim), "متفق عليها" to listOf(bukhari, muslim),
            abuDawud.ar to listOf(abuDawud), "أبي داود" to listOf(abuDawud), ibnMajah.ar to listOf(ibnMajah),
        ).mapKeys { TextNormalizer.normalize(it.key) }
        private val firstWords = doubles.keys.map { it.substringBefore(' ') }.toSet()
        private val prefixes = listOf("و", "ل", "ول")
        private val ibn = TextNormalizer.normalize("بن")

        fun detect(takhrijAr: String): List<HadithCollection> {
            val words = SearchQuery.words(takhrijAr)
            val found = mutableSetOf<HadithCollection>()
            words.forEachIndexed { index, word ->
                bare(word, singles.keys)?.let(singles::get)?.let {
                    if (it != malik || words.getOrNull(index - 1) != ibn) found.add(it)
                }
                val next = words.getOrNull(index + 1)
                val first = bare(word, firstWords)
                if (next != null && first != null) found.addAll(doubles["$first $next"].orEmpty())
            }
            return entries.filter(found::contains)
        }

        private fun bare(word: String, names: Set<String>): String? {
            if (word in names) return word
            return prefixes.firstNotNullOfOrNull { prefix ->
                word.removePrefix(prefix).takeIf { word.startsWith(prefix) && it in names }
            }
        }
    }
}

object ReferenceText {
    fun copy(arabic: String?, translation: String?, grade: String, takhrij: String, link: String?): String {
        val blocks = listOfNotNull(arabic, translation).filter(DisplayText::hasContent)
        val source = listOf(grade, takhrij).map(DisplayText::unwrapped).filter(DisplayText::hasContent).joinToString(" — ")
        val tail = listOfNotNull(
            source.takeIf(String::isNotEmpty),
            link?.takeIf(DisplayText::hasContent)?.let { "HadeethEnc.com: $it" },
        ).joinToString("\n")
        return (blocks + listOfNotNull(tail.takeIf(String::isNotEmpty))).joinToString("\n\n")
    }
}

object ShareImageRule {
    const val width = 360
    const val minHeight = 450
    const val maxHeight = 640
    val scales = listOf(1f, 0.9f, 0.8f)
    fun scale(measuringHeight: (Float) -> Float) = scales.firstOrNull { measuringHeight(it) <= maxHeight }
}
