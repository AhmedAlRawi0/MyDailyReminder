# Handoff — MyDailyHadith

Read this, then `CLAUDE.md`, `SPEC.md` and `DESIGN.md`. Update **Status** and **Next** at the end of every session.

## Status

- **iOS app: milestones 1–6 done** (SPEC section 9): data pipeline and core, Today and reader, widgets and daily reminder, search and topics, Saved/folders/notes/copy/share, French and Arabic, Settings, About, onboarding.
- **Arabic-only collection and translated-only filter** are implemented on iOS and Android. The shared database is **33,652,736 bytes** (33.7 MB), with **3,582 hadiths**. Search and topics support the filter and a temporary reveal. Arabic-only hadiths are available in Saved and through direct links. The daily pool remains 751 hadiths, including 527 with French translations.
- **Offline vector Madani Mushaf** is implemented on iOS and Android. Both draw the same 604 pages of the King Fahd Complex’s 1441H Hafs artwork, via the pinned Quran.ws v2.0.0 release. The shared vector pack is **81,954,790 bytes**. The separate **2,644,824-byte** text and coordinate bundle keeps all 6,236 ayahs. The importer checks 77,432 printed word identities and every verse seal. See `data/quran/README.md` for source, licence and regeneration details.
- **Saved position and appearances**. Readers retain their saved ayah. Contents includes surahs, juz, numbered hizb search, pages and an Ayahs search that accepts Arabic or a reference like `2:7`. Reading options offers Match app, Day and Night. Marginal hizb decoration stays outside the reader. The printed inline marks and verse seals are preserved.
- **Mushaf interaction**. Portrait shows one page and wide landscape shows facing pages. A swipe slides across the same spread and curls across a spread boundary. Tap the page to enter full screen and tap again to return to the Qur’an tab. Contents and Reading options stay in the regular tab. Pinch redraws the vector contours at the new size, and drag pans in screen coordinates. Long-pressing a verse lets the reader copy the complete Tanzil ayah. VoiceOver and TalkBack still use the corresponding Tanzil text.
- **Page 3 recitation signs**. The former font-based renderer intersected the pause sign with a final mīm in 2:7 and the iqlāb mīm with the dammatan in 2:10. The new reader preserves the positions in the published outlines and uses the same 345 × 550 frame for every page and both platforms. The shared data verifier checks the pinned pack and both native app suites check the ayah regions across all pages.
- **Vector verification**. The source verifier passes for 3,582 hadiths and the bundled Qur’an verifier passes for 6,236 ayahs and 604 pages. Swift core, both dedicated iOS app suites, Android core, debug assembly, lint and 11 instrumented tests on each dedicated emulator pass. The iPhone UI check covered copy, pinch, pan, reset and opening an Ayahs search result. Pages 5 and 6 were visually checked in iPad portrait and page 3 in Night mode. Both Android emulators passed forward, reverse and cancelled curls with the vector pages. The phone also passed the same-spread slide.
- **Full-screen verification**. The iPhone simulator passed tap entry, button-free full screen, double-tap zoom reset, page turning and tap exit at the same page. The Android phone and landscape tablet passed tap entry, tap exit and Back exit. The app suites passed on both iOS simulators and both Android emulators. The iPad interaction automation paused waiting for SpringBoard, so the tap sequence was checked on the iPhone simulator.
- **Physical iPhone preview**. Installed the signed Debug build with the tap-to-enter and tap-to-exit flow on the owner’s iPhone 13 mini on 9 December 2026. The phone was locked when CoreDevice tried to launch it.
- **Android page curl**. Crossing a spread boundary bends the outgoing sheet and reveals the stationary page underneath. Landscape turns one leaf across the spine and shows its reverse. The lift follows the touch height and stays inside the viewport. Same-spread portrait swipes slide.
- **Prior raster releases**. TestFlight build 7 and Play version code 5 shipped the portrait layout. The prepared iOS 8 archive and Android 6 bundle use the uniform raster sheets. Builds iOS 9 and Android 7 include the live-text reader.
- **App icon**: حديث in Ruqʿah (Aref Ruqaa), chosen by the owner.
- **Arabic app name**: حديث اليوم under the icon (`Shared/InfoPlist.xcstrings`) and inside the Arabic interface (`MyDailyHadith` key in `Shared/Localizable.xcstrings`). The Arabic App Store name could not be set to it (taken by another developer), so the store name stays MyDailyHadith. The Arabic Play listing title is also حديث اليوم.
- **TestFlight**. **1.0.0 (10)** is available to the internal Owners group as of 9 December 2026. App Store Connect confirmed that the build is in internal beta testing and that testing notes are saved in English, French and Arabic. The build includes the vector Mushaf and tap-to-enter and tap-to-exit full screen. The signed archive is `.build/MyDailyHadith-1.0.0-10.xcarchive`.
- **App Store metadata uploaded** (1 December 2026) with `swift scripts/store/asc_metadata.swift --apply`: name, subtitle, description, keywords and promotional text in English, French and Arabic, and categories Reference and Education. The app's primary language is **English (Canada), `en-CA`**; the script puts the `fastlane/metadata/en-US` text there rather than adding a second English listing. Privacy and support URLs are prepared in the metadata files. Remaining store work includes setting the URLs, screenshots, age rating, price, content rights, review notes and copyright.
- **Android milestone 7 is implemented.** It has a native Compose app, a Kotlin port of the shared rules, a resizable Glance widget and an optional daily reminder. The Arabic launcher label is حديث اليوم. Android ships the same verified database and widget data, keeps all three languages installed for offline switching, and has no INTERNET permission.
- **Tablet layouts** are implemented for both apps. iPad has native portrait and landscape support and an adaptive tab bar. Android uses a navigation rail in wider windows. Search and Saved can keep a reader beside the list, and Arabic and its translation can sit side by side where both fit. Narrow windows and large text use a single column.
- **Checks for the Arabic-only milestone** cover source equality for all 3,582 hadiths, 35 Swift core tests, 20 Kotlin core tests, 63 iOS tests on each dedicated simulator, and six Android instrumented tests on each dedicated emulator. Android debug assembly and lint pass. Hadith 3057 was checked in the reader, search, Saved, copy and share in all three languages on both phones and both tablets. The checks covered both switch states in English and French and confirmed Arabic always shows the full collection.
- **Pixel emulator smoke checks** covered French fallback, Arabic right-to-left layout, saved folders and notes, image sharing, adding and opening the launcher widget, and a daily reminder that fired and opened its hadith.
- **Google Play Alpha**. **1.0.0 (8)** is published on Closed testing – Alpha as of 9 December 2026. Google’s API confirmed the published release, the signed bundle checksum, and the English, French and Arabic testing notes. The signed bundle is `.build/MyDailyHadith-1.0.0-8.aab`.
- **Google Play testers**. Use the dedicated MyDailyHadith audience configured for Alpha. See `docs/STORE-SETUP.md` for the review, tester and declarations checklist.
- **Web**: The landing site, privacy and support pages, and both readers use the mobile design tokens. The readers have a separate mosque display mode with fullscreen and auto-scroll at `/?display=1`. The existing Vercel frontend and shared Render API are the current production setup. A hosting migration is still a proposal.

