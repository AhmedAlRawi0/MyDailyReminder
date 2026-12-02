"""Convert the HadeethEnc exports into data/build/hadiths.json, every cell copied verbatim.

    python3 scripts/data/convert.py

The Arabic fields for shared hadiths come from the English export. The Arabic
export supplies records with no English translation. The
French export must carry identical Arabic for every hadith it shares; if not, the
conversion stops and the owner decides.
"""
import glob
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import xlsx  # noqa: E402

APP = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AR = {"title": "title_ar", "hadith_text": "hadith_text_ar", "explanation": "explanation_ar",
      "benefits": "benefits_ar", "grade": "grade_ar", "takhrij": "takhrij_ar"}
TR = {"title": "title", "hadith_text": "hadith_text", "explanation": "explanation",
      "benefits": "benefits", "grade": "grade", "takhrij": "takhrij", "link": "link"}


def source_file(lang):
    files = glob.glob(os.path.join(APP, "data", "source", f"hadeethenc-{lang}-v*.xlsx"))
    if len(files) != 1:
        raise SystemExit(f"expected one {lang} export in data/source, found {files}")
    return files[0]


def load(lang):
    path = source_file(lang)
    header, rows = xlsx.read_export(path)
    if xlsx.language_of(header) != lang or any(r.get("lang", "ar") != lang for r in rows):
        raise SystemExit(f"{path} is not a {lang} export")
    version, updated = xlsx.version_of(header)
    meta = {"file": os.path.relpath(path, APP), "version": version, "updated": updated, "header": header}
    return meta, {int(r["id"]): r for r in rows}


def main():
    ar_meta, ar = load("ar")
    en_meta, en = load("en")
    fr_meta, fr = load("fr")
    missing = sorted(fr.keys() - en.keys())
    if missing:
        raise SystemExit(f"French export has hadiths missing from the English export: {missing[:10]}")
    missing_ar = sorted((en.keys() | fr.keys()) - ar.keys())
    if missing_ar:
        raise SystemExit(f"Translated exports have hadiths missing from the Arabic export: {missing_ar[:10]}")
    for i in sorted(fr.keys()):
        for f in AR.values():
            if fr[i][f] != en[i][f]:
                raise SystemExit(f"Arabic field {f} differs between the exports for hadith {i}")
    hadiths = []
    for i in sorted(ar):
        hadiths.append({
            "id": i,
            "ar": ({k: en[i][src] for k, src in AR.items()} if i in en
                   else {k: ar[i][src] for k, src in TR.items()}),
            "en": {k: en[i][src] for k, src in TR.items()} if i in en else None,
            "fr": {k: fr[i][src] for k, src in TR.items()} if i in fr else None,
        })
    out = {"sources": {"ar": ar_meta, "en": en_meta, "fr": fr_meta}, "hadiths": hadiths}
    os.makedirs(os.path.join(APP, "data", "build"), exist_ok=True)
    with open(os.path.join(APP, "data", "build", "hadiths.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False)
    print(f"hadiths.json: {len(hadiths)} hadiths, {len(fr)} with French "
          f"(en {en_meta['version']}, fr {fr_meta['version']})")


if __name__ == "__main__":
    main()
