# VICENAV

**Your world. Your route.** Unofficial mobile companion prototype for GTA VI players, created by **Ksyusha (Ксюша)**.

VICENAV v0.1.0 is a touch-first, installable web app with a Capacitor scaffold for iOS and Android. Its current world, landmarks and missions are entirely original demonstration data; it does **not** contain game geography, Rockstar assets, verified game locations, real-time game telemetry, or any affiliation with Rockstar Games.

## First version

- Interactive 3D map with procedurally generated buildings, terrain, street network, pan, pinch-to-zoom, rotation, keyboard controls and 2D/3D pitch.
- Selectable mission, collectible, service, landmark and custom waypoint markers; search and map layers.
- Shortest-path routing across the demo road graph, anchored route summary and expandable step list.
- Quest board, saved locations, completion tracking, spoiler toggle and locally saved custom waypoints.
- Responsive bottom sheet with drag/threshold dismissal, plus a desktop sidebar.
- Device-local storage and offline caching after an HTTPS visit.

## Run locally

Requires Node.js 20+ and Python 3. No dependency installation is needed for the browser prototype or unit tests.

```sh
npm test
npm start
```

Open http://localhost:8080. For an installable PWA, serve the `www/` folder from HTTPS.

## Native packaging (planned next)

The application source can be wrapped in native hosts with Capacitor. Native projects and installable packages have not yet been generated or signed.

```sh
npm install
npx cap add android
npx cap add ios
npm run sync
npx cap open android
npx cap open ios
```

Android requires the Android SDK and compatible JDK. iOS requires macOS and Xcode with signing configured. An IPA or APK is not included in this version.

## Data and implementation

- `www/data.js`: original demo geography, road graph, location records, shortest-path routing and progress.
- `www/map.js`: orthographic 3D projection, procedural scene and gesture handling.
- `www/app.js`: map and quest UI, persistent preferences and waypoint workflow.
- `www/style.css`: independent VICENAV visual identity, responsive layout and reduced-motion handling.
- `www/manifest.webmanifest`, `www/sw.js`: install/offline support.
- `tests/data.test.js`: connected routes, route edge cases, progress and camera bounds.
- `tests/browser.test.cjs`: repeatable Chromium interaction checks (requires Playwright).

To test the browser UI, install Playwright and Chromium separately, then run `node tests/browser.test.cjs`. The test starts its own local static server.

## Open UI reference study

Consulted `21ar/open-ui`'s AI.md, the Apple Maps, Music and Apple Podcasts app guides, reference entry guides, posters and sampled frames from their MP4 clips:

- **1552325629** — anchored expanding directions → route summary and turn list.
- **1352194170** — responsive favorite state → bookmark animation.
- **1889105194** — drag-to-dismiss surface → collapsible location sheet.
- **1594240226** — presets and continuous precision control → map pitch controls.

These interaction principles were adapted, not copied visually. The map, style, artwork and application code are original. No source reference media is redistributed.

## Roadmap

Replace demo locations only with verified, lawfully sourced data; add content moderation and submissions, sync, multi-stop exploration plans, richer terrain and proper native signed releases.
