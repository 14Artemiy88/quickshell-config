# Shared Settings tooltip primitive — v2180

## Scope

Extract the repeated Settings tooltip presentation into one reusable QML primitive and migrate existing Settings tooltip call sites without changing their text or trigger conditions.

## Implementation

- Added `components/settings/primitives/SettingsToolTip.qml`, based on Qt Quick Controls `ToolTip`.
- The shared popup uses `Config.settingsBackground`, `Config.settingsBorder`, `Config.accent`, `Config.text`, `Config.settingsFontFamily` and scaled Settings spacing. A narrow accent marker distinguishes the popup without introducing a heavy filled card.
- Text is plain, word-wrapped and capped at a scaled 320px width; padding and corner radius follow the Settings visual system.
- Tooltip popups are non-modal, never take keyboard focus and use `Popup.NoAutoClose`; the owner controls visibility, so Escape, keyboard navigation and pointer actions remain with Settings.
- Migrated search highlight overlays, text/combo input fields, tabs, SettingsGroup headings, navigation folders, SettingsButton, the Settings search status, and the Window/Launcher/Notifications DND/Player/Modules section tooltips.
- Callers still own the text, hover state, delay and anchor parent. Existing 350ms/450ms/500ms timing overrides are preserved.
- Removed native attached `ToolTip.visible/text/delay` declarations from `components/settings`; other non-Settings application tooltips are untouched.
- Added a five-case QML suite and a source/registration guard. Updated the redundant-field-tooltip assertion to expect the shared primitive.
- No persisted setting, Config key, profile field, schema bump, runtime dependency, backend or README change.

## Validation

- Settings tooltip primitive source/registration guard: PASS; five QML cases are registered. Actual QML runtime: SKIP because `quickshell`/`qs` is unavailable.
- Settings search highlight/UI/controller, redundant field-tooltip, options-group animation, accessibility, navigation order, description markers, profile dirty and Save/Reset scope guards: PASS, except the pre-existing `settings/test_settings_search_shortcut_lifecycle.sh` source expectation (see below).
- The `test_settings_search_shortcut_lifecycle.sh` failure is reproduced unchanged on the original v2179 archive: its expectation for a lifecycle case is already absent from `qml/settings/search_integration.qml`; this is not introduced by v2180.
- All modified QML files and the new QML suite pass delimiter-balance checks. `bash -n CHECK.sh` and the new test script: PASS.
- Test inventory: 741/741; CI coverage: 741/741; test audit inventory: PASS.
- Actual KDE rendering, tooltip placement and keyboard focus behavior remain subject to the manual checklist `tests/settings/SETTINGS_TOOLTIP_MANUAL_TESTS.md`.
- Full CHECK remains deferred to v2200.

## Files

- Shared component: `components/settings/primitives/SettingsToolTip.qml`
- QML suite: `tests/qml/settings/tooltip_primitive.qml`
- Suite guard: `tests/infrastructure/test_settings_tooltip_primitive_qml_suite.sh`
- Coverage: `tests/TEST_COVERAGE_MATRIX.md`
- Manual acceptance: `tests/settings/SETTINGS_TOOLTIP_MANUAL_TESTS.md`
