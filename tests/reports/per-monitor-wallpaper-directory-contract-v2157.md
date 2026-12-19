# Per-monitor wallpaper directory overrides — implementation contract v2157

Review base: quickshell-widgets v2156.
Disposition: design/contract only. No production QML, JavaScript, shell, settings schema, profile data, or runtime behavior is changed in this release.

## 1. Existing architecture confirmed

The Launcher already has connector-safe per-output selection and apply behavior. This work must extend the catalogue source only; it must not reimplement output targeting or wallpaper history.

| Area | Existing implementation | Contract consequence |
|---|---|---|
| Output identity | `LauncherWallpaperPicker.screenName()` reads the actual `screen.name`; `screenIndex()` rejects duplicate connector identities | Use only the exact non-empty connector name. Never key by model, index, or a synthetic screen label. |
| Output selection | `wallpaperSelectedScreenName`, `wallpaperSelectScreen()` and the output chips in `Launcher.qml` | Keep the existing selector and add a catalogue reload when its selected connector changes. |
| Apply | `applyWallpaper()` validates the selected connector with `wallpaperScreenIndex()` before invoking the existing backend | Do not change apply scripts, Plasma targeting, `swww` targeting, or connector validation. |
| Catalogue | `expandedWallpaperDirectory()` currently resolves only `Config.launcherWallpaperDirectory`; `loadWallpaperCatalog()` passes one directory and a generation to `scripts/launcher_wallpapers` | Add an effective-directory resolver; retain the existing request-generation guard and directory argument contract. |
| Async protection | `loadWallpaperCatalog()` increments `wallpaperCatalogGeneration`; `acceptWallpaperCatalog()` rejects responses whose generation is no longer pending | Every directory or selected-output change must issue a new generation while the wallpaper picker is active. A stale response must never replace the current catalogue. |
| Preferences | `LauncherWallpaperPicker` keeps favourites shared by path, and usage/applied records per `screenName` | Do not change the wallpaper-data v1 schema or migrate favourites, usage, or applied records. |
| Settings | One global `launcherWallpaperDirectory` is in Config, defaults, persistence, apply, reset and the Launcher Search settings subtab | Keep the global key and add the new override map through the same profile lifecycle. |
| Directory worker | `scripts/launcher_wallpapers DIR GENERATION` returns JSON with the supplied generation | Keep its CLI contract and image filtering unchanged. |

## 2. Persistent representation

Add one optional profile setting in the implementation stage:

```json
"launcherWallpaperDirectoryOverrides": {
  "HDMI-A-3": "/home/user/Pictures/Wallpapers/Landscape",
  "DP-2": "~/Pictures/Wallpapers/Portrait"
}
```

Rules:

1. The value is a plain JSON object mapping the exact connector name to a directory string.
2. Connector keys are the exact non-empty values returned by `LauncherWallpaperPicker.screenName()` for a uniquely resolvable connected output. Keys are case-sensitive and are not lowercased or rewritten.
3. Empty or whitespace-only directory values mean “no override”; the UI clear action removes the key rather than storing an empty value.
4. The map is replaced immutably when edited (copy → set/delete → assign) so QML bindings and profile dirty tracking observe the change.
5. Use own-property checks for map lookup. Do not trust inherited object properties as connector entries.
6. Keep valid keys for disconnected or renamed outputs. Never prune them merely because they are absent from `Quickshell.screens`.
7. Do not create or migrate keys from monitor models, Qt indices, `Screen N` labels, or ambiguous connector names.
8. The existing `launcherWallpaperDirectory` remains the global fallback with exactly its current meaning. An absent map in an older profile is equivalent to `{}`.

The setting is additive and defaults to `{}`. The current settings snapshot schema is version 7; adding this optional field does not change wallpaper-data storage version 1 and does not require a settings-schema migration: profiles predating the setting inherit the empty default and continue using the global directory. Implementation tests must prove this against both legacy/full and sparse profile loading before relying on that decision.

## 3. Effective directory resolution

