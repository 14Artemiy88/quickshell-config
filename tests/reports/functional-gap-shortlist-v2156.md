# Functional gap shortlist — v2156

Review base: quickshell-widgets v2155 (working candidate after the QML duplicate-member guard closure).
Review date: 2026-12-15.
Scope: compare the previously recorded deferred candidates with the actual v2155 source tree and avoid repeating completed work.

## Executive result

The next best-contained functional candidate is **per-monitor wallpaper directory overrides in Launcher**. The project already applies wallpapers to a selected output and stores applied/usage information per output, but the wallpaper image catalog still comes from one global directory. This is a source-confirmed gap and a natural extension of the existing connector-safe multi-monitor workflow.

This is a recommendation for v2157 scope design, not an assertion that the user has explicitly requested the feature. No runtime code or preferences are changed in v2156.

## Existing work verified in v2155

- Output selection in `components/launcher/Launcher.qml` uses `wallpaperSelectedScreenName`, `LauncherWallpaperPicker.screenName()` and connector-safe `screenIndex()` resolution.
- `applyWallpaper()` records the selected output name and index; the existing `scripts/set_wallpaper` path applies to the selected output using the session-specific backend.
- `LauncherWallpaperPicker.normalizeData()` keeps usage keyed by image path plus screen name, and keeps the last applied wallpaper per screen (`applied`).
- Startup restore is already output-aware and Plasma intentionally skips replaying Plasma-owned wallpaper state.
- Wallpaper picker controls expose the output selector and reject unavailable or ambiguous connector identities.
- Existing manual coverage includes output isolation, connector reorder/hotplug, restore, ambiguous IDs and non-Plasma `swww` behavior.

These existing mechanisms must be reused; do not reimplement per-monitor apply, history, restore, connector identity or backend selection.

## Confirmed gap

The catalogue source remains global:

- `Config.qml`: one `property string launcherWallpaperDirectory`.
- `SettingsDefaults.js`: one global default (`""`, resolved to `~/Pictures/Wallpapers`).
- `SettingsPersistence.js`, `SettingsApplySystemVisual.js`, `SettingsResets.js`, and `SettingsSubTabScopes.js`: persist/apply/reset one global directory key.
- `SettingsLauncherSection.qml`: one “Папка с изображениями” field.
- `Launcher.qml`: `expandedWallpaperDirectory()` resolves only `Config.launcherWallpaperDirectory`; `loadWallpaperCatalog()` does not select a directory by connector.
- `scripts/launcher_wallpapers` accepts one directory per invocation. The catalog therefore does not change when the selected output changes.

There is no `launcherWallpaperDirectories` connector-to-path map or equivalent per-output catalogue setting in v2155.

## Shortlist

| Candidate | Evidence in v2155 | Benefit / KDE fit | Scope and risk | Decision |
|---|---|---|---|---|
| Per-monitor wallpaper directories | Confirmed single global catalogue directory; output selection, per-output apply and history already exist | Useful extension for multi-monitor setups with different wallpaper collections; fits Launcher and KDE output identity | Medium scope: additive profile setting, Settings editor, selected-output catalogue resolution and stale-request invalidation. Risk manageable if connector names remain the only keys and global fallback is preserved | **Recommended next** |
| Richer QML duplicate analysis (inheritance, `id`, imported type resolution) | Explicit parser limits recorded in v2154; no concrete production false positive/negative remains open | Improves static diagnostics, not a direct user-facing function | High semantic complexity; would need compiler/type metadata and a new accuracy review | Defer unless a real defect demonstrates need |
| Notification sender activation | Implemented and unit/source tested in v2155; live KDE manual acceptance remains pending | Valuable, but the next action is user-session validation, not another implementation | No code change justified until manual cases report a failure | Keep pending manual acceptance; do not reimplement |
| Additional OSD types | Existing decision requires reliable backend signals and state ownership | No new backend signal confirmed in this audit | Risk of synthetic/duplicate state | Do not start |
| Plugin runtime | Previously deferred pending trust boundary, manifest, lifecycle and permissions design | Could broaden extensibility | High security and lifecycle burden without a concrete plugin use-case | Do not start |
| NetworkManager connection editor | KDE already provides system connection settings; project currently lists and controls connection state | Duplicates native KDE control plane | High scope around credentials, VPN and backend compatibility | Rejected for current scope |
| Screenshot-specific notification actions | No project-owned screenshot capture workflow exists | Depends on a missing upstream workflow | Not a gap in the current product surface | Do not start |

## Recommended v2157 scope contract

1. Keep `launcherWallpaperDirectory` as the global fallback and preserve its current meaning for existing profiles.
2. Add optional per-output overrides keyed **only** by unambiguous connector name (for example `HDMI-A-3`), never by monitor model, enumeration index or synthetic `Screen N` label.
3. If an output has no override, use the global directory; if the connector is missing or ambiguous, do not guess an override and use the safe global fallback only for browsing. Applying still follows existing output-targetability rules.
4. When the selected output changes, resolve its effective directory and reload the catalogue through the existing generation/cancellation mechanism. A stale response from the previously selected output must never replace the new catalogue.
5. Preserve existing favourites, usage history and applied-wallpaper schema. Favourites remain shared by path; usage and applied state remain per output as they are today.
6. Add a compact Settings editor for connector overrides, with per-output add/edit/clear actions and the global fallback visible. Follow existing adaptive settings layout and Save/Reset/profile scope conventions.
7. Do not include light/dark subfolders, automatic wallpaper rotation, automatic theme switching or per-monitor dynamic-scheme variants in this scope.
8. Do not change `scripts/set_wallpaper` backend behavior, KDE restore ownership, `swww` output targeting or connector resolution.
9. Before implementation, confirm the exact persistent representation and how disconnected/renamed connector entries are retained; do not silently discard saved overrides.

## Manual acceptance criteria for the future implementation

- Two connectors can browse different image collections at the same time by switching the Launcher output selector.
- An output without an override uses the existing global directory.
- Clearing an override returns that output to the global directory.
- Changing the selected output during catalog loading cannot display results from the previous output.
- Applying an image changes only the selected output and usage/applied history remains attributed to that connector.
- Reordering screens or reconnecting outputs does not move a directory override to another monitor.
- Unavailable/ambiguous connector identities never become override keys and never trigger guessed output targeting.
- Existing profiles containing only `launcherWallpaperDirectory` behave exactly as before.
- `swww` and non-Plasma restore behavior remain unchanged; Plasma wallpaper restore remains owned by Plasma.

## v2156 disposition

- Shortlist reviewed against actual source and existing tests.
- One recommended next candidate recorded: per-monitor wallpaper directory overrides.
- No production QML/JS, scripts, settings schema, preferences or runtime processes changed.
- Notification sender activation remains implemented but awaits live KDE acceptance; it is not an unfinished implementation task.
- No new dependencies introduced.
