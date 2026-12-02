"""Download HadeethEnc's current exports and topic tree. Run by hand, only to update the data.

    python3 scripts/data/fetch.py            # exports and topics
    python3 scripts/data/fetch.py exports    # only the Arabic, English and French exports
    python3 scripts/data/fetch.py exports ar # only the named exports (ar, en, fr)
    python3 scripts/data/fetch.py topics     # only the topic tree and membership

Exports land in data/source/ as hadeethenc-<lang>-<version>.xlsx (older versions
of the same language are removed; git keeps them). Topics land in data/topics/
as the API returned them. A summary of what changed is printed for the owner to
review before committing. Nothing here edits a hadith.
"""
import json
import os
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(__file__))
import xlsx  # noqa: E402

APP = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SOURCE = os.path.join(APP, "data", "source")
TOPICS = os.path.join(APP, "data", "topics")
EXPORT_URL = "https://hadeethenc.com/{lang}/browse/download/{lang}"
API = "https://hadeethenc.com/api/v1"
LANGS = ["ar", "en", "fr"]
USER_AGENT = "MyDailyHadith-data-fetch/1.0"


def get(url, attempts=4):
    # curl uses the system's trusted certificates, whichever Python runs this.
    for i in range(attempts):
        r = subprocess.run(["curl", "-sSfL", "--max-time", "180", "-A", USER_AGENT, url], capture_output=True)
        if r.returncode == 0:
            return r.stdout
        if i == attempts - 1:
            raise SystemExit(f"download failed: {url}: {r.stderr.decode(errors='replace').strip()}")
        print(f"  retry {url}")
        time.sleep(2 * (i + 1))


def summarize(old_path, new_path):
    if not old_path:
        _, new = xlsx.read_export(new_path)
        print(f"  first version: {len(new)} hadiths")
        return
    _, old = xlsx.read_export(old_path)
    _, new = xlsx.read_export(new_path)
    o, n = {r["id"]: r for r in old}, {r["id"]: r for r in new}
    print(f"  hadiths: {len(o)} -> {len(n)}; added {len(n.keys() - o.keys())}, removed {len(o.keys() - n.keys())}")
    for f in [f for f in new[0] if f != "id"]:
        changed = sum(1 for i in o.keys() & n.keys() if o[i][f] != n[i][f])
        if changed:
            print(f"  {f}: changed in {changed}")


def fetch_exports(langs=LANGS):
    os.makedirs(SOURCE, exist_ok=True)
    for lang in langs:
        print(f"export {lang}")
        data = get(EXPORT_URL.format(lang=lang))
        with tempfile.NamedTemporaryFile(suffix=".xlsx", delete=False) as tmp:
            tmp.write(data)
        header, _ = xlsx.read_export(tmp.name)
        if xlsx.language_of(header) != lang:
            raise SystemExit(f"export for {lang} says it is {xlsx.language_of(header)}")
        version, updated = xlsx.version_of(header)
        target = os.path.join(SOURCE, f"hadeethenc-{lang}-{version}.xlsx")
        old = [os.path.join(SOURCE, f) for f in os.listdir(SOURCE)
               if f.startswith(f"hadeethenc-{lang}-") and f.endswith(".xlsx")]
        if os.path.exists(target):
            print(f"  {version} ({updated}) already present")
            os.unlink(tmp.name)
            continue
        print(f"  {version} ({updated})")
        summarize(old[0] if old else None, tmp.name)
        os.replace(tmp.name, target)
        for p in old:
            os.unlink(p)


def fetch_topics():
    os.makedirs(TOPICS, exist_ok=True)
    cats = {}
    for lang in ["ar", "en", "fr"]:
        cats[lang] = json.loads(get(f"{API}/categories/list/?language={lang}"))
        with open(os.path.join(TOPICS, f"categories.{lang}.json"), "w") as f:
            json.dump(cats[lang], f, ensure_ascii=False, indent=1)
        print(f"categories {lang}: {len(cats[lang])}")
    # Membership from the Arabic lists, which cover every hadith. Each category is listed as the API gives it.
    membership = {}
    for i, c in enumerate(cats["ar"]):
        ids, page = [], 1
        while True:
            d = json.loads(get(f"{API}/hadeeths/list/?language=ar&category_id={c['id']}&page={page}&per_page=500"))
            ids += [int(h["id"]) for h in d["data"]]
            if page >= int(d["meta"]["last_page"]):
                break
            page += 1
        membership[c["id"]] = sorted(set(ids))
        if i % 50 == 0:
            print(f"  membership {i}/{len(cats['ar'])}")
        time.sleep(0.15)
    with open(os.path.join(TOPICS, "membership.json"), "w") as f:
        json.dump(membership, f, indent=0, sort_keys=True, separators=(",", ":"))
    print(f"membership: {len(membership)} categories, {len(set().union(*membership.values()))} distinct hadiths")


if __name__ == "__main__":
    what = sys.argv[1:] or ["exports", "topics"]
    langs = [a for a in what if a in LANGS] or LANGS
    if "exports" in what:
        fetch_exports(langs)
    if "topics" in what:
        fetch_topics()
    print("Review the summary above, then commit data/source and data/topics.")
