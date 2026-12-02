#!/bin/sh
# Builds data/build/hadith.sqlite when any of its inputs changed, then verifies it against the
# source (SPEC 7.2). Xcode runs this before every app build, with a clean environment.
set -eu
cd "$(dirname "$0")/../.."
db=data/build/hadith.sqlite
if [ ! -f "$db" ] || [ -n "$(find data/source data/topics data/grade-classes.json data/daily-pool.json \
        scripts/data tools/build-db/Sources HadithCore/Sources App/Fonts -newer "$db" -print 2>/dev/null | head -1)" ]; then
    echo "Building hadith data"
    python3 scripts/data/convert.py
    swift run --package-path tools/build-db build-db
fi
python3 scripts/data/verify.py
