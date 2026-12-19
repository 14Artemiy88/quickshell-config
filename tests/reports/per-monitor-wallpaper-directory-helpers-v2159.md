# Per-monitor wallpaper directory helpers — v2159

## Implemented

`js/launcher/LauncherWallpaperPicker.js` now owns four pure helpers for the upcoming catalogue integration stage:

- `normalizeDirectoryOverrides(value)` accepts a plain object map, returns an independent object, preserves exact connector-key spelling/case and disconnected keys, trims path values, and ignores empty/malformed keys or non-string/empty values. Non-plain objects, arrays, strings, null and other invalid top-level values produce `{}`. Special own keys are defined as data properties rather than mutating the result prototype.
- `exactDirectoryOverride(overrides, connectorName)` returns only a non-empty string from an own, exact, case-sensitive property. Inherited properties, malformed keys and non-plain map objects are ignored.
- `expandWallpaperDirectory(configuredPath, homeDirectory)` reproduces the current Launcher global-path expansion: empty value → `HOME/Pictures/Wallpapers`; `~`, `~/`, `$HOME`, `$HOME/`, absolute and home-relative inputs preserve the existing semantics. It is pure and performs no filesystem access.
- `effectiveWallpaperDirectory(overrides, screens, selectedScreenName, globalDirectory, homeDirectory)` uses the existing `screenIndex()` rule to require one uniquely resolvable connected output, obtains its canonical exact connector name from the live Screen object, consults that exact override, and otherwise expands the unchanged global fallback. Missing and ambiguous names cannot receive an override.

The helper module does not infer identities from model names, screen positions, or synthetic display labels. Connector lookup uses the actual connected screen name. Case-insensitive `screenIndex()` input matching is retained for compatibility, while persisted map lookup itself remains case-sensitive against the canonical live connector name.

## Explicitly not implemented

- `Launcher.qml` is unchanged and still passes only the global `launcherWallpaperDirectory` into the catalogue worker.
- No per-output catalogue reload, process lifecycle, generation/race handling or stale response behavior changed. Those are v2160.
- No Settings editor was added. That remains v2161.
- No filesystem existence/readability check is done in these pure helpers; a configured invalid directory must be surfaced by the existing catalogue error path once v2160 connects the resolver.
- Wallpaper-data v1, favourites, per-output usage/applied state, Plasma targeting, `scripts/set_wallpaper` and `scripts/launcher_wallpapers` are unchanged.

## Regression coverage

- `tests/qml/launcher/wallpaper_preferences.qml` now registers three cases; the third exercises map normalization, malformed maps and values, own-property/case-sensitive lookup, disconnected-key retention, missing/ambiguous connector fallback and all legacy path expansion forms.
- `tests/launcher/test_launcher_wallpaper_screen_identity.sh` guards helper declarations and their identity boundary, and checks the corresponding QML assertions are present.
- `tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh` requires exactly three cases. The QML runner was invoked but skipped with status 77 because neither `quickshell` nor `qs` is installed.
- An isolated JavaScript smoke run executed the production helper source and passed normalization, exact connector, ambiguous-output and path expansion cases. No Node dependency or test runner was added to the repository.
- Focused wallpaper profile/settings, catalogue script, restore, QML delimiter, test inventory and CI coverage checks passed; 739/739 categorized shell tests are registered exactly once.

## Next

v2160 connects `effectiveWallpaperDirectory()` to the live Launcher catalogue request, reloads when the selected connector or relevant override changes, and makes the existing generation guard authoritative for stale directory responses. It must retain the single existing catalogue process and keep all backends and wallpaper persistence unchanged.