The implementation must provide a pure helper that resolves an effective directory for a selected screen name:

1. Resolve the selected name against the live `Quickshell.screens` collection using the existing `screenIndex()` function.
2. Only if the name resolves to exactly one current screen may the exact-name override be consulted.
3. If a non-empty override exists, expand it using the same path rules as the existing global setting (`~`, `~/`, `$HOME`, `$HOME/`, absolute paths, and current home-relative path behavior).
4. If no override exists, use `launcherWallpaperDirectory` exactly as today; an empty global value still resolves to `~/Pictures/Wallpapers`.
5. If the selected name is missing, empty, or ambiguous, do not guess an override. Browsing may use the global fallback, but applying remains subject to the existing `applyWallpaper()` targetability check and must fail safely.
6. If a configured override directory does not exist or cannot be read, surface the existing catalogue error/empty state for that directory. Do not silently fall back to the global folder: that would make a broken override appear to work while showing the wrong collection.

A connector rename is treated as a different key. The old entry remains stored and becomes a retained/disconnected entry; the newly named output uses the global fallback until the user assigns a new override. Do not infer physical monitor continuity from model, position, or enumeration order.

## 4. Settings UX contract

Extend the existing Launcher → Search → Wallpapers settings group; do not create a new top-level Settings page or a new settings tab.

The group must show:

- The current global “Папка с изображениями” field, unchanged and clearly identified as the fallback for outputs without an override.
- One compact override row for each currently connected, uniquely targetable connector. Each row displays the connector name and its configured path; an empty field means “Использовать общую папку”.
- A clear action for each override. Clearing removes only that connector key and immediately returns it to the global fallback.
- A retained section for saved connector keys that are currently disconnected. These values remain editable/removable and are not silently deleted.
- An explicit non-actionable warning for duplicate/ambiguous connector names. Such an output must not write or resolve an override.

Use the existing compact Settings row/text-field patterns, scale helpers, framed SettingsGroup, active-profile source of truth, Save/Reset behavior and dirty-scope mechanism. Do not introduce a custom folder-picker dependency or additional package solely for this feature; text path entry follows the existing global field unless a native folder picker already exists in the project and can be reused without dependencies.

Add `launcherWallpaperDirectoryOverrides` to all corresponding settings contracts when implementing: Config/defaults, snapshot persistence, apply, Launcher reset, legacy-default fallback, SettingsGroup `changeKeys`, and `SettingsSubTabScopes`. Keep the global field in the same Save/Reset scope. A Launcher page Reset restores the active profile's global path and override map; it must not clear unrelated Launcher settings.

## 5. Catalogue switching and race handling

When the wallpaper picker is active:

- Changing `wallpaperSelectedScreenName` recomputes the effective directory and requests the catalogue if it differs from the current request.
- Editing/clearing the selected connector override reloads the catalogue.
- Editing the global fallback reloads only when the selected connector has no valid override; otherwise the currently displayed catalogue is unaffected, though its fallback will be used if the override is later cleared.
- Each request captures the effective directory, selected connector name and a monotonically increasing generation.
- Only the latest generation for the current selected connector/directory may publish entries or errors. Cancellation is best-effort; generation validation is authoritative.
- Switching away from `>wallpaper` invalidates or safely abandons the outstanding response using the existing lifecycle conventions; returning to the picker resolves the current connector's directory again.

Do not add one process per monitor. Continue using the existing `wallpaperCatalogProcess` and `scripts/launcher_wallpapers` invocation.

## 6. Existing data and backend invariants

- `~/.cache/quickshell-launcher-wallpaper-data.json` remains version 1.
- Favourites remain global and keyed by the full image path. A favourite can appear in more than one monitor's catalogue if the same path is present in both.
- Usage and recent lists remain per connector, exactly as today.
- Last-applied wallpaper remains per connector, exactly as today.
- Random selection uses only the currently loaded effective catalogue and the selected connector's usage history.
- `scripts/set_wallpaper`, Plasma `screenForConnector()` targeting, KDE restore ownership and `swww --outputs` behavior are unchanged.
- No image copy/move, directory creation, auto-import, automatic rotation, Light/Dark folders, automatic theme switching, or per-monitor dynamic-scheme behavior is introduced.

