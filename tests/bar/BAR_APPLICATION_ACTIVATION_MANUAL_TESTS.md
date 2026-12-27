# Bar running-application activation — manual checks

Run these checks on a live desktop after installing the candidate archive.

## KDE Plasma

1. Open two different applications and confirm both icons appear in Bar. Click the inactive application's icon. Its existing window should become focused; a second instance must not launch.
2. Open two windows of the same application with application grouping enabled. Click its icon and confirm the TaskManager group activates the application window rather than launching another instance.
3. Disable application grouping in Bar settings. Confirm each window has its own icon and clicking each icon activates the corresponding window.
4. Minimize an application window, then click its icon. Confirm the existing window is restored and focused.
5. Click the icon of the already focused application. It should remain focused rather than being minimized or toggled away.
6. Reduce Bar capacity until the `+N` overflow slot appears. Confirm ordinary visible application icons remain clickable and the overflow marker itself does not activate an unrelated window.
7. Enter Smart Editing. Confirm application icons no longer capture clicks for activation while the Bar editing surface remains interactive.

On Plasma 6.6 the `org.kde.taskmanager` QML model may not expose `requestActivate()` even though the C++ TaskManager API has it. In that case Bar uses a short-lived KWin script over the existing session D-Bus connection. It first requires a matching application identity (`desktopFileName`, resource class, or resource name); the task title only disambiguates windows belonging to that app, never another app with a coincidentally identical title. It restores a minimized match, requests activation through `workspace.activeWindow`, then unloads the temporary script. The backend re-resolves the live TaskManager row at click time to avoid activating a stale index after model changes. It must not launch another application instance. If activation still fails, report the Plasma version and Quickshell/KWin log output.

## Other Wayland compositors

1. Confirm the compositor exposes Quickshell `ToplevelManager` entries for running windows.
2. Click an application's icon with one window open, then with multiple windows open. The active matching window should be preferred; if none is active, the first window associated with the Bar's monitor should be focused.
3. Minimize a window and click its icon. It should be restored before activation.
4. Confirm an active modal child/dialog is preferred over an inactive root window where the compositor reports the parent relationship.


## Running application icons

1. Open Tor Browser and GoLand and confirm their Bar icons are the same recognizable application icons shown by KDE Task Manager. Bar should use the native KDE TaskManager window icon (`DecorationRole`) when available, then fall back to desktop-entry icon paths or theme names. This must also work when a desktop entry uses an icon path KDE resolves internally.
2. Confirm applications that use ordinary theme icon names (for example Firefox or Dolphin) continue to display their icon as before.
3. If an application has a missing or invalid icon path, confirm the existing generic application fallback remains visible rather than leaving an empty slot.
