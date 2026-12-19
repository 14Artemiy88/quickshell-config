# Settings tooltip clean frame — v2181

## Change

The user accepted the shared Settings tooltip introduced in v2180 and requested one visual adjustment: remove the vertical stripe on the left edge.

`components/settings/primitives/SettingsToolTip.qml` no longer contains the decorative accent `Rectangle` or its unused `accentColor` property. The popup retains its Settings background, outline, rounded corners, 10px scaled left/right padding, 7px scaled vertical padding, Settings font, bounded width, word wrapping, 450ms delay, non-modal state, non-focusable state and `Popup.NoAutoClose` policy.

No caller, tooltip text, hover/focus condition, parent/anchor, search route, keyboard navigation, Settings preference, profile, persistence schema, dependency, or non-Settings tooltip was changed.

## Regression coverage

- Updated the existing five-case `tests/qml/settings/tooltip_primitive.qml` source inspection to explicitly reject `Config.accent`, `accentColor` and the decorative nested `Rectangle`.
- Updated `tests/infrastructure/test_settings_tooltip_primitive_qml_suite.sh` to require the normal Settings border and reject the removed accent decoration.
- Updated `tests/settings/SETTINGS_TOOLTIP_MANUAL_TESTS.md` and the corresponding `TEST_COVERAGE_MATRIX.md` description.

## Validation status

QML source/registration checks and targeted Settings regressions are run for this release. Actual QML runtime execution requires Quickshell/`qs`; if unavailable it is reported as SKIP. Live visual confirmation remains a KDE-side acceptance item.

## Scope assurance

This is a presentation-only correction. No Settings logic or persisted data changed.
