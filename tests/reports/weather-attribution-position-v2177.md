# Weather attribution position alignment — v2177

## Change

Weather Now previously placed its compact Open-Meteo attribution marker at the bottom-right corner, while Hourly and Daily forecast cards placed the same marker at the top-right. Weather Now now uses the same `y: 1` position and the same right inset of 2px as `WeatherList`.

The shared marker's 8px glyph, 12px pointer/focus target, 38% idle opacity, hover/focus emphasis, 450ms tooltip delay, accessibility description, attribution text and Open-Meteo license URL are unchanged.

## Scope boundaries

- No Weather provider selection, data normalization, forecast layout, cache, Settings, profile, script/backend, dependency or persistence behavior changed.
- Dashboard card attribution placement is unchanged; this request concerns the Weather Now, Hourly and Daily module blocks.
- No README or documentation directory changes.

## Validation

- `tests/weather/test_weather_placeholder_navigation_icon_color_attribution.sh`: PASS.
- `tests/weather/test_weather_openmeteo_fallback.sh`: PASS.
- All 47 `tests/weather/test_weather_*.sh` tests: PASS.
- Weather QML source/registration guard: PASS; actual QML runtime: SKIP if Quickshell/`qs` is unavailable.
- QML delimiter balance: PASS.
- Test inventory and CI coverage: PASS, 739/739; test audit inventory: PASS; `bash -n CHECK.sh`: PASS.
- No live KDE visual runtime result is claimed.

The manual display procedure remains `tests/weather/WEATHER_OPEN_METEO_DISPLAY_MANUAL_TESTS.md`.