## Git

**`hadith-app`** tracks `origin/hadith-app` in `AhmedAlRawi0/MyDailyReminder`. It contains milestones 1–7 and the authorized web updates. The Android milestone was developed on a local branch and consolidated here on 2 December 2026. The repository belongs to the wider MyDailyReminder team. Ask the owner before changing files outside `mydailyhadith-app/`.

Commit only when the owner asks; end commit messages with the attribution line the harness gives you. Ask before pushing or opening pull requests. Before any push, scan the commits for credentials (none of `.env`, `.secrets/`, key or issuer ids may appear).

## Build, test, ship

From `mydailyhadith-app/` (full table in `CLAUDE.md`):

```sh
xcodegen generate
xcodebuild test -scheme App -destination 'platform=iOS Simulator,name=MyDailyHadith_iPhone' -derivedDataPath .build/DerivedData
cd HadithCore && swift test
```

Xcode and Gradle both call `scripts/data/build.sh`. It serializes access to generated data, rebuilds when inputs change and verifies every build against the source. Xcode runs it in a clean environment so its iOS SDK variables stay out of the macOS build tools.

For Android, use the local Android 36 SDK and Android Studio's JDK. From `mydailyhadith-app/`:

```sh
export JAVA_HOME='/Applications/Android Studio.app/Contents/jbr/Contents/Home'
export ANDROID_HOME="$HOME/Library/Android/sdk"
cd android
./gradlew :core:test :app:assembleDebug :app:assembleDebugAndroidTest :app:lintDebug
"$ANDROID_HOME/platform-tools/adb" -s emulator-5586 install -r app/build/outputs/apk/debug/app-debug.apk
"$ANDROID_HOME/platform-tools/adb" -s emulator-5586 install -r app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk
"$ANDROID_HOME/platform-tools/adb" -s emulator-5586 shell am instrument -w \
  com.buildnest.mydailyhadith.test/androidx.test.runner.AndroidJUnitRunner
```

