# OiOi ConfMap iOS — STATUS

## 2026-12-03 · Step 2: SwiftUI code written locally (not built on macOS yet)

Nothing pushed, no GitHub repo, no App Store Connect changes, nothing uploaded.

### Done
- **Icon**: neutral badge (cyan→violet orb + orbit ring + white map pin, no country) replaces the
  China flag. `ios-design/v1/AppIcon-1024-neutral.png` (= `AppIcon-1024.png`), home-screen strip
  re-rendered; copied into `ConfMap/Resources/Assets.xcassets/AppIcon.appiconset`.
- XcodeGen project (app + widget extension + hostless test bundle), Info.plist / entitlements /
  PrivacyInfo for both targets, xcconfig API base, fastlane (Data Cosmos / Sleep Magic signing
  approach), CI drafts (macos-26, tag `ios-v*`, TestFlight) in `ci-drafts/` — not enabled.
- Core (pure Foundation) + 39 XCTests, **compiled with -warnings-as-errors and passing on Linux**
  (Swift 6.1.2, `tools/linux_check.sh`), decoding the real bundled `all.json` (973 editions,
  556 discipline/series pairs, 61 countries). The app's zone parser reproduces every one of the
  web build's precomputed UTC instants.
- All app/widget Swift files pass `swiftc -parse` (31 files). String Catalog: 163 keys + 3 Info.plist
  keys, zh-Hans / en / ja all translated, `build_strings.py --check` passes.
- 271 flags rasterised to PNG asset catalog (Shared/Flags.xcassets, used by app + widgets).

### Not verified (needs macOS + Xcode 26 / device)
- Type-checking and building of every SwiftUI / SceneKit / MapKit / WidgetKit / ActivityKit /
  AppIntents / EventKit file (Linux can only parse them). Expect a handful of small compile fixes.
- Globe: SceneKit texture V orientation (assumed v=0 = top = north) and east/west direction of the
  custom mesh; badge projection alignment; frame rate on older devices; atmosphere shader modifier.
- Hologram: beam end point is a fixed screen point (80 % height) under the card, not the projected
  venue — the globe is rotated so the venue sits there, but it is approximate.
- Liquid Glass look on iOS 26 vs material fallback on iOS 18; mask-based scan reveal.
- Live Activity start (only while the app is foreground — ActivityKit rule), Dynamic Island layout,
  widget timelines, notification delivery, iCloud KVS sync between two devices, Spotlight,
  Siri phrases, ImageRenderer share image, EventKit write-only prompt.
- `Map(position:interactionModes:)` without content builder and `onMapCameraChange` reclustering.

### Before the first TestFlight
1. Register App Group `group.com.oioiacademy.confmap` in the developer portal and assign it to
   `com.oioiacademy.confmap` and `.widgets` (ASC API can't create groups); iCloud (KVS only) and
   Time-Sensitive Notifications are enabled by fastlane `ensure_app_ids`.
2. Create the GitHub repo, copy `ci-drafts/*.yml` → `.github/workflows/`, add secrets.
3. Point `CONFMAP_API_BASE` at the deployed API if it differs from the default.

### Decisions
- **SceneKit** for the globe (proven in Data Cosmos, `projectPoint` for the SwiftUI badge overlay,
  works on iOS 18–26); all placement math is renderer-agnostic in `Core/Logic/GlobeLayout.swift`.
- Country badge anchor = spherical centroid of that country's venues (not the capital).
- Favourites sync with **NSUbiquitousKeyValueStore** (per-id newest-wins merge with tombstones),
  not CloudKit: no container, no schema, works offline, falls back to local-only.
- Metal is used for the title's chromatic aberration only; the scan reveal and scanlines are
  SwiftUI masks/Canvas so the glass/material backdrop of the card keeps working.
- Theme = "夜空" (navy) or "纯黑 OLED" — the design is night-only, so no light theme.
- "Simple mode" (or system Reduce Motion) → flat map, no auto-rotation, no hologram effects.
- Widgets show favourites; with no favourites they show the next deadlines in followed fields.
- Live Activity: earliest favourite deadline within 24 h; one activity at a time; ended 15 min after.
- Reminder ids `dl.<conf>.<kind>.<epoch>.<offset>`; reconcile is idempotent, capped at 60 pending.
- Bundled licences: data CC BY 4.0, xzx34 MIT/CC BY, ccf-deadlines MIT, GeoNames, Natural Earth,
  NASA Black Marble, flag-icons (MapLibre/topojson are web-only, not bundled).
