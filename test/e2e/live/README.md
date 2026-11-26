# Live Full-Stack Web & Chrome CDP E2E Runner (Tier 4)

Self-contained, zero-dependency Node `v26+` ESM runner that verifies the running backend at `http://localhost:8080`, builds Flutter Web (`CanvasKit`, offline CDN assets), serves it over an ephemeral loopback port, attaches CDP (`WebSocket`) at `about:blank` before navigation at mobile `390x844 @ 2x`, and captures a strict 15-screenshot Dark + Light verification pack.

## Prerequisites
- Dart backend running at `http://localhost:8080` (do **not** let the runner start/kill `:8080`)
- Flutter SDK (`flutter build web`)
- Node.js `v26+` (built-in global `fetch` and `WebSocket`)
- Google Chrome or Microsoft Edge installed locally

## Usage

```powershell
# Full run (backend preflight + fresh Flutter Web build + headless Chrome walkthrough)
node test/e2e/live/verify_live_e2e.mjs

# Reuse an existing prebuilt web directory (skips ~90s build)
node test/e2e/live/verify_live_e2e.mjs --skip-build --web-dir C:\path\to\web_build
```

## Outputs & Strict Pass Criteria
- `test/e2e/live/screenshots/*.png` — **All 15 required** mobile `390x844 @ 2x` screenshots (no optional route skips):
  1. `01_auth_dark.png`
  2. `02_auth_light.png`
  3. `03_home_espacios_dark.png`
  4. `04_events_hub_dark.png`
  5. `05_event_detail_map_dark.png` (Event Detail hero, date tile, RSVP card)
  6. `05b_event_detail_osm_map_dark.png` (Scrolled Event Detail showing `OsmVenueMap` & `Mapa` CTA)
  7. `06_calendar_sync_dark.png`
  8. `07_explore_dark.png`
  9. `08_community_feed_dark.png`
  10. `09_account_dark.png`
  11. `10_store_dark.png`
  12. `11_checkout_dark.png`
  13. `12_account_light.png`
  14. `13_events_hub_light.png`
  15. `14_home_espacios_light.png`
- `test/e2e/live/report.json` — Machine-readable summary requiring `passed: true`:
  - `screenshots.length === 15`
  - `consoleErrors.length === 0`
  - `pageErrors.length === 0`
  - `http5xx.length === 0`
  - `apiErrors.length === 0` (`http://localhost:8080` status `>= 400`)
  - `networkErrors.length === 0` (`Network.loadingFailed` on `http://localhost:8080` or static Web bundle assets)
