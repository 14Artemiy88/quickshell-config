# Open-Meteo display readability checks

Run in KDE Plasma with the Weather provider set to Open-Meteo or Auto while Open-Meteo is the active source.

1. Inspect current wind. The direction arrow must be visibly separated from the number; a wind speed of 8.56 m/s must display as `8.6 м/с`, not as a joined token such as `085`.
2. Inspect pressure. A current response containing `pressure_msl: 1039.48` hPa must display as `779.7 мм рт. ст.`. No long floating-point tail may be visible.
3. Confirm `м/с` and `мм рт. ст.` remain readable Cyrillic even when the configurable weather-value font is a seven-segment/LED font. Explicit unit-font overrides must still work.
4. Compare the current-weather glyph and hourly/daily forecast glyphs with the same shared monochrome SVG icons used for Gismeteo at the same configured icon dimensions. WMO glyphs must occupy approximately the same visual area rather than appearing as tiny inline symbols.
5. Enable Weather Now, Hourly and Daily together. No provider/license caption should appear over values. Each Open-Meteo surface retains only a tiny muted information marker (8px glyph in a 12px hit target); it becomes fully visible on hover or keyboard focus.
6. Hover the marker for at least 450ms. Its tooltip must identify Open-Meteo, state that the data were adapted for quickshell-widgets, identify CC BY 4.0, and explain that activation opens the license. Click it and confirm the official provider license opens.
7. Tab to the marker and confirm it receives keyboard focus, becomes fully visible, and exposes its attribution description to accessibility tools.
8. Disable Weather Now while keeping Hourly and Daily enabled. The compact marker must remain on the enabled hourly and daily panels that display Open-Meteo data.
9. Repeat with Gismeteo as the active source. Values retain one-decimal readability, the legacy PNG icon path and all existing manual layout settings remain unchanged; no Open-Meteo credit marker is shown.
