# VICENAV

**Your world. Your route.**

An independent mobile companion for GTA VI players, created by **Ksyusha (Ксюша)**. Explore the live game map, organize discoveries, and keep your progress in one place.

[![Latest release](https://img.shields.io/github/v/release/y2kbeatzz-dot/VICENAV?style=flat-square&color=C6F44A&label=release)](https://github.com/y2kbeatzz-dot/VICENAV/releases/latest)
[![Mobile builds](https://github.com/y2kbeatzz-dot/VICENAV/actions/workflows/mobile.yml/badge.svg)](https://github.com/y2kbeatzz-dot/VICENAV/actions/workflows/mobile.yml)

## Download VICENAV v0.2.0

| Platform | Download | Installation |
| --- | --- | --- |
| iPhone / iPad | [VICENAV-0.2.0-unsigned.ipa](https://github.com/y2kbeatzz-dot/VICENAV/releases/download/v0.2.0/VICENAV-0.2.0-unsigned.ipa) | Sign and sideload with Sideloadly, or build and sign using Xcode. |
| Android | [VICENAV-0.2.0.apk](https://github.com/y2kbeatzz-dot/VICENAV/releases/download/v0.2.0/VICENAV-0.2.0.apk) | Install the debug APK on a compatible Android device. |

[Release notes and all downloads](https://github.com/y2kbeatzz-dot/VICENAV/releases/tag/v0.2.0) · [Build history](https://github.com/y2kbeatzz-dot/VICENAV/actions)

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

## Features

### Game map and guides

- Launches into a game-map guide.
- Opens the complete [GTABase interactive GTA VI map](https://www.gtabase.com/gta-6/map/?), including [ATM locations](https://www.gtabase.com/gta-6/map/?feature=atm).
- Curated links for collectibles, activities, vehicles, secrets and other game-map categories.
- Native in-app browser on iOS and Android; closing the map returns you to VICENAV.

### Exploration and progress

- Personal game-location checklist, saved independently on the device.
- Original interactive 3D **demo** world with terrain, procedural buildings, pan, pinch zoom, rotation, tilt, search and map filters.
- Demo quest board, route planning, custom waypoints, saved locations, completion tracking and spoiler preferences.
- Offline local progress, responsive mobile controls, reduced-motion support and a standalone app icon.

The demo map and its sample missions are not the actual GTA VI world or verified in-game quest locations. The external GTABase map requires an internet connection. VICENAV does not import or redistribute GTABase's map tiles, location database or proprietary assets.

## Build and test status

- Android native APK compiled successfully.
- iOS unsigned device IPA compiled successfully.
- Unit tests passed for data, routing and provider URL validation.
- Browser interaction tests passed.
- Real-device testing and independent verification of the live provider map are still outstanding.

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

Interaction research from [21ar/open-ui](https://github.com/21ar/open-ui) informed the anchored expanding directions, favorite feedback, dismissal gestures and precision tilt controls. VICENAV adapts those principles into an original interface rather than duplicating proprietary designs or redistributing reference media.

## Credits and independence

**Creator:** Ksyusha (Ксюша)

GTABase provides the external interactive game map. VICENAV is an unofficial independent companion and is not affiliated with, endorsed by or sponsored by Rockstar Games, Take-Two Interactive or GTABase. All third-party names and trademarks belong to their respective owners.
