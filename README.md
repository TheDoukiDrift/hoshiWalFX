# HoshiWalFX

[![WARN-LLM GENERATED](https://img.shields.io/badge/WARN-LLM%20GENERATED-FF6347)](https://github.com/40ants/ai-badges)

[Changelog](CHANGELOG.md)

HoshiWalFX adds wallpaper transitions to DMS, including **Contagion** and silhouette-based **Outline**, adapted from [pocket-dots](https://github.com/diegoMalagrida/pocket-dots). It also includes a photo-archive wallpaper picker. Transitions work with the native picker, IPC and the HoshiWalFX overlay. DMS renders the wallpaper at rest and manages the palette.

![Contagion captured mid-transition in nested Niri](docs/registry/contagion.png)

[Outline captured while drawing a test silhouette](docs/registry/outline.png).

## Try it locally

Tested with DMS `2.2-beta` (`6f43a54`) and Niri `26.04`. Other DMS builds and compositors are not yet verified. Contagion has no extra runtime dependencies.

Copy this checkout or symlink it into `${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins/hoshiWalFX`. Then enable **HoshiWalFX** in DMS Settings → Plugins, or run:

```sh
dms ipc call plugins enable hoshiWalFX
```

Keep the native wallpaper enabled and use **Fill**. Change a static wallpaper through the usual DMS picker or `dms ipc call wallpaper set /absolute/path/to/image.jpg`. No Niri rule is required by the plugin. In Overview and on the lock screen, DMS draws the wallpaper without the effect.

The effect is skipped on first load, on unsupported sources such as solid colors, and in other fill modes. For video wallpapers, the transition uses the native DMS poster; DMS still runs the player. A playing frame can look different from its poster. If DMS cannot extract a poster, the plugin leaves that change to DMS. A desktop widget on the same layer may be covered while the effect is visible. The plugin does not add a transition to the built-in DMS menu.

## Open the wallpaper library

Configure wallpaper folders in DMS. Bind `dms ipc call hoshiWalFX toggle` to a shortcut, for example in Niri:

```kdl
Mod+R repeat=false { spawn "dms" "ipc" "call" "hoshiWalFX" "toggle"; }
```

The compact bottom bar contains the filename, favorite, layout menu, preview and Apply actions; there is no top bar or side rail. The layout menu offers Deck, Gallery, Slant and Cinema, plus the experimental Coverflow and Vinyl layouts. New installations start with Deck; the overlay remembers an existing view. The removed Honeycomb layout falls back to Deck. In **DMS Settings → Plugins → HoshiWalFX → Wallpaper picker**, adjust background dimming, thumbnail scale, animation speed (zero for still layouts) and muted video autoplay.

| Input | Action |
|---|---|
| Arrows, wheel, drag, click | Browse |
| Tab | Next main layout: Deck → Gallery → Slant → Cinema |
| Type | Search immediately; a pause of 1.2 seconds starts a new query |
| `/` / Backspace / Ctrl+U | Start a search / delete a character / clear the query |
| Click the query | Clear the search |
| Right-click / move to the bottom edge | Toggle / show the bottom bar |
| Ctrl+F or hover the bar and click the filter icon | Open filters; the icon stays visible when a filter is active |
| Ctrl+D / Ctrl+R | Toggle favorite / shuffle filtered results without repeats |
| Space / hold Alt | Fullscreen preview / compare; Space types a space while searching |
| Ctrl+P | Preview the selected transition without applying; requires Fill and two different usable frames |
| Enter or click the selected item / Esc | Apply / cancel |

Use the filter menu for favorites or recent changes, including changes made outside the picker. These lists are stored locally in DMS plugin state; history keeps up to 50 distinct paths. Folder, media and sort rows cycle their options. With per-monitor wallpapers enabled, use the monitor row to change the target. Selected video playback uses Qt Multimedia. Transitions and comparisons use still frames; an unavailable Outline map falls back to Contagion.

To keep browsing responsive, a selected video's still poster is shown first and muted playback starts after the selection has stayed on it for half a second. Fullscreen preview starts without this delay. DMS caches extracted video posters under `${XDG_CACHE_HOME:-$HOME/.cache}/dms/video-wallpaper`; image tiles use Qt's in-memory image cache rather than a separate persistent thumbnail cache.

## Choose a transition

The transition setting applies to all monitors. **Contagion**, **Dissolve**, **Push**, **Dither**, **Scan** and **Luma** work without silhouette maps. **Outline**, **Hold**, **Trace** and **Depth** use maps prepared by Outline setup. If a map is unavailable or invalid, Outline and Trace fall back to Contagion; Hold and Depth fall back to Dissolve. Existing transition settings remain unchanged.

## Set up Outline

Open **DMS Settings → Plugins → HoshiWalFX**. Choose **Outline** from **Transition** and click **Set up Outline** to install an isolated runtime and download BiRefNet General Lite (about 214 MiB). Without a matching map, Outline falls back to Contagion.

- **NixOS:** the bundle is built from the pinned flake with Nix and linked from the user cache. It does not modify the OS, plugin directory, or system Python.
- **Other Linux distributions:** setup uses Python 3.11 or newer with `venv` and `pip` to install binary wheels in a private environment. Distributions may ship their venv module separately.

Once installed, a background worker prepares maps for the current wallpapers and the folders configured in DMS. For video it uses DMS posters; the picker selection and the active wallpaper request a frame on demand instead of extracting posters for every video in advance. DMS announces the start and end of any new batch. Plugin settings show setup progress by stage, the downloaded and remaining MiB, and the number of completed and remaining maps. New or edited files are processed at the next scan; previously selected paths are matched by exact path, and on-disk results use the source's content fingerprint. Existing v1 and v2 maps remain usable while v3 maps are generated in a separate cache. Model inference runs on the CPU and never sends images over the network. All generated files and the optional runtime are kept under `${XDG_CACHE_HOME:-$HOME/.cache}/dms/hoshiWalFX/outline`.

## Development

The Contagion PNG maps and `.qsb` shaders are bundled. To verify and rebuild them with the Outline Python runtime and Qt Shader Tools:

```sh
python3 tools/build-assets.py assets
qsb --qt6 -o shaders/contagion.frag.qsb shaders/contagion.frag
qsb --qt6 -o shaders/outline.frag.qsb shaders/outline.frag
qsb --qt6 -o shaders/transitions.frag.qsb shaders/transitions.frag
python3 -m unittest discover -s tests -v
node --test tests/*.test.cjs
```

To exercise the full plugin against installed DMS, `tests/niri-smoke.py` starts a nested Niri with private config, cache, state, runtime, and D-Bus. It requires `grim` and a parent Wayland session. Use `--backdrop` to test with a transparent workspace over the DMS backdrop:

```sh
dbus-run-session -- python3 tests/niri-smoke.py \
  /path/to/installed/dms/qml "$(mktemp -d)" --backdrop
```

Pass `--outline-runtime /path/to/outline/runtime` to exercise Outline with a synthetic silhouette and a prewarmed cache. Run the test with the runtime's `bin/python` for the extra image dependencies.

Add `--subject-modes` to that command to exercise Hold, Trace and Depth with a prewarmed silhouette. The test checks their minimum durations and verifies that Hold preserves the old subject while the background changes.

Pass `--video` instead to test all three video handoffs. This test needs FFmpeg to build local clips and to let DMS generate their posters.

Use `--picker` with `wtype` for the four main layouts, settings, search, history, favorites, dragging via Niri's virtual pointer protocol, comparison and transition preview. Add `--video` for video fixtures, `--light` for the light theme, or `--still` for zero picker motion. `--showcase` captures all six layouts, including the experimental ones.

See [NOTICE](NOTICE) for upstream attribution and [LICENSE](LICENSE) for GPL-3.0.
