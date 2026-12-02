package com.buildnest.mydailyhadith.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.KeyboardArrowRight
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.selected
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.*
import com.buildnest.mydailyhadith.data.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

private data class SearchResults(val matches: TranslationMatches, val summaries: Map<Int, Map<ContentLanguage, Summary>>) {
    val ids get() = matches.ids
}

@OptIn(ExperimentalLayoutApi::class, ExperimentalMaterial3Api::class)
@Composable
internal fun SearchScreen(
    db: HadithDatabase, language: ContentLanguage, text: String, onText: (String) -> Unit,
    filters: SearchFilters, onFilters: (SearchFilters) -> Unit, requiredTranslation: ContentLanguage?,
    onTopic: (Int) -> Unit, onReader: (List<Int>, Int) -> Unit,
    scroll: LazyListState, selectedHadith: Int? = null,
) {
    val query = remember(text) { SearchQuery.parse(text) }
    val active = !query.isEmpty || filters.active
    val focus = LocalFocusManager.current
    var showFilters by remember { mutableStateOf(false) }
    val topic = db.topics.firstOrNull { it.id == filters.topicId }
    var showUntranslated by rememberSaveable(text, filters, language, requiredTranslation) { mutableStateOf(false) }
    val requiring = requiredTranslation.takeUnless { showUntranslated }
    var results by remember(text, filters, language, requiring, db) { mutableStateOf<SearchResults?>(null) }
    LaunchedEffect(db, language, query, filters, requiring) {
        if (active) {
            if (!query.isEmpty) delay(200)
            results = withContext(Dispatchers.IO) {
                val matches = db.translationMatches(db.search(query, language, filters), requiring)
                SearchResults(matches, db.summaries(matches.ids))
            }
        }
    }

    LazyColumn(
        modifier = Modifier.widthIn(max = ReadingMeasure.single).fillMaxSize(),
        state = scroll,
        contentPadding = PaddingValues(Spacing.space4),
        verticalArrangement = Arrangement.spacedBy(Spacing.space3),
    ) {
        item { Heading(stringResource(R.string.search), display = true) }
        item {
            OutlinedTextField(
                value = text,
                onValueChange = onText,
                modifier = Modifier.fillMaxWidth(),
                label = { Label(stringResource(R.string.search_hadith), Type.caption) },
                placeholder = { Label(stringResource(R.string.search_placeholder), Type.body, color = colors.inkMuted) },
                leadingIcon = { Icon(Icons.Outlined.Search, null) },
                trailingIcon = if (text.isNotEmpty()) {
                    { IconButton({ onText("") }) { Icon(Icons.Outlined.Close, stringResource(R.string.clear)) } }
                } else null,
                singleLine = true,
                shape = RoundedCornerShape(Radius.radiusSm),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedContainerColor = colors.surfaceSunk, unfocusedContainerColor = colors.surfaceSunk,
                ),
            )
            FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                AssistChip(
                    onClick = { focus.clearFocus(); showFilters = true },
                    label = { Label(stringResource(R.string.filters), Type.label, color = colors.lapis) },
                )
                for (grade in filters.grades) {
                    ActiveFilter(gradeLabel(grade)) { onFilters(filters.copy(grades = filters.grades - grade)) }
                }
                for (collection in filters.collections) {
                    ActiveFilter(collection.label(language)) { onFilters(filters.copy(collections = filters.collections - collection)) }
                }
                topic?.title(language)?.let { (title, _) ->
                    ActiveFilter(title) { onFilters(filters.copy(topicId = null)) }
                }
            }
        }
        if (!active) {
            item { Heading(stringResource(R.string.topics)) }
            items(db.topics.filter { it.parentId == null && it.count(requiredTranslation) > 0 }, key = { "topic-${it.id}" }) {
                TopicRow(it, language, onTopic, it.count(requiredTranslation))
            }
        } else {
            val found = results
            if (found == null) item { CircularProgressIndicator() }
            else {
                val count = found.ids.size
                if (count > 0) item {
                    val label = if (query.isEmpty) pluralStringResource(R.plurals.hadith_count, count, count)
                    else pluralStringResource(R.plurals.hadith_query_count, count, count, text)
                    Label(label, Type.caption, color = colors.inkMuted)
                }
                if (count == 0 && found.matches.hiddenCount == 0) item { Label(stringResource(R.string.search_empty)) }
                items(found.ids, key = { "result-$it" }) { id ->
                    found.summaries[id]?.let { fields ->
                        ResultRow(fields, language, query, isSelected = id == selectedHadith) {
                            focus.clearFocus()
                            onReader(found.ids, found.ids.indexOf(id))
                        }
                    }
                }
                if (found.matches.hiddenCount > 0 && requiring != null) item {
                    UntranslatedMatches(found.matches.hiddenCount, requiring) { showUntranslated = true }
                }
            }
        }
    }

    if (showFilters) ModalBottomSheet(onDismissRequest = { showFilters = false }) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(Spacing.space4),
            verticalArrangement = Arrangement.spacedBy(Spacing.space3),
        ) {
            Heading(stringResource(R.string.filters))
            Heading(stringResource(R.string.grade))
            FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                for (grade in listOf(GradeClass.authentic, GradeClass.good)) {
                    val selected = grade in filters.grades
                    FilterChoice(gradeLabel(grade), selected) {
                        onFilters(filters.copy(grades = if (selected) filters.grades - grade else filters.grades + grade))
                    }
                }
            }
            Label(stringResource(R.string.detailed_grade_help), Type.caption, color = colors.inkMuted)
            Heading(stringResource(R.string.collection))
            FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                for (collection in HadithCollection.entries) {
                    val selected = collection in filters.collections
                    FilterChoice(collection.label(language), selected) {
                        onFilters(filters.copy(collections = if (selected) filters.collections - collection else filters.collections + collection))
                    }
                }
            }
            FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                if (filters.active) Quiet(stringResource(R.string.clear_filters), { onFilters(SearchFilters()) })
                Button({ showFilters = false }) { Text(stringResource(R.string.done)) }
            }
        }
    }
}

