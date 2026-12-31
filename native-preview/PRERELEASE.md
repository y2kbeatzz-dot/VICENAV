# VICENAV 0.7.0-alpha.1.1 — Native Map Launch Fix

**Experimental prerelease.** This is the first milestone in the larger Open UI / React Bits-inspired native rebuild, not the complete Vice Experience Update. The current stable release remains available and this preview installs under a separate application identifier. Progress from the existing app is not imported automatically.

## Launch reliability hotfix

- Link the Rust engine as a static iOS archive and verify no unbundled Rust dynamic-library dependency.
- Load map data asynchronously, validate marker indices and camera state, and draw cached geometry.
- Native iPhone simulator launch and search test before publication.
- Android JNI fallback, asynchronous loading, and 16 KiB page-size compatibility.
- Updates the existing native preview without resetting its stored progress.

## Included in this milestone

- Native SwiftUI iOS and Kotlin Android map screens, with no WebView.
- Shared Rust world-space marker sampler with stable IDs and fixed zoom bands. No numbered cluster bubbles.
- Community map data packaged offline, category filters, pinch zoom, pan, reset, search, tap-to-select, location details, local completion tracking and progress counts.
- Original dark, cyan and pink VICENAV interface, adapted from Gowalla's pin and sheet interaction and the selected React Bits effects. No proprietary screen assets.
- Actual Xcode device build and Android Gradle APK pipeline. The IPA is unsigned and needs sideload signing.
- Source attribution: [Open GTA 6 Map](https://github.com/fbritoferreira/gta6), CC BY 4.0. Community geography is approximate, not official game data.

## Planned next prereleases

- **Alpha 2:** Vice Radio — native audio/video imports, metadata and artwork, persistent mini-player, queue, volume/seek controls, playlists, album carousel and vinyl/CD interactions.
- **Alpha 3:** navigation — camera bearing/pitch, 2D/3D toggle, route planning on validated connected road data, multi-stop routes, screenshots using authorized images, saved locations, notes and spoiler controls.
- **Alpha 4:** progress and themes — achievements, mission boards, progress trends, backup/import, themes, native haptics and accessibility, performance optimizations and widgets.
- **Beta:** real-device testing, gesture reliability, performance profiling, persistence migration/export and regression tests. PlayStation and music-service integrations are conditional on documented authorized access; no unsupported syncing is promised.
- **Final 0.7.0:** publish stable after acceptance testing, preserving existing features and user data.

## Reference plan

[Open UI workflow](https://github.com/21ar/open-ui/blob/main/AI.md) and [React Bits catalog](https://github.com/DavidHDev/react-bits) inform original native interaction designs. Planned references: Gowalla 1251073157 and 1432854068 (map sheet/splash), Droplay 1989009952 and 1133702058 (record swap/album seek), Dropset 1613903768 and 1996454530 (picker/graph), DTD Sounds 1934932376 and 1324801993 (slider/recap), Kuvera 1681248771 (coordinated selection), Lyft 4593454112 (brand motion). Apple Maps, Music and Podcasts inform familiar navigation and audio behavior, not exact interface copies. React Bits component concepts will be reimplemented natively rather than adding React or WebView overhead.

Creator: Ksyusha (Ксюша).
