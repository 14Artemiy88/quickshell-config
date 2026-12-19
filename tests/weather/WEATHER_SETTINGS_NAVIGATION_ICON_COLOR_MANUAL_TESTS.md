# Weather settings navigation and shared icon color checks

Run in KDE Plasma with both Gismeteo and Open-Meteo available.

1. From an unavailable-source placeholder in Weather Now, Hourly and Daily, activate the settings action. Each must open Settings → Погода → Общие at the top.
2. In Погода → Общие, verify the global "Цвет погодных иконок" group is visible.
3. Confirm "Следовать цвету темы" is enabled by default. Current, hourly, daily and Dashboard weather icons must follow the KDE accent color.
4. Disable theme-following, choose a custom RGB color and save. Every weather icon across Weather Now, hourly/daily lists and Dashboard must use that same color.
5. Switch weather sub-tabs and verify the color setting remains in Общие, while size and placement controls remain in Сейчас.
6. Save a profile, change the color, then Reset Общие. The color must return to the active profile value; Reset Сейчас must not modify it.
7. Select Open-Meteo. No visible provider/license caption should be drawn over weather values. A small information marker remains adjacent to each Open-Meteo weather surface; hover exposes credit and license details, and clicking it opens Open-Meteo license information.
8. Switch back to Gismeteo. The information marker disappears, and monochrome SVG icons retain the same global color setting.
