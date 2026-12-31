# VICENAV 0.7.0-alpha.3 — Map & Media Studio

Experimental native preview. Stable v0.6 and earlier preview releases remain unchanged.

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
