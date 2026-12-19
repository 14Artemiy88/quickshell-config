# Hourly and daily weather icon checks

Run these checks with both Gismeteo and Open-Meteo selected.

1. Confirm the current, hourly and daily weather icons are all monochrome and use the active Settings accent color.
2. Check clear daytime/nighttime, partly cloudy, overcast, fog, drizzle, rain, freezing rain, snow, snow showers and thunderstorm conditions when available.
3. Compare Gismeteo identifiers (for example `d_2`, `n_0`) and Open-Meteo WMO tokens that represent the same condition. They must resolve to the same SVG artwork.
4. Change the theme accent color and confirm all weather SVGs update without restarting Quickshell.
5. Check regular, compact and wide forecast layouts. The SVG must preserve aspect ratio and fill the same square bounds for hourly and daily items.
6. Confirm Gismeteo no longer loads colored `assets/gismeteo/new_png/*.png` for weather surfaces and no WMO code is requested as a PNG.
7. Check unknown Gismeteo codes with a description: map the description to the closest shared weather SVG, falling back to cloud when no semantic match exists.

Expected behavior: `WeatherNow.qml`, `WeatherForecastItem.qml` and Dashboard use `WeatherIcon.qml`; its white SVG mask is tinted through `QtQuick.Effects.MultiEffect` using `Config.accent`. Both provider adapters share the same 13 local SVG assets under `assets/weather/monochrome/`.
