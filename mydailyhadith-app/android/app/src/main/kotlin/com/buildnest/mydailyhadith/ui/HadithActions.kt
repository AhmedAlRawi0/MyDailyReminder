package com.buildnest.mydailyhadith.ui

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.widget.Toast
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.HadithRecord
import com.buildnest.mydailyhadith.core.SavedLibrary
import com.buildnest.mydailyhadith.share.ShareCard
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun HadithActions(
    record: HadithRecord, language: ContentLanguage, showArabic: Boolean, saved: SavedLibrary,
    changeSaved: ((SavedLibrary) -> SavedLibrary) -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var showFolders by remember(record.id) { mutableStateOf(false) }
    var showShare by remember(record.id) { mutableStateOf(false) }
    var shareBusy by remember(record.id) { mutableStateOf(false) }
    var card by remember(record.id, language, showArabic) { mutableStateOf<ShareCard?>(null) }
    val isSaved = saved.isSaved(record.id)
    val copyLabel = stringResource(R.string.copy_with_reference)

    fun openShare() {
        if (shareBusy) return
        scope.launch {
            shareBusy = true
            try {
                card = withContext(Dispatchers.Default) { ShareCard.fitting(context, record, language, showArabic) }
                showShare = true
            } finally {
                shareBusy = false
            }
        }
    }

    val entries = listOf(
        Action(
            stringResource(if (isSaved) R.string.saved_action else R.string.save),
            stringResource(if (isSaved) R.string.remove_from_saved else R.string.save),
            icon = if (isSaved) R.drawable.ic_bookmark_filled else R.drawable.ic_bookmark,
        ) { changeSaved { it.toggle(record.id) } },
        Action(stringResource(R.string.folders), icon = R.drawable.ic_folder) { showFolders = true },
        Action(stringResource(R.string.copy), copyLabel, icon = R.drawable.ic_copy) {
            context.getSystemService(ClipboardManager::class.java)
                .setPrimaryClip(ClipData.newPlainText(copyLabel, record.reference(language)))
            if (android.os.Build.VERSION.SDK_INT < 33) Toast.makeText(context, R.string.copied_with_reference, Toast.LENGTH_SHORT).show()
        },
        Action(stringResource(R.string.share), vector = Icons.Outlined.Share, click = ::openShare),
    )
    if (LocalDensity.current.fontScale >= 1.5f) {
        Column(Modifier.fillMaxWidth()) { entries.forEach { ActionButton(it, Modifier.fillMaxWidth(), stacked = true) } }
    } else {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(Spacing.space1)) {
            entries.forEach { ActionButton(it, Modifier.weight(1f), stacked = false) }
        }
    }

    if (showFolders) FolderPicker(record.id, saved, changeSaved) { showFolders = false }
    if (showShare) ModalBottomSheet(onDismissRequest = { showShare = false }) {
        fun share(intent: Intent) {
            showShare = false
            context.startActivity(Intent.createChooser(intent, null))
        }

        Column(Modifier.fillMaxWidth().padding(Spacing.space4).verticalScroll(rememberScrollState())) {
            Heading(stringResource(R.string.share))
            card?.let { fitting ->
                Quiet(stringResource(R.string.share_as_image), {
                    scope.launch {
                        try {
                            share(withContext(Dispatchers.IO) { fitting.write(context) })
                        } catch (_: java.io.IOException) {
                            Toast.makeText(context, R.string.share_image_failed, Toast.LENGTH_SHORT).show()
                        }
                    }
                })
            }
            Quiet(stringResource(R.string.share_as_text), {
                share(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, record.reference(language)))
            })
            record.link(language)?.let { link ->
                Quiet(stringResource(R.string.share_hadeethenc_link), {
                    share(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, link))
                })
            }
        }
    }
}

private data class Action(
    val label: String, val accessible: String = label, val icon: Int? = null,
    val vector: ImageVector? = null, val click: () -> Unit,
)

@Composable
private fun ActionButton(action: Action, modifier: Modifier, stacked: Boolean) {
    Column(
        modifier.heightIn(min = Size.targetMin).clickable(onClick = action.click)
            .clearAndSetSemantics { contentDescription = action.accessible; onClick { action.click(); true } }
            .padding(vertical = Spacing.space1),
        horizontalAlignment = if (stacked) Alignment.Start else Alignment.CenterHorizontally,
    ) {
        if (stacked) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                ActionIcon(action)
                Label(action.label, Type.body, color = colors.lapis)
            }
        } else {
            ActionIcon(action)
            Label(action.label, Type.caption, color = colors.lapis)
        }
    }
}

@Composable
private fun ActionIcon(action: Action) {
    val modifier = Modifier.size(Spacing.space5)
    action.vector?.let { Icon(it, null, modifier, tint = colors.lapis) }
    action.icon?.let { Icon(painterResource(it), null, modifier, tint = colors.lapis) }
}
