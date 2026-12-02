#!/bin/sh
# Pulls new and changed interface strings into Shared/Localizable.xcstrings after a simulator build.
# Then translate every new key into French and Arabic; LocalizationTests fails on any missing one.
set -eu
cd "$(dirname "$0")/../.."
find .build/DerivedData/Build/Intermediates.noindex/MyDailyHadith.build/Debug-iphonesimulator \
    \( -path "*App.build*" -o -path "*WidgetExtension.build*" \) -name "*.stringsdata" -print0 \
  | xargs -0 xcrun xcstringstool sync Shared/Localizable.xcstrings --stringsdata
python3 - <<'PY'
import json
s = json.load(open("Shared/Localizable.xcstrings"))["strings"]
todo = [k for k, v in s.items() if not {"fr", "ar"} <= set(v.get("localizations", {})) or v.get("extractionState") == "stale"]
print(f"{len(s)} strings; {len(todo)} need translation or removal" + ("".join(f"\n  {k}" for k in todo)))
PY
