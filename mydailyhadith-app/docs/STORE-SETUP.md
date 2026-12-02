# MyDailyHadith — store setup for the owner

What to create in Apple's and Google's consoles, with every value to enter. Steps marked **now** can be done before any build exists. Everything the agent can upload later (listing text, screenshots, builds) is marked as such; you only create the records and answer the declarations.

The listing text for each language is in `fastlane/metadata/<locale>/` (App Store) and `fastlane/android/metadata/<locale>/` (Google Play). The French and Arabic text needs a fluent reader before release.

## Before you start: two things to settle

1. **HadeethEnc's terms.** Both stores ask whether you have the rights to third-party content. Confirm HadeethEnc's republishing terms (their site's Terms and Policies, or ask through hadeethenc.com's contact page) before you answer "yes" at submission. Creating the records can go ahead.
2. **Privacy policy and support pages.** Both stores need a privacy policy URL and Apple needs a support URL. The pages are implemented in `mdr-landing` at `https://mydailyreminder.ca/privacy` and `https://mydailyreminder.ca/support`. Deploy the site before adding the URLs to the consoles.

Support email used in the listings: `mydailyreminder24@gmail.com` (the team's public address). Change it if you want replies to come to you.

---

## Apple

### A1. Identifiers (now) — developer.apple.com > Certificates, Identifiers & Profiles

1. **Identifiers > App Groups > +**
   - Description: `MyDailyHadith shared`
   - Identifier: `group.com.buildnest.mydailyhadith`
2. **Identifiers > App IDs > + > App**
   - Description: `MyDailyHadith`
   - Bundle ID (explicit): `com.buildnest.mydailyhadith`
   - Capabilities: tick **App Groups**, then **Configure** and select `group.com.buildnest.mydailyhadith`.
3. Again for the widget:
   - Description: `MyDailyHadith Widget`
   - Bundle ID (explicit): `com.buildnest.mydailyhadith.widget`
   - Capabilities: **App Groups**, the same group.

No push notifications capability is needed: the daily reminder is a local notification.

### A2. App record (now) — App Store Connect > Apps > + > New App

| Field | Value |
|---|---|
| Platforms | iOS |
| Name | `MyDailyHadith` |
| Primary language | English (U.S.) |
| Bundle ID | `com.buildnest.mydailyhadith` |
| SKU | `mydailyhadith-ios` |
| User access | Full access |

If Apple says the name is taken, try `MyDailyHadith: Daily Hadith` and tell the agent, which will update `fastlane/metadata/*/name.txt`.

### A3. App Information (now)

| Field | Value |
|---|---|
| Subtitle (English) | `Authentic hadith, with sources` (the agent can upload it) |
| Category | Primary **Reference**, secondary **Education** |
| Content rights | "Yes, it contains, shows or accesses third-party content", and tick "I have the necessary rights" **only after** the terms check above |
| Age rating | Answer **None** or **No** to every question. Expected result: **4+**, as for other scripture and reference apps. The app has no web view, no user-generated content, no chat and no purchases. |
| Made for Kids | No |
| Localizations | Add **French (France)** and **Arabic** (App Store Connect calls it `ar-SA`) |

### A4. Pricing and Availability (now)

- Price: **Free** (USD 0.00).
- Availability: all countries and regions.
- No in-app purchases.

### A5. App Privacy (now)

- Privacy Policy URL: `https://mydailyreminder.ca/privacy` (once the page exists).
- **Data Collection: "No, we do not collect data from this app."** The app has no account, analytics, crash reporting, ads or network requests. Saved hadiths, notes and settings never leave the phone.
- Then **Publish** the privacy answers.

### A6. Version 1.0 page (the agent fills most of it)

For each of English (U.S.), French (France) and Arabic, from `fastlane/metadata/<en-US|fr-FR|ar-SA>/`:

| Field | File | Limit |
|---|---|---|
| Promotional text | `promotional_text.txt` | 170 |
| Description | `description.txt` | 4,000 |
| Keywords | `keywords.txt` | 100 |
| Support URL | `support_url.txt` | |
| Marketing URL | `marketing_url.txt` | optional |
| Screenshots | made in milestone 8 | iPhone 6.9-inch, 3 to 10 per language |

The agent uploads text and screenshots with the App Store Connect API key in `.env`, as for Yourline. Fill these by hand:

| Field | Value |
|---|---|
| Copyright | `2027 Buildnest` (the year of release; App Store Connect adds the ©) |
| Devices | iPhone only (no iPad layout in v1) |
| App Review: sign-in required | No |
| App Review: contact | your name, phone and email |
| App Review: notes | Paste the text in section A8 |
| Version release | Manually release this version |

Export compliance is answered in the build (`ITSAppUsesNonExemptEncryption = NO`), so App Store Connect won't ask.

### A7. TestFlight (when the first build is uploaded)

- **TestFlight > Internal Testing > +**: create a group `Owner`, add yourself. Builds you archive from Xcode appear there.
- Install TestFlight on your iPhone and accept the invite.

### A8. Notes for App Review (paste at submission)

> MyDailyHadith shows authentic hadith (sayings of the Prophet Muhammad) in Arabic, English and French, with Home Screen and Lock Screen widgets.
>
> No sign-in is needed and the app makes no network requests. All content is bundled in the app.
>
> The hadith texts, translations, explanations, grades and sources come from HadeethEnc.com (the Encyclopedia of Translated Prophetic Hadiths), which publishes them for republication. They are shown without modification and credited on every hadith screen.
>
> To try it: the Today tab shows the day's hadith. The Search tab searches all hadiths (try "mercy"), filters by grade and collection, and browses topics. Save a hadith with the bookmark; it appears under Saved. Settings > Daily reminder schedules an optional local notification. Add the widget from the Home Screen widget gallery after opening the app once.

### A9. What the agent needs back from you (Apple)

- [ ] A1 to A5 done, and confirmation the bundle IDs and App Group match exactly.
- [ ] The Apple ID (the number) of the app record, from App Information. The upload tools use it.

---

## Google Play

### Current closed test handoff · December 2, 2026

Build **1.0.0 (1)** is uploaded to Closed testing – Alpha and staged in [Publishing overview](https://play.google.com/console/developers/7970326050049451288/app/4972128309371682967/publishing). It is awaiting submission for review. The listing includes copy and four phone screenshots in all three languages, the icon and the shared feature graphic. Release notes, category, public contacts, ages 13 and over, and the applicable app declarations are saved. The content rating and Advertising ID show as actioned.

1. Deploy the privacy policy page and enter `https://mydailyreminder.ca/privacy` in [Privacy policy](https://play.google.com/console/developers/7970326050049451288/app/4972128309371682967/app-content/privacy-policy).
2. Open [Data safety](https://play.google.com/console/developers/7970326050049451288/app/4972128309371682967/app-content/data-privacy-security). The draft answers that the app collects and shares no user data. Save it after the policy URL is live.
3. Create or select a dedicated MyDailyHadith email list or Google Group in the [Alpha Testers tab](https://play.google.com/console/developers/7970326050049451288/app/4972128309371682967/tracks/4700408544414940032?tab=testers). Canada is selected. Add countries for testers whose Play accounts are based elsewhere. The support email is already saved for feedback.
4. Confirm that distribution meets [HadeethEnc’s republishing terms](https://hadeethenc.com/en/home), then submit the staged changes from Publishing overview. After approval, share the opt-in link. This account’s dashboard requires 12 testers continuously opted in for 14 days to apply for production access.

The signed bundle is at `android/app/build/outputs/bundle/release/app-release.aab`. Gradle reads the upload key through ignored `android/keystore.properties` and the key is stored under the repository’s ignored `.secrets/`. Keep both backed up securely. The next upload uses version code 2. Existing service-account access is optional for future automation, since Play returned HTTP 403 for this app and the first bundle was uploaded in the signed-in Console.

### G1. Create the app (now) — Play Console > Create app

| Field | Value |
|---|---|
| App name | `MyDailyHadith` |
| Default language | English (United States) – en-US |
| App or game | App |
| Free or paid | Free |
| Declarations | Tick all three |

The package name, `com.buildnest.mydailyhadith`, is fixed by the first uploaded build, not typed here.

### G2. Give the uploader access (now) — Play Console > Users and permissions

The Yourline service account is reused; no new Google Cloud setup is needed.

1. **Invite new users** (or open the existing entry for the service account if it is already listed).
2. Email: the `client_email` in `.secrets/play-service-account.json` (it ends in `iam.gserviceaccount.com`). Ask the agent to print just that one field if you don't have it handy.
3. **App permissions > Add app > MyDailyHadith**, tick:
   - View app information and download bulk reports (read-only)
   - Release apps to testing tracks
   - Manage testing tracks and edit tester lists
   - Manage store presence
4. Save or send the invite.

Add **Release to production, exclude devices, and use Play App Signing** later, after the closed test.

### G3. Testers (now)

Your account needs a closed test with **at least 12 testers opted in for 14 days in a row** before this app can go to production.

- Use a dedicated email list or Google Group for the MyDailyHadith audience.
- Testers need an Android phone; they join from the link Play Console gives once the closed test is live.

### G4. Store settings (now) — Grow users > Store presence > Store settings

| Field | Value |
|---|---|
| App category | **Books & Reference** |
| Tags | Reference, Education, Religion (pick the closest Play offers) |
| Email | `mydailyreminder24@gmail.com` |
| Website | `https://mydailyreminder.ca` |
| External marketing | your choice |

The listing text (title, short and full description) for en-US, fr-FR and ar, plus graphics, is uploaded by the agent from `fastlane/android/metadata/`. Limits: title 30, short description 80, full description 4,000. Graphics made in milestone 8: icon 512 × 512, feature graphic 1024 × 500, 2 to 8 phone screenshots per language.

### G5. App content declarations (Policy > App content)

| Declaration | Answer |
|---|---|
| Privacy policy | `https://mydailyreminder.ca/privacy` |
| Ads | No, the app does not contain ads |
| App access | All functionality is available without special access |
| Content rating | Use **All Other App Types**. Answer the IARC questionnaire against the full bundled collection, including mentions of combat and physical punishment. Use the support email |
| Target audience | **13–15, 16–17, 18 and over**. "Could the app unintentionally appeal to children?" No |
| Data safety | **No** to "Does your app collect or share any of the required user data types?" (the agent can submit this through the uploader, as for Yourline) |
| Advertising ID | No |
| Government app | No |
| Financial features | None |
| Health | No |
| News app | No |

### G6. Android release builds

Run `./gradlew :core:test :app:bundleRelease :app:lintRelease` from `android/`. Upload the signed AAB to the intended track and check the version code before saving the release. Play’s Publishing overview shows changes that are still awaiting submission. The current closed test and the remaining steps are recorded above.

---

## Summary of fixed identifiers

| Item | Value |
|---|---|
| iOS bundle ID | `com.buildnest.mydailyhadith` |
| Widget bundle ID | `com.buildnest.mydailyhadith.widget` |
| App Group | `group.com.buildnest.mydailyhadith` |
| Android package | `com.buildnest.mydailyhadith` |
| SKU | `mydailyhadith-ios` |
| Name (all languages) | MyDailyHadith |
| Store locales | App Store: en-US, fr-FR, ar-SA. Play: en-US, fr-FR, ar |
| Price | Free, no in-app purchases |
| Privacy | No data collected |
