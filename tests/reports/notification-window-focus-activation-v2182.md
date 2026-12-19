# KDE notification window focus activation — v2182

## User-visible issue

A Telegram/other messenger notification's avatar/body click already invoked the
protocol `default` action and opened the correct chat, but the application
window could remain behind another window or minimized. Re-running the desktop
entry was not acceptable because it could start a duplicate process or disrupt
the conversation deep link.

## Implementation

- Preserve the existing default-action-first flow in
  `NotificationActivation.activate()`. The successful protocol action still
  performs the exact chat/room navigation and remains the sole app activation
  call.
- After a successful activation, `Notifications.qml` requests a separate,
  best-effort window raise. It does not call `DesktopEntry.execute()` again.
- `NotificationActivation.windowActivationIdentifiers()` returns only
  conservative identifiers from the notification's `desktopEntry` and the
  resolved Quickshell `DesktopEntry.id` / `startupClass`. Display `appName`,
  paths, whitespace and unsafe punctuation are not used as window identities.
- A single QML `Process` serializes requests and holds a bounded queue (maximum
  four pending requests), avoiding concurrent KWin script load/run/unload
  sequences.
- On KDE sessions only, `scripts/activate-notification-window` uses the
  existing `qdbus6` or `qdbus` command to load a uniquely named, short-lived
  script into KWin's scripting service. The script enumerates
  `workspace.stackingOrder`, matches existing normal windows using exact, case-normalized
  `desktopFileName`, `resourceClass`, or `resourceName`, prefers an already
  active / attention-demanding match, otherwise selects the uppermost
  non-minimized matching window, unminimizes it if required, and sets
  `workspace.activeWindow = target`. It then unloads the temporary script.
- The temporary script is private under `$XDG_RUNTIME_DIR` where available and
  is removed on every exit path. Identifiers are restricted to a conservative
  character set before they are embedded in JavaScript.
- Non-KDE sessions, missing qdbus/KWin scripting, invalid identity, and no
  matching application window are no-ops. The bridge does not bypass KWin's
  focus-stealing policy; KWin may still decline foreground activation.

## API notes

- KWin 6 documents `workspace.stackingOrder`, read/write
  `workspace.activeWindow`, and window properties `desktopFileName`,
  `resourceClass`, `resourceName`, `normalWindow`, `minimized`, and
  `demandsAttention` in its scripting API:
  <https://develop.kde.org/docs/plasma/kwin/api/>
- Quickshell 0.3.1 `DesktopEntry` documents `id` and `startupClass`:
  <https://quickshell.org/docs/v0.3.1/types/Quickshell/DesktopEntry/>
- Quickshell's `ToplevelManager` exposes windows through
  `zwlr-foreign-toplevel-management-v1`, so it is not used as the Plasma
  window-control mechanism:
  <https://quickshell.org/docs/v0.2.0/types/Quickshell.Wayland/ToplevelManager/>
- KWin's `/Scripting` D-Bus load/run/unload interface is an internal interface,
  not a stable public D-Bus contract. It is used only as an opportunistic KDE
  bridge and requires live validation on the target Plasma version.

## Validation

- `test_notifications_default_action_click.sh`: PASS.
- `test_notifications_sender_activation.sh`: PASS.
- `test_notifications_kwin_window_activation.sh`: PASS. A mock qdbus verifies
  KDE-only gating, exact validated identifiers, case normalization on both
  identity sides, script load/run/unload, and rejection of path/injection-like
  identity strings.
- `test_notifications_sender_activation_qml_suite.sh`: source/registration
  PASS; 16 cases registered. Actual QML execution is SKIP because
  Quickshell/`qs` is unavailable in this environment.
- `test_check_test_inventory_consistency.sh`: PASS, 742/742.
- `test_ci_test_coverage.sh`: PASS, 742/742.
- `test_test_audit_inventory.sh`: PASS.
- `bash -n CHECK.sh` and `bash -n scripts/activate-notification-window`:
  PASS.
- Live Telegram/Element focus behavior was not run here. The updated target
  KDE procedure remains required, including hidden/covered, minimized,
  virtual-desktop and false-match cases.

## Scope boundaries

No settings/profile/schema changes, no new dependencies, no persistent KWin
script, no second desktop-entry launch, and no changes to non-KDE activation
behavior. Full CHECK remains reserved for v2200.
