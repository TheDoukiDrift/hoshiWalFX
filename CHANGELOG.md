# Changelog

## 0.9.1 - unreleased

- Added a shader transition toggle for using the picker without HoshiWalFX transitions or automatic Outline preparation.
- Reworked Vinyl as aged sleeves in a diagonal overlapping queue with crooked stamp previews; the chosen sleeve shifts down-left, its record peeks through the cut corner, spins slowly, and carries the filename along its arc.
- Reworked Slant as a scrolling photo film strip with a continuous band, sprocket holes that move with the film, and frame numbers.
- Avoid loading full-resolution Coverflow reflections in other layouts and size visible reflections to their display.
- Keep the cached poster visible while browsing quickly; start muted video playback after the selection settles.

## 0.9.0 - unreleased

- Replaced the picker’s top bar and layout rail with one compact DMS-themed bottom bar, including filter and layout popovers.
- Added immediate filename search with a timed reset, subsequence matching and clear controls; Tab cycles the four main layouts.
- Kept Coverflow and Vinyl available in the layout menu, and retained reduced-motion support for the controls.

## 0.8.9 - unreleased

- Added Dissolve, Push, Dither, Scan and Luma transitions, plus map-assisted Hold, Trace and Depth with explicit fallbacks.
- Updated Outline with a matte silhouette, tapered ink line, pen head and revised timing. New maps encode contour phase with 16-bit precision; existing v1 and v2 maps remain available while v3 maps are generated.
- Refreshed the picker around a photo-archive theme with flat controls, a layout rail, larger labeled Deck prints, film gates and a contact-sheet Gallery. New installations start in Deck with stronger dimming; existing settings are preserved.
- Tab cycles Deck, Gallery, Slant and Cinema. Coverflow and Vinyl are experimental settings; the removed Honeycomb layout falls back to Deck.
- Outline maps now keep small characters, fill enclosed holes, harden soft edges and reject scattered text, foliage noise and full-width horizon bands. The v3 cache regenerates in the background while v2 maps stay usable.
- Video wallpapers get Outline as well: the picker and the active wallpaper request a poster frame, and the map is queued as soon as that frame exists.

- Made the synthetic map and transition seed deterministic for a wallpaper, so desktop and picker previews use the same inputs.

## 0.8.0 - unreleased

- Choose Slant, Gallery, Honeycomb, Vinyl, Coverflow, Deck or Cinema from visual settings. Adjust dimming, scale, motion speed and video autoplay. Existing Grid and Hex preferences open Gallery and Honeycomb.
- Type to search, drag to browse, save favorites, revisit up to 50 recent wallpapers or shuffle the current results without repeats.
- Compare against the current wallpaper and preview the transition with the same shaders used on the desktop. The auto-hiding controls show whether Outline has a map for the selection.

## 0.7.0 - unreleased

- Replaced the opaque browser with a transparent picker. Slant now expands the centered image between narrow, angled previews and wraps while scrolling. Existing view preferences are retained.
- Press Space to preview, `/` to search or `F` to show filters. Click the selected item or press Enter to apply.

## 0.6.0 - unreleased

- Added `dms ipc call hoshiWalFX toggle` to browse the DMS library in Grid, Hex, Vinyl or Slant view. The view is shared with plugin settings.
- Added search, folder and media filters, sorting, monitor targeting in per-monitor mode and muted video preview. Only Apply or Enter changes the wallpaper.

## 0.5.0 - unreleased

- Added the Outline transition and a transition selector in DMS plugin settings.
- Added one-click model setup through Nix or a private Python virtual environment, background map generation, and progress for model downloads and maps.
- Added transitions to, from, and between video wallpapers using native DMS posters. Playback still belongs to DMS.

## 0.4.1 - unreleased

- Initial Contagion transition for static wallpapers, using a temporary layer over the native DMS background.

## idea -> 0.4

- Doesn't noted
