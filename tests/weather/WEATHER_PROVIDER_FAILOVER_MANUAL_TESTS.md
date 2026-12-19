# Weather provider selection and failover — KDE manual checks

Run these checks from a KDE session with the Weather module and/or Dashboard enabled.

1. Open Settings → Weather → Основные. Confirm the source selector offers Gismeteo, Open-Meteo and Автоматически.
2. Select Gismeteo. Confirm the Gismeteo token field is visible, Open-Meteo coordinates are hidden, and the existing weather feed continues using Gismeteo.
3. Select Open-Meteo. Confirm the token field is hidden and the explicit latitude/longitude rows appear. Enter valid coordinates for the desired location and save. Confirm current, hourly and daily weather load without a Gismeteo token; a compact linked information marker is available on each surface showing Open-Meteo data; no source caption overlays the weather values.
4. Keep Open-Meteo selected and temporarily make its network request fail. Confirm it does not silently switch to Gismeteo; the last valid Open-Meteo cache may remain visible as stale data.
5. Select Автоматически and ensure both coordinates and a valid Gismeteo token are configured. Confirm successful requests use Gismeteo; on a simulated/real primary failure, Open-Meteo is used and correctly attributed.
6. With Автоматически selected, remove the Gismeteo token. Confirm Open-Meteo continues working from the configured coordinates.
7. Restore Gismeteo connectivity/token while Auto remains selected. After the Gismeteo cache expires or a forced refresh, confirm the primary provider is retried and its data is preferred again.
8. Change the Open-Meteo coordinates and refresh. Confirm the previous coordinate-specific cache is not shown for the new location.
9. Switch providers while a request is in flight. Confirm the completed response from the old provider is discarded and the selected provider is queried; no old response overwrites the new source.
10. Save profiles with each provider selection, switch between profiles, and use page Reset. Confirm the provider and its coordinates follow the active profile.


11. Compare provider output in the same Weather Now and forecast widgets. Switch between Gismeteo and Open-Meteo without changing the UI: temperature, feels-like temperature, wind speed/direction, pressure, hourly temperatures and daily high/low values should populate the same positions with no `undefined`, blank units or provider-specific layout.
12. Confirm the current Open-Meteo WMO icon falls back to a shared accent-tinted monochrome SVG as Gismeteo. Check clear, cloudy, fog, rain, snow and thunder examples when available. Open-Meteo WMO tokens must not produce `QQuickImage Cannot open .../wmo-N.png` warnings; both provider tokens should resolve through `assets/weather/monochrome/`.
13. Check wind directions around N, NE, E, SE, S, SW, W and NW, plus calm wind. At 360° the direction should wrap to north; calm wind should display `Штиль` rather than an arbitrary direction.
14. Check that current pressure displays the same unit/format as Gismeteo. Open-Meteo's `pressure_msl` is returned in hPa and normalized into the existing hPa/mmHg/inHg fields.

Expected behavior: Gismeteo is the default for legacy profiles. Explicit Gismeteo and Open-Meteo modes are strict. Auto is Gismeteo-first with Open-Meteo as the configured fallback. `(0, 0)` is treated as an unconfigured coordinate pair and is rejected for Open-Meteo and Auto.
