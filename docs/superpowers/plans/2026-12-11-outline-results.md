# Outline verification

- DMS 2.2-beta `6f43a54` / Niri 26.04, nested with backdrop: observed an Outline stroke, fallback to Contagion for a negative result, fast replacement, a missing wallpaper, and no effect layer over Overview. This uses a synthetic cached silhouette to make pixel checks reproducible.
- NixOS: built the pinned runtime through Nix from a read-only source tree. Ran the resulting worker with the actual BiRefNet model and a real wallpaper. The cold run emitted `start → map → done`; rerunning the same input emitted only the cached map.
- Debian slim container with Python 3.13: installed the runtime wheels into the private venv from a read-only plugin mount. With networking disabled, the installed runtime loaded BiRefNet and wrote an Outline map pair.
- Model: downloaded the official release asset, checked it against the upstream rembg MD5, pinned the SHA-256, and checked publish/reuse/rejection behavior with local fixtures.
- The dropdown uses the stock DMS plugin settings component. The nested render test consumed a persisted Outline setting; it did not click the dropdown or setup button in a live desktop.
- The test fixture mock is only in `tests/niri-smoke.py`. No test model, cache contents, or downloaded weights are tracked.
