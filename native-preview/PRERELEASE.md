# VICENAV 0.7.0-alpha.4 — Offline street detail

Experimental native preview. Stable v0.6 and earlier preview releases remain unchanged.

## Alpha 4 • Offline street detail

Zoom to 4× to see building footprints and 5× for minor roads. The main map also shows beaches, shallow water, parks, built-up areas and paved runways. Mint marks ATMs, orange marks fuel stops and purple marks side missions. Completed pins stay green.

The native apps use [Open GTA 6 Map](https://github.com/fbritoferreira/gta6/tree/32f9e9e1b8ee8b47d18e18d5a0369f989e968343/public/data) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The bundled `native-preview/detail.json.gz` adapts surface.json and roads.json into spatial batches with VICENAV colors and coordinates (x × 1.65 − 66.27, y × 1.65 − 318.565, rounded to hundredths). It contains 2,634 building polygons and 6,337 road lines. Routing still uses the smaller connected graph. The tilt view shows flat footprints.

[GTABase](https://www.gtabase.com/gta-6/map/) is a separate online reference. Its [ATM](https://www.gtabase.com/gta-6/map/?feature=atm), [gas station](https://www.gtabase.com/gta-6/map/?feature=gas-station) and [side mission](https://www.gtabase.com/gta-6/map/?feature=side-mission) totals differ. The preview preserves existing location IDs and local progress. Exact in-game coverage and colors remain unverified.

## Map
- 0.35–72× camera zoom, full-map reset, bearing control, optional tilted perspective, and zoom-dependent representative selection plus screen-space pin collision prevention.
- Searchable independent location filters using the source IDs and kinds, including ATMs and gas stations. Multiple selections combine; All and None remain available.
- Community road graph navigation with start/destination pins or the center of the map as a custom starting point. Only connected supplied road segments are used; off-road links are dotted and disconnected routes are reported rather than invented.
- Name personal pins at the center and persist them locally. Save favorites and use dedicated mission, collectible, saved-place and personal-pin tracker lists. Add a location photo that you own or have permission to use.
- No official Rockstar art, map images, models, icons or game screenshots are bundled. The 3D-like tilted perspective is not a true 3D terrain model. The community road guide is approximate, not verified in-game turn-by-turn routing. Official mission data is not available from the existing catalog; the mission list requires supplied mission records.

## Vice Radio
- Pick or drag your own audio and video files into the native player; accepted media is copied to app-local storage, not uploaded.
- Read supported MP3 ID3 and other container metadata: title, artist, album, genre, track number, year, embedded cover; use filename/unknown fallbacks. Import a user-owned alternate image.
- Persistent media queue and named saved queue playlists, scrubbing, previous/next, shuffle and repeat track. Mini-player remains available over the map; tap to open an artwork-focused player and collapse to return.
- Native video rendering and iOS audio session / Android foreground media service with system media controls. Supported codecs depend on device.
- Interaction references: [Open UI AI.md](https://github.com/21ar/open-ui/blob/main/AI.md), [untitled] guide; 1532562713 (seek), 1748499886 (mini-player expansion), 1416935454 (drop target). Reference guides, poster frames and sampled observations inform original VICENAV controls; no reference media copied.
- Real-device drag/drop, metadata, audio focus, lock-screen playback, video, artwork and performance validation remain required. Apple device build is unsigned and APK is debug-signed.

Source: Open GTA 6 Map community data, CC BY 4.0. Existing progress keys and native preview identifiers are retained.
Creator: Ksyusha (Ксюша).
