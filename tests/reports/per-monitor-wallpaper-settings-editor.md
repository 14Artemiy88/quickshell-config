# Per-monitor wallpaper Settings editor — v2161

## Scope

Add the per-output wallpaper directory editor to the existing Launcher → Search → Wallpapers SettingsGroup. Keep the global wallpaper directory as the fallback. This release does not change the catalogue worker, path resolution, wallpaper application, profile schema, favorites, usage history, applied-wallpaper state, or backend scripts.

## Implementation

- `LauncherWallpaperPicker.directoryOverrideInventory(screens, overrides)` returns a pure inventory for the Settings UI; `setDirectoryOverride()` produces a fresh map when a path is changed or cleared:
  - `connected`: exact connector names that are unique under the same case-insensitive collision rule used by `screenIndex()`;
  - `ambiguous`: duplicate/case-colliding live connector names, which must not be edited;
  - `disconnected`: retained map entries with no exact unique live connector match;
  - `ambiguousOverrides`: saved paths whose connector identity is currently ambiguous;
  - `unnamedCount`: displays that do not expose a connector name.
- The inventory never uses model names, screen indices, or synthetic labels as map keys. Stored keys remain exact and case-sensitive; a case-only rename is displayed as a retained disconnected entry rather than silently rebound.
- The existing global field remains unchanged and continues to serve as fallback when a per-monitor field is empty.
- Each unique connected output has a compact path field and clear control. Editing or clearing immutably replaces `Config.launcherWallpaperDirectoryOverrides` and persists through the existing `Settings.save()` path.
- Disconnected/renamed entries remain in a separate editable section so they can be preserved for a later reconnect, corrected manually, or removed.
- Ambiguous connected outputs are displayed as warnings, not as editable rows. Stored overrides matching an ambiguous identity are shown as non-actionable information and remain in the profile map.
- Displays without a connector name are reported but do not receive a synthetic ID.
- `Quickshell.screensChanged` and override-map changes refresh the Settings inventory. The existing Launcher Search → Wallpapers dirty/save/reset scope already owns the map from v2158.

## Regression coverage

The wallpaper preference QML suite now registers five cases. The new case verifies:

- only uniquely identified connected outputs appear in editable inventory;
- case-insensitive connector collisions are classified as ambiguous;
- ambiguous saved values are retained separately and never exposed as editable rows;
- disconnected and case-mismatched keys remain visible;
- unnamed screens are counted without receiving generated identities;
- the existing wallpaper SettingsGroup owns the editor, immutable map replacement, save call, hotplug refresh, warning, and cleanup controls.

## Validation

- `tests/launcher/test_launcher_wallpaper_scripts.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_restore.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_screen_identity.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_directory_overrides_settings.sh`: PASS.
- `tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh`: PASS for source/registration/delimiter guards; actual QML suite SKIPPED because neither `quickshell` nor `qs` is installed.
- Isolated JavaScript inventory/resolver/editor-update smoke test: 9/9 PASS.
- Test inventory: 739/739 categorized tests registered exactly once.
- CI coverage: all 739 categorized tests wired exactly once.
- Test-audit exact duplicate/inventory guard: PASS.
- QML delimiter balance for `SettingsLauncherSection.qml` and wallpaper preference suite: PASS.
- `test_test_directory_grouping.sh` still reports the same legacy versioned report paths already present in v2160; comparison of baseline and v2161 output is identical, and the new v2161 report uses a version-neutral filename.

A wider loop over all Launcher shell tests was attempted but exceeded the command time budget while running the pre-existing `test_launcher_async_search_race.sh`; the test did not produce a failure result. The directly affected wallpaper tests and infrastructure audits were run individually and passed.

## Manual KDE acceptance still required

On a Plasma session with two monitors:

1. Confirm the global field remains visible and its empty value still means `~/Pictures/Wallpapers`.
2. Give each connected monitor a different existing directory; open `>wallpaper`, switch output chips, and verify the catalogue changes to the matching folder.
3. Clear one monitor's field and verify it uses the global folder while the other monitor keeps its override.
4. Unplug/reconnect a monitor and verify its old override is retained and becomes active again only when the exact connector name returns.
5. Confirm duplicate/ambiguous connector names are warnings, not editable rows or active overrides.
6. Confirm a display with no connector name has no editable override row.
7. Save, reload the profile, and exercise Launcher page Reset plus subtab dirty/save indicators.

The two-monitor live acceptance remains scheduled for v2163; do not infer it from source tests.
