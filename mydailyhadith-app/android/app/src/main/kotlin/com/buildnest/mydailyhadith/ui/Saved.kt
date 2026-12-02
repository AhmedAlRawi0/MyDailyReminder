package com.buildnest.mydailyhadith.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Menu
import androidx.compose.material.icons.outlined.MoreVert
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.SavedLibrary
import com.buildnest.mydailyhadith.core.takeScalars
import com.buildnest.mydailyhadith.data.HadithDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.abs
import kotlin.math.roundToInt

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun FolderPicker(
    hadithId: Int, library: SavedLibrary, change: ((SavedLibrary) -> SavedLibrary) -> Unit, close: () -> Unit,
) {
    var creating by remember { mutableStateOf(false) }
    ModalBottomSheet(onDismissRequest = close) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(Spacing.space4),
            verticalArrangement = Arrangement.spacedBy(Spacing.space2),
        ) {
            Heading(stringResource(R.string.add_to_folders))
            Label(stringResource(R.string.adding_a_hadith_to_a_folder_also_saves_it), Type.caption, color = colors.inkMuted)
            library.folders.forEach { folder ->
                val selected = hadithId in folder.hadithIds
                Row(
                    Modifier.fillMaxWidth().heightIn(min = Size.targetMin)
                        .toggleable(selected, role = Role.Checkbox) { include ->
                            change { it.setMembership(hadithId, folder.id, include) }
                        },
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Label(folder.name, modifier = Modifier.weight(1f))
                    Checkbox(checked = selected, onCheckedChange = null)
                }
            }
            Quiet(stringResource(R.string.new_folder), { creating = true })
            Button(close) { Text(stringResource(R.string.done)) }
        }
    }
    if (creating) FolderNameDialog(null, { creating = false }) { name ->
        val id = java.util.UUID.randomUUID().toString()
        change { it.createFolder(name, id).setMembership(hadithId, id, true) }
        creating = false
    }
}

@Composable
internal fun SavedScreen(
    db: HadithDatabase, language: ContentLanguage, library: SavedLibrary, folderId: String?,
    change: ((SavedLibrary) -> SavedLibrary) -> Unit, onFolder: (String) -> Unit, onReader: (List<Int>, Int) -> Unit,
    scroll: LazyListState = rememberLazyListState(), selectedHadith: Int? = null,
) {
    val folder = library.folders.firstOrNull { it.id == folderId }
    val ids = if (folderId == null) library.items.map { it.hadithId } else folder?.hadithIds.orEmpty()
    val summaries by produceState(emptyMap(), db, ids) {
        value = withContext(Dispatchers.IO) { db.summaries(ids) }
    }
    var creating by remember { mutableStateOf(false) }
    var renaming by remember { mutableStateOf<SavedLibrary.Folder?>(null) }
    var deleting by remember { mutableStateOf<SavedLibrary.Folder?>(null) }

    LazyColumn(
        Modifier.widthIn(max = ReadingMeasure.single).fillMaxSize(),
        state = scroll, contentPadding = PaddingValues(Spacing.space4),
        verticalArrangement = Arrangement.spacedBy(Spacing.space3),
    ) {
        item { Heading(folder?.name ?: stringResource(R.string.saved), display = true) }
        if (folderId == null) {
            item {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { Heading(stringResource(R.string.folders)) }
                    Quiet(stringResource(R.string.new_folder), { creating = true })
                }
            }
            items(library.folders, key = { it.id }) { entry ->
                val position = library.folders.indexOf(entry)
                SwipeActions(
                    start = stringResource(R.string.rename) to { renaming = entry },
                    end = stringResource(R.string.delete_folder) to { deleting = entry },
                ) {
                    FolderRow(
                        entry, canMoveUp = position > 0, canMoveDown = position < library.folders.lastIndex,
                        open = { onFolder(entry.id) }, rename = { renaming = entry }, delete = { deleting = entry },
                        move = { by -> change { it.moveFolder(entry.id, by) } },
                    )
                }
            }
            item {
                Heading(stringResource(R.string.hadiths))
                Label(pluralStringResource(R.plurals.saved_count, ids.size, ids.size), Type.caption, color = colors.inkMuted)
            }
        }
        if (ids.isEmpty()) item { Label(stringResource(if (folderId == null) R.string.saved_empty else R.string.folder_empty)) }
        items(ids, key = { it }) { id ->
            summaries[id]?.let { fields ->
                val remove = {
                    change { if (folderId == null) it.unsave(id) else it.setMembership(id, folderId, false) }
                }
                val title = stringResource(if (folderId == null) R.string.remove_from_saved else R.string.remove_from_folder)
                Column {
                    SwipeActions(end = title to remove) {
                        ResultRow(fields, language, isSelected = id == selectedHadith) { onReader(ids, ids.indexOf(id)) }
                    }
                    Quiet(title, remove)
                }
            }
        }
    }
    if (creating) FolderNameDialog(null, { creating = false }) { name ->
        change { it.createFolder(name) }
        creating = false
    }
    renaming?.let { selected ->
        FolderNameDialog(selected, { renaming = null }) { name ->
            change { it.renameFolder(selected.id, name) }
            renaming = null
        }
    }
    deleting?.let { selected ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Heading(stringResource(R.string.delete_folder)) },
            text = { Label(stringResource(R.string.delete_folder_message)) },
            dismissButton = { Quiet(stringResource(R.string.cancel), { deleting = null }) },
            confirmButton = {
                Quiet(stringResource(R.string.delete), {
                    change { it.deleteFolder(selected.id) }
                    deleting = null
                }, danger = true)
            },
        )
    }
}

