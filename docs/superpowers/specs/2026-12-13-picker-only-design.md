# Picker-only mode

## Intent

Allow HoshiWalFX to provide its wallpaper picker without shader transitions.

## Behavior

- Add a persistent shader-transition toggle to the existing plugin settings.
- Default it to enabled, including for installations without a saved value.
- When disabled, remove the plugin's transition windows, disable transition audition in the picker, and stop automatic Outline preparation. The picker and wallpaper application remain available.
- DMS retains control over its own wallpaper animation. The plugin does not change DMS settings.
- Re-enabling restores the previously selected transition and automatic Outline preparation without restarting the shell.

## Approach

Use one boolean setting shared by the existing daemon and picker. An alternative is a separate picker-only plugin, but that duplicates the existing plugin lifecycle and settings. Do not remove the selected transition or cached Outline data on disk.