@Composable
private fun gradeLabel(grade: GradeClass) = stringResource(when (grade) {
    GradeClass.authentic -> R.string.authentic
    GradeClass.good -> R.string.good
    GradeClass.detailed -> R.string.detailed
})

@Composable
private fun ActiveFilter(label: String, onRemove: () -> Unit) {
    FilterChip(
        selected = true, onClick = onRemove, label = { Text(label) },
        trailingIcon = { Icon(Icons.Outlined.Close, stringResource(R.string.clear), Modifier.size(Size.daraSm)) },
        colors = FilterChipDefaults.filterChipColors(selectedContainerColor = colors.lapis, selectedLabelColor = colors.onLapis,
            selectedTrailingIconColor = colors.onLapis),
    )
}

@Composable
private fun FilterChoice(label: String, selected: Boolean, change: () -> Unit) {
    FilterChip(
        selected = selected, onClick = change, label = { Text(label) },
        leadingIcon = if (selected) ({ Icon(Icons.Outlined.Check, null, Modifier.size(Size.daraSm)) }) else null,
        colors = FilterChipDefaults.filterChipColors(
            selectedContainerColor = colors.lapis, selectedLabelColor = colors.onLapis,
            selectedLeadingIconColor = colors.onLapis, containerColor = colors.surface,
        ),
    )
}

@Composable
private fun UntranslatedMatches(count: Int, language: ContentLanguage, reveal: () -> Unit) {
    val message = if (language == ContentLanguage.fr) R.plurals.more_hadiths_without_french else R.plurals.more_hadiths_without_english
    Column {
        Label(pluralStringResource(message, count, count), Type.caption, color = colors.inkMuted)
        Quiet(stringResource(R.string.show_them), reveal)
    }
}

