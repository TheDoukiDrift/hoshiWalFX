# Photo archive and transitions implementation plan

**Goal:** Deliver the photo-archive picker and expanded wallpaper transitions without changing wallpaper application or existing settings.

**Architecture:** Keep `TransitionRenderer` shared by desktop and picker; resolve modes and missing-map fallbacks centrally. Keep picker navigation and application in the existing components and apply the archive language to their presentation.

**Specs:** `docs/wallpaper-picker-redesign.md`, `docs/wallpaper-picker-layouts.md`, `docs/wallpaper-transitions.md`.

## Constraints

- Preserve existing settings, video posters, monitor targeting, drag safety and reduced motion.
- Shader endpoints must return the exact old and new frames; subject effects require a complete map pair.
- Do not overwrite pre-existing user changes or publish releases.
- Prefer SemVer minor for new backward-compatible features and patch for compatible fixes.

## Stages

1. Cover mode resolution, missing maps, invalid mode and interrupted transitions with tests. Add centralized mode selection and independently testable shaders; bake the shipped QSBs.
2. Update Outline presentation and map precision with explicit map versioning and tests for old and new maps.
3. Implement archive tokens, flat controls and print presentation, retaining all seven layouts and input mechanics. Make Deck and stronger dimming defaults only for new settings.
4. Group and describe settings, document features and version history, run Node and Python tests, shader validation and the available Niri smoke test; capture a visual preview when available.

## Review focus

- Missing, malformed or slow subject maps must use the declared fallback.
- Existing configuration and v1 cache must remain usable without silent data loss.
- Picker preview and desktop must resolve the same mode and deterministic parameters.
- Zero motion must disable all animations; drag and keyboard navigation must remain safe.
- Cropping and exact transition endpoints must work at mismatched aspect ratios.
