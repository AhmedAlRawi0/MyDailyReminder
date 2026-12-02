# data/

Everything the apps show comes from here. See `SPEC.md` 3 and 7.2.

| Path | What | Edited by |
|---|---|---|
| `source/hadeethenc-<lang>-<version>.xlsx` | HadeethEnc's exports, exactly as downloaded. `en` and `fr` hold the Arabic beside each translation; `ar` holds every hadith in Arabic only, with an extra `word_meanings` column (`scripts/data/xlsx.py` `AR_FIELDS`). The `ar` export is not yet used by the build: see `HANDOFF.md` | `scripts/data/fetch.py` only, never by hand |
| `topics/categories.<lang>.json`, `topics/membership.json` | HadeethEnc's topic tree and which hadiths each topic lists, as the API returned them | `scripts/data/fetch.py` only |
| `grade-classes.json` | Each distinct `grade_ar` value mapped to `authentic`, `good` or `detailed`, for the grade filter only | The owner reviews; a build with an unmapped grade fails |
| `daily-pool.json` | The HadeethEnc topics whose hadiths form the daily pool | The owner decides |
| `daily-order.json` | The daily hadith order | `tools/build-db` only; existing entries never move |
| `build/` | Generated and git-ignored: `hadiths.json`, `hadith.sqlite`, `MANIFEST.json` | The build |

Build and check:

```
python3 scripts/data/convert.py
swift run --package-path tools/build-db build-db
python3 scripts/data/verify.py
```

Updating to a new HadeethEnc version: run `python3 scripts/data/fetch.py`, read the summary of what changed (hadiths added and removed, fields changed), and commit only once the owner approves. New grade values then need a line in `grade-classes.json` before the build passes.

HadeethEnc's export header ("PLEASE DON'T REMOVE THIS IMPORTANT INFORMATION") is kept in each source file and stored in the database's `meta` table for the About screen.
