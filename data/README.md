# OiOi ConfMap · public data mirror

`data/api/v1/` is a byte-for-byte copy of the web app's open API (`public/api/v1/` in the
oioi-confmap web build): `all.json`, `meta.json` and `ics/<discipline>.ics`. Licences as in
`ConfMap/Resources/Licenses/` (conference data CC BY 4.0).

The iOS app tries its sources in order:

1. `CONFMAP_API_BASE` — the website API (`https://oioi-academy.com/conferences/api/v1/`)
2. `CONFMAP_API_MIRROR` — this mirror, served as
   `https://raw.githubusercontent.com/2023Anita/oioi-confmap-ios/main/data/api/v1/`
3. the on-device cache, then the snapshot bundled in the app

A downloaded feed replaces the current data only if it decodes, is not much smaller, and its
`generated` stamp is not older than the data the app already has.

## Refreshing the mirror

```sh
WEB=../oioi-confmap tools/update_mirror.sh   # copies all.json, meta.json, ics/ (refuses an older build)
tools/update_data.sh                          # optional: also refresh the bundled snapshot
git add data ConfMap/Resources/*.json && git commit -m "Data mirror: <generated>" && git push
```
