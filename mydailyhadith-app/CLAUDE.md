# CLAUDE.md

Instructions for AI coding sessions on the MyDailyHadith app. Read `SPEC.md` first; it defines what to build. This file defines how. Read `DESIGN.md` before any UI work.

This folder sits inside the shared MyDailyReminder repository. The backend, websites and `mydailyhadith-mobile` (an earlier Expo prototype) belong to the wider team: do not change anything outside `mydailyhadith-app/` without asking.

## Hard rules

1. **Never modify or add to the ahadith.** Every displayed hadith field is the HadeethEnc source cell, byte for byte (`SPEC.md` 3.1). No generated, summarised, translated, corrected or truncated hadith text, anywhere: code, data, tests, fixtures, screenshots or store listings. Test fixtures and screenshots use real records copied from the source by script, never retyped.
2. **Source files are never edited.** Files in `data/source/` and `data/topics/` are exactly as downloaded. Updating them is a deliberate owner-approved step (`scripts/data/fetch.py`).
3. **`scripts/data/verify.py` must pass** before any pull request and in CI. If it fails, fix the pipeline, never the check.
4. **No network code in the apps.** No URLSession, OkHttp, analytics, crash reporters or SDKs that phone home. The Android manifest has no INTERNET permission. Links to HadeethEnc open in the system browser. Only `scripts/data/fetch.py` touches the network, and only when the owner runs it.
5. **No third-party dependencies** without asking. iOS: Apple frameworks and the Swift standard library. Android: AndroidX, Jetpack Compose, Glance and JetBrains Kotlin libraries. Data scripts: the Python standard library.
6. **`HadithCore` imports Foundation only** and builds and tests on Linux. Its Kotlin port, `android/core`, uses no Android classes. A rule changed on one side is changed on the other, and `tests/vectors/core.json` passes on both.
7. **Widgets never open the database or search.** They read their bundled widget pool and the shared settings file only.
8. **Never commit secrets.** Store access lives in the repository root `.env` and `.secrets/`, which are git-ignored and excluded. Never print, copy, log or commit their contents. Scripts read paths from `.env`.
9. **Never hand-edit an `.xcodeproj`.** Change `project.yml` and run XcodeGen. Never hand-edit generated token files; change `design/tokens.json` and regenerate.
10. **Do not expand scope.** `SPEC.md` section 6 lists what is out of v1.

## Environment

The owner's Mac runs other projects and agents at the same time.

- Build output stays in this folder: `xcodebuild -derivedDataPath .build/DerivedData`.
- Simulators: use the dedicated `MyDailyHadith_iPhone` and `MyDailyHadith_iPad` devices. Never shut down, erase or reset other devices.
- Android: use the dedicated `MyDailyHadith_Pixel` or `MyDailyHadith_Tablet` emulator on a console port you have checked is free. Never `adb kill-server`, stop another emulator, or `./gradlew --stop`.
- Never kill a process you did not start. Check a port is free before using one.
- Do not change global git config, Homebrew packages, Xcode settings or SDK packages without asking.

## Commands

| Purpose | Command |
|---|---|
| Build the data | `python3 scripts/data/convert.py && swift run --package-path tools/build-db build-db && python3 scripts/data/verify.py` |
| Update the source data (owner-approved only) | `python3 scripts/data/fetch.py`, review its summary, then build the data |
| Regenerate shared test vectors | `python3 scripts/vectors/generate_core.py` (after building the data) |
| Verify the bundled Qur’an assets | `python3 scripts/quran/build.py` |
| Core tests | `cd HadithCore && swift test` |
| App Store listing text | `swift scripts/store/asc_metadata.swift` (plan), then `--apply` |
| Generate tokens | `python3 scripts/design/generate.py` |
| Pull new interface strings into the catalog (after a simulator build) | `scripts/i18n/sync.sh`, then translate the keys it lists |
| Open the Qur’an tab for simulator screenshots | `... launch ... -MDHTab quran -MDHOnboarding NO`; add `-MDHQuranFullScreen YES` to start full screen |
| Run in another language (simulator) | `... launch ... -AppleLanguages "(ar)" -AppleLocale ar_SA` (or `(fr)`, `fr_FR`); `-MDHOnboarding NO` skips the welcome |
| Redraw the app icon | `swift scripts/design/make_icon.swift` |
| Widget gallery, worst cases at iPhone SE sizes (debug builds) | `xcrun simctl launch MyDailyHadith_iPhone com.buildnest.mydailyhadith -MDHWidgetGallery YES -MDHGalleryLanguage en` (or `ar`, `fr`) |
| Open Search with a query, or a topic (debug builds) | `... launch ... -MDHSearch mercy`, `... -MDHOpenTopic 5` |
| Sample Saved data, the Saved tab, a share image (debug builds) | `... -MDHSeedSaved YES -MDHTab saved`; `... -MDHRenderShare <id>` writes Documents/share-<id>.png in the app's data container |
| Screenshot the reader (debug builds) | `xcrun simctl launch MyDailyHadith_iPhone com.buildnest.mydailyhadith -MDHOpenHadith <id>` |
| Generate project | `xcodegen generate` |
| App tests | `xcodebuild test -scheme App -destination 'platform=iOS Simulator,name=MyDailyHadith_iPhone' -derivedDataPath .build/DerivedData` |
| Android core tests | `cd android && ./gradlew :core:test` |
| Android build | `cd android && ./gradlew :app:assembleDebug` |

These commands are added as each milestone builds them.

## Conventions

- Swift 6 with strict concurrency, SwiftUI only, built with Xcode 27 and the iOS 27 SDK, iOS 17 minimum. Kotlin with Compose, minimum API 26.
- Logic goes in `HadithCore` and `android/core`, tested directly. App and widget targets stay thin.
- The database is opened read-only. User data (Saved, folders, notes, settings) is Codable JSON in the App Group container (Android: app-private files), through core store types, written atomically.
- Every user-facing string is translatable into English, French and Arabic, with no sentences built from fragments. iOS strings in `Shared/Localizable.xcstrings` (one catalog for the app and the widget); Android strings will be generated from the same catalog. `LocalizationTests` fails on a missing or stale translation. When one English word needs two translations (the Saved tab and the Saved state of the button), give it its own key with an English value (`Saved.action`). Counts use plural variations; Arabic has all six forms.
- Check every layout in Arabic (`-AppleLanguages "(ar)"` on iOS). Use leading and trailing, and mirrored directional icons.
- Dynamic Type, Android font scale, VoiceOver and TalkBack labels on every screen and widget from the start.
- UI uses the design tokens and components in `DESIGN.md`. No raw colours, font sizes or spacing in screens or widgets.

## How to work

1. One milestone at a time, in `SPEC.md` section 9 order. Do not start the next until the owner confirms the build on a phone.
2. One branch and small pull request per milestone or coherent part of one. Commit only when the owner asks.
3. Before reporting done: data verified, core tests, app build and tests all pass locally.
4. Each pull request says what was built, what the tests verify, what needs a device, and exactly what the owner should check on their phone.
5. If the spec is ambiguous, or a platform limit blocks a requirement, stop and ask. Propose the `SPEC.md` change in the same pull request once decided.

## Needs the owner

Apple Developer and Play Console setup (bundle ID, App Group, app records, service-account access), confirming HadeethEnc's terms, reviewing `data/grade-classes.json`, approving data updates, archiving iOS builds, on-device testing, and fluent review of French and Arabic text.