## 7. Required tests before implementation is considered complete

### Data/profile

1. Missing `launcherWallpaperDirectoryOverrides` in an old profile resolves to `{}` and preserves the global directory behavior.
2. Full profiles, sparse profiles and `profileOverrides` round-trip multiple connector entries.
3. Adding, editing and deleting one connector entry does not modify other entries.
4. Resetting the Launcher wallpaper settings restores both global and override values from the active profile.
5. Disconnected keys survive save/reload and become effective again when the same connector returns.
6. A renamed connector does not inherit the old key automatically.

### Resolution and catalogue

7. A unique connector with an override uses that path; a unique connector without one uses global fallback.
8. Empty global path retains `~/Pictures/Wallpapers` behavior.
9. An invalid override directory reports its own error and does not show global-folder images.
10. Missing, unnamed or ambiguous connector identity never resolves a per-monitor override.
11. Switching output while a catalogue request is pending rejects the stale response.
12. Editing an override while a request is pending rejects the old response; only the latest directory publishes.
13. Switching to/from the global fallback reloads correctly.

### Preservation

14. Shared favourites still work across two catalogues when paths overlap.
15. Recent usage and applied state remain isolated by connector.
16. Random mode uses only the selected output's catalogue.
17. Existing connector reorder/hotplug, Plasma restore suppression and non-Plasma `swww` behavior remain unchanged.

## 8. Manual KDE Plasma acceptance

Use two uniquely named outputs with different image directories:

1. Set a distinct directory for each connector and confirm `>wallpaper` shows only that output's images after selecting its chip.
2. Confirm an output without an override shows the global folder.
3. Clear one override and confirm it immediately uses the global folder.
4. Change the selected output while a large catalogue is loading; results from the previous output must never appear after the switch.
5. Disconnect one output and reopen Settings. Its saved override must remain in the disconnected section.
6. Reconnect the same connector; its override must become active again.
7. Rename/change the connector identity. The new connector must use global fallback, while the old override remains retained and editable/removable.
8. Reorder screens and verify directories stay attached to connector names, not screen positions.
9. Apply one image per monitor. Only the selected monitor changes; usage/recent lists remain per output.
10. Verify shared favourites across collections.
11. Confirm opening Launcher does not replay or rewrite Plasma-owned wallpapers.
12. In a non-Plasma `swww` session, confirm existing output-specific apply and restore behavior is unchanged.

## 9. Implementation sequencing after v2157

| Release | Scope |
|---|---|
| v2158 | Add the `launcherWallpaperDirectoryOverrides` setting to Config/defaults, profile snapshot/apply/reset and the existing Settings dirty/save scope. No catalogue behavior change yet. |
| v2159 | Add pure normalization, safe exact-connector lookup and effective-directory/path expansion helpers with tests. |
| v2160 | Switch Launcher catalogue resolution by selected connector; reload on connector/override changes and test generation-based stale-response rejection. |
| v2161 | Add the compact connected/disconnected connector override editor in the existing Wallpaper Settings group. |
| v2162 | Complete profile, catalogue, reset, favourites/history, random, invalid-directory and compatibility regression coverage. |
| v2163 | Cross-module audit; verify no duplicate processes or backend changes; prepare/run the two-monitor Plasma acceptance checklist. |
| v2164 | Stage closure, final report, known limitations and next roadmap. |

## 10. v2157 verification result

- Reviewed the v2156 source paths listed in Section 1.
- Confirmed a single global catalogue directory and an existing per-output selector/apply/history architecture.
- Confirmed the existing catalogue generation guard can be reused for stale-response rejection.
- Confirmed the additive override map can use the existing profile snapshot/apply/reset/dirty-scope lifecycle; implementation must test sparse profile replacement semantics before shipping.
- No production source or runtime settings changed in v2157.
