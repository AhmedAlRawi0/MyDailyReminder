# MyDailyHadith — Identity and Design System

This file defines how MyDailyHadith looks and sounds. `SPEC.md` says what to build; this says how it should feel. Every screen and widget follows it.

The live design system, with component previews in both themes, is at https://claude.ai/artifact/NxJSZuae97HyJ4KvQJ5iga (private to the owner). The tokens' source of truth is `design/tokens.json`; the Swift and Kotlin token files are generated from it (`scripts/design/`). If this file, the artifact and `tokens.json` disagree, `tokens.json` wins for values and this file wins for rules. A change to one is made to all three in the same pull request.

Units: `px` in the token file means points on iOS and dp on Android; font sizes are points and sp, scaled by Dynamic Type and the Android font scale.

## 1. Identity

**Name.** MyDailyHadith in English and French. حديث اليوم in the Arabic interface and under the launcher icon.

**Promise.** Authentic hadith, every one exactly as it was received, with its source.

**The idea: the collated manuscript.** Paper, ink, lapis and a little gold, as in an illuminated manuscript. The interface stays quiet so the hadith carries the voice.

**The mark: the dara.** Early hadith scribes drew a small circle, the *dara* (دارة), between one hadith and the next, and put a dot inside it once the copy had been checked against the original. The dotted dara is the brand mark. It says what the app promises: this text was checked against its source and nothing was changed.

- A `gold` ring with a centred `gold` dot (30% of the ring). `dara-md` on cards and in the reader, `dara-sm` in widgets and result rows.
- One per hadith, at the head of its card, row or widget. Never a pattern, a bullet or decoration inside the app.
- The open ring (no dot) marks a placeholder while content loads, and nothing else.
- Hidden from VoiceOver and TalkBack.

## 2. The hadith text is never edited

This rule comes before every design choice (`SPEC.md` 3.1).

- Never truncate a hadith to fit. Small surfaces choose a hadith that fits whole. Result rows show the full title and wrap.
- Never style part of a hadith differently, except the words that matched a search (`gold-tint` behind `ink`).
- Honorifics appear exactly as the source writes them. Never replace them with a symbol such as ﷺ.
- Grade and takhrij appear as the source words them, without square brackets that wrap the whole field.
- A section whose source field is empty is left out. Nothing fills it.
- Every hadith screen and share shows the source: the HadeethEnc link on screen, "HadeethEnc.com" and the link on a shared image or copied text.

## 3. Voice

| Do | Don't |
|---|---|
| Say what a control does: "Copy with reference", "Save", "Next hadith" | Clever or devotional labels: "Spread the reward" |
| Sentence case: "Daily reminder" | Title Case or ALL CAPS |
| Speak to one person, sparingly: "Choose when your reminder arrives" | Exclamation marks, emoji, streaks, guilt ("You missed 3 days") |
| Use the source's terms: "Grade", "Source", HadeethEnc's topic names | Invent ratings, scores or topic names |
| Explain limits plainly: "No hadith matches these words. Try fewer words, another spelling, or remove a filter." | Blame the user |

- Every string is translated into English, French and Arabic. Never build a sentence from fragments.
- French follows French typography: a non-breaking space before `:` `;` `?` `!` and inside « guillemets ».
- The interface never comments on a hadith's meaning. Explanation and benefits are the source's, under their own headings.

## 4. Colour

Colours are named for their job. Day and Night follow the system appearance unless the user picks one.

| Token | Day | Night | Use |
|---|---|---|---|
| `paper` | `#f7f5f0` | `#0e1220` | Page ground of every screen and the widget background. |
| `surface` | `#ffffff` | `#161b2b` | Raised surfaces: the hadith card, result rows, sheets, the tab bar. |
| `surface-sunk` | `#eeebe3` | `#1e2436` | Fields and idle segmented controls set into the page: the search field, the language switch track. |
| `hairline` | `#ded8cc` | `#2b3249` | Decorative borders and dividers. Never the only edge of a control. |
| `edge` | `#8c8778` | `#6b7594` | Borders that define a control (search field, secondary button, idle chip). |
| `ink` | `#141826` | `#ede9df` | Hadith text and primary interface text. |
| `ink-muted` | `#555a69` | `#a2a6b5` | Supporting text: the takhrij, dates, captions, placeholders. |
| `lapis` | `#233f8f` | `#93abf2` | The working colour: primary buttons, selected chips and tabs, links, the focus ring. |
| `on-lapis` | `#ffffff` | `#0e1220` | Text and icons on a lapis fill. |
| `lapis-tint` | `#e2e7f5` | `#233056` | The grade badge and the selected segment of the language switch. Carries `lapis` text. |
| `gold` | `#a07a22` | `#d6b25b` | Illumination only: the dara and the rule beside a widget's dara. |
| `gold-tint` | `#f3e6c4` | `#3a3220` | Behind the words that matched a search. Carries `ink` text. |
| `danger` | `#b3261e` | `#f2b8b5` | Destructive actions and errors, always with a word. |

