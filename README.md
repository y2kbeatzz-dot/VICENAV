# VICENAV

**Your world. Your route.**

An independent mobile companion for GTA VI players, created by **Ksyusha (Ксюша)**. Use your phone as a second screen while playing on PlayStation or between sessions.

[![Latest release](https://img.shields.io/github/v/release/y2kbeatzz-dot/VICENAV?style=flat-square&color=FF83CB&label=release)](https://github.com/y2kbeatzz-dot/VICENAV/releases/latest)
[![Mobile builds](https://github.com/y2kbeatzz-dot/VICENAV/actions/workflows/mobile.yml/badge.svg)](https://github.com/y2kbeatzz-dot/VICENAV/actions/workflows/mobile.yml)

<img src="www/icon-192.png" width="112" alt="VICENAV sunset compass icon">

## Download VICENAV

Version 0.3.0 is published automatically after the interaction tests and both native builds succeed. If the new release is still building, [latest release](https://github.com/y2kbeatzz-dot/VICENAV/releases/latest) provides the previous stable version.

| Platform | Download | Installation |
| --- | --- | --- |
| iPhone / iPad | [VICENAV-0.3.0-unsigned.ipa](https://github.com/y2kbeatzz-dot/VICENAV/releases/download/v0.3.0/VICENAV-0.3.0-unsigned.ipa) | Sign and sideload with Sideloadly, or build and sign using Xcode. |
| Android | [VICENAV-0.3.0.apk](https://github.com/y2kbeatzz-dot/VICENAV/releases/download/v0.3.0/VICENAV-0.3.0.apk) | Install the debug APK on a compatible Android device. |

[Release notes and all downloads](https://github.com/y2kbeatzz-dot/VICENAV/releases/tag/v0.3.0) · [Build history](https://github.com/y2kbeatzz-dot/VICENAV/actions)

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

## What's new in v0.3.0 — Vice City second screen

- **The full map is home.** Native cold launch opens the original, unfiltered [GTABase interactive map](https://www.gtabase.com/gta-6/map/?), covering all categories and regions available from the provider. When you close the full-screen map, the companion returns to its map dashboard.
- **One tap to missions.** The Missions tab and map dashboard open the provider's side-mission map and spoiler-free story mission list directly. The provider controls interactions within its own page; VICENAV cannot change its marker gestures.
- **Independent tracking.** Add your own real-game mission or place, select its category, and check it off inside VICENAV. No GTABase or PlayStation login is needed; the tracker is local.
- **Offline personal progress.** Add a mission, collectible, activity, stunt, vehicle, location or other item. Tap once to complete it, filter by all / to do / done and category, and resume later. Existing checklist and demo saves are retained.
- **Vice City-inspired look.** Original sunset-pink, electric cyan and midnight-violet palette, new sunset compass icon with original palm silhouettes, clearer touch targets and spring-like menu reveal with reduced-motion support.
- **Optional sandbox.** Existing fictional map, demo missions, waypoint and route controls remain accessible under Sandbox. They are not real game locations.

### PlayStation compatibility

This is a standalone phone companion for use alongside GTA VI on PlayStation. You mark progress manually; the app does not connect to your PSN account, read game saves, or claim to report official in-game completion statistics. Personal progress is stored by VICENAV, not the map provider.

The real game map is a live reference displayed from its original hosted source, not copied or redistributed. An independent offline map of actual game geography requires an authorized map dataset; the bundled sandbox is illustrative only. Internet is required for provider pages. The local companion and checklist do not require internet after installation.

## Build and test status

Version 0.3.0 uses the existing Capacitor native shell and GitHub Actions Android / Xcode iOS build pipeline. The iOS package is unsigned. Current release status is available under [Actions](https://github.com/y2kbeatzz-dot/VICENAV/actions); real-device and provider-page interaction validation remain outstanding.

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
