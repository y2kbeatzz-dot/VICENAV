# VICENAV

**Your world. Your route.** Unofficial mobile companion for GTA VI players, created by **Ksyusha (Ксюша)**.

## v0.2.0 — standalone mobile companion

VICENAV launches into a game-map guide with direct access to the full [GTABase interactive GTA VI map](https://www.gtabase.com/gta-6/map/?) and its [ATM filter](https://www.gtabase.com/gta-6/map/?feature=atm), plus other curated category links. The live map belongs to GTABase and is opened in the native in-app browser when installed; it requires internet access. VICENAV is independent of GTABase and Rockstar Games and does not copy their map tiles, location database or assets.

The app also offers an **original demonstration 3D world** for trying navigation mechanics, a game-location checklist you fill yourself, local bookmarks and quest progress. The demo geography and demo missions are not actual or verified GTA VI locations.

### Included

- Native application shell for iOS and Android with assets bundled on-device.
- Full external game map plus ATM, collectible, secret and vehicle category shortcuts.
- Game checklist saved on the device, independent of the external provider.
- Original 3D demonstration map with procedural buildings, terrain, pan, pinch zoom, rotation, pitch, search and map filters.
- Demo route planning, quest board, save and completion states, progress tracking, custom waypoints and spoiler preferences.
- Responsive mobile layout, keyboard alternatives, reduced-motion support, icon and installation manifest.

## Installable mobile builds

GitHub Actions workflow **Standalone mobile builds** produces two downloadable artifacts from the main branch:

- `VICENAV-Android`: Android debug APK; install after permitting installation from the relevant trusted source.
- `VICENAV-iOS-unsigned`: unsigned device IPA; sign with an Apple ID/device using a compatible sideloading workflow or use Xcode signing. It is not an App Store-ready signed distribution.

Visit the repository's **Actions** tab to see the build status and retrieve successfully produced artifacts. Native builds require successful CI execution.

## Run the web prototype

Node.js 20+ and Python 3 are sufficient for the browser demo and unit tests.

```sh
npm test
npm start
```

Open http://localhost:8080. A PWA can be installed from an HTTPS host; the packaged native version does not require the browser tab.

## Build native locally

```sh
npm install
npm run build:native
npx cap add android
npx cap add ios --packagemanager SPM
npx capacitor-assets generate
npm run sync
npx cap open android
npx cap open ios
```

Android requires the SDK and JDK; iOS requires macOS and Xcode. The native bundle uses Capacitor's Browser plugin for the provider map, preserving the local application state when the map is dismissed. No unverified direct import or offline copy of GTABase is attempted.

## Project files

- `www/data.js`: original demo road graph and locations.
- `www/map.js`: 3D projection and gesture handling.
- `www/sources.js`: curated provider links with exact URL allowlist.
- `www/app.js`, `www/style.css`: app interface and local progress.
- `scripts/build-native.mjs`: native web asset bundling.
- `tests/`: routing, progress, source URL validation and browser UI tests.
- `.github/workflows/mobile.yml`: Android and iOS package automation.

## Open UI reference study

Studied `21ar/open-ui` AI.md, Apple Maps, Music, and Apple Podcasts app guides and sampled video frames for these references:

- **1552325629** — anchored expanding directions.
- **1352194170** — favorite feedback for bookmarks.
- **1889105194** — drag-to-dismiss content sheet.
- **1594240226** — discrete presets and continuous precision adjustment for the 3D tilt.

VICENAV adapts these interaction principles into its own original design rather than copying their proprietary interfaces. No reference media is redistributed.

For UI tests, install Playwright and Chromium, then run `node tests/browser.test.cjs`. Device builds and real provider access require separate end-to-end verification.