Rules:

- Depth comes from `surface` on `paper` with a `hairline` border. No shadows, no gradients.
- `lapis` is the only working colour. `gold` is never text, an icon, a button or a background.
- Text pairs meet WCAG AA (4.5:1) in both themes: `ink` and `ink-muted` on `paper`, `surface` and `surface-sunk`; `ink` on `gold-tint` and `lapis-tint`; `lapis` on `paper`, `surface`, `surface-sunk` and `lapis-tint`; `on-lapis` on `lapis`. `edge` and `gold` meet 3:1 on every ground they sit on. All checked on 1 December 2026; recheck when a value changes.
- Meaning never rests on colour alone. Grades are words, never colour codes.

## 5. Typography

**The hadith is set in book faces, the interface in Readex Pro.** All three faces are bundled (SIL Open Font License) and credited in About.

| Style | Face | Size / line | Weight | Use |
|---|---|---|---|---|
| `hadith-ar` | Amiri | 24 / 44 | 400 | Arabic hadith text in the reader and on the Today card. |
| `hadith-ar-compact` | Amiri | 19 / 34 | 400 | Arabic titles in widgets and search results. |
| `explanation-ar` | Amiri | 19 / 36 | 400 | Arabic explanation and benefits. |
| `hadith` | Literata | 19 / 30 | 400 | English and French hadith text. |
| `hadith-compact` | Literata | 16 / 24 | 500 | Titles in widgets and search results. |
| `explanation` | Literata | 17 / 28 | 400 | Explanation and benefits. |
| `widget-title-ar` | Amiri | 17 / 28 | 400 | Arabic titles in the small widget. Fixed size. |
| `widget-title` | Literata | 15 / 21 | 500 | English and French titles in the medium widget. Fixed size. |
| `widget-title-sm` | Literata | 13 / 17 | 500 | English and French titles in the small widget. Fixed size. |
| `display` | Readex Pro | 32 / 38 | 600 | One screen title per screen. |
| `title` | Readex Pro | 20 / 26 | 600 | Section and sheet titles, topic names. |
| `headline` | Readex Pro | 17 / 24 | 500 | Button labels, settings row titles. |
| `body` | Readex Pro | 16 / 24 | 400 | Interface prose. |
| `label` | Readex Pro | 14 / 20 | 500 | Grade badges, chips, tabs, segmented controls. |
| `caption` | Readex Pro | 13 / 18 | 400 | The takhrij, dates, result counts. The smallest text. |

- Amiri's tall leading keeps the tashkeel clear; never tighten it. No letter spacing on Arabic. `display` has -0.01em tracking in Latin only.
- Every style scales with Dynamic Type and the Android font scale, except the widget styles: widgets are fixed so each size can choose hadiths that fit it whole. The reader's text-size control (80% to 200%) scales the hadith faces on top of that.
- Hadith text runs at most about 34em wide.

## 6. Layout, spacing and shape

Spacing: `space-1` 4, `space-2` 8, `space-3` 12, `space-4` 16, `space-5` 24, `space-6` 32, `space-7` 48.
Radius: `radius-sm` 10, `radius-md` 16, `radius-lg` 24, `radius-pill` capsule.
Sizes: `target-min` 44, `button-height` 52, `dara-md` 22, `dara-sm` 14.

- Screen side margin `space-4`. Padding inside the hadith card `space-5`. `space-5` between the Arabic and the translation; `space-6` between reader sections.
- Hadith card, sheets and widgets: `radius-lg`. Result rows and segmented controls: `radius-md`. Grade badge and search field: `radius-sm`. Buttons and chips: `radius-pill`.
- The Arabic comes first, then the translation. In the Arabic interface there is no translation.
- On tablets, adapt to the available window and pane widths. Keep a comfortable line length in a single reading column. Use two columns for Arabic and its translation when both fit with their full type sizes. Preserve the Arabic-first reading order and stack at accessibility sizes.
- In wide windows, keep Search and Saved beside the reader. Outline the selected result in `lapis` and announce its selection to assistive technology.
- **Right to left.** The Arabic interface mirrors the whole layout. Arabic text is always right-aligned; English and French text is always left-aligned, even inside the Arabic interface. Use leading and trailing, never left and right.

## 7. Components

Each has a preview and guidelines in the design system artifact. App code builds them from the tokens above; no raw colours, sizes or spacing in screens or widgets.

