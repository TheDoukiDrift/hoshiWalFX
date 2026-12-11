# HoshiWalFX

[Changelog](CHANGELOG.md)

HoshiWalFX adds two wallpaper transitions from [pocket-dots](https://github.com/diegoMalagrida/pocket-dots) to DMS. **Contagion** reveals pixelated patches with glowing edges. **Outline** draws the subject's silhouette, fills it in, then reveals the background. Both work with the native picker, IPC and the optional HoshiWalFX overlay. DMS renders the wallpaper at rest and manages the palette.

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

The transparent overlay starts in Slant and remembers your last view. **Tab** cycles Slant, Grid, Hex and Vinyl. Use arrows, the wheel or a click to browse, **Space** to toggle fullscreen preview, **Enter** or a click on the selected item to apply and **Esc** to cancel.

Press **/** to search, or **F** or right-click to toggle the controls. Folder, media and sort buttons cycle their options. With per-monitor wallpapers enabled, click the output name to change the target; otherwise the selection applies globally. Only the selected video plays in the muted preview (requires Qt Multimedia).

## Set up Outline

Open **DMS Settings → Plugins → HoshiWalFX**. Choose **Outline** from **Transition** and click **Set up Outline** to install an isolated runtime and download BiRefNet General Lite (about 214 MiB). Without a matching map, Outline falls back to Contagion.

- **NixOS:** the bundle is built from the pinned flake with Nix and linked from the user cache. It does not modify the OS, plugin directory, or system Python.
- **Other Linux distributions:** setup uses Python 3.11 or newer with `venv` and `pip` to install binary wheels in a private environment. Distributions may ship their venv module separately.

Once installed, a background worker prepares maps for the current wallpapers and the folders configured in DMS. For video it uses DMS posters that are already available, rather than extracting posters for every video in advance. DMS announces the start and end of any new batch. Plugin settings show setup progress by stage, the downloaded and remaining MiB, and the number of completed and remaining maps. New or edited files are processed at the next scan; previously selected paths are matched by exact path, and on-disk results use the source's content fingerprint. Model inference runs on the CPU and never sends images over the network. All generated files and the optional runtime are kept under `${XDG_CACHE_HOME:-$HOME/.cache}/dms/hoshiWalFX/outline`.

## Development

The Contagion PNG maps and both `.qsb` shaders are bundled. To verify and rebuild them with the Outline Python runtime and Qt Shader Tools:

```sh
python3 tools/build-assets.py assets
qsb --qt6 -o shaders/contagion.frag.qsb shaders/contagion.frag
qsb --qt6 -o shaders/outline.frag.qsb shaders/outline.frag
python3 -m unittest discover -s tests -v
node --test tests/state.test.cjs
```

To exercise the full plugin against installed DMS, `tests/niri-smoke.py` starts a nested Niri with private config, cache, state, runtime, and D-Bus. It requires `grim` and a parent Wayland session. Use `--backdrop` to test with a transparent workspace over the DMS backdrop:

```sh
dbus-run-session -- python3 tests/niri-smoke.py \
  /path/to/installed/dms/qml "$(mktemp -d)" --backdrop
```

Pass `--outline-runtime /path/to/outline/runtime` to exercise Outline with a synthetic silhouette and a prewarmed cache. Run the test with the runtime's `bin/python` for the extra image dependencies.

Pass `--video` instead to test all three video handoffs. This test needs FFmpeg to build local clips and to let DMS generate their posters.

Use `--picker` with `wtype` for overlay navigation, cancellation and applying a search result. Add `--video` for the muted preview fixture.

See [NOTICE](NOTICE) for upstream attribution and [LICENSE](LICENSE) for GPL-3.0.
