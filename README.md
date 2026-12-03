# OiOi ConfMap · 会议地图 · 学会マップ (iOS)

Conference Deadlines Map — every discipline's conferences on a 3D night globe, with deadline
countdowns, hologram cards, widgets and a Live Activity. Native SwiftUI companion of the web app
(`../oioi-confmap`, same open API). **Made by Lixin Yin · OiOi MedAI Academy.**

* iOS 18+, iPhone + iPad · SwiftUI · 6 languages: 中文（简体）/ English / 日本語 / 한국어 / Español / Français (String Catalogs, fully translated; in-app switcher, applies instantly)
* No account · **Data Not Collected** · everything on-device (notifications, Live Activity, widgets)
* Bundle `com.oioiacademy.confmap` (+ `.widgets`) · App Group `group.com.oioiacademy.confmap` · Team `Q363G77A3C`

## Features
| Tab | What it does |
|---|---|
| 地球 Globe | SceneKit night globe (NASA Black Marble), glowing venue dots, round flag badges with discipline-share rings + counts, clustered so they never overlap; toggle to a flat MapKit map; discipline chips (default **all**); country ranking; "next deadline" glass pill |
| 截稿 Deadlines | every open deadline sorted by time, grouped by local day; flags, countdown rings; search (same fuzzy scoring as the web); multi-filter (field, deadline type, format, CS rank, country); 全部 / 已收藏 / 本周 |
| 我的 Mine | favourites (iCloud key-value sync, tombstone merge), year Gantt timeline |
| 设置 Settings | followed fields, reminder offsets (7 d / 1 d / 3 h), Live Activity, language, theme (night / OLED black), simple mode, data source & licences, `.ics` subscriptions, report an error (mailto) |

Hologram card: light beam + ground ripples, scan-line reveal, Metal chromatic aberration on the
title (`HoloShaders.metal`, `.layerEffect`), haptics; Reduce Motion / simple mode → plain fade.
Liquid Glass on iOS 26 (`glassEffect`), material fallback on iOS 18.

System integrations: local notifications for favourites, widgets (small / medium / lock-screen),
Live Activity + Dynamic Island in the last 24 h (ActivityKit, local start, no push), Add to Calendar
(EventKit write-only) + web `.ics` subscriptions, App Intents (Siri/Shortcuts: next deadline, open
conference), Spotlight (CoreSpotlight), share the card as an image (ImageRenderer).

## Data
* Bundled snapshot `ConfMap/Resources/all.json` + `meta.json` (= web `public/api/v1/`) for first
  launch / offline. Online refresh tries, in order, the website API (`CONFMAP_API_BASE`, default
  `https://oioi-academy.com/conferences/api/v1/`) and the public mirror in this repo
  (`CONFMAP_API_MIRROR`, `data/api/v1/` served from raw.githubusercontent.com), both set in
  `Config/ConfMap.xcconfig`, 10 s timeout each; a feed is accepted only if it validates and is not
  older than the current data, then cached in Application Support. Refresh the snapshot with
  `tools/update_data.sh` and the mirror with `tools/update_mirror.sh` (see `data/README.md`).
* Times are shown in the device's zone with the organiser's original wall-clock + zone underneath.
  A deadline with no stated zone shows **时区待核实** and counts down to the earliest possible global
  instant (the date read in UTC+14) — identical to the web build (`deadline_utc`); the test suite
  re-derives all 1 213 API instants with the app's own parser.

## Layout
```
project.yml            XcodeGen (xcodeproj not committed)
Config/                Info.plist, entitlements, PrivacyInfo, ConfMap.xcconfig (API base + mirror)
ConfMap/App            app entry, AppModel (@Observable), RootView (tabs)
ConfMap/Core           pure Foundation: model, zone/countdown math, filters, globe layout +
                       clustering, reminder / Live Activity / timeline plans, stores, widget snapshot
ConfMap/Globe          SceneKit globe controller, SwiftUI badge overlay, MapKit flat map
ConfMap/Features       Home, Hologram (+ Metal shader), Deadlines, Mine, Settings, Onboarding
ConfMap/Services       data, notifications, calendar, Live Activity, Spotlight, widgets, share image
ConfMap/Intents        App Intents + App Shortcuts
ConfMapWidgets/        WidgetKit bundle (small, medium, accessories, Live Activity)
Shared/                app + widget: App Group store, localisation, design tokens, flags catalog
ConfMapTests/          XCTest (also run on Linux)
tools/                 linux_check.sh, build_strings.py (+ strings_table.py), make_assets.py, …
fastlane/, .github/   signing, CI (simulator build + tests), TestFlight (internal)
```

## Build (macOS, Xcode 26)
```bash
brew install xcodegen && xcodegen generate
open ConfMap.xcodeproj            # or: fastlane test
```
Strings: edit `tools/strings_table.py` (zh-Hans → en, ja) and `tools/strings_table_more.py` (→ ko, es, fr), then
`python3 tools/build_strings.py` (`--check` in CI fails unless all 6 locales are complete). After `xcodegen generate`,
`python3 tools/known_regions.py` adds the 6 languages to the project's knownRegions (CI does this).
Assets: `python3 tools/make_assets.py` (flags SVG→PNG, icon, earth texture).
Linux check (no Xcode): `SWIFT_BIN=/path/to/swift/usr/bin tools/linux_check.sh`.

## Release (TestFlight, internal only)
Workflows: `ci.yml` (every push: strings/JSON check → simulator Debug build → unit tests),
`ios-testflight.yml` (push a tag `ios-v*` → fastlane beta → TestFlight internal group),
`asc-testflight.yml` (manual: internal group / tester / build status). Signing material lives only
in encrypted repo secrets (ASC API key, distribution .p12 in two parts + password) — never committed.

## Licences
Code MIT (`LICENSE`); app icon artwork all rights reserved (`ART_LICENSE.md`). Data and assets keep their licences (`ConfMap/Resources/Licenses/`, shown in
the app): OiOi ConfMap data CC BY 4.0, xzx34/conference-map (CC BY 4.0 data / MIT code),
ccfddl/ccf-deadlines MIT, GeoNames CC BY 4.0, Natural Earth public domain, NASA Black Marble,
flag-icons MIT.
