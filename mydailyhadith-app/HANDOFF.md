# Handoff — MyDailyHadith

Read this, then `CLAUDE.md`, `SPEC.md` and `DESIGN.md`. Update **Status** and **Next** at the end of every session.

## Status

- **iOS app: milestones 1–6 done** (SPEC section 9): data pipeline and core, Today and reader, widgets and daily reminder, search and topics, Saved/folders/notes/copy/share, French and Arabic, Settings, About, onboarding.
- **App icon**: حديث in Ruqʿah (Aref Ruqaa), chosen by the owner.
- **Arabic app name**: حديث اليوم under the icon (`Shared/InfoPlist.xcstrings`) and inside the Arabic interface (`MyDailyHadith` key in `Shared/Localizable.xcstrings`). The Arabic App Store name could not be set to it (taken by another developer), so the store name stays MyDailyHadith. The Arabic Play listing title is also حديث اليوم.
- **TestFlight**: version 1.0.0, builds 1 and 2 were uploaded on 1 December 2026. **Build 3**, with native iPad support, was uploaded on 2 December 2026. **The next iOS upload must be build 4.**
- **App Store metadata uploaded** (1 December 2026) with `swift scripts/store/asc_metadata.swift --apply`: name, subtitle, description, keywords and promotional text in English, French and Arabic, and categories Reference and Education. The app's primary language is **English (Canada), `en-CA`**; the script puts the `fastlane/metadata/en-US` text there rather than adding a second English listing. Privacy and support URLs are prepared in the metadata files. Remaining store work includes setting the URLs, screenshots, age rating, price, content rights, review notes and copyright.
- **Android milestone 7 is implemented.** It has a native Compose app, a Kotlin port of the shared rules, a resizable Glance widget and an optional daily reminder. The Arabic launcher label is حديث اليوم. Android ships the same verified database and widget data, keeps all three languages installed for offline switching, and has no INTERNET permission.
- **Tablet layouts** are implemented for both apps. iPad has native portrait and landscape support and an adaptive tab bar. Android uses a navigation rail in wider windows. Search and Saved can keep a reader beside the list, and Arabic and its translation can sit side by side where both fit. Narrow windows and large text use a single column.
- **Checks** include 18 Kotlin test methods covering the shared vectors, 3 Android tests on the Pixel Tablet emulator, Android build and lint, and 59 iOS tests on the iPad Air simulator. Search retained the selected hadith when each tablet narrowed to a single pane. Saved also opened the reader alongside the list on both tablets.
- **Pixel emulator smoke checks** covered French fallback, Arabic right-to-left layout, saved folders and notes, image sharing, adding and opening the launcher widget, and a daily reminder that fired and opened its hadith.
- **Google Play Alpha** has signed version 1.0.0, version code 1, staged in Publishing overview. It has release notes and listing text in English, French and Arabic, four phone screenshots per language, the app icon and a shared feature graphic. Store category and contact information, the ages 13+ audience, no ads, unrestricted app access, and the government, financial and health declarations are saved. Play also marks Content ratings and Advertising ID as actioned.
- **Google Play submission** still needs the public privacy policy URL and the final Data safety save. The No data collected or shared answer is saved as a draft. Alpha availability is Canada and the feedback email is saved. MyDailyHadith needs its own tester list for a separate audience. See `docs/STORE-SETUP.md`.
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

**TestFlight upload**. Bump `CURRENT_PROJECT_VERSION` in `project.yml` first. Builds 1–3 are taken.

```sh
xcodegen generate
xcodebuild archive -scheme App -configuration Release -destination 'generic/platform=iOS' \
  -archivePath .build/MyDailyHadith.xcarchive -derivedDataPath .build/DerivedData -allowProvisioningUpdates
xcodebuild -exportArchive -archivePath .build/MyDailyHadith.xcarchive \
  -exportOptionsPlist .build/ExportOptions.plist -exportPath .build/export -allowProvisioningUpdates
```

`.build/ExportOptions.plist`: method `app-store-connect`, destination `upload`, teamID `AU8UT6NCV4`, signingStyle `automatic`, `manageAppVersionAndBuildNumber` false. Signing uses the Apple ID signed in to Xcode on the owner's Mac.

**Owner's iPhone 13 mini**: `xcodebuild … -destination 'platform=iOS,id=00008110-001631E43E3B801E' -allowProvisioningUpdates build`, then `xcrun devicectl device install app --device 00008110-001631E43E3B801E .build/DerivedData/Build/Products/Debug-iphoneos/MyDailyHadith.app`.

## Credentials

- Repository root `.env` (ASC key id and issuer, Play service-account path) and `.secrets/` (the `.p8` key and the Play JSON), copied from the owner's Yourline project. Git-ignored and also listed in `.git/info/exclude`. **Never print, copy, commit or send their contents.**
- The App Store Connect API key works for REST calls (apps, bundle IDs, certificates, devices: all returned 200). **`xcodebuild -authenticationKeyPath` rejects it** ("Authentication failed"), so signing relies on the Xcode account. Store metadata uploads can use the REST API directly (Yourline's `../../quote-widget/scripts/store/asc.swift` shows how; port it).
- App Store Connect: app record exists for `com.buildnest.mydailyhadith`; bundle IDs `com.buildnest.mydailyhadith` and `.widget`; App Group `group.com.buildnest.mydailyhadith`. The existing Play service account returned HTTP 403 for MyDailyHadith. The first Android bundle was uploaded in the signed-in browser.

## The rule, and how it is enforced

Never modify or add to the ahadith (`CLAUDE.md` rule 1, `SPEC.md` 3.1). Enforced by:
- `scripts/data/verify.py`: every displayed field in `hadith.sqlite` and `widget-pool.json` equals the HadeethEnc export cell, byte for byte (runs every build).
- `AppTests/HadithDatabaseTests.everyRecordMatchesTheSource`: the app's own database layer returns every field unchanged.
- Allowed presentation only: unwrapping square brackets around a whole grade/takhrij, benefit lines as a list, search highlights. Widgets and share images choose hadiths that fit whole; nothing is cut.

## Map

| Where | What |
|---|---|
| `data/source/`, `data/topics/` | HadeethEnc exports (en v1.25.0, fr v1.17.0) and topic tree, as downloaded |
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

## Next

1. Deploy the landing-site pages and verify https://mydailyreminder.ca/privacy publicly. Save that URL in Play Console, then reopen the Data safety draft and save the verified answer.
2. Create or select a dedicated MyDailyHadith tester list and add the testers’ Play countries if they are outside Canada. Verify content rights and use Publishing overview to submit the staged changes. After approval, share the opt-in link. This account needs 12 testers opted in for 14 consecutive days before applying for production access.
3. Keep the Android upload key and signing properties backed up securely. Build 1 is already in Play; the next Android upload uses version code 2. The current AAB was built with `cd android && ./gradlew :core:test :app:bundleRelease :app:lintRelease`.
4. For iOS production preparation, complete the store screenshots and any remaining App Store Connect requirements. App Store listing text is already uploaded.

## Waiting on the owner

- Confirm HadeethEnc's republishing terms before submission (both stores ask about third-party content rights).
- Landing-site deployment for `mydailyreminder.ca/privacy` and `mydailyreminder.ca/support` before store submission.
- Review `data/grade-classes.json`.
- Fluent review of the French and Arabic interface (`Shared/Localizable.xcstrings`) and store text (`fastlane/`).
- Play Console service-account access is optional for automating later releases. The signed-in Console is available for this release.