The dedicated AVDs are `MyDailyHadith_Pixel` (Pixel 9, port 5586) and `MyDailyHadith_Tablet` (Pixel Tablet, port 5588), both on Android 16. Check the console port is free before starting another instance. The Android data build uses the macOS Swift toolchain. Regenerate Android strings from the app directory with `python3 scripts/i18n/android.py` after editing a translation catalog. Gradle checks generated strings before building.

**TestFlight upload**. Bump `CURRENT_PROJECT_VERSION` in `project.yml` first. Build 10 contains the vector Mushaf and the tap-to-enter and tap-to-exit full-screen flow.

```sh
xcodegen generate
xcodebuild archive -scheme App -configuration Release -destination 'generic/platform=iOS' \
  -archivePath .build/MyDailyHadith.xcarchive -derivedDataPath .build/DerivedData -allowProvisioningUpdates
xcodebuild -exportArchive -archivePath .build/MyDailyHadith.xcarchive \
  -exportOptionsPlist .build/ExportOptions.plist -exportPath .build/export -allowProvisioningUpdates
```

`.build/ExportOptions.plist`: method `app-store-connect`, destination `upload`, teamID `AU8UT6NCV4`, signingStyle `automatic`, `manageAppVersionAndBuildNumber` false. Signing uses the Apple ID signed in to Xcode on the owner's Mac.

**Owner's iPhone 13 mini**. Build for the paired physical device before installing. Use the tablet's identifier from `xcrun devicectl list devices` when installing on a paired iPad.

```sh
device=00008110-001631E43E3B801E
app="$PWD/.build/DerivedData/Build/Products/Debug-iphoneos/MyDailyHadith.app"
xcodegen generate &&
  xcodebuild -scheme App -configuration Debug -destination "platform=iOS,id=$device" \
    -derivedDataPath .build/DerivedData -allowProvisioningUpdates COMPILER_INDEX_STORE_ENABLE=NO build &&
  xcrun devicectl device install app --device "$device" "$app" &&
  xcrun devicectl device process launch --device "$device" com.buildnest.mydailyhadith
```

Simulator tests produce `Debug-iphonesimulator`. A missing `Debug-iphoneos` bundle can produce the CoreDevice bookmark error alongside the missing-file error. Launching by bundle identifier can still open the version already installed.

## Credentials

