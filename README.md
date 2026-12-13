# HoshiWalFX

![LLM Used Attention](https://img.shields.io/badge/LLM%20Used-Attention-orange?style=for-the-badge)


Wallpaper transitions and a photo-archive picker for DMS, including **Contagion** and silhouette-based **Outline** transitions adapted from [pocket-dots](https://github.com/diegoMalagrida/pocket-dots). Transitions work through the native DMS picker, IPC and the HoshiWalFX overlay; DMS still renders the wallpaper at rest and manages the palette.

<p align="center">
  <img src="docs/registry/contagion.png" width="49%" alt="Contagion captured mid-transition in nested Niri">
  <img src="docs/registry/outline.png" width="49%" alt="Outline captured while drawing a test silhouette">
</p>

**[▶ Watch the HoshiWalFX preview](img/preview.mp4)** (52 seconds)

**[Changelog](CHANGELOG.md)** · **License:** [GPL-3.0](LICENSE) · **Attribution:** [NOTICE](NOTICE)

## Contents

- [Highlights](#highlights)
- [Requirements](#requirements)
- [Installation](#installation)
- [Wallpaper picker](#wallpaper-picker)
- [Transitions](#transitions)
- [Outline setup](#outline-setup)
- [Notes and limitations](#notes-and-limitations)
- [Development](#development)

## Highlights

- **Ten transitions** — Contagion, Dissolve, Push, Dither, Scan, Luma, Outline, Hold, Trace and Depth; six work without silhouette maps.
- **Photo-archive picker** — Deck, Gallery, Slant and Cinema layouts, plus experimental Coverflow and Vinyl layouts.
- **Fast browsing** — type-to-search, filters, favorites, recent history, shuffle, drag/keyboard navigation and per-monitor targeting.
- **Video-aware previews** — DMS poster frames are cached on disk; muted playback starts after the selection settles, while image tiles use Qt's in-memory cache.
- **Local Outline maps** — optional BiRefNet silhouette maps are generated and stored locally; no images leave the device.

## Requirements

| Component | Support |
|---|---|
| DMS | Minimum target: 2.2; tested with `2.2-beta` (`6f43a54`). DMS 2.1.2 lacks the wallpaper library APIs used by the picker; the stable 2.2 release has not been tested. |
| Distribution | NixOS tested. Other Linux distributions have an optional Outline setup path but have not been verified. |
| Compositor | Niri 26.04 tested. Wallpaper shader transitions are enabled only on Niri; other compositors, including Hyprland, are not verified. |
| Outline launcher | `sh`. The picker and map-free transitions need no additional external packages. |
| Optional Outline dependencies | Nix with flakes on NixOS; Python 3.11+ with `venv` and `pip` on other distributions. Setup installs NumPy, Pillow, OpenCV and ONNX Runtime in an isolated runtime and downloads the model. |

Keep the native DMS wallpaper enabled and use the **Fill** mode. DMS compares plugin version requirements by their numeric version, so `>=2.2.0` also admits 2.2 beta builds; beta snapshots other than the tested commit may not contain the required APIs.

## Installation

1. Copy this checkout, or symlink it, into the DMS plugins directory:

   ```sh
   ${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins/hoshiWalFX
   ```

2. Enable **HoshiWalFX** in **DMS Settings → Plugins**, or run:

   ```sh
   dms ipc call plugins enable hoshiWalFX
   ```

3. Change a wallpaper through the usual DMS picker or IPC:

   ```sh
   dms ipc call wallpaper set /absolute/path/to/image.jpg
   ```

No Niri rule is required by the plugin.

## Wallpaper picker

Configure wallpaper folders in DMS, then bind the toggle command to a shortcut. For example, in Niri:

```kdl
Mod+R repeat=false { spawn "dms" "ipc" "call" "hoshiWalFX" "toggle"; }
```

The picker uses one compact bottom bar — no top bar or side rail — with the filename, favorite action, layout menu, transition preview, fullscreen preview and **Apply**. New installations start in Deck; the overlay remembers the existing view. The removed Honeycomb layout falls back to Deck.

| Layout | Type | Notes |
|---|---|---|
| Deck | Main | Stacked photo prints; the default layout |
| Gallery | Main | Contact-sheet grid with a caption on the selected print |
| Slant | Main | Scrolling photo film strip with sprocket holes and frame numbers |
| Cinema | Main | Full-frame preview with filmstrip thumbnails |
| Coverflow | Experimental | Rotated centre cover with side covers |
| Vinyl | Experimental | Aged sleeves in a diagonal overlapping queue with crooked stamp previews; the chosen sleeve shifts down-left and its record spins with the filename along its arc |

`Tab` cycles only the main layouts: **Deck → Gallery → Slant → Cinema**. Choose Coverflow or Vinyl from the layout menu in the bottom bar or from plugin settings. Background dimming, thumbnail scale, animation speed and muted video autoplay are available in **DMS Settings → Plugins → HoshiWalFX → Wallpaper picker**; animation speed `0` disables picker motion.

### Keyboard controls

| Input | Action |
|---|---|
| Arrows, wheel, drag, click | Browse |
| `Tab` | Next main layout |
| Type | Search immediately; a 1.2 s pause starts a new query |
| `/` | Start a cleared search |
| `Backspace` | Delete the last query character |
| `Ctrl+U` or click the query | Clear the search |
| Right-click | Toggle the bottom bar |
| Move pointer to the bottom edge | Show the bottom bar |
| `Ctrl+F` | Open filters |
| Hover bar → filter icon | Open filters; the icon remains visible while a filter is active |
| `Ctrl+D` | Toggle favorite |
| `Ctrl+R` | Shuffle filtered results without repeats |
| `Space` | Fullscreen preview — or type a space while searching |
| Hold `Alt` | Compare with the current wallpaper |
| `Ctrl+P` | Preview the selected transition without applying it |
| `Enter` or click selected item | Apply |
| `Esc` | Cancel and close |

> [!NOTE]
> `Ctrl+P` requires **Fill** mode and two different usable frames. Browsing, searching and previewing never change the wallpaper — only **Apply** or `Enter` does.

Use the filter menu for favorites or recently applied wallpapers, including changes made outside the picker. Favorites and up to 50 recent paths are stored in local DMS plugin state. Folder, media and sort rows cycle their options; in per-monitor mode, use the monitor row to change the target.

For video wallpapers, the picker first shows the cached DMS poster. Muted playback starts after the selection has remained on the same video for half a second; fullscreen preview starts immediately. DMS caches extracted posters under `${XDG_CACHE_HOME:-$HOME/.cache}/dms/video-wallpaper`.

## Transitions

The transition setting applies to all monitors. Existing transition settings are preserved.

To use only the picker, turn off **Shader transitions** in **DMS Settings → Plugins → HoshiWalFX**. This disables HoshiWalFX transitions, transition previews and automatic Outline map preparation; wallpaper changes and any transition configured in DMS still work. Turning it back on restores the selected HoshiWalFX transition. The setting is enabled by default.

| Transition | Silhouette map required | Fallback when unavailable |
|---|---:|---|
| Contagion | No | — |
| Dissolve | No | — |
| Push | No | — |
| Dither | No | — |
| Scan | No | — |
| Luma | No | — |
| Outline | Yes | Contagion |
| Hold | Yes | Dissolve |
| Trace | Yes | Contagion |
| Depth | Yes | Dissolve |

## Outline setup

Outline, Hold, Trace and Depth use silhouette maps prepared by the optional local runtime.

1. Open **DMS Settings → Plugins → HoshiWalFX**.
2. Choose **Outline** under **Transition**.
3. Click **Set up Outline** to install the isolated runtime and download BiRefNet General Lite (about 214 MiB).
4. Wait for background map generation to finish, or keep browsing — unavailable or invalid maps use the fallbacks above.

- **NixOS:** the bundle is built from the pinned flake with Nix and linked from the user cache. Setup does not modify the OS, plugin directory or system Python.
- **Other Linux distributions:** setup uses Python 3.11 or newer with `venv` and `pip` to install binary wheels in a private environment. Distributions may ship their `venv` module separately.

<details>
<summary><strong>How background map generation and caching work</strong></summary>

<br>

A background worker prepares maps for the current wallpapers and the folders configured in DMS. For video, it uses DMS posters: the picker selection and the active wallpaper request a frame on demand instead of extracting posters for every video in advance.

DMS announces the start and end of each batch. Plugin settings show progress by stage, downloaded and remaining MiB, and completed and remaining maps. New or edited files are processed at the next scan. Previously selected paths are matched by exact path, and on-disk results are keyed by the source's content fingerprint.

Existing v1 and v2 maps remain usable while v3 maps are generated in a separate cache. Model inference runs on the CPU and never sends images over the network. Generated files and the optional runtime are kept under:

```text
${XDG_CACHE_HOME:-$HOME/.cache}/dms/hoshiWalFX/outline
```

</details>

## Notes and limitations

- The effect is skipped on first load, for unsupported sources such as solid colors, and in fill modes other than **Fill**.
- In Niri Overview and on the lock screen, DMS draws the wallpaper without the transition effect.
- For video wallpapers, transitions use the native DMS poster while DMS continues to run the player; a playing frame can therefore look different from its poster. If DMS cannot extract a poster, the change is left to DMS.
- A desktop widget on the same layer may be covered while a transition is visible.
- The plugin does not add a transition to DMS's built-in wallpaper menu.

## Development

The QML modules are grouped by role:

| Path | Contents |
|---|---|
| `daemon/` | Plugin entry point, settings page and per-screen transition host |
| `picker/` | Picker overlay, layouts, controls, tiles, and the pure state/theme JS |
| `transitions/` | Transition state helpers and the shader renderer |
| `outline/` | Outline singleton and its `qmldir` |
| `assets/`, `shaders/` | Bundled map textures and compiled shaders |
| `tools/`, `tests/` | Runtime setup, map worker and test suites |

The Contagion PNG maps and `.qsb` shaders are bundled. Rebuild them with the Outline Python runtime and Qt Shader Tools if needed:

```sh
python3 tools/build-assets.py assets
qsb --qt6 -o shaders/contagion.frag.qsb shaders/contagion.frag
qsb --qt6 -o shaders/outline.frag.qsb shaders/outline.frag
qsb --qt6 -o shaders/transitions.frag.qsb shaders/transitions.frag
```

Run the unit tests with:

```sh
python3 -m unittest discover -s tests -v
node --test tests/*.test.cjs
```

### Nested Niri smoke tests

`tests/niri-smoke.py` starts a nested Niri session with private config, cache, state, runtime and D-Bus directories. It requires `grim` and a parent Wayland session:

```sh
dbus-run-session -- python3 tests/niri-smoke.py \
  /path/to/installed/dms/qml "$(mktemp -d)" --backdrop
```

Useful options:

| Option | Purpose |
|---|---|
| `--picker` | Exercise layouts, search, filters, history, favorites, dragging, comparison and transition preview |
| `--video` | Test transitions to, from and between video wallpapers; requires FFmpeg |
| `--light` | Start DMS with its light theme |
| `--still` | Set picker animation speed to zero |
| `--outline-runtime PATH` | Exercise Outline with a synthetic silhouette and prewarmed cache; run with that runtime's `bin/python` |
| `--subject-modes` | With `--outline-runtime`, verify Hold, Trace and Depth timing and Hold's subject behavior |
| `--showcase PATH` | Capture all six picker layouts for a wallpaper and its folder |

---

See [NOTICE](NOTICE) for upstream attribution and [LICENSE](LICENSE) for licensing terms.