@Composable
internal fun TopicRow(topic: Topic, language: ContentLanguage, onClick: (Int) -> Unit, count: Int = topic.count) {
    topic.title(language)?.let { (title, lang) ->
        CardPanel(Modifier.clickable { onClick(topic.id) }.semantics(mergeDescendants = true) {}, compact = true) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                Column(Modifier.weight(1f)) {
                    Source(title, lang, Type.headline)
                    Label(pluralStringResource(R.plurals.hadith_count, count, count), Type.caption, color = colors.inkMuted)
                }
                Icon(Icons.AutoMirrored.Outlined.KeyboardArrowRight, null, tint = colors.lapis)
            }
        }
    }
}

@Composable
internal fun ResultRow(
    fields: Map<ContentLanguage, Summary>, language: ContentLanguage, query: SearchQuery? = null,
    isSelected: Boolean = false, onOpen: () -> Unit,
) {
    val ar = fields[ContentLanguage.ar]
    val translation = fields.translation(language)
    val source = translation?.fields ?: ar ?: return
    val displayedLanguage = translation?.language ?: ContentLanguage.ar
    CardPanel(
        Modifier.clickable(onClick = onOpen).semantics(mergeDescendants = true) {
            if (isSelected) selected = true
        },
        compact = true, selected = isSelected,
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(Spacing.space2), verticalAlignment = Alignment.Top) {
            Dara(small = true)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                Source(
                    source.title, displayedLanguage,
                    if (displayedLanguage == ContentLanguage.ar) Type.hadithArCompact else Type.hadithCompact,
                    query = query,
                )
                if (translation == null) NoTranslationNote(language)
                if (translation?.isFallback == true) Label(stringResource(R.string.english_translation), Type.caption, color = colors.inkMuted)
                if (translation != null && ar != null) Source(ar.title, ContentLanguage.ar, Type.hadithArCompact, query = query)
                SourceLine(source.grade, source.takhrij, displayedLanguage)
            }
        }
    }
}

@Composable
internal fun TopicScreen(
    db: HadithDatabase, id: Int, language: ContentLanguage, requiredTranslation: ContentLanguage?, onTopic: (Int) -> Unit,
    onReader: (List<Int>, Int) -> Unit, onSearch: () -> Unit, selectedHadith: Int? = null,
) {
    val topic = db.topics.firstOrNull { it.id == id } ?: return
    var showUntranslated by rememberSaveable(id, requiredTranslation) { mutableStateOf(false) }
    val requiring = requiredTranslation.takeUnless { showUntranslated }
    val count = topic.count(requiring)
    val children = remember(db, id, requiring) { db.topics.filter { it.parentId == id && it.count(requiring) > 0 } }
    var results by remember(db, id, requiring) { mutableStateOf<SearchResults?>(null) }
    LaunchedEffect(db, id, requiring) {
        results = withContext(Dispatchers.IO) {
            val matches = db.translationMatches(db.topicIds(id), requiring)
            SearchResults(matches, db.summaries(matches.ids))
        }
    }
    LazyColumn(
        Modifier.widthIn(max = ReadingMeasure.single).fillMaxSize(), contentPadding = PaddingValues(Spacing.space4),
        verticalArrangement = Arrangement.spacedBy(Spacing.space3),
    ) {
        item {
            topic.title(language)?.let { (title, lang) -> Source(title, lang, Type.display) }
            Label(pluralStringResource(R.plurals.hadith_count, count, count), Type.caption, color = colors.inkMuted)
            Quiet(stringResource(R.string.search_in_this_topic), onSearch)
        }
        if (children.isNotEmpty()) {
            item { Heading(stringResource(R.string.subtopics)) }
            items(children, key = { "topic-${it.id}" }) { TopicRow(it, language, onTopic, it.count(requiring)) }
        }
        item { Heading(stringResource(R.string.hadiths)) }
        val found = results
        if (found == null) item { CircularProgressIndicator() }
        else {
            items(found.ids, key = { "result-$it" }) { hadith ->
                found.summaries[hadith]?.let {
                    ResultRow(it, language, isSelected = hadith == selectedHadith) { onReader(found.ids, found.ids.indexOf(hadith)) }
                }
            }
            if (found.matches.hiddenCount > 0 && requiring != null) item {
                UntranslatedMatches(found.matches.hiddenCount, requiring) { showUntranslated = true }
            }
        }
    }
}
