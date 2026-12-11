# WallFX 0.4.1 verification

- Assets and shader: 2 Python tests pass; the shipped PNGs match the generator and Qt Shader Baker reports a fragment package with SPIR-V and OpenGL variants.
- State: 5 Node tests pass. Runtime manifest passes the upstream JSON Schema.
- Nested Niri 26.04, DMS 2.2-beta `6f43a54`: the `--backdrop` smoke test passed through real DMS IPC. Captured frames contained the old and new colors during Contagion and showed the new wallpaper at rest. No premature new wallpaper was observed in the sampled frames (not a frame-complete recording). Tested a path with spaces, rapid replacement, a missing file, Overview, workspace switching, and layer unmapping.
- Ruling: Qt displays a normalized URL string, so the load handler compares the image source to a normalized `QUrl`, not to the percent-encoded original text. Without this, a wallpaper with a space in its path timed out and skipped the effect.
- Not verified: physical pointer input, native picker UI, varied image geometry, multiple/fractionally scaled outputs, or stable DMS releases. The registry entry remains a draft until the repository and screenshot reach GitHub and the entry passes the registry link check.
