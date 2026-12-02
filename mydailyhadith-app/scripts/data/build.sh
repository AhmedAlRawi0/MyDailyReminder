#!/bin/sh
# Both native builds share these generated files. Verify the source on every build.
set -eu
cd "$(dirname "$0")/../.."
exec python3 - <<'PY'
import fcntl
import subprocess
import sys
from pathlib import Path

build = Path("data/build")
build.mkdir(exist_ok=True)
inputs = [
    Path("data/source"), Path("data/topics"), Path("data/grade-classes.json"), Path("data/daily-pool.json"),
    Path("data/daily-order.json"), Path("scripts/data"), Path("tools/build-db/Sources"),
    Path("tools/build-db/Package.swift"), Path("HadithCore/Sources"), Path("HadithCore/Package.swift"),
    Path("App/Fonts"),
]
outputs = [build / name for name in ("hadith.sqlite", "widget-pool.json", "MANIFEST.json")]
with (build / "build.lock").open("a") as lock:
    fcntl.flock(lock, fcntl.LOCK_EX)
    inputs = (file for path in inputs for file in (path.rglob("*") if path.is_dir() else [path]))
    newest_input = max(file.stat().st_mtime_ns for file in inputs if file.is_file() and file.suffix != ".pyc")
    if not all(path.is_file() for path in outputs) or outputs[-1].stat().st_mtime_ns < newest_input:
        print("Building hadith data", flush=True)
        subprocess.run([sys.executable, "scripts/data/convert.py"], check=True)
        subprocess.run(["swift", "run", "--package-path", "tools/build-db", "build-db"], check=True)
    subprocess.run([sys.executable, "scripts/data/verify.py"], check=True)
PY
