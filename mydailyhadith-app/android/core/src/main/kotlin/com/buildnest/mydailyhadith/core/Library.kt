package com.buildnest.mydailyhadith.core

import java.util.UUID
import kotlin.math.roundToInt
import kotlinx.serialization.Serializable

@Serializable
data class Settings(
    val textScale: Float = 1f,
    val showArabic: Boolean = true,
    val reminderEnabled: Boolean = false,
    val reminderMinutes: Int = 420,
    val appearance: Appearance = Appearance.system,
    val onboardingCompleted: Boolean = false,
    val translatedHadithsOnly: Boolean = true,
) {
    @Serializable
    enum class Appearance { system, day, night }

    fun requiredTranslation(language: ContentLanguage): ContentLanguage? =
        language.takeIf { translatedHadithsOnly && it != ContentLanguage.ar }

    fun normalized() = copy(
        textScale = if (textScale.isFinite()) (textScale.coerceIn(0.8f, 2f) * 10).roundToInt() / 10f else 1f,
        reminderMinutes = reminderMinutes.coerceIn(0, 1439),
    )
}

@Serializable
data class SavedLibrary(
    val items: List<Item> = emptyList(),
    val folders: List<Folder> = emptyList(),
) {
    @Serializable
    data class Item(val hadithId: Int, val note: String = "")

    @Serializable
    data class Folder(val id: String, val name: String, val hadithIds: List<Int> = emptyList())

    fun isSaved(id: Int) = items.any { it.hadithId == id }
    fun note(id: Int) = items.firstOrNull { it.hadithId == id }?.note.orEmpty()
    fun toggle(id: Int) = if (isSaved(id)) unsave(id) else save(id)

    private fun save(id: Int) = if (isSaved(id)) this else copy(items = listOf(Item(id)) + items)

    fun unsave(id: Int) = copy(
        items = items.filterNot { it.hadithId == id },
        folders = folders.map { it.copy(hadithIds = it.hadithIds - id) },
    )

    fun setNote(id: Int, note: String): SavedLibrary {
        val clean = note.trim().takeScalars(maxNoteLength)
        if (clean.isEmpty() && !isSaved(id)) return this
        val library = save(id)
        return library.copy(items = library.items.map { if (it.hadithId == id) it.copy(note = clean) else it })
    }

    fun createFolder(name: String, id: String = UUID.randomUUID().toString()): SavedLibrary {
        val clean = name.trim().takeScalars(maxFolderNameLength)
        return if (clean.isEmpty()) this else copy(folders = folders + Folder(id, clean))
    }

    fun renameFolder(id: String, name: String): SavedLibrary {
        val clean = name.trim().takeScalars(maxFolderNameLength)
        return if (clean.isEmpty()) this else copy(folders = folders.map { if (it.id == id) it.copy(name = clean) else it })
    }

    fun deleteFolder(id: String) = copy(folders = folders.filterNot { it.id == id })

    fun moveFolder(id: String, by: Int): SavedLibrary {
        val index = folders.indexOfFirst { it.id == id }
        if (index < 0) return this
        val target = (index + by).coerceIn(folders.indices)
        if (target == index) return this
        val reordered = folders.toMutableList()
        reordered.add(target, reordered.removeAt(index))
        return copy(folders = reordered)
    }

    fun setMembership(hadithId: Int, folderId: String, included: Boolean): SavedLibrary {
        if (folders.none { it.id == folderId }) return this
        val library = if (included) save(hadithId) else this
        return library.copy(folders = folders.map { folder ->
            if (folder.id != folderId) folder
            else if (included && hadithId in folder.hadithIds) folder
            else folder.copy(hadithIds = if (included) listOf(hadithId) + folder.hadithIds else folder.hadithIds - hadithId)
        })
    }

    companion object {
        const val maxNoteLength = 2000
        const val maxFolderNameLength = 60
    }
}

fun String.takeScalars(max: Int) = substring(0, offsetByCodePoints(0, minOf(scalarCount(), max)))
