# VICENAV

**[Native preview for iOS and Android](native-preview/README.md)** • Alpha 4 adds offline building footprints and detailed streets. [Preview releases](https://github.com/y2kbeatzz-dot/VICENAV/releases)

**Your world. Your route.**

An independent mobile companion for GTA VI players, created by **Ksyusha (Ксюша)**. Use your phone as a second screen while playing on PlayStation or between sessions.

[![Latest release](https://img.shields.io/github/v/release/y2kbeatzz-dot/VICENAV?style=flat-square&color=FF83CB&label=release)](https://github.com/y2kbeatzz-dot/VICENAV/releases/latest)
[![Mobile builds](https://github.com/y2kbeatzz-dot/VICENAV/actions/workflows/mobile.yml/badge.svg)](https://github.com/y2kbeatzz-dot/VICENAV/actions/workflows/mobile.yml)

<img src="www/icon-192.png" width="112" alt="VICENAV 3D neon navigation icon">

## Download VICENAV

Version 0.6.0 is published automatically after the interaction tests and both native builds succeed. If the new release is still building, [latest release](https://github.com/y2kbeatzz-dot/VICENAV/releases/latest) provides the previous stable version.

| Platform | Download | Installation |
| --- | --- | --- |
| iPhone / iPad | [VICENAV-0.6.0-unsigned.ipa](https://github.com/y2kbeatzz-dot/VICENAV/releases/download/v0.6.0/VICENAV-0.6.0-unsigned.ipa) | Sign and sideload with Sideloadly, or build and sign using Xcode. |
| Android | [VICENAV-0.6.0.apk](https://github.com/y2kbeatzz-dot/VICENAV/releases/download/v0.6.0/VICENAV-0.6.0.apk) | Install the debug APK on a compatible Android device. |

[Release notes and all downloads](https://github.com/y2kbeatzz-dot/VICENAV/releases/tag/v0.6.0) · [Build history](https://github.com/y2kbeatzz-dot/VICENAV/actions)

### iOS installation

1. Download the unsigned IPA.
2. Open Sideloadly on your Mac or Windows computer.
3. Connect your iPhone or iPad, select the IPA and your Apple ID, then start signing and installation.
4. If prompted by iOS, enable Developer Mode and trust the developer profile.

The IPA is an unsigned device build, not an App Store distribution. Apple signing and device requirements apply.

### Android installation

1. Download the APK directly from the release.
2. Open the downloaded package on your phone.
3. If prompted, allow installation from the trusted app used to open the package.

The APK is a debug-signed standalone package, not a Play Store release.

## What's new in v0.6.0 — Vice Radio

- **In-app local media:** tap Media, then Add files to import audio or videos. Files are stored locally in the app's device storage when space is available; session-only imports are explicitly labeled. Individual files are limited to 250 MB.
- **Now Playing:** play/pause, seek, skip, repeat, shuffle, favorites, and an upcoming queue. Pull down or use the collapse button; the header mini-player keeps playback accessible while you use the map and tracker.
- **Open UI references:** [Music guide](https://github.com/21ar/open-ui/blob/main/guides/apps/music-131260cb/DESIGN.md), play/pause (1397339491), sheet collapse (1889105194). Adapted the visual state changes and drag behavior into VICENAV's original pink-purple design; no Apple assets or music are bundled.
- **Privacy:** no music service login, uploads, or streams. The device's supported audio/video codecs determine whether a file plays. Playback across in-app tabs is supported; lock-screen and background playback when leaving the app are not guaranteed.

## Offline map (v0.5.0)

- **Map already installed.** VICENAV launches into a community-derived map of Leonida with **11,254** location records across **54** source categories, simplified coastline, and 1,449 major-road polylines. It loads from local packaged data and needs no website, account, or map import.
- **Marker clustering and filters.** Zoom to separate grouped markers; use category and completion filters, search and bookmarks. Select a pin and complete or undo it offline.
- **Source transparency.** Names, coordinates, categories and confidence are from the community project, not an official game dataset. Community locations may be approximate or missing; story missions are not automatically populated. No Rockstar map art, screenshots, icon assets or game models are included.

### Licensed map data

Map data from [Open GTA 6 Map (fbritoferreira and contributors)](https://github.com/fbritoferreira/gta6), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). VICENAV normalized coordinates, grouped categories, retained factual location names/areas/confidence, and generalized the community coastline and major-road polylines. Its map rendering and interface are original. The upstream game screenshots and map artwork are excluded. Source blob IDs and transformation details are recorded in `www/community/catalog.js`.

### Offline map workspace and imports

- **Map is the home screen.** No website launches automatically. The app has its own offline map canvas, search, layers, zoom, rotation and pitch controls.
- **Import your own authorized map.** A JSON map pack can contain an embedded raster background, land shapes, roads, 3D buildings, labels and up to 1,500 locations. The active map is saved locally.
- **Track individual locations.** Tap a pin once, then mark it complete or undo. Mission, collectible, service, landmark, activity, stunt, vehicle and custom locations have unique IDs and persistent progress. The Missions and Progress tabs list locations from the active map.
- **Personal pins.** Place and categorize a new location, search for it, bookmark it and track completion. Personal and imported-map pins are separated by map ID; old demo data remains intact.
- Optional live GTABase references are under Reference. The fictional demo remains accessible from Map and Missions; its roads and mission examples are not real game data. Road routing is available only in that demo.
- Original Vice City-inspired sunset compass icon, pink/cyan/purple theme and accessible interactions.

### Import a map pack

1. Obtain a map image/geometry and location coordinates you own or have permission to use.
2. Create a version 1 JSON pack using [the fictional example](examples/fictional-map-pack.json) and the schema below.
3. In VICENAV, tap **Map → Import map**, then select the JSON file from your device.
4. Tap any pin to view objectives and complete it. Data persists across app restarts. The map does not need a network connection.
5. Reimport the same pack ID and stable location IDs to retain progress. Clearing the imported map removes its locally stored geometry but retains its progress and personal pins for later reimport. Only one imported pack is installed at a time.

Map coordinates are normalized to x=0–1200, y=0–1000, with the origin at the upper-left. A pack is limited to 2.5 MB (including any embedded image). Required: `version: 1`, unique `id` (letters, digits, hyphens or underscores), `name`, and `attribution`. Optional: `land` (polygons of [x,y] pairs), `roads` (polylines), `buildings` (x,y,w,d,h), `labels` (x,y,name), `points` (id,name,type,x,y, optional area/desc/steps/spoiler). For a background image, set `image` to a base64 PNG/JPEG/WebP data URL. Remote URLs, SVG and executable content are rejected. Supported point types: mission, collectible, landmark, service, activity, stunt, vehicle, custom.

**The bundled map uses licensed community data, not official game assets.** A blank personal map and fictional import example are optional. To restore the map after using a personal or imported pack, select Restore bundled Leonida map.

### PlayStation compatibility

This is a standalone phone companion for use alongside GTA VI on PlayStation. You mark progress manually; the app does not connect to your PSN account, read game saves, or claim to report official in-game completion statistics. Personal progress is stored by VICENAV, not the map provider.

The live provider map is available only as an optional reference. The bundled map uses licensed community map data; precision and completeness are not guaranteed. The local map, imported data, and checklist work without internet after installation.

## Build and test status

Version 0.6.0 uses the existing Capacitor native shell and GitHub Actions Android / Xcode iOS build pipeline. The iOS package is unsigned. Current release status is available under [Actions](https://github.com/y2kbeatzz-dot/VICENAV/actions); real-device and provider-page interaction validation remain outstanding.

## Develop locally

Requirements: Node.js 20+, Python 3, and npm.

```sh
npm install
npm test
npm start
```

Open `http://localhost:8080`.

To run browser interaction tests, install Playwright and Chromium according to the project workflow, then run:

```sh
node tests/browser.test.cjs
```

### Native builds

```sh
npm run build:native
npx cap add android
npx cap add ios
npx capacitor-assets generate
npm run sync
npx cap open android
npx cap open ios
```

Android requires the Android SDK and JDK. iOS requires macOS, Xcode and appropriate signing; the iOS project uses the CocoaPods integration. The native bundle uses Capacitor's Browser plugin and packages the local app assets.

## Project structure

| Path | Purpose |
| --- | --- |
| `www/app.js` | App interface, controls and local progress |
| `www/style.css` | Responsive visual design |
| `www/data.js` | Original demo road graph and sample locations |
| `www/map-pack.js` | Validated offline map-pack import and namespaced location progress |
| `www/map.js` | 3D projection and map gestures |
| `www/sources.js` | Curated game-map links and URL validation |
| `scripts/build-native.mjs` | Native asset bundling |
| `tests/` | Unit and browser interaction tests |
| `.github/workflows/mobile.yml` | Android and iOS build automation |

## Design references

Interaction research from [21ar/open-ui](https://github.com/21ar/open-ui), Apple Maps reference 1552325629, informed the anchored expanding menus, dismissal and existing route sheet. Original glow, reveal and selection feedback are inspired by [React Bits](https://reactbits.dev/); the current Capacitor version implements these effects with CSS, not a bundled React Bits library. VICENAV adapts those principles into an original interface rather than duplicating proprietary designs or redistributing reference media.

## Credits and independence

**Creator:** Ksyusha (Ксюша)

GTABase provides the external interactive game map. VICENAV is an unofficial independent companion and is not affiliated with, endorsed by or sponsored by Rockstar Games, Take-Two Interactive or GTABase. All third-party names and trademarks belong to their respective owners.
