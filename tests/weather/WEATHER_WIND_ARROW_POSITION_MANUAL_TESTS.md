# Weather wind-direction arrow position checks

Run in KDE with Weather Now populated and a non-calm wind direction.

1. Open Settings → Weather → Сейчас → Стрелка ветра. Confirm the X field is initialized to `2` after upgrading from a profile that used the old `weatherWindArrowGap` key.
2. Confirm the arrow is immediately to the left of the rendered speed digits, not aligned to the left edge of the wider speed text column.
3. Change X from `2` to `-10`: the arrow must move left by 12 px. Restore X to `2`: the arrow must return to its baseline position.
4. Set X below `-40` or above `2` in an imported profile: profile loading must clamp it to the supported range.
5. Test right-, center-, and left-aligned wind-speed text; the arrow must remain adjacent to the visible digits for each alignment.
6. Save, restart Quickshell, and confirm the position persists. Reset the Weather page and confirm the active profile's offset is restored.
7. Confirm the arrow retains at least a two-pixel gap before the first speed digit and never merges with the numeric value.
