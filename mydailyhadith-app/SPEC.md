# MyDailyHadith — Product Spec (v1, iOS and Android)

This spec is the source of truth for what gets built. `CLAUDE.md` covers how. `DESIGN.md` covers the identity and design system.

## 1. Product in one paragraph

A free app for iPhone, iPad and Android with three parts: a daily hadith on the home screen (widgets and an optional daily reminder), a search for finding evidence on a subject, and a reader that shows each hadith in full with its explanation, benefits, grade and source. Every hadith comes from HadeethEnc and is shown exactly as received, in Arabic, English and French. No accounts, servers, ads or data collection. Saved data stays on the device. The Qur’an tab adds an offline Hafs Mushaf and resumes at the last reading position.

## 2. Decisions already made

| Topic | Decision |
|---|---|
| Name | MyDailyHadith in English and French. Arabic: **حديث اليوم** under the icon and inside the app (owner's choice, 1 December 2026); the Arabic App Store name stays MyDailyHadith because حديث اليوم is taken on the App Store |
| Platforms | iOS and Android, both native, in this folder (`mydailyhadith-app/`) |
| Owner | Built and published by the owner on their own Apple and Google developer accounts, in collaboration with the MyDailyReminder team |
| Price | Free. No purchases, no ads, no subscriptions |
| Backend | None. The app makes no network requests. Links to HadeethEnc open in the browser |
| Content | HadeethEnc's published exports only, shown unchanged (section 3) |
| Languages | Interface and content in English, French and Arabic |
| Build tools | Xcode 27 and the iOS 27 SDK, which App Store uploads require |
| Minimum OS | iOS 17 (pending owner confirmation); Android 8 (API 26), targeting Android 16 (API 36) |
| Identifiers | iOS `com.buildnest.mydailyhadith`, widget `com.buildnest.mydailyhadith.widget`, App Group `group.com.buildnest.mydailyhadith`, Android `com.buildnest.mydailyhadith`. Store setup: `docs/STORE-SETUP.md` |
| Architecture | Same as Yourline (`../../quote-widget`): a tested core with no UI (Swift package and its Kotlin port, held together by shared test vectors), thin app and widget targets |

## 3. The source and the rule

### 3.1 The rule

**Nothing is modified or added to the ahadith. Only what the source provides is used.** In practice:

- Every displayed field of a hadith (title, text, explanation, benefits, grade, takhrij, in each language) is the source's cell, byte for byte. A test compares the app's database with the source files on every build and fails on any difference.
- Nothing is written by the app or by a model: no summaries, paraphrases, machine translations, generated titles or added notes.
- Nothing is cut. Where space is short (widgets, notifications, share images), the app chooses a hadith that fits whole, or shows something else (section 5).
- Missing stays missing. A field the source leaves empty is not shown. A hadith with no French translation can show its labelled English translation if one exists. A hadith without either translation shows the source Arabic (section 5.9).
- The only presentational changes allowed: square brackets that wrap a whole grade or takhrij field are dropped, line breaks in the source become line breaks (benefits become a list, one line per item), and search matches are highlighted.
- Matching aids (normalised Arabic, grade classes, collection names, topic membership) live in separate index columns and tables. They are never displayed in place of the source text.
- The user's own content (saved folders, notes) is stored apart from the hadith data and always labelled as theirs.

### 3.2 What the source provides

HadeethEnc ("Encyclopedia of Translated Prophetic Hadiths", hadeethenc.com) publishes a spreadsheet per language. Checked on 2 December 2026:

| Export | Version | Last update | Hadiths |
|---|---|---|---|
| English | v1.25.0 | 2026-05-10 | 2,328 |
| French | v1.17.0 | 2026-05-10 | 1,790 (every one also in English) |
| Arabic | v1.8.0 | 2026-10-14 | 3,582 (1,254 Arabic-only) |

The English and French rows contain Arabic and translated fields. For the 2,328 hadiths with an English translation, displayed Arabic comes from the English export's `*_ar` cells. The Arabic export contributes only the 1,254 remaining hadiths, including their source links. The pipeline omits the Arabic export's `word_meanings` column pending the owner's decision. It builds hadith 65065 from the English export as supplied.

**Topics** are HadeethEnc's own. The app indexes 493 topics under 7 roots (The Noble Qur'an and Qur'anic Sciences, The Hadith and Hadith Sciences, The Creed, Jurisprudence and Juristic Principles, Virtues and Manners, Da'wah and Hisbah, Seerah and History). Titles and memberships come from their public API (`/api/v1/categories/list`, `/api/v1/hadeeths/list`) and are bundled with the app.

