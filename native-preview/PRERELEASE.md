# VICENAV 0.7.1 — Leonida Day

Tap any screenshot for a full-screen view. Pinch or double-tap to zoom. Search filters by district, shop or activity. Selected types combine, while Screenshots and Inside buildings narrow the results. Use Show building layer to toggle the additional outlines and extrusions. Building shadows and heights are illustrative. District filters use Open GTA 6 Map's approximate district polygons with a source area fallback.

Install the Android Release APK directly or sign the unsigned iPhone Release IPA with Sideloadly. The APK uses the runner's debug signing key. If an installed preview has a different signing key, an in-place upgrade may fail. Back up local data before removing any app.

Both native builds bundle Day tiles at levels 0 and 2 from [Open GTA 6 Map](https://github.com/fbritoferreira/gta6/tree/32f9e9e1b8ee8b47d18e18d5a0369f989e968343) by fbritoferreira and contributors, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Marker coordinates, colors, category symbols and map imagery come from the same revision. VICENAV converts the coordinate grid, adds overlays and preserves existing IDs. Map artwork and screenshots belong to their respective owners.

Tap 3D from the overview to visit a warehouse with two mapped activities. Tap a roof or wall for the locations within its footprint and four local image slots. Heights are estimates. Screenshot previews load from the source website when online. Tapping the current track toggles playback.

For a local build, mirror the workflow's sparse checkout into `leonida-source` before running `node native-preview/export-map.mjs`.

[GTABase](https://www.gtabase.com/gta-6/map/) is a separate online reference. Its [ATM](https://www.gtabase.com/gta-6/map/?feature=atm), [gas station](https://www.gtabase.com/gta-6/map/?feature=gas-station) and [side mission](https://www.gtabase.com/gta-6/map/?feature=side-mission) totals differ. The preview preserves existing location IDs and local progress. Exact in-game coverage and colors remain unverified.

## Map
- 0.35–72× camera zoom, full-map reset, bearing control, optional tilted perspective, and zoom-dependent representative selection plus screen-space pin collision prevention.
- Searchable independent location filters using the source IDs and kinds, including ATMs and gas stations. Multiple selections combine; All and None remain available.
- Community road graph navigation with start/destination pins or the center of the map as a custom starting point. Only connected supplied road segments are used; off-road links are dotted and disconnected routes are reported rather than invented.
- Name personal pins at the center and persist them locally. Save favorites and use dedicated mission, collectible, saved-place and personal-pin tracker lists. Add a location photo that you own or have permission to use.
- Open GTA 6 Map supplies the recolored base map. Online screenshots require connectivity. Routes are approximate and the mission list depends on available records.

## Vice Radio
- Pick or drag your own audio and video files into the native player; accepted media is copied to app-local storage, not uploaded.
- Read supported MP3 ID3 and other container metadata: title, artist, album, genre, track number, year, embedded cover; use filename/unknown fallbacks. Import a user-owned alternate image.
- Persistent media queue and named saved queue playlists, scrubbing, previous/next, shuffle and repeat track. Mini-player remains available over the map; tap to open an artwork-focused player and collapse to return.
- Native video rendering and iOS audio session / Android foreground media service with system media controls. Supported codecs depend on device.
- Interaction references: [Open UI AI.md](https://github.com/21ar/open-ui/blob/main/AI.md), [untitled] guide; 1532562713 (seek), 1748499886 (mini-player expansion), 1416935454 (drop target). Reference guides, poster frames and sampled observations inform original VICENAV controls; no reference media copied.
- Real-device drag/drop, metadata, audio focus, lock-screen playback, video, artwork and performance validation remain required. Apple device build is unsigned and APK is debug-signed.

Source: Open GTA 6 Map community data, CC BY 4.0. Existing progress keys and native preview identifiers are retained.
Creator: Ksyusha (Ксюша).
