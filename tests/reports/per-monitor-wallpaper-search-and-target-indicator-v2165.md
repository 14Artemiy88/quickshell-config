# Settings search routing and physical wallpaper target indicator — v2165

## Scope

Address two Launcher wallpaper UX issues:

1. Searching Settings for `Обои` must reveal that the control belongs to Launcher → Search → Wallpapers, and the corresponding subtab must receive the same search outline/count as its controls.
2. While `>wallpaper` is active, visually identify the physical output selected for wallpaper browsing/application without relying on vague connector labels such as `HDMI-A-3` and `HDMI-4`.

## Root cause and Settings search correction

Several Settings sections use a `SettingsGroup` as both the searchable page root (`objectName: settings-search-page:<id>`) and the owner of `settingsSearchSubTabIndex` / `heading`. The search walker correctly discovered the page ID from that root but the route helpers stopped traversal before reading properties on the root itself. As a result, child controls lost the subtab index and group heading. Search results could therefore omit the subtab from breadcrumbs and the visible subtab had no matching count/highlight, even when descendant controls matched.

`SettingsSearchRouting.subTabIndex()` now uses the page-root index as a fallback after checking closer descendants. New `groupHeading()` follows the same nearest-ancestor-first rule and reads the page-root heading as a fallback. `SettingsSearchController` delegates to this shared helper. A regression test models the Launcher wallpaper SettingsGroup, resolves index 3 / label `Обои`, confirms the `Обои` query matches the child control and verifies the complete route:

`Лаунчер → Поиск → Обои → Обои рабочего стола → Папка с изображениями`

The existing SettingsSubTab match-count and border bindings are unchanged; they now receive correct matches for root-owned routes. The fix applies to other SettingsGroup-rooted subtabs as well.

## Physical monitor target indication

`LauncherWallpaperPicker.isWallpaperTargetScreen()` is a pure helper. It accepts a candidate only when its actual connector name exactly matches the selected connector and `screenIndex()` confirms that the name is unique among live outputs. Case-insensitive duplicates, missing names, model labels, and non-selected screens are rejected.

`shell.qml` now creates transparent full-screen `PanelWindow` surfaces at the ShellRoot level, one per live Quickshell screen through `Variants`. The surfaces exist only while the wallpaper picker is active; each one resolves its own screen through the exact connector helper, and only the unique selected connector receives a non-transparent frame while all of these hold:

- the Launcher is open;
- the active Launcher mode is Apps;
- `>wallpaper` is active;
- the candidate screen uniquely matches the exact selected connector.

The frame is 4px wide, inset 8px from the edges and uses `Config.accent`. It cross-fades between outputs over 140ms. The surfaces are non-focusable, run on the Overlay layer, use an empty `Region` input mask, and therefore do not claim pointer or keyboard input. It follows selection changes directly and disappears when the wallpaper picker or Launcher closes. It does not create processes or touch catalogue/backend/persistence state.

## Regression coverage

- `tests/qml/settings/search_integration.qml` adds coverage for a SettingsGroup acting as the page root, root-owned subtab index, root heading, `Обои` query matching and full search route. `test_settings_search_qml_suites.sh` validates the new case registration.
- `tests/settings/test_settings_search_ui.sh` guards the shared root-aware route helper and the Launcher Wallpapers metadata.
- `tests/qml/launcher/wallpaper_preferences.qml` adds pure helper checks for selected output, other output, wrong-case selection, duplicate identities, model-only and unnamed outputs, plus static checks for the overlay visibility, Overlay layer, empty input mask, accent border and no-focus contract. The wallpaper QML suite registration guard expects seven cases.
- `tests/launcher/test_launcher_wallpaper_screen_identity.sh` guards the physical target helper and ambiguity rejection.
- The two-monitor KDE acceptance checklist now includes frame movement, pointer pass-through, close behavior, duplicate/missing output safety, and Settings search breadcrumb/subtab highlighting.

## Validation

- `tests/settings/test_settings_search_ui.sh`: PASS.
- `tests/settings/test_settings_search_controller_extraction.sh`: PASS.
- `tests/infrastructure/test_settings_search_qml_suites.sh`: PASS (suite registration/source checks); QML execution SKIP because neither `quickshell` nor `qs` is available.
- `tests/launcher/test_launcher_wallpaper_screen_identity.sh`: PASS.
- `tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh`: PASS (source/registration checks); QML execution SKIP because neither `quickshell` nor `qs` is available.
- `tests/launcher/test_launcher_wallpaper_directory_overrides_settings.sh`: PASS.
- No live KDE session was available. The overlay's compositor layer, physical-screen mapping, visual appearance and mouse pass-through remain target-machine acceptance items, not verified runtime facts.

## Compatibility and non-goals

No new settings, schema changes, dependencies, wallpaper backend arguments, catalogue workers, or per-monitor processes. Settings stays schema v7; wallpaper preference data stays schema v1. The shared global wallpaper directory remains the fallback. No automatic display renaming or model/index fallback was added.

## Result

The source-level regression that hid Launcher subtab context and prevented subtab search outlines is fixed. The physical target frame is implemented with guarded connector identity and click-through input semantics. Actual QML execution and live Plasma verification remain pending and are listed explicitly in the acceptance checklist.
