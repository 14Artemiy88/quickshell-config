# Launcher live-screen migration checks

Run in a KDE Plasma Wayland session with at least two enabled outputs. Use different desktop resolutions when possible.

1. Open Launcher in the Apps tab, type a distinctive query, and keep keyboard focus in the search field.
2. Disconnect the output currently hosting Launcher, or change the configured Launcher monitor through a test setup that does not first take keyboard focus away from Launcher. The Launcher must remain open on the selected fallback/target output.
3. Confirm that the query text and active tab are preserved, keyboard focus returns to the search field, and typing immediately continues the same search.
4. Repeat from the Power tab. After migration, Up/Down and Enter must operate the Power selection without clicking the Launcher first.
5. During migration, verify that the Launcher does not disappear, fade out and back in, or replay its configured slide/fade entrance animation. It should settle directly at its final position on the new output.
6. Trigger two output changes in quick succession. A deferred completion from the first output must not steal focus or restore geometry after the second change.
7. Start a normal focus-loss event by switching to another application before changing an output. The existing focus-loss policy must still close Launcher; monitor handling must not reclaim focus from that application.
8. Enter Launcher layout editing and begin dragging the preview, then change or disconnect the selected output. The drag must be cancelled and no geometry from the stale output may be saved.
9. Close Launcher while a screen migration is still settling, then reopen it. The old deferred callback must not affect the new Launcher session or suppress its normal entrance animation.

Expected behavior: a live output migration invalidates cached panel geometry, cancels an in-flight layout drag, suppresses only the migration-time visibility transition, and restores keyboard focus after geometry readiness when a previously focused session was displaced by the handoff.
