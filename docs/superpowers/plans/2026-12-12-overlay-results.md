# HoshiWalFX 0.8.0 verification

- Unit: 11 Python and 13 Node tests pass. Node covers view migration, shuffle, 50-entry history, gallery proportions and the drag threshold; Python keeps the existing Contagion, Outline, setup and video-poster coverage.
- Nested Niri with DMS `2.2-beta` (`6f43a54`), private XDG and D-Bus: all seven layouts render transparently with portrait and landscape fixtures; each screenshot is distinct and keeps the desktop visible.
- Settings: the seven miniatures render, select a layout and persist `pickerView`; sliders and the autoplay toggle render in the stock plugin settings surface.
- Input: typing `forest` filters without `/`, Enter applies through `SessionData.applyWallpaperPick`, Esc cancels. Favorite and recent lists survive reopening; history also records native `dms ipc call wallpaper set` changes. A 40 px drag inside a Gallery tile no longer applies it; ribbon drags browse and Gallery drags scroll.
- Preview: Ctrl+P runs the real Contagion/Outline renderer. Cancelling, choosing another item or hitting a broken clip leaves the session wallpaper, history and favorites unchanged; the temporary layer unmaps. A wallpaper without an Outline map falls back to Contagion and the controls label it.
- Existing scenarios: static Contagion, video handoffs and the synthetic Outline run pass, including rapid replacement, missing files and Overview suppression.
- Live desktop: DMS restarted, plugin loaded, `dms ipc call hoshiWalFX toggle` opens the transparent overlay over the real library.
- Not verified interactively: DMS's own settings scroll container with every outline section expanded on a short display; visual parity of a playing video frame with its poster in the preview.
