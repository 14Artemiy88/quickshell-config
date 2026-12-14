# OSD presentation handoff — KDE manual checks

Run these checks on a live KDE Plasma session with the Quickshell OSD enabled.

1. **DND then Volume:** show the DND OSD, then change the system volume before DND hides. DND must finish its exit animation; the Volume OSD must then appear with the latest level.
2. **Volume then DND:** change volume, then toggle DND while the Volume OSD is visible. Both presentations must appear in arrival order.
3. **Same-mode burst:** change volume several times while another mode is pending. The queued Volume presentation should appear once with the newest level, not replay every intermediate level.
4. **Three-mode burst:** trigger DND, Volume and a media-track change in quick succession. Each distinct mode should receive one presentation slot and appear in FIFO order.
5. **During exit:** trigger another mode while the current card is fading out. The next card must not overlap or reverse the exit animation; it should start immediately after the old transition settles.
6. **Disabled queued mode:** queue a mode, disable that mode before its turn, and confirm it is skipped while other queued modes still appear.
7. **Animation disabled:** set the relevant OSD animation profile to `none` or duration to zero. Queued events must still advance through the fallback path.

The KDE Discover / Plasma “Updates available” banner is not one of this project's built-in OSD modes. On systems where `plasmashell` owns `org.freedesktop.Notifications`, it is rendered by Plasma and is not routed through `SystemOsd`; these controls therefore do not style that external banner.
