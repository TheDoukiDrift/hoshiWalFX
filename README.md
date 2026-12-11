# HoshiWalFX

HoshiWalFX adds the **Contagion** wallpaper transition from [pocket-dots](https://github.com/diegoMalagrida/pocket-dots) to DMS. The new image spreads in pixelated patches with a glowing edge. DMS still picks the wallpaper, renders it at rest and manages the palette; the plugin only draws during a change.

![Contagion captured mid-transition in nested Niri](docs/registry/contagion.png)

## Try it locally

Tested with DMS `2.2-beta` (`6f43a54`) and Niri `26.04`. Other DMS builds and compositors are not yet verified. No runtime dependencies beyond DMS and Niri.

Copy this checkout or symlink it into `${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins/hoshiWalFX`. Then enable **HoshiWalFX** in DMS Settings → Plugins, or run:

```sh
dms ipc call plugins enable hoshiWalFX
```

Keep the native wallpaper enabled and use **Fill**. Change a static wallpaper through the usual DMS picker or `dms ipc call wallpaper set /absolute/path/to/image.jpg`. No Niri rule is required by the plugin. In Overview and on the lock screen, DMS draws the wallpaper without the effect.

The effect is skipped on first load, on unsupported sources (including videos and solid colors), and in other fill modes. A desktop widget on the same layer may be covered while the effect is visible. The plugin does not add a transition to the built-in DMS menu. `Outline` is not included.

## Development

The PNG maps and the `.qsb` shader are bundled. To rebuild them with Python/NumPy/Pillow and Qt Shader Tools:

```sh
python3 tools/build-assets.py assets
qsb --qt6 -o shaders/contagion.frag.qsb shaders/contagion.frag
python3 -m unittest discover -s tests -v
node --test tests/state.test.cjs
```

To exercise the full plugin against installed DMS, `tests/niri-smoke.py` starts a nested Niri with private config, cache, state, runtime, and D-Bus. It requires `grim` and a parent Wayland session. Use `--backdrop` to test with a transparent workspace over the DMS backdrop:

```sh
dbus-run-session -- python3 tests/niri-smoke.py \
  /path/to/installed/dms/qml "$(mktemp -d)" --backdrop
```

See [NOTICE](NOTICE) for upstream attribution and [LICENSE](LICENSE) for GPL-3.0.
