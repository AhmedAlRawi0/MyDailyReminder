"""Check that the app's database shows exactly what HadeethEnc published (SPEC 3.1).

    python3 scripts/data/verify.py

Re-reads the exports in data/source/ and compares every displayed field of every
hadith in data/build/hadith.sqlite, byte for byte. Fails on any difference, any
missing or extra row, or a daily order that does not match data/daily-order.json.
Runs before every app build and in CI. If it fails, fix the pipeline, never this check.
"""
import glob
import json
import os
import sqlite3
import sys

sys.path.insert(0, os.path.dirname(__file__))
import xlsx  # noqa: E402

APP = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
COLUMNS = ["title", "hadith_text", "explanation", "benefits", "grade", "takhrij", "link"]
AR_SOURCE = {"title": "title_ar", "hadith_text": "hadith_text_ar", "explanation": "explanation_ar",
             "benefits": "benefits_ar", "grade": "grade_ar", "takhrij": "takhrij_ar"}


def expected_rows():
    """(hadith_id, lang) -> dict of displayed fields, straight from the exports."""
    out = {}
    exports = {}
    for lang in ("ar", "en", "fr"):
        files = glob.glob(os.path.join(APP, "data", "source", f"hadeethenc-{lang}-v*.xlsx"))
        if len(files) != 1:
            raise SystemExit(f"expected one {lang} export, found {files}")
        _, rows = xlsx.read_export(files[0])
        exports[lang] = {int(r["id"]): r for r in rows}
    ids = set(exports["ar"])
    if len(ids) != 3582 or not exports["fr"].keys() <= exports["en"].keys() <= ids:
        raise SystemExit("Unexpected source count or translated IDs missing from original exports")
    for i in ids - exports["en"].keys():
        out[(i, "ar")] = {c: exports["ar"][i][c] for c in COLUMNS}
    for i, r in exports["en"].items():
        out[(i, "ar")] = {c: r[AR_SOURCE[c]] for c in AR_SOURCE} | {"link": None}
    for lang in ("en", "fr"):
        for i, r in exports[lang].items():
            out[(i, lang)] = {c: r[c] for c in COLUMNS}
            if lang == "fr":
                for c, src in AR_SOURCE.items():
                    if r[src] != exports["en"][i][src]:
                        raise SystemExit(f"Arabic {c} differs between exports for hadith {i}")
    return out, ids


def main():
    db_path = os.path.join(APP, "data", "build", "hadith.sqlite")
    if not os.path.exists(db_path):
        raise SystemExit("no database: run tools/build-db first")
    expected, ids = expected_rows()
    db = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    actual = {}
    for row in db.execute(f"SELECT hadith_id, lang, {', '.join(COLUMNS)} FROM hadith_text"):
        actual[(row[0], row[1])] = dict(zip(COLUMNS, row[2:]))

    problems = []
    missing = expected.keys() - actual.keys()
    extra = actual.keys() - expected.keys()
    if missing:
        problems.append(f"{len(missing)} source records missing from the database, e.g. {sorted(missing)[:5]}")
    if extra:
        problems.append(f"{len(extra)} database records with no source, e.g. {sorted(extra)[:5]}")
    differing = 0
    for key in sorted(expected.keys() & actual.keys()):
        for c in COLUMNS:
            if expected[key][c] != actual[key][c]:
                differing += 1
                if differing <= 10:
                    problems.append(f"hadith {key[0]} [{key[1]}] {c} differs from the source")
    if differing > 10:
        problems.append(f"... {differing} differing fields in all")

    hadith_ids = {r[0] for r in db.execute("SELECT id FROM hadith")}
    if hadith_ids != ids:
        problems.append("hadith table ids do not match the Arabic export")
    has_en = {r[0] for r in db.execute("SELECT id FROM hadith WHERE has_en = 1")}
    if has_en != {k[0] for k in expected if k[1] == "en"}:
        problems.append("has_en flags do not match the English export")
    docids = {r[0] for r in db.execute("SELECT docid FROM search_docsize")}
    language_code = {"ar": 0, "en": 1, "fr": 2}
    if docids != {i * 4 + language_code[lang] for i, lang in expected}:
        problems.append("FTS document IDs do not match source records")
    has_fr = {r[0] for r in db.execute("SELECT id FROM hadith WHERE has_fr = 1")}
    if has_fr != {k[0] for k in expected if k[1] == "fr"}:
        problems.append("has_fr flags do not match the French export")
    order_db = [r[0] for r in db.execute("SELECT hadith_id FROM daily_order ORDER BY position")]
    order_file = json.load(open(os.path.join(APP, "data", "daily-order.json")))["order"]
    if order_db != order_file:
        problems.append("daily_order does not match data/daily-order.json")
    if not set(order_db) <= has_en or len(set(order_db)) != len(order_db):
        problems.append("daily order has untranslated, unknown or repeated hadiths")

    # The widgets' file carries titles, grades and takhrij outside the database: same check.
    pool_path = os.path.join(APP, "data", "build", "widget-pool.json")
    widget_fields = 0
    if not os.path.exists(pool_path):
        problems.append("data/build/widget-pool.json is missing")
    else:
        pool = json.load(open(pool_path, encoding="utf-8"))
        if not {int(hid) for hid in pool["records"]} <= set(order_db):
            problems.append("widget records include hadiths outside the daily order")
        for hid, langs in pool["records"].items():
            for lang, rec in langs.items():
                src = expected.get((int(hid), lang))
                if src is None:
                    problems.append(f"widget record {hid} [{lang}] has no source")
                    continue
                for c in ("title", "grade", "takhrij", "link"):
                    widget_fields += 1
                    if rec.get(c) != src[c]:
                        problems.append(f"widget record {hid} [{lang}] {c} differs from the source")
        for lang, lp in pool["languages"].items():
            for kind, entries in lp["pools"].items():
                if not {e["id"] for e in entries} <= set(lp["order"]) <= set(order_file):
                    problems.append(f"widget pool {lang}/{kind} has hadiths outside the daily order")

    checked = len(expected.keys() & actual.keys())
    if problems:
        print("VERIFY FAILED")
        for p in problems:
            print("  " + p)
        sys.exit(1)
    print(f"verified: {checked} records ({len(ids)} hadiths), {checked * len(COLUMNS)} fields identical to the source; "
          f"widget pools: {widget_fields} fields identical")


if __name__ == "__main__":
    main()
