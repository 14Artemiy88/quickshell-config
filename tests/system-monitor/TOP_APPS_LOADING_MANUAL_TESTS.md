# Top Apps loading-state manual checks

Run on a live KDE/Wayland session with the Top Apps CPU and RAM modules available.

1. Enable Top Apps CPU after it has been disabled while Top Apps RAM remains active. The CPU section should show `Сбор данных` until the first completed CPU counter interval; RAM should continue displaying its rows.
2. Disable and re-enable Top Apps RAM. Its section should show `Сбор данных` only until the next successful process snapshot, then show the RAM rows.
3. Toggle CPU and RAM rapidly while System Monitor is collecting. A result launched with the previous module flags must not replace the new state; the current enabled sections should populate without waiting for another regular polling interval.
4. Leave CPU enabled and idle the system. After a valid CPU interval the loading label should disappear even if the completed ranking happens to contain no positive-usage rows; an actually empty result must not be mistaken for a still-running collection.
5. Disable either Top Apps section while its loading state is active. `Сбор данных` must disappear with the module exit transition and must not remain visible while the module is disabled.
6. Disable both Top Apps sections while another System Monitor module remains enabled, then re-enable one section. Confirm that the section uses the current collector flags and that the other System Monitor modules continue updating.
7. While Top Apps RAM has populated rows, disable it while the System Monitor collector is still updating. The displayed rows must remain unchanged throughout the full module fade-out; they must not collapse, reorder, or flash before the module disappears.
8. Enable either CPU or RAM with no ready sample. `Сбор данных` must be centered horizontally and vertically in the complete module block, not inserted as a row under the optional heading. Check both module types with headers enabled and disabled, and with narrow/wide geometry.
9. Re-enable a section immediately while its previous exit animation is still running. The frozen exit snapshot must be released, loading must be shown only if the new section data is not ready, and the latest successful rows must appear without a stale exit snapshot overwriting them.
