#!/usr/bin/env bash
# Refresh the bundled snapshot from the web build (run before a release).
# The public data mirror (data/api/v1/) is refreshed separately: tools/update_mirror.sh
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
WEB="${WEB:-$APP/../oioi-confmap}"
cp "$WEB/public/api/v1/all.json" "$WEB/public/api/v1/meta.json" "$APP/ConfMap/Resources/"
python3 -c "import json,sys; d=json.load(open('$APP/ConfMap/Resources/all.json')); assert d['api_version']==1; print(len(d['conferences']), 'conferences, generated', d['generated'])"
