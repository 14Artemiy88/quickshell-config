# Concurrent System OSD — KDE manual checks

Run these checks on a live KDE Plasma session with Quickshell OSD enabled.

1. **Volume + DND:** show DND, then change the system volume before DND expires. Both cards must remain visible at the same time; neither may replace or delay the other.
2. **DND + Volume in reverse order:** change volume, then toggle DND. Both cards must remain visible and independently count down.
3. **All three modes:** trigger a DND change, a Volume change and a Player track change in quick succession. All three cards must appear together in deterministic vertical slots, regardless of event order.
4. **Same-mode updates:** change volume repeatedly while its card is visible. Only the Volume card updates and restarts its own timeout; Player and DND keep their content and countdowns.
5. **Independent expiry:** trigger Volume and DND, then wait for the shorter timeout. That card must disappear while the other remains visible in its own slot.
6. **Independent disable:** show all modes, then disable only Player OSD. Player disappears; Volume and DND stay visible and do not move into one another's lifetime.
7. **Integrated mode:** enable notification-card integration for all three modes and trigger all three. Ordinary notification toasts and all OSD cards must coexist; OSD cards stack after the regular notification stack without covering it.
8. **Standalone mode:** disable integration for all three modes and trigger all three. They must stack near the normal standalone OSD position without overlapping.
9. **Mixed integration:** enable integration for Volume and DND only. The integrated pair and standalone Player card must occupy separate groups and must not overlap.
10. **Discover ordinary notification:** ensure Quickshell owns `org.freedesktop.Notifications`, trigger a Discover “Updates available” notification and a Volume/DND OSD. The Discover toast must remain an ordinary Notifications card while OSD is visible at the same time.
11. **Mode-specific timers and animation:** use different hide delays/animation styles for each OSD. Each mode must preserve its own timeout and transition when another mode appears or disappears.
12. **Settings and persistence:** change the three per-mode notification integrations, save/reload the profile, and confirm that layout stacking follows the restored settings without persisting runtime active/height fields.

The QML and shell suites cover independent state, deterministic grouping, geometry, mode ownership and runtime-only surface tracking. Real compositor overlap, animation and D-Bus delivery still require live KDE validation.
