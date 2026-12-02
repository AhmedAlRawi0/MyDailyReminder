# Handoff — MyDailyHadith

For the next agent (Codex) taking over from Claude on 1 December 2026. Read this, then `CLAUDE.md` (how to work; its rules apply to you), `SPEC.md` (what to build) and `DESIGN.md` (how it looks). Keep this file current: update **Status** and **Next** at the end of every session.

## Status

- **iOS app: milestones 1–6 done** (SPEC section 9): data pipeline and core, Today and reader, widgets and daily reminder, search and topics, Saved/folders/notes/copy/share, French and Arabic, Settings, About, onboarding. 58 tests pass (33 in `HadithCore`, 25 app tests).
- **App icon**: حديث in Ruqʿah (Aref Ruqaa), chosen by the owner.
- **Arabic app name**: حديث اليوم under the icon (`Shared/InfoPlist.xcstrings`) and inside the Arabic interface (`MyDailyHadith` key in `Shared/Localizable.xcstrings`). The Arabic App Store name could not be set to it (taken by another developer), so the store name stays MyDailyHadith. In milestone 7, use حديث اليوم as the Android app label in Arabic; the Play title in `fastlane/android/metadata/ar/title.txt` is set to it but not yet uploaded (Play may also refuse it).
- **TestFlight**: version 1.0.0, build 1 (milestones 1–6) and **build 2** (adds the Arabic name حديث اليوم), both uploaded 1 December 2026 from the `hadith-app` branch. The owner adds testers in App Store Connect › TestFlight. **The next upload must be build 3.**
- **App Store metadata uploaded** (1 December 2026) with `swift scripts/store/asc_metadata.swift --apply`: name, subtitle, description, keywords and promotional text in English, French and Arabic, and categories Reference and Education. The app's primary language is **English (Canada), `en-CA`**; the script puts the `fastlane/metadata/en-US` text there rather than adding a second English listing. Not set yet: privacy policy, support and marketing URLs (pages don't exist), screenshots, age rating, price, content rights, review notes, copyright.
- **Not started**: milestone 7 (Android), milestone 8 (release prep).
- **Owner has tested on an iPhone 13 mini** up to milestone 5 and liked it; milestone 6 not yet confirmed on the phone.

## Git

All work is on one branch, **`hadith-app`** (pushed to `origin`, `AhmedAlRawi0/MyDailyReminder`, and tracking it). It holds every milestone so far as separate commits on top of `main`; the earlier per-milestone branches were folded into it and deleted on 1 December 2026 at the owner's request. **`main` is untouched; no pull requests are open.** The repository belongs to the wider MyDailyReminder team; only change `mydailyhadith-app/` without asking.

For new work, start a short-lived branch off `hadith-app` per milestone (for example `hadith-app-m7-android`; not `hadith-app/…`, which Git cannot create next to a branch named `hadith-app`), and merge it back into `hadith-app` when the owner has checked it.

Commit only when the owner asks; end commit messages with the attribution line the harness gives you. Ask before pushing or opening pull requests. Before any push, scan the commits for credentials (none of `.env`, `.secrets/`, key or issuer ids may appear).

## Build, test, ship

From `mydailyhadith-app/` (full table in `CLAUDE.md`):

```sh
xcodegen generate
xcodebuild test -scheme App -destination 'platform=iOS Simulator,name=MyDailyHadith_iPhone' -derivedDataPath .build/DerivedData
cd HadithCore && swift test
```

The widget target's pre-build step rebuilds the hadith database when inputs change and runs `scripts/data/verify.py` on every build (a clean environment via `env -i`, so Xcode's iOS SDK variables don't reach the macOS tools).

**TestFlight upload** (what produced build 1). Bump `CURRENT_PROJECT_VERSION` in `project.yml` first; builds 1 and 2 are taken.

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
- App Store Connect: app record exists for `com.buildnest.mydailyhadith`; bundle IDs `com.buildnest.mydailyhadith` and `.widget`; App Group `group.com.buildnest.mydailyhadith`. Play Console: see `docs/STORE-SETUP.md` (the owner was creating the app; confirm the service account has access before uploading).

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
| `tests/vectors/core.json` | shared vectors from `scripts/vectors/generate_core.py` (independent Python reference). **The Kotlin port must pass these.** |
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
- Shared machine: use only the `MyDailyHadith_iPhone` simulator; never kill other processes or emulators (see `CLAUDE.md`).

## Next

1. **Wait for the owner's TestFlight check** of build 1 (all of milestones 3–6 on the phone). Fix what they report first.
2. **Milestone 7: Android** (SPEC 7.4, 13-style approach of Yourline in `../../quote-widget/android` and `docs/ANDROID.md` there):
   - `android/core`: Kotlin port of `HadithCore`, passing every case in `tests/vectors/core.json` (normalise, dayNumber, dailyIndex, splitmix64, shuffle, updatedOrder, collections, unwrapped, isLongGrade, benefitLines, hasContent, dailyPick, widgetPick, reminderBody, searchQuery, highlight, rankOrder, referenceCopy). Count Unicode code points, not UTF-16 units.
   - `android/app`: Compose screens mirroring iOS; ship `hadith.sqlite` and `widget-pool.json` as assets; FTS4 queries as in `App/Data/HadithDatabase.swift`; no INTERNET permission.
   - Glance widget: Android widget sizes differ from iOS; decide its content width and add an Android `WidgetLayout` (and pools) through `tools/build-db`, measured the same way; keep "never cut".
   - Strings: generate `strings.xml` (en, fr, ar) from `Shared/Localizable.xcstrings`, as Yourline's `android/strings/generate.py` does; fail on missing translations.
   - Use the emulator rules in `CLAUDE.md` (a dedicated `MyDailyHadith_Pixel`, free console port).
3. **Milestone 8: release prep**: screenshots in three languages (iPhone 6.9-inch, Play phone), listing text is already uploaded (re-run `scripts/store/asc_metadata.swift` after editing `fastlane/metadata/`), URLs once the pages exist, privacy answers, review notes (`docs/STORE-SETUP.md` A8), Play internal test then closed test (12 testers, 14 days).

## Waiting on the owner

- Confirm HadeethEnc's republishing terms before submission (both stores ask about third-party content rights).
- Privacy and support pages: proposed at `mydailyreminder.ca/app/privacy` and `/app/support` (needs the team's OK for `mdr-landing`), or a Cloudflare page as for Yourline. Required before submission.
- Review `data/grade-classes.json`.
- Fluent review of the French and Arabic interface (`Shared/Localizable.xcstrings`) and store text (`fastlane/`).
- Play Console: app created and the service account given access.
