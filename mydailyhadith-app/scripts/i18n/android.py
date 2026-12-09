"""Generate Android resources from the shared string catalogs and Android platform copy."""
import argparse
import json
import re
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "android/app/src/main/res"
FORMS = {
    "en": ("one", "other"),
    "fr": ("one", "other"),
    "ar": ("zero", "one", "two", "few", "many", "other"),
}
NAMES = {
    "Qur’an": "quran",
    "Page %lld": "quran_page_number",
    "Page %lld of %lld": "quran_page_progress",
    "Juz %lld": "quran_juz_number",
    "Hizb %lld": "quran_hizb_number",
    "%lld more hadiths match and have no English translation.": "more_hadiths_without_english",
    "%lld more hadiths match and have no French translation.": "more_hadiths_without_french",
    "Search and topics only show hadiths translated into your app language when this is on.": "translated_hadiths_only_help",
    "Text size %@": "text_size_value",
    "%lld hadiths": "hadith_count",
    "%lld hadiths mention “%@”": "hadith_query_count",
    "%lld saved": "saved_count",
    "A hadith every day, and the whole collection when you need evidence. Every hadith exactly as HadeethEnc.com published it, with its source.": "onboarding_intro",
    "A hadith every day, and the whole collection when you need evidence. Every hadith is shown exactly as HadeethEnc.com published it, with its grade and source. Free, with no ads and no account.": "about_intro",
    "A notification at this time each day with the day's hadith.": "reminder_description",
    "Add hadiths to this folder with Folders under any hadith.": "folder_empty",
    "Delete this folder? Its hadiths stay in Saved.": "delete_folder_message",
    "Hadiths whose grade carries a note or differs between narrations appear only without a grade filter.": "detailed_grade_help",
    "Hadiths you save appear here. Tap Save under any hadith.": "saved_empty",
    "MyDailyHadith comes from the team behind MyDailyReminder, which shares a daily verse and hadith by email and on the web.": "about_team",
    "No hadith matches these words. Try fewer words, another spelling, or remove a filter.": "search_empty",
    "Notifications are off for MyDailyHadith. You can turn them on in Settings.": "notification_permission_help",
    "Only you can see this note. It is not included when you copy or share.": "note_privacy",
    "Search hadith: a word, a topic, a narrator": "search_placeholder",
    "The app icon is set in Aref Ruqaa, also under the SIL Open Font License.": "icon_font_credit",
    "The day's hadith from MyDailyHadith.": "widget_description",
    "The hadiths, translations, explanations, benefits, grades and sources come from HadeethEnc.com, the Encyclopedia of Translated Prophetic Hadiths, and are shown without modification.": "about_source",
    "The source has no French translation of this hadith yet.": "french_fallback",
    "The widget shows a new hadith each day. Each size shows only hadiths whose titles fit it whole, so sizes may show different hadiths. Tap the widget to read the hadith in full.": "widget_behavior",
}
IOS_ONLY = {
    "Add MyDailyHadith to your Home Screen or Lock Screen to see the day's hadith there. Settings explains how.",
    "Lock Screen",
    "MyDailyHadith collects no data. It makes no network requests and has no account, analytics or ads. Your saved hadiths, notes and settings stay on this device; deleting the app deletes them.",
    "Touch and hold an empty area of the Home Screen, tap Edit, then Add Widget. Search for MyDailyHadith, choose a size, and tap Add Widget.",
    "Touch and hold the Lock Screen, tap Customize, then Lock Screen. Tap the area under the clock and choose MyDailyHadith.",
    "Choose the app language in Settings. MyDailyHadith is in English, French and Arabic.",
}
FORMAT = re.compile(r"%(?:(\d+)\$)?(lld|@|arg)")


def android_format(value):
    index = 0

    def replace(match):
        nonlocal index
        position, kind = match.groups()
        index += 1
        return f"%{position or index}${'s' if kind == '@' else 'd'}"

    return FORMAT.sub(replace, value)


def xml(value):
    # Android string resources interpret quotes, apostrophes and whitespace after XML parsing.
    return '"' + escape(value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")) + '"'


def value(unit, source=False):
    if (not source and unit["state"] != "translated") or not unit["value"]:
        raise ValueError(f"Incomplete translation: {unit}")
    return unit["value"]


def localized(key, entry, language):
    translations = entry["localizations"]
    if language == "en" and "en" not in translations:
        return key
    loc = translations[language]
    if "substitutions" in loc:
        base = value(loc["stringUnit"])
        (name, substitution), = loc["substitutions"].items()
        if substitution["argNum"] != 1:
            raise ValueError(f"Unexpected plural argument: {key}")
        plural = substitution["variations"]["plural"]
        return {form: base.replace(f"%#@{name}@", value(plural[form]["stringUnit"])) for form in FORMS[language]}
    if "variations" in loc:
        plural = loc["variations"]["plural"]
        return {form: value(plural[form]["stringUnit"]) for form in FORMS[language]}
    return value(loc["stringUnit"], source=language == "en")


def entries(language):
    catalog = json.loads((ROOT / "Shared/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
    bundle = json.loads((ROOT / "Shared/InfoPlist.xcstrings").read_text(encoding="utf-8"))["strings"]
    platform = json.loads(Path(__file__).with_name("android.json").read_text(encoding="utf-8"))
    yield "app_name", localized("CFBundleDisplayName", bundle["CFBundleDisplayName"], language)
    for key, entry in catalog.items():
        if key in IOS_ONLY:
            continue
        name = NAMES.get(key, re.sub(r"[^a-z0-9]+", "_", key.replace("%@", "").lower()).strip("_"))
        yield name, localized(key, entry, language)
    for name, translations in platform.items():
        if not translations[language]:
            raise ValueError(f"Missing {language} translation for {name}")
        yield name, translations[language]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    for language in FORMS:
        lines = ['<?xml version="1.0" encoding="utf-8"?>', "<!-- Generated by scripts/i18n/android.py. -->", "<resources>"]
        seen = set()
        for name, text in sorted(entries(language)):
            if name in seen:
                raise ValueError(f"Duplicate resource: {name}")
            seen.add(name)
            if isinstance(text, dict):
                lines.append(f'    <plurals name="{name}">')
                for form, phrase in text.items():
                    lines.append(f'        <item quantity="{form}">{xml(android_format(phrase))}</item>')
                lines.append("    </plurals>")
            else:
                lines.append(f'    <string name="{name}">{xml(android_format(text))}</string>')
        lines.append("</resources>")
        output = "\n".join(lines) + "\n"
        path = RES / ("values" if language == "en" else f"values-{language}") / "strings.xml"
        if args.check:
            if not path.exists() or path.read_text(encoding="utf-8") != output:
                raise SystemExit(f"{path.relative_to(ROOT)} is out of date. Run python3 scripts/i18n/android.py.")
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(output, encoding="utf-8")


if __name__ == "__main__":
    main()
