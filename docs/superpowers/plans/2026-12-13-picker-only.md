# Picker-only Implementation Plan

**Goal:** Let users disable plugin shader transitions while keeping the picker functional.

**Architecture:** Persist `transitionsEnabled`, defaulting to `true`. Gate the daemon's per-screen transition windows and Outline service lifecycle, and gate the picker's transition audition independently of wallpaper application.

**Tech Stack:** QML, Quickshell, DMS plugin settings, Python Niri smoke tests.

**Spec:** `docs/superpowers/specs/2026-12-13-picker-only-design.md`

## Global Constraints

- Preserve the selected transition and existing settings; do not alter DMS's own transition setting.
- Changing the setting takes effect without a shell restart.
- Preserve on-disk Outline caches and unrelated user changes.

## Review Focus

- Missing setting defaults to enabled: verify before explicitly changing it.
- Disable while the picker or transition is active: ensure audition and transition windows disappear.
- Re-enable after disabling: ensure the previous transition and Outline lifecycle resume.
- Apply from the picker while disabled: ensure DMS receives the wallpaper change.
- Background Outline work while disabled: ensure automatic preparation stops and does not restart before re-enabling.

### Task 1: Toggle and lifecycle

**Files:** `daemon/WallFxSettings.qml`, `daemon/WallFxDaemon.qml`, `outline/OutlineService.qml` if needed, `picker/WallpaperPicker.qml`, `picker/PickerControls.qml`, `tests/SmokeHost.qml`, `tests/niri-smoke.py`.

**Interface:** `transitionsEnabled` is a boolean plugin setting, default `true`; it does not replace the existing `transition` setting.

- [ ] Add failing smoke coverage for default-on, live off/on, Outline activity, disabled audition, picker apply and restoring the selected transition.
- [ ] Run the targeted Niri smoke test and confirm it fails for the missing setting or behavior.
- [ ] Add the toggle using existing settings widgets; gate per-screen windows and the Outline service, including disabling during an active transition or audition.
- [ ] Gate both the audition button and keyboard path while retaining regular picker preview and apply.
- [ ] Rerun the targeted Niri smoke test and confirm all assertions pass.

### Task 2: Documentation and regression checks

**Files:** `README.md`, `CHANGELOG.md` (preserve pre-existing edits).

- [ ] Document picker-only behavior, DMS's independent transition setting, and the default.
- [ ] Run `node --test tests/*.test.cjs`.
- [ ] Run `/home/douki/.cache/dms/hoshiWalFX/outline/runtime/bin/python -m unittest discover -s tests -p 'test_*.py'`.
- [ ] Run the relevant Niri `--picker --video` smoke checks and `git diff --check`; inspect logs and report any unverified configurations.
