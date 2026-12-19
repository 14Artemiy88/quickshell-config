# Project backlog audit — v2170

## Purpose

Review previously discussed but potentially unfinished quickshell-widgets items before selecting another implementation task. This is an audit-only release: no production QML, JavaScript, shell runtime, configuration, persistence schema, dependencies, or test inventory are changed.

## Findings

### Dashboard Escape close — already implemented

- `components/Dashboard.qml` owns the configured back/close sequence as a `Qt.WindowShortcut`, enabled only while the Dashboard is open and its context owns the surface.
- `shell.qml` connects the configured sequence and context to the Dashboard; the action is dispatched through `HotkeyManager`.
- `tests/dashboard/test_dashboard_escape_window_shortcut.sh` guards the ownership, context, and registration contract.
- Result: source and shell contract PASS. The nested QML runtime suite is registered but SKIP in this environment because `quickshell`/`qs` is unavailable. Do not implement a duplicate global Escape shortcut.

### Network traffic explanation — already implemented

- `components/settings/sections/SettingsNetworkSection.qml` explains the distinction between live rates and accumulated totals, session/boot persistence, optional persistence across PC reboots, first-run counter initialization, and why system interface totals may differ from an application's own session statistics (including Transmission).
- The text also explains decimal KB/MB/GB/TB units and points to `scripts/diagnostics/network-interface-accounting` for included/excluded interfaces and default-route diagnostics.
- `tests/settings/test_settings_description_toggle.sh` guards the explanation and expandable descriptions; `tests/settings/test_settings_network_persistent_totals_setting.sh` guards the persistent-total setting and collector wiring.
- Result: both tests PASS. Do not add another tooltip or duplicate explanation absent a concrete usability problem.

### Timer CLI — intentionally not an active task

- The previously discussed standalone CLI replacement for the old eww timer command was removed from the approved scope; timer scheduling and notifications remain implemented through the existing settings/daemon workflow.
- No CLI is reintroduced in this audit. Reconsider only after an explicit new request and a separate interface/scope decision.

### Notification sender activation — implementation complete, live acceptance pending

- v2155 implementation and v2169 source/automated audit remain valid. The default action is invoked first; conservative DesktopEntry fallback is used only when appropriate.
- The exact Telegram/Element chat-opening behavior still requires a real KDE notification bus and app session. This cannot be inferred from source checks or simulated QML cases.
- Keep the manual acceptance procedure in `tests/notifications/NOTIFICATION_SENDER_ACTIVATION_MANUAL_TESTS.md`; do not rewrite production code without a reproducible live failure.

## Focused validation

- `tests/notifications/test_notifications_sender_activation.sh`: PASS.
- `tests/infrastructure/test_notifications_sender_activation_qml_suite.sh`: source/registration PASS; runtime SKIP because Quickshell is unavailable (14 cases registered).
- `tests/dashboard/test_dashboard_escape_window_shortcut.sh`: source/registration PASS; runtime SKIP because Quickshell is unavailable.
- `tests/settings/test_settings_description_toggle.sh`: PASS.
- `tests/settings/test_settings_network_persistent_totals_setting.sh`: PASS.
- `tests/infrastructure/test_check_test_inventory_consistency.sh`: PASS, 739/739.
- `tests/infrastructure/test_ci_test_coverage.sh`: PASS, all 739 tests wired exactly once.
- `tests/infrastructure/test_test_audit_inventory.sh`: PASS.
- `bash -n CHECK.sh`: PASS.

## Disposition

No remaining, explicitly approved production-code task was identified among the previously discussed Dashboard Escape, network-total explanation, and timer CLI items. The notification sender-activation code is complete but still awaits target-machine acceptance. Deferred items remain deferred: plugin runtime, additional OSD types without reliable backend events/state ownership, NetworkManager editor, and richer QML inheritance/type analysis.

The next feature implementation must start only after the user explicitly approves a concrete scope. Until then, the actionable next step is the manual Telegram/Element KDE acceptance; no further implementation or version bump should be inferred from this audit.
