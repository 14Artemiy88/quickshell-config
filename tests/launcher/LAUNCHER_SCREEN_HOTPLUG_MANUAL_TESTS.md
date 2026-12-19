# Launcher monitor hotplug and layout geometry checks

Run these checks in a KDE Plasma session with at least two enabled displays. Give the displays distinct wallpapers and note their connector names.

1. Configure Launcher to use the second output, open it, and confirm it appears on that output.
2. Reorder display positions in KDE System Settings and confirm Launcher remains on the same connector, not the same enumeration index or model name.
3. Temporarily disable or disconnect the selected output. Launcher must remain usable on the configured default output (or the available-output fallback when the default is also unavailable).
4. Reconnect the selected output. Confirm the saved connector preference is resolved again without requiring a Quickshell restart.
5. Use two displays of the same model where possible. Confirm a legacy model-only setting is not used to guess between them; an exact connector selection must still target the intended display.
6. Enter Launcher layout edit mode and drag its preview across displays, including a display positioned left of or above the primary display. Coordinates must be committed relative to the display containing the preview center.
7. Begin a layout drag and disconnect the Launcher source display before releasing the pointer. The drag must cancel; stale geometry must not be saved.
8. Reconnect the display, open layout edit mode again, and confirm a new drag works normally.
9. Repeat after changing display arrangement and after restarting Quickshell. Verify the selected monitor and placement remain consistent.

Expected behavior: connector names take precedence; legacy model names are accepted only when unique; disconnected or ambiguous targets do not resolve through screen-list order. A change to the Launcher window's selected screen cancels an active drag. The shell/QML test suites cover the resolver and geometry selection; this checklist validates live compositor behavior.