@Composable
private fun SwipeActions(
    end: Pair<String, () -> Unit>,
    start: Pair<String, () -> Unit>? = null,
    content: @Composable () -> Unit,
) {
    val state = rememberSwipeToDismissBoxState()
    val scope = rememberCoroutineScope()
    SwipeToDismissBox(
        state = state,
        enableDismissFromStartToEnd = start != null,
        onDismiss = { direction ->
            when (direction) {
                SwipeToDismissBoxValue.StartToEnd -> start?.second?.invoke()
                SwipeToDismissBoxValue.EndToStart -> end.second()
                SwipeToDismissBoxValue.Settled -> Unit
            }
            scope.launch { state.reset() }
        },
        backgroundContent = {
            val forward = state.dismissDirection == SwipeToDismissBoxValue.StartToEnd
            val label = if (forward) start?.first.orEmpty() else end.first
            Box(
                Modifier.fillMaxSize().background(colors.paper).padding(Spacing.space4).clearAndSetSemantics {},
                contentAlignment = if (forward) Alignment.CenterStart else Alignment.CenterEnd,
            ) { Label(label, Type.label, color = if (forward) colors.lapis else colors.danger) }
        },
    ) { content() }
}

@Composable
private fun FolderRow(
    folder: SavedLibrary.Folder, canMoveUp: Boolean, canMoveDown: Boolean,
    open: () -> Unit, rename: () -> Unit, delete: () -> Unit, move: (Int) -> Unit,
) {
    var menu by remember { mutableStateOf(false) }
    val moveFolder by rememberUpdatedState(move)
    var rowHeight by remember { mutableIntStateOf(0) }
    val distance = rowHeight.coerceAtLeast(1).toFloat()
    CardPanel(Modifier.onSizeChanged { rowHeight = it.height }, compact = true) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(
                Modifier.weight(1f).heightIn(min = Size.targetMin).clickable(onClick = open),
                verticalArrangement = Arrangement.Center,
            ) {
                Label(folder.name, Type.headline)
                val count = folder.hadithIds.size
                Label(pluralStringResource(R.plurals.hadith_count, count, count), Type.caption, color = colors.inkMuted)
            }
            if (canMoveUp || canMoveDown) {
                Box(
                    Modifier.size(Size.targetMin).pointerInput(folder.id, distance) {
                        var movement = 0f
                        detectDragGesturesAfterLongPress(
                            onDragStart = { movement = 0f },
                            onDragEnd = { if (abs(movement) >= distance / 2f) moveFolder((movement / distance).roundToInt()) },
                        ) { change, drag ->
                            change.consume()
                            movement += drag.y
                        }
                    },
                    contentAlignment = Alignment.Center,
                ) { Icon(Icons.Outlined.Menu, null, tint = colors.inkMuted) }
            }
            Box {
                IconButton({ menu = true }) {
                    Icon(Icons.Outlined.MoreVert, stringResource(R.string.folder_options), tint = colors.lapis)
                }
                DropdownMenu(menu, { menu = false }) {
                    DropdownMenuItem({ Text(stringResource(R.string.rename)) }, {
                        menu = false
                        rename()
                    })
                    if (canMoveUp) DropdownMenuItem({ Text(stringResource(R.string.move_up)) }, {
                        menu = false
                        move(-1)
                    })
                    if (canMoveDown) DropdownMenuItem({ Text(stringResource(R.string.move_down)) }, {
                        menu = false
                        move(1)
                    })
                    DropdownMenuItem({ Label(stringResource(R.string.delete_folder), color = colors.danger) }, {
                        menu = false
                        delete()
                    })
                }
            }
        }
    }
}

@Composable
private fun FolderNameDialog(folder: SavedLibrary.Folder?, close: () -> Unit, submit: (String) -> Unit) {
    var name by rememberSaveable { mutableStateOf(folder?.name.orEmpty()) }
    AlertDialog(
        onDismissRequest = close,
        title = { Heading(stringResource(if (folder == null) R.string.new_folder else R.string.rename_folder)) },
        text = {
            OutlinedTextField(name, { name = it.takeScalars(SavedLibrary.maxFolderNameLength) },
                label = { Text(stringResource(R.string.name)) }, singleLine = true)
        },
        confirmButton = {
            TextButton({ submit(name) }, enabled = name.isNotBlank()) {
                Text(stringResource(if (folder == null) R.string.create else R.string.save))
            }
        },
        dismissButton = { Quiet(stringResource(R.string.cancel), close) },
    )
}

@Composable
internal fun Note(id: Int, library: SavedLibrary, change: ((SavedLibrary) -> SavedLibrary) -> Unit) {
    var editing by remember { mutableStateOf(false) }
    val stored = library.note(id)
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.space2)) {
        Divider()
        Heading(stringResource(R.string.your_note))
        if (stored.isNotEmpty()) Label(stored)
        Label(stringResource(R.string.note_privacy), Type.caption, color = colors.inkMuted)
        Quiet(stringResource(if (stored.isEmpty()) R.string.add_a_note else R.string.edit), { editing = true })
    }
    if (editing) {
        var note by rememberSaveable { mutableStateOf(stored) }
        AlertDialog(
            onDismissRequest = { editing = false },
            title = { Heading(stringResource(R.string.your_note)) },
            text = {
                OutlinedTextField(note, { note = it.takeScalars(SavedLibrary.maxNoteLength) },
                    label = { Text(stringResource(R.string.your_note)) }, maxLines = 6)
            },
            confirmButton = {
                Quiet(stringResource(R.string.save), {
                    change { it.setNote(id, note) }
                    editing = false
                })
            },
            dismissButton = { Quiet(stringResource(R.string.cancel), { editing = false }) },
        )
    }
}
