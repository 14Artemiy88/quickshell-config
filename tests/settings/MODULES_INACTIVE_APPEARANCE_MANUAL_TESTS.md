# Disabled-module appearance — KDE manual tests

Run in a live KDE Plasma session with the Settings window open.

1. Open Settings → Modules → Основные. Turn off a visible module such as Time. Its geometry and frame/background/blur controls, plus row Save/Reset controls when present, should become visibly muted. The enable checkbox should remain legible and clickable.
2. Re-enable the module from the same checkbox. All related controls should immediately return to their normal appearance without reopening Settings.
3. Repeat with a module that has independent appearance toggles, such as Player or CAVA. Confirm the row reflects the exact module's enabled state and does not mute neighboring rows.
4. Turn off Launcher. Its dedicated geometry, frame/background/blur and profile controls should be muted while the Launcher checkbox remains usable. Re-enable it and verify normal appearance returns.
5. Open Settings → Modules → Порядок. Every disabled Bottom module should be visibly muted while enabled modules retain normal emphasis.
6. Drag a disabled module to a different position. The reorder must still work and persist. Switch back to Основные and enable it; it should return to normal emphasis while retaining its new stacking-order position.
7. Switch profiles or reset Modules. The muted appearance must follow the active module-enabled values and must not create additional profile overrides.

Expected behavior: inactive styling is derived from the existing module-enable flags only. It does not disable the settings controls, remove modules from the order list, or change profile/storage schemas.