**Grades** are displayed as supplied. For filtering, `data/grade-classes.json` maps each displayed Arabic grade to `authentic`, `good` or `detailed` (mixed or annotated). An unmapped grade fails the build. The four classes added for the Arabic-only export await owner review.

**Collections** are detected from the displayed Arabic takhrij by a fixed table (البخاري, مسلم, متفق عليه or عليها counted as both Bukhari and Muslim, أبو داود or أبي داود, الترمذي, النسائي, ابن ماجه, أحمد, مالك, الدارمي). Matching uses whole words after normalisation, allows a leading و or ل (وأحمد، لمسلم), and ignores مالك after بن. Hadiths with no detected collection appear only when no collection filter is set.

**Terms.** HadeethEnc's download terms reportedly allow republishing on condition of no modification and clear credit to HadeethEnc.com. This is not verified; the owner confirms it before release (section 10). Each export's header block ("PLEASE DON'T REMOVE THIS IMPORTANT INFORMATION") is kept in the source files and shown in About.

## 4. Constraints that shape the design

1. **No network.** All hadiths, topics and indexes ship inside the app. New HadeethEnc versions arrive as app updates.
2. **Widgets have tight limits.** They read a small, prebuilt widget pool bundled with them and compute today's hadith from the date, so they keep working on days the app is not opened.
3. **Long texts.** The longest hadith runs to 18,000 characters and some explanations to 26,000. The reader handles any length; small surfaces choose what fits instead of cutting.
4. **Arabic is right to left and fully vowelled.** Arabic text needs tall line height and search that ignores tashkeel.
5. **Three-way language mix.** An English or French interface shows Arabic beside the translation; the Arabic interface shows Arabic only.

## 5. Features

### 5.1 Today

- One hadith per day for each language, the same for every user on the same date, in local time.
- **Daily pool:** hadiths under HadeethEnc's "Virtues and Manners" root (751 at last count) that exist in the interface language. The owner may widen this (section 11).
- **Order:** `data/daily-order.json` (committed) holds one shuffled order of the pool for all languages; each language uses the entries it has. Day *n* since 1 January 2027 (local date; earlier dates count backwards) shows entry *n* mod that language's pool size. The data build keeps the existing order, drops hadiths that left the pool, and appends new ones, sorted by id and then shuffled (SplitMix64 seeded with 20270101 plus the number of entries kept, Fisher–Yates), so the order already shown does not change.
- **Card:** the dara and the date, the Arabic text, the translation (except in the Arabic interface), the source line (grade, takhrij, HadeethEnc link), then Save, Copy with reference and Share. Tapping the text opens the reader.
- **Next hadith** and **Previous** step through the daily order without changing what the widget shows.

### 5.2 Reader

