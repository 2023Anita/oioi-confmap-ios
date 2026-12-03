#!/usr/bin/env bash
# Refresh the public data mirror (data/api/v1/) from the web build, so the app's fallback source
#   https://raw.githubusercontent.com/2023Anita/oioi-confmap-ios/main/data/api/v1/
# serves the same files as the web API (all.json, meta.json, ics/*.ics).
# Usage: WEB=/path/to/oioi-confmap tools/update_mirror.sh   (then commit data/ and push to main)
# The mirror is never allowed to go backwards: it refuses a build older than what is already mirrored.
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
WEB="${WEB:-$APP/../oioi-confmap}"
SRC="$WEB/public/api/v1"
DST="$APP/data/api/v1"
mkdir -p "$DST/ics"
python3 - "$SRC" "$DST" <<'PY'
import json, sys, os
src, dst = sys.argv[1:]
new = json.load(open(os.path.join(src, "all.json")))
assert new["api_version"] == 1 and new["conferences"], "bad all.json"
json.load(open(os.path.join(src, "meta.json")))
old_p = os.path.join(dst, "all.json")
if os.path.exists(old_p):
    old = json.load(open(old_p))
    assert new["generated"] >= old["generated"], f"web build {new['generated']} is older than mirror {old['generated']}"
print(len(new["conferences"]), "conferences, generated", new["generated"])
PY
cp "$SRC/all.json" "$SRC/meta.json" "$DST/"
rm -f "$DST"/ics/*.ics
cp "$SRC"/ics/*.ics "$DST/ics/"
echo "mirror updated: $(ls "$DST/ics" | wc -l) calendars"
