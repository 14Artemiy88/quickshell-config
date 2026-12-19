# Weather attribution presentation refinement — v2176

## Scope

Reduce the visual prominence of source attribution in Weather blocks without removing credit required by the selected provider's data licence.

## Why the link remains

Open-Meteo provides API data under CC BY 4.0 and its own licence instructions explicitly ask for an attribution link next to any location where Open-Meteo data are displayed. The UI therefore must retain a link on every active Open-Meteo weather surface. This does not apply to Gismeteo-only data. The link points to the official Open-Meteo licence page:

- https://open-meteo.com/en/license
- https://creativecommons.org/licenses/by/4.0/

The provider's attribution instructions are also published in its official repository README: https://github.com/open-meteo/open-meteo#data-license.

## Implementation

- Keep the shared `WeatherAttributionLink` on Weather Now, the hourly/daily forecast panels and Dashboard weather cards. It is available only when the data actually displayed came from Open-Meteo.
- Reduce the visible info glyph from 10px to 8px and render it in a 9x9 visual area. Keep the existing 12x12 clickable/focusable target so the control is not made harder to use.
- Resting opacity is 0.38. Pointer hover or keyboard focus raises it to full opacity with a short 120ms easing transition.
- Delay the tooltip by 450ms. The tooltip names Open-Meteo, indicates that the data were adapted for quickshell-widgets, identifies CC BY 4.0 and tells the user that clicking opens the licence.
- Expose an accessibility description; the existing accessible link name remains the full source/credit string.
- No provider selection, data transformation/cache, Weather settings, profiles, backend scripts, persistence schema, dependencies or README files changed.

## Validation

- All 47 Weather shell tests: PASS.
- `test_weather_placeholder_navigation_icon_color_attribution.sh`: PASS.
- `test_weather_fallback_settings_contract.sh`: PASS.
- `test_weather_openmeteo_fallback.sh`: PASS.
- Weather provider-selection QML source/registration guard: PASS; seven QML scenarios guarded. Actual QML runtime: SKIP because Quickshell/`qs` is not installed in the build environment.
- QML delimiter checks for `WeatherAttributionLink.qml` and `tests/qml/weather/now_metadata.qml`: PASS.
- Test inventory: 739/739; CI coverage: 739/739; test audit inventory: PASS; `bash -n CHECK.sh`: PASS.
- No live API response, QML runtime rendering or KDE visual acceptance is claimed.

## Manual acceptance

Run `tests/weather/WEATHER_OPEN_METEO_DISPLAY_MANUAL_TESTS.md` on KDE Plasma. Verify the small marker on Open-Meteo data, its hover tooltip, click-through to the licence and keyboard focus. Verify that Gismeteo-only weather shows no Open-Meteo marker.