- Sections in this order: the hadith in Arabic, the translation, the source line, the explanation, the benefits, the topics it belongs to (tappable), and Open on HadeethEnc.
- In English and French each section shows the Arabic then the translation; a setting hides the Arabic. In the Arabic interface only the Arabic columns show.
- A section whose source field is empty is left out.
- Text size control for the hadith faces, 80% to 200%, remembered.
- Swiping or the Next and Previous controls move through the current list (today's order, search results, a topic, or a saved folder).

### 5.3 Find evidence: search and topics

- **Search** covers titles, hadith text, explanations, benefits and takhrij, in Arabic and in the interface language.
- **Arabic matching** ignores tashkeel and tatweel, and treats أ إ آ ٱ ا as one letter, ة ه as one, and ى ي as one; hamza on a seat (ؤ ئ) matches the bare seat (و ي). Arabic-Indic digits match ASCII digits. Latin matching ignores case and accents. The normalisation lives in `HadithCore` (`TextNormalizer`) and is applied to the index at build time and to the query at search time.
- Several words match hadiths containing all of them; quotes match a phrase; the last word also matches as a prefix ("chari" finds "charity").
- **Ranking:** title matches first, then hadith text, then explanation and benefits, then takhrij, then words spread across fields; ties by the daily order, then the HadeethEnc number. FTS4's standard syntax cannot limit a phrase to one field, so a phrase ranks by its words appearing in the field.
- **Known effect of letter folding:** treating ة and ه as one letter means, for example, رحمة (mercy) also finds رحمه (his kin). The spec accepts this for recall; quoted phrases narrow it.
- **HadeethEnc number:** typing a number opens that hadith if it exists, so a citation can be followed.
- **Filters:** grade class (Authentic, Good; `detailed` hadiths appear only with no grade filter), collection, and topic, set in a Filters sheet and shown as removable chips under the field. Within a group, any selected value matches; across groups, all must. Filters combine with or without a query. Collection labels use each collection's most common spelling in that language's takhrij (the source is not consistent, e.g. "Abu Daoud" and "Abu Dāwūd"). A topic filter is set from a topic page ("Search in this topic").
- **Results:** the count with the query ("69 hadiths mention "mercy""), then result rows (DESIGN.md: ResultRow): the dara, the title with matches highlighted, the Arabic title, the source line. Rows open the reader.
- **Empty state:** "No hadith matches these words. Try fewer words, another spelling, or remove a filter."
- **Topics:** shown on the Search tab when nothing is typed: HadeethEnc's 7 roots, then their subtopics, then the hadiths in each (by HadeethEnc number), with counts. Topic titles come from HadeethEnc in the interface language; a topic with no title in that language shows its English, then Arabic, title. The reader's topic tags open these pages.
- **Navigation:** a tab bar with Today and Search (Saved and Settings join in milestones 5 and 6).

### 5.4 Saved

- **Save** adds a hadith to Saved in one tap; tapping again removes it.
- **Folders:** the user can create named folders ("Evidence on kindness to parents") and file a saved hadith in any number of them. Folders can be renamed, reordered and deleted (deleting a folder keeps the hadiths in Saved).
- **Notes:** a short private note per saved hadith, shown under "Your note" in the reader, visually apart from the hadith. Notes are never included in copies or shares in v1.
- Stored on the device only, in `saved.json` in the App Group container (`SavedLibrary` in `HadithCore`).
- **Where:** a Saved tab lists folders (with counts; swipe to rename or delete; drag to reorder) and then every saved hadith, newest first (swipe to remove). Under every hadith, on the Today card and in the reader, an action row: Save, Folders (a sheet to file the hadith in folders or a new one), Copy, Share. The reader shows "Your note" under the actions for saved hadiths.

### 5.5 Copy and share

- **Copy with reference** copies plain text in this form, in the interface language (Arabic lines only in the Arabic interface):

  ```
  <hadith_text_ar>

  <hadith_text>

  <grade> — <takhrij>
  HadeethEnc.com: <link>
  ```

  The format is a `HadithCore` function with tests.
- **Share as image** renders the share card (DESIGN.md) with the HadeethEnc number at the top and "HadeethEnc.com" and "MyDailyHadith" at the foot, always in the Day palette: 360 points wide at 3x (1080 pixels), 450 to 640 points tall (4:5 to 9:16). It is offered only when the whole text fits at text scale 1.0, 0.9 or 0.8 (`ShareImageRule` in `HadithCore`); otherwise only text and link sharing are offered. The image renders only when chosen in the share sheet.
- **Share link** shares the hadith's HadeethEnc link.

### 5.6 Widgets

- **iOS:** small, medium and large home screen widgets; a rectangular Lock Screen widget. (An inline Lock Screen widget was dropped in milestone 3: only 4 of the 751 daily hadiths fit its single line, and the system would cut the rest.)
- **Android:** a resizable Glance home screen widget with small, medium and large content layouts. The shared build premeasures Android candidate pools, and the widget checks available space and glyph bounds before drawing the complete titles and source line.
- **Content** (DESIGN.md, Widget), set at fixed sizes:
  - Small: the dara and the title in the interface language. A glance; the grade does not fit beside it.
  - Medium: the title in the interface language, then the dara, the grade, and " · takhrij" when the whole line fits.
  - Large: the Arabic title, the translated title, then the dara, grade and takhrij on up to two lines.
  - Lock Screen: the title only.
- **Widget pools:** `tools/build-db` measures every daily-pool title with the bundled fonts (CoreText), at the content widths of the smallest supported iPhone (iPhone SE) and the line limits in `HadithCore`'s `WidgetLayout`, and writes `data/build/widget-pool.json`. A hadith enters a size's pool only when its titles and grade fit whole. First build (English): small 123, medium 426, large 523, Lock Screen 178 of 751; Arabic and French in `MANIFEST`. `AppTests` re-measures every pooled title with the phone's own text layout at full width.
- **Which hadith:** today's hadith when it is in that size's pool; otherwise the pooled hadith at the day's position in that pool (`WidgetPick`), so every size still changes daily. The text is never shrunk below `caption` or cut.
- iOS refreshes at local midnight with a week of entries per timeline. Android schedules a refresh at local midnight through an inexact alarm and refreshes when the app opens. Tapping opens the reader on the displayed hadith.

### 5.7 Daily reminder

- Optional and off until the user turns it on (in onboarding or Settings), at a time they choose (default 07:00).
- The notification reads "Today's hadith" with the day's title as its body when the title is at most 110 characters; otherwise only "Today's hadith". Tapping opens the reader.
- Scheduled on the device. iOS: the next 30 days of local notifications are scheduled each time the app opens. Android: an inexact daily alarm that builds the notification when it fires; asks for the notification permission on Android 13 and later.

### 5.8 Onboarding, Settings and About

- **Onboarding:** one screen, shown until "Start" is tapped: what the app is, today's hadith title, the language (with a link to change it in the Settings app), the daily reminder, and a pointer to adding the widget.
- **Settings** is a tab with the language, Reading, appearance (System, Day, Night), reminder controls, widget help and About. Reading includes text size and, in the English and French interfaces, **Show the Arabic** and **Translated hadiths only**. The translated-only switch defaults to on, including for settings files saved before it was added.
- **About:** what the app is; the source (HadeethEnc.com, each export's version and date, and its header notice word for word); the MyDailyReminder team with a link to mydailyreminder.ca; the privacy statement; the fonts with their licence texts (and Aref Ruqaa for the icon); the app version.

### 5.9 Languages

- The interface is translated into English, French and Arabic; Arabic mirrors the layout.
- **Arabic-only hadiths:** 1,254 hadiths have neither an English nor a French translation. They show the Arabic source even with **Show the Arabic** off. The English and French interfaces explain that the source has no translation yet. The Arabic interface shows these hadiths like any other.
- **French content gaps:** 538 more hadiths have an English translation and no French translation. When shown in the French interface, they include the labelled English translation and a note that the source provides no French translation.
- **Translated hadiths only** uses the exact interface language for search, topic lists and topic counts. When the filter hides matches, **Show them** reveals them for the current search or topic without changing the setting. Changing the search or its filters resets the override. Arabic always includes the full collection.
- Saved and direct links can always open any hadith. Today, widgets and the reminder use the existing daily pool, which excludes Arabic-only hadiths. The French daily rotation includes only hadiths with a French translation.
- **Changing language:** iOS uses the per-app language in the Settings app (the in-app switch opens it); Android 13 and later sets the per-app locale in the app, earlier versions follow the phone.
- **Dates** are formatted by the phone's locale, so a locale whose calendar is Hijri (for example Arabic, Saudi Arabia) shows the Hijri date. The day boundary for the daily hadith is the local Gregorian date.
- **Translations** of the interface (French and Arabic, in `Shared/Localizable.xcstrings`) were written without a fluent reviewer and need one before release.

### 5.10 Privacy

- No network requests, analytics, crash reporters, accounts or ads. The Android manifest has no INTERNET permission.
- App Store privacy label and Play data safety: no data collected.
- Saved hadiths, notes and settings stay on the device; deleting the app deletes them.

### 5.11 Tablet layouts

- iPad supports portrait and landscape, with platform tabs that can adapt to a sidebar. Android uses a navigation rail where the window has room for it.
- In wide windows, Search and Saved keep the list open beside the selected hadith. Narrow windows present the reader as a single screen. The selected hadith follows the window as it changes size.
- Today and the reader can place Arabic and the translation side by side when both are enabled and there is room for two readable columns. At accessibility text sizes or in a narrow pane, the passages stack. Arabic-only and translation-only reading stay in a single column.

### 5.12 Qur’an reader

- The Qur’an tab opens a single offline Hafs Madani Mushaf. It draws the King Fahd Complex’s 1441H vector outlines from the Quran.ws release. Reading options controls the Mushaf’s appearance. **Match app** is the default, with **Day** and **Night** overrides that also style the navigation and system bars while the Qur’an tab is open.
- Contents jumps to any surah, juz, hizb or Madani page. The Hizbs section filters by number. The Ayahs section searches the verified Tanzil text or a surah and ayah reference such as 2:7. The app stores the last ayah offset and Mushaf appearance locally. Changing appearance or rotating keeps the open ayah.
- Portrait windows show one page. Each page uses the same crop and a uniform scale. Original line placement, verse seals and recitation signs are retained. A short physical edge rule marks the side of a page in narrow windows. Wide landscape windows can show facing pages, starting with Al-Fatihah on the right and the opening of Al-Baqarah on the left.
- Swipe horizontally to read. When viewing one page at a time, the two pages of a spread slide past each other. Across a spread boundary the sheet curls from the touched edge over the next page. In landscape one leaf turns across the centre of the facing spread. Previous and Next remain available as accessibility actions.
- Tap the page to enter full screen and tap again to return to the Qur’an tab at the same ayah. The regular tab contains Contents and Reading options. Full screen shows the page with its running headings and folio while hiding app navigation and system bars. Screen readers can use the **Full screen** and **Exit full screen** actions. Android’s Back action also exits full screen.
- Pinch a page to zoom. The reader draws the vector artwork at the enlarged size. Drag the page in the direction your finger moves, within its limits. Long-press a verse to copy its complete Tanzil text. Pinch in or double-tap an enlarged page to return to page fit and resume swiping. The same pages expose the corresponding verified Tanzil text with Arabic screen-reader pronunciation. Reduced Motion and screen readers use the swipe without the curl.
- All assets and notices are bundled. The build verifies the Qur’an text, page coordinates, and vector pack checksum independently of the hadith database. Source and packaging notes are in `data/quran/README.md`.

## 6. Out of scope for v1

Any server or sync (iCloud, accounts). Daily Quran verses (MyDailyVerse). Languages beyond English, French and Arabic. Audio. Search by meaning or any language model. Including notes in shares. Apple Watch and Wear OS. Interactive widget buttons. Email subscription. Hijri dates.

## 7. Technical design

### 7.1 Folder layout

```
mydailyhadith-app/
  SPEC.md  DESIGN.md  CLAUDE.md
  design/tokens.json         Design tokens (source of truth, from the design system)
  data/
    source/                  HadeethEnc exports as downloaded (xlsx), never edited
    topics/                  HadeethEnc topic tree and membership, as fetched (JSON)
    grade-classes.json       grade_ar value -> authentic | good | detailed (owner-reviewed)
    build/                   Generated: hadith.sqlite, widget-pool.<lang>.json, MANIFEST.json
  HadithCore/                Swift package, Foundation only: models, normalisation, daily pick,
                             search query building and ranking, filters, copy format, fit rules,
                             saved store, settings store
  tools/build-db/            Swift package (macOS): builds the SQLite database with HadithCore
  App/  Widget/  Shared/     iOS targets (SwiftUI, WidgetKit), XcodeGen project.yml
  android/core/              Kotlin port of HadithCore, plain Kotlin
  android/app/               Compose app, Glance widget
  tests/vectors/             Shared test vectors for both cores
  scripts/data/              Fetch, convert, verify and build the data
  scripts/design/            Generates Swift and Kotlin token files from design/tokens.json
  scripts/store/  scripts/play/   Store metadata and upload tools (ported from Yourline)
  fastlane/                  Store listing text and screenshots per language
```

### 7.2 Data pipeline

1. `scripts/data/fetch.py` (run by hand, only when updating): downloads the current English, French and Arabic exports into `data/source/` with their version in the file name, and the topic tree and membership into `data/topics/`. Prints a summary of what changed since the last version (hadiths added, removed, fields changed) for the owner to approve before committing.
2. `scripts/data/convert.py`: reads the xlsx files with the Python standard library only and writes `data/build/hadiths.json` with every cell copied verbatim.
3. A Swift command-line tool, `tools/build-db` (macOS, a separate package that depends on `HadithCore`), builds `data/build/hadith.sqlite` from that JSON. It uses `HadithCore`'s normaliser for the index columns, so the index and the app normalise identically. It also updates `data/daily-order.json`, writes the widget pools (from milestone 3) and `MANIFEST.json` (source versions, counts, a SHA-256 of each language's displayed fields).
4. `scripts/data/verify.py` reopens the xlsx files and the SQLite database and fails if any displayed field differs by a single byte, or if any source row is missing. It runs in CI and before every app build.

The database is opened read-only by both apps. Display tables hold source fields only. The search index is a contentless FTS4 table (FTS4 because Android's built-in SQLite does not always include FTS5) over normalised text; it returns document ids (`hadith_id * 4 + language`, ar 0, en 1, fr 2) and never text. The build with 3,582 hadiths is 33,652,736 bytes (33.7 MB).

### 7.3 iOS

- Swift 6, SwiftUI, WidgetKit, App Intents (widget configuration only), UserNotifications. XcodeGen. No third-party dependencies.
- Targets: `App`, `WidgetExtension`, and the `HadithCore` package.
- Storage: Saved, folders, notes and settings are Codable JSON files in the App Group container, through `HadithCore` stores; writes are atomic. The widget reads only its bundled pool and the settings file (language, appearance).
- Fonts bundled: Amiri, Literata, Readex Pro (SIL Open Font License), scaled with Dynamic Type.

### 7.4 Android

- Kotlin, Jetpack Compose, Glance, WorkManager and AlarmManager. AndroidX and JetBrains Kotlin libraries only.
- `android/core` is the Kotlin port of `HadithCore`; both pass `tests/vectors/`.
- The same `hadith.sqlite` and widget pools ship as assets. Saved data and settings in app-private JSON files.
- No INTERNET permission.

### 7.5 Shared test vectors

`tests/vectors/core.json` holds cases both cores must pass: Arabic and Latin normalisation, query parsing, daily pick for given dates, grade class lookup, collection detection, copy-with-reference output, widget and share-image fit decisions.

## 8. Build and release

- Development on the owner's Mac. Each milestone builds and passes all tests locally before its pull request.
- **Store access:** the App Store Connect API key and the Google Play service account from Yourline, referenced from the repository root `.env` with key files in `.secrets/`. Both are git-ignored and excluded locally; never committed, printed or copied elsewhere. The store tools read `.env` from the repository root.
- iOS builds are archived and uploaded by the owner from Xcode; metadata and screenshots go up through the App Store Connect API.
- Android: internal test, then a closed test if Play requires it for this app (12 testers for 14 days on personal accounts), then production. Bundles and listings go up with the Play uploader ported from Yourline.
- Store listings in English (en-US), French (fr-FR) and Arabic (ar-SA / ar), with screenshots in each language.

## 9. Milestones

Each milestone is one or more small pull requests, ends with all tests passing, and is checked by the owner on a phone before the next begins.

1. **Data.** Fetch and commit the current exports and topics; converter; `HadithCore` normaliser with shared vectors; `build-db`; verify script; grade-class table drafted for owner review.
2. **iOS skeleton, Today and reader.** XcodeGen project, tokens generated from `design/tokens.json`, fonts, Today and reader screens in English.
3. **Widgets and daily reminder** on iOS.
4. **Search and topics** on iOS: search, filters, topic browsing, number lookup.
5. **Saved, copy and share** on iOS: Saved, folders, notes, copy with reference, share as image.
6. **Languages and accessibility:** French and Arabic interface, right-to-left pass, Dynamic Type and VoiceOver pass, onboarding, Settings and About.
7. **Android:** `android/core` port passing the vectors, then every screen and the widget.
8. **Release prep:** store listings and screenshots in three languages, privacy labels, review notes, TestFlight and Play internal test.

## 10. What only the owner can do

- Confirm HadeethEnc's terms for republishing in an app, ideally in writing through hadeethenc.com's contact page.
- Create the App Store Connect app record and the Play Console app; give the iOS bundle ID and Android package name (proposed: `com.buildnest.mydailyhadith`); create the App Group (proposed: `group.com.buildnest.mydailyhadith`).
- Grant the Yourline Play service account access to the new app in Play Console.
- Review `data/grade-classes.json` and the daily pool.
- Archive and upload iOS builds; test each build on a real iPhone and Android phone.
- Have fluent readers review the French and Arabic interface text and store listings.

## 11. Decisions on the first open questions (1 December 2026)

1. **Daily pool:** "Virtues and Manners" and its subtopics, as in 5.1.
2. **Store text:** subtitle, keywords and descriptions in `fastlane/metadata/` and `fastlane/android/metadata/`, pending fluent review.
3. **Collaboration:** About credits the MyDailyReminder team and links to mydailyreminder.ca. The privacy and support pages live on mydailyreminder.ca (`/privacy`, `/support`) and are implemented in `mdr-landing`.

## 12. Risks

- **Source terms not yet confirmed.** Release waits on the owner's check (section 10).
- **Data updates.** HadeethEnc corrects texts between versions. Each update goes through the fetch summary and the verify script, and the owner approves the diff.
- **Search quality in Arabic.** Normalisation without stemming misses some word forms (prefixes such as ال، و، ب). v1 accepts this; prefix matching on the last word softens it. Stemming would be a later, tested addition to the index only.
- **App size.** The database with its index is 33.7 MB. It is bundled for offline search on both platforms.
- **Play closed-test requirement** may add two weeks before production.
