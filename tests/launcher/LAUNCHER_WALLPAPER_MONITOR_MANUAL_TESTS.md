# Launcher wallpaper multi-monitor checks

Run these checks in a KDE Plasma session with at least two enabled outputs whose wallpapers are different.

1. Record the current wallpaper on each monitor and note each output connector name (for example `HDMI-A-3` and `HDMI-A-4`).
2. Open and close Launcher repeatedly, including its first open after Quickshell starts. The wallpaper on every monitor must remain unchanged; Plasma-native wallpaper restoration must not be triggered by Launcher initialization.
3. Open `>wallpaper`, select the first connector, apply a clearly identifiable image, and verify that only that monitor changes.
4. Select the second connector, apply a different image, and verify that only the second monitor changes.
5. Repeat the manual selections after changing monitor positions or reconnecting outputs. The connector selected in the Launcher must receive the image, regardless of Qt/Plasma screen enumeration order.
6. Restart Quickshell and repeat steps 2–4. Opening Launcher must still not rewrite Plasma's saved wallpapers.
7. In a non-Plasma session using `swww`, confirm that output-specific application and persisted startup restoration still work.

Expected KDE behavior: `scheduleWallpaperRestore()` skips the replay queue when the session is identified as KDE/Plasma; `scripts/set_wallpaper` resolves the target through Plasma's `screenForConnector(outputName)` API and refuses the operation if that connector cannot be resolved. It must never fall back to a positional index that could select another monitor.

8. Verify every picker chip corresponds to a real output connector. If a screen exposes no connector name, it may show a descriptive disabled label but must not become selectable by its model name or screen position.
9. Confirm the same selected connector remains the target after changing `Quickshell.screens` enumeration order (for example, by reconnecting outputs); ambiguous duplicate connector identities must be visibly non-actionable and fail safely rather than choosing the first match.