| Component | What it is | Key rules |
|---|---|---|
| `DaraMark` | The mark | Section 1. |
| `HadithCard` | Today: one hadith in full | Dara and date, Arabic, translation, source line (tapping opens the reader), then a `hairline` and the action row. Grows with the text; never clamped. The text is read as one element. |
| `HadithActions` | The action row under a hadith | Save (bookmark, filled when saved), Folders, Copy, Share: icon over a `caption` label, equal widths, at least `target-min` tall. VoiceOver labels say the full action ("Copy with reference", "Remove from Saved"). |
| `ShareCard` | The shared image | `paper` in the Day palette, `space-6` padding, 360 pt wide: dara and HadeethEnc number, Arabic, translation, source line, a `hairline`, then "HadeethEnc.com" and "MyDailyHadith". |
| `Toast` | A brief confirmation, such as "Copied with reference" | `paper` text on an `ink` capsule at the top, fades after about 2 seconds, announced to VoiceOver. |
| `SourceLine` | Grade badge and takhrij | Badge: `label`, `lapis` on `lapis-tint`. Takhrij: `caption`, `ink-muted`, wraps freely. A grade with line breaks or over 40 characters is set as a `caption` block in `ink-muted` below the badge row, not squeezed into the badge. |
| `SearchField` | The way into search | `surface-sunk`, `edge` border, `radius-sm`, at least `target-min` tall; Clear appears once there is text. |
| `FilterChip` | Grade, collection and topic filters | Idle: `surface`, `edge` border, `ink`. Selected: `lapis` fill, `on-lapis` text and a checkmark, announced as selected. Wrap, never scroll sideways. Labels from the source. |
| `ResultRow` | One search result | `dara-sm`, the full title with matches in `gold-tint`, the Arabic title, the source line. `surface`, `hairline`, `radius-md`. |
| `Button` | Actions | Primary `lapis` (at most one per screen), secondary `surface` with `edge`, quiet `lapis` text, danger `danger` text. Pressed darkens, focus 2px `lapis` ring offset 2, disabled 45% opacity. Stack at accessibility sizes. |
| `LanguageSwitch` | العربية, English, Français | Each option written in its own language. Selected: `surface` with `lapis` text and `edge` outline on the `surface-sunk` track. |
| `TabBar` | Today, Qur’an, Search, Saved, Settings | Platform tab bar styled with tokens. Selected `lapis`, others `ink-muted`. |
| `Widget` | Home screen and Lock Screen | `paper` ground. Small: `dara-sm` with a `gold` rule, then the title (`widget-title-sm`, or `widget-title-ar` in Arabic). Medium: the title (`widget-title`, or `hadith-ar-compact`), then a footer of `dara-sm`, the grade and, when the line fits whole, " · " and the takhrij, in `caption`. Large: the Arabic title (`hadith-ar-compact`), the translated title (`hadith-compact`), and a two-line footer. Lock Screen: the title only, in the system font. Fixed sizes; only hadiths measured to fit whole (`SPEC.md` 5.6). |

## 8. Iconography

- Platform icons: SF Symbols on iOS; Material Symbols Outlined, weight 400, on Android.
- Fixed meanings: bookmark for Save, square-on-square for Copy with reference, share arrow for Share, magnifier for Search, sun on the horizon for Today, gear for Settings.
- Directional icons mirror in Arabic.
- No emoji, illustrations or religious glyphs as decoration. The dara is the only drawn mark.

## 9. Motion

A new hadith cross-fades in over 0.25 seconds. Sheets use the platform transition. Nothing bounces, loops or celebrates. With Reduce Motion, changes are instant.

The Qur’an pager follows the drag. A short lapis rule at the physical edge identifies the current leaf in a narrow window. The two sides of a spread slide when shown one at a time. Turns between spreads lift a single sheet and reveal the stationary page underneath. iOS uses UIKit’s page curl. Android projects the live page around a curved fold with an illuminated edge and a cast shadow. In landscape the back of the turning sheet shows the facing page in the next spread. Reduce Motion keeps the swipe and suppresses the curl. The Mushaf uses the same paper colour for the sheets, margins and reader controls. Day uses warm paper and Night uses dark paper with light ink. The publisher’s verse seals, surah headings and recitation marks use the same readable ink. Each page preserves its printed contours and uses the same aspect ratio and fit transform for the same viewport. Draw the outlines at the current zoom. Running headings align with the centered text column and the folio is centered. A tap switches between the regular Qur’an tab and a full-screen page. Contents and Reading options belong in the regular tab.

## 10. App icon

The word حديث (hadith) in Ruqʿah calligraphy, set in Aref Ruqaa Bold, `gold` (Night value) on a solid `lapis` (Day value) square, sized by its ink to 64% of the width and centred optically. Chosen by the owner on 1 December 2026 from five calligraphic styles. Drawn by `scripts/design/make_icon.swift`; the font (SIL Open Font License) lives beside it and is not bundled in the app. Android adaptive icon: the same word inside the safe zone; monochrome variant: the word alone. Inside the app, the dara stays the mark for each hadith.

## 11. Accessibility

- Contrast as in section 4.
- Focus ring: 2px solid `lapis`, offset 2, on every focusable control.
- Touch targets at least `target-min`.
- A hadith card or result row is read as one element: text, then grade, then takhrij. Arabic text carries the Arabic language tag so it is read with an Arabic voice.
- At the largest text sizes, cards scroll and side-by-side buttons stack.

## 12. Adding to the system

Add a token before using a new value: in `design/tokens.json`, this file and the artifact, in the same pull request, then regenerate the platform token files.