- Repository root `.env` (ASC key id and issuer, Play service-account path) and `.secrets/` (the `.p8` key and the Play JSON), copied from the owner's Yourline project. Git-ignored and also listed in `.git/info/exclude`. **Never print, copy, commit or send their contents.**
- The App Store Connect API key works for REST calls (apps, bundle IDs, certificates, devices: all returned 200). **`xcodebuild -authenticationKeyPath` rejects it** ("Authentication failed"), so signing relies on the Xcode account. Store metadata uploads can use the REST API directly (Yourline's `../../quote-widget/scripts/store/asc.swift` shows how; port it).
- App Store Connect: app record exists for `com.buildnest.mydailyhadith`; bundle IDs `com.buildnest.mydailyhadith` and `.widget`; App Group `group.com.buildnest.mydailyhadith`. The shared Play service account has access to MyDailyHadith. Version code 3 was uploaded through the Google Play Developer API.

## The rule, and how it is enforced

Never modify or add to the ahadith (`CLAUDE.md` rule 1, `SPEC.md` 3.1). Enforced by:
- `scripts/data/verify.py`: every displayed field in `hadith.sqlite` and `widget-pool.json` equals the HadeethEnc export cell, byte for byte (runs every build).
- `AppTests/HadithDatabaseTests.everyRecordMatchesTheSource`: the app's own database layer returns every field unchanged.
- Allowed presentation only: unwrapping square brackets around a whole grade/takhrij, benefit lines as a list, search highlights. Widgets and share images choose hadiths that fit whole; nothing is cut.

## Map

| Where | What |
|---|---|
| `data/source/`, `data/topics/` | HadeethEnc exports (ar v1.8.0, en v1.25.0, fr v1.17.0) and topic tree, as downloaded. The ar export is not in the build yet (see the feature section) |
| `data/grade-classes.json` | grade filter classes, drafted for owner review (not yet reviewed) |
| `scripts/data/` | `fetch.py` (owner-run), `xlsx.py`, `convert.py`, `verify.py`, `build.sh` |
| `tools/build-db/` | Swift (macOS) tool: SQLite DB, daily order, widget pools measured with CoreText |
| `HadithCore/` | Foundation-only core: normaliser, daily order, collections, grade classes, display rules, search query/highlight/ranking, widget layouts and pick, saved library, reference text, share-image rule, settings |
| `tests/vectors/core.json` | shared vectors generated by the independent Python reference in `scripts/vectors/generate_core.py`. Both cores pass them |
| `android/core/`, `android/app/` | Kotlin rules, Android SQLite and persistence, Compose screens, Glance widget, AlarmManager and WorkManager |
| `scripts/i18n/android.py`, `scripts/i18n/android.json` | Android resource generator and Android-specific interface copy in the same three languages |
| `App/`, `Widget/`, `Shared/` | iOS targets; tokens generated from `design/tokens.json` |
| `Shared/Localizable.xcstrings` | 113 strings, en/fr/ar; sync with `scripts/i18n/sync.sh` |
| `fastlane/` | store listing text (en/fr/ar) and Play icon; `docs/STORE-SETUP.md` for the owner |

Design system artifact (private to the owner): https://claude.ai/artifact/NxJSZuae97HyJ4KvQJ5iga. `design/tokens.json` is the source of truth for values.

## Decisions made with the owner

- Native iOS and Android; free; no network; name MyDailyHadith; English, French, Arabic; iOS 17 minimum, built with Xcode 27 / iOS 27 SDK.
- Daily pool: HadeethEnc topic "Virtues and Manners" (751 hadiths; 527 in French). Grade brackets dropped in display.
- Widgets (measured): no inline Lock Screen widget; small shows dara + title only; when today's hadith doesn't fit a size, that size shows its pool's hadith for the day.
- Reminder, Settings, About, onboarding as in SPEC 5.7–5.8. App icon Ruqʿah.

## Gotchas learned

- python.org Python on this Mac has no CA certificates: network scripts use `curl` via subprocess. Xcode's `/usr/bin/python3` is 3.9; keep scripts 3.9-compatible.
- zsh does not split unquoted variables: pass file lists with `find -print0 | xargs -0`.
- FTS4 standard syntax cannot restrict a phrase to a column (silently returns nothing); see `SearchQuery.matchExpression(column:)`.
- Swift 6: top-level globals in `tools/build-db` are main-actor isolated (helpers are `@MainActor`); `#require` cannot wrap mutating calls; `isolated deinit` needs a newer runtime than iOS 17.
- `String(localized:)` picks plural forms by `locale:` and wraps interpolations in bidi isolates (U+2068/2069).
- Debug launch arguments for screenshots are listed in `CLAUDE.md` (`-MDHOpenHadith`, `-MDHSearch`, `-MDHOpenTopic`, `-MDHWidgetGallery`, `-MDHSeedSaved`, `-MDHTab`, `-MDHRenderShare`, `-MDHOnboarding`). They compile only in Debug.
- Android framework SQLite binds `rawQuery` arguments as strings. Cast the language argument to INTEGER in the FTS document-ID expression, which has no column affinity.
- Amiri has a large font-wide bounding box. Android widgets and share images measure actual rendered glyph bounds and leave enough room for the whole text. Android widget layout widths and candidate pools live in `WidgetLayout.androidLayouts` and share the Swift data pipeline.
- Use only the dedicated phone and tablet devices on the shared Mac (see `CLAUDE.md`). The `MyDailyHadith_iPad` simulator uses an 11-inch iPad Air.

## Feature to build: Arabic-only hadiths and "Translated hadiths only"

Agreed with the owner on 2 December 2026. One feature, in two parts:

1. **Add the hadiths that HadeethEnc publishes only in Arabic.** Claude fetched the data (Part A). Codex builds the rest (Part B).
2. **Add the "Translated hadiths only" setting** (Part C), so English and French readers can hide hadiths without a translation in their language.

Build it on iOS and Android. Commit any work in progress first, so this change can be reviewed on its own.

### Part A — source export, committed as `156ad4c`

- **`data/source/hadeethenc-ar-v1.8.0.xlsx`.** HadeethEnc's Arabic export (updated 2026-10-14), downloaded by `python3 scripts/data/fetch.py exports ar`. The file is byte-identical to the download. The English (v1.25.0) and French (v1.17.0) exports were checked the same day and are still current.
- **`scripts/data/xlsx.py`.** It reads the Arabic export's own layout (`AR_FIELDS`: `id, title, hadith_text, explanation, word_meanings, benefits, grade, takhrij, link`). It chooses the layout from the language in the header and stays strict for all three exports.
- **`scripts/data/fetch.py`.** It now fetches `ar` with `en` and `fr`, and `exports ar` fetches one language.
- **`data/README.md`.** It notes the new file.

**What the Arabic export contains** (checked by script against the other exports and `data/topics/`):
- 3,582 hadiths. They include every hadith in the English and French exports.
- **1,254 are Arabic-only.** None has an English or French translation. Their ids run from 3057 to 66404.
  - 1,246 of them are in HadeethEnc's topic lists.
  - 8 are in no topic: 65585, 65960, 65990, 66108, 66109, 66117, 66285 and 66286. They are reachable by search only.
  - 271 are in the daily-pool topic, Virtues and Manners.
- **Links** are `https://hadeethenc.com/ar/browse/hadith/<id>` for every Arabic-only hadith.
- **Empty fields** among the Arabic-only hadiths: one has no benefits (65920). Every title, text, explanation, grade and takhrij is present.
- **Grades.** Four grade values were newly mapped in `data/grade-classes.json`:
  - `حسن لشواهده`
  - `حسن لطرقه`
  - `صحيح وحديث جابر حسن`
  - `صحيح إلا (نصف يوم من)`
- **`word_meanings`** (definitions of difficult words) exists only in this export. It is filled for most hadiths. Eighteen cells hold just `....`, and 135 are empty.
- **Where the Arabic exports disagree.** For the 2,328 shared hadiths, the Arabic export matches the `*_ar` columns of the English and French exports except in two hadiths:
  - **5457:** one vowel mark in the hadith text, `عِبَادُكَ` (Arabic export) against `عِبَادَكَ` (English and French exports).
  - **65065:** a different title vowelling, explanation and benefits, and a **different grade**. The Arabic export (October 2026) says `ضعيف` (weak). The English export (May 2026) says `صحيح`, with "Authentic hadith" in English. 65065 has no French translation.

### Part B — Arabic-only collection, committed as `c34cd7c`

Decisions taken, unless the owner changes them:
- **Arabic text source.** Hadiths in the English export keep their Arabic from that export's `*_ar` columns, as now. The Arabic shown then matches the translation beside it. The Arabic export supplies only the 1,254 hadiths that are missing from the English export. 65065 is flagged for the owner (see Waiting on the owner).
- **`word_meanings` is not shown or stored** in this change. Showing it would add a new section for every hadith, which needs the owner's decision.
- **Today, widgets and the reminder are unchanged.** Arabic-only hadiths stay out of `daily-order.json` and the widget pools. `DailyOrder.index` is `dayNumber % count`, so adding entries would change every day's hadith.
- **Display.** In the English and French interfaces, an Arabic-only hadith shows the Arabic text, explanation, benefits, grade and takhrij exactly as the source gives them. It shows no translation section and adds a note such as "The source has no English translation of this hadith yet." It works like the existing `TranslationFallbackNote`. In the Arabic interface it looks like any other hadith. **Never machine-translate or fill in anything.**

Steps:
1. **`convert.py`.** Read the Arabic export. Emit the 1,254 Arabic-only hadiths with `ar` fields only, and `en` and `fr` set to null. Record the Arabic export in `sources`. Fail if an id in the English or French export is missing from the Arabic export.
2. **`data/grade-classes.json`.** Draft classes for the four new grades, marked for owner review.
3. **build-db.**
   - Make the `hadith` table say which languages each hadith has: add `has_en` beside `has_fr`, or a languages mask.
   - Write only the `ar` rows and the `ar` FTS documents (docid `id*4+0`) for Arabic-only hadiths.
   - Add topic memberships as now, and add `source.ar.*` to `meta` for About.
   - Keep the daily order and the widget pools to hadiths with English.
   - Note the new database size in this file.
4. **`verify.py`, `AppTests/HadithDatabaseTests.everyRecordMatchesTheSource` and the Android equivalent.**
   - Every Arabic-only record must equal its Arabic-export cells, byte for byte.
   - Existing records are still checked against the English and French exports.
   - The total is 3,582 hadiths.
   - Update the hard-coded counts in `AppTests/HadithDatabaseTests.swift`, `scripts/vectors/generate_core.py`, `tests/vectors/core.json` and `SPEC.md`.
5. **Both cores and apps.**
   - The hadith model allows a missing English translation.
   - The reader, card, search rows, Saved, the copy-with-reference text and share images all handle a hadith with Arabic only. Share images use the Arabic grade and takhrij.
   - "Open on HadeethEnc" uses the source's `/ar/` link.
   - About lists the Arabic export's version.
   - Add shared vectors for the reference text and display rules of an Arabic-only hadith.

### Part C — "Translated hadiths only", implemented on both platforms

**Behaviour**
- Settings › Reading has one switch, **"Translated hadiths only"**. It is **on by default** and appears only in the English and French interfaces. The Arabic interface always shows every hadith.
- "Translated" means translated into the interface language:
  - **English:** the switch hides the 1,254 Arabic-only hadiths.
  - **French:** it hides those plus the 538 hadiths that have only an English translation, which currently appear with the English fallback (SPEC 5.9).
- **Search results and topic lists, including topic counts:** when the switch is on, show only translated hadiths. When it is off, show everything, with the fallback or Arabic-only note.
- **When the switch hides matches,** end the results with a line such as "14 more hadiths match but have no French translation. Show them." Tapping it includes them for that search or topic only and does not change the setting.
  - Use a plural form, with all six Arabic forms in the catalog even though the Arabic interface never shows this line, as `LocalizationTests` expects.
  - Arabic searches in the English and French interfaces are where this line matters most, because Arabic-only hadiths match Arabic words.
- **Unchanged by the switch:**
  - Today, the widgets and the reminder (translated only, per Part B and SPEC 5.9).
  - Saved, which always shows everything the user saved.
  - Opening a hadith directly from a link, widget, notification or saved item.
- This is filtering only. Do not alter any hadith field.

**Where**
- **Settings:** a new field in `HadithCore` `Settings`, default true. Settings files saved without it decode as true. Port it to `android/core`.
- **Search filter:** in both cores (`SearchQuery`, and the database query that applies it), with a count of the hidden matches. Add shared vectors in `scripts/vectors/generate_core.py` and regenerate `tests/vectors/core.json`.
- **Screens:** on iOS, `SettingsView`, `SearchModel` and `SearchView`, and `TopicViews`. On Android, the matching Settings, Search and topic screens.
- **Strings:** the switch label, a footer explaining what it hides, the "more hadiths" line, and the Arabic-only note, in English, French and Arabic.
  - Sync the iOS catalog, then regenerate the Android strings with `scripts/i18n/android.py`.
  - Mark them for fluent review.
- **Spec:** update `SPEC.md` 3 (data source), 5.9 (French content gaps) and the Settings section.

### Tests and checks for B and C

- `verify.py` and `everyRecordMatchesTheSource` pass with 3,582 hadiths.
- **With the switch on:**
  - An English search hides Arabic-only hadiths.
  - A French search also hides hadiths with only an English translation.
- **With the switch off:** an Arabic word search in the English interface finds Arabic-only hadiths.
- The hidden count is correct.
- Saved still lists a saved untranslated hadith after the switch is turned on.
- The Arabic interface never shows the switch.
- On a phone and a tablet, in all three languages, check that the reader, sharing and copying work for an Arabic-only hadith (for example 3057).

## Next

- On the owner’s iPhone, tap the Mushaf to enter full screen, turn a page, then tap again to return with Contents, Reading options and navigation restored at that page. Double-tap while zoomed to confirm the view resets within full screen.
- On the owner’s iPhone and tablet, read page 3 at normal size and zoomed in. Review the ṣilā sign in 2:7 and the small mīm in 2:10 with a fluent reader. Compare pages 5 and 6 as a spread and one at a time. Check the opening pages and the signs at 11:41 and 12:11 in Day and Night.
- Check long-press copy, then open the same ayah from Contents › Ayahs. Try `2:7` and its Arabic text. Rotate the tablet and relaunch to check the saved position. With airplane mode enabled, search for Hizb 12 and check that it opens page 112.
- On a physical Android device, slide from 5 to 6 and curl from 6 to 7. Try reversing and cancelling a turn. On a landscape tablet, check that one leaf turns across the spine. Pinch and pan in all four directions, then double-tap to reset.
- The owner can review the vector reader in TestFlight build 10 and Play Alpha version code 8.

0. Check the new reading flow on a physical phone.
   - In English and French, confirm **Translated hadiths only** starts on in Settings › Reading. Search for `3057`, tap **Show them**, and open the result. Check the Arabic text, the missing-translation note and the Arabic HadeethEnc link. Save it, copy with reference, and open the text and image share previews.
   - Open `3057` from Saved with the switch on. Turn it off and search again. In French, also search for `1751` to check the labelled English fallback.
   - In Arabic, confirm Reading omits the switch and search finds `3057`. Open it from Saved and check copy and sharing.
1. Deploy the landing-site privacy and support pages. On 2 December 2026, the public `/privacy` and `/support` URLs still served the landing page. Verify the published policy, save its URL in Play Console, then reopen the Data safety draft and save the verified answer.
2. Create or select a dedicated MyDailyHadith tester list and add the testers’ Play countries if they are outside Canada. Verify content rights and use Publishing overview to submit the staged changes. After approval, share the opt-in link. This account needs 12 testers opted in for 14 consecutive days before applying for production access.
3. Alpha testers can update to build 8 in Google Play.
4. The Owners group can update to build 10 in TestFlight. For iOS production preparation, complete the store screenshots and any remaining App Store Connect requirements.

## Waiting on the owner

- Confirm HadeethEnc's republishing terms before submission (both stores ask about third-party content rights).
- Landing-site deployment for `mydailyreminder.ca/privacy` and `mydailyreminder.ca/support` before store submission.
- **Hadith 65065:** HadeethEnc's newer Arabic export grades it `ضعيف` (weak). The English export, which the app uses, grades it `صحيح` ("Authentic hadith"). The build uses the English export as supplied. The owner will decide how to handle the discrepancy in a future release. Hadith 5457 differs by one vowel mark only.
- Whether to show `word_meanings` (definitions of difficult words) from the Arabic export, as a new reader section. It is not part of this feature.
- Review the four new grade classes in `data/grade-classes.json`.
- Fluent review of the French and Arabic interface (`Shared/Localizable.xcstrings`) and store text (`fastlane/`).
