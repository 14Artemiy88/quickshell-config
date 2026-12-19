# Per-monitor wallpaper directory acceptance (KDE Plasma)

Run this checklist in the user's actual KDE Plasma session with two enabled
monitors that expose different, unique connector names. Automated source and
shell tests cannot prove that Plasma's live ScreenPool maps those names to the
expected physical outputs.

## User-reported runtime feedback and v2166 retest

The user tested v2165 in the target KDE session and confirmed that Settings search highlighting works
and that the physical target frame appears and follows the selected monitor. Two refinements were
reported: the frame was inset farther from the screen edges than desired, and Launcher logged repeated
`Cannot read property 'running' of undefined` warnings from `Launcher.qml`'s catalogue `Process.onExited`
handler. v2166 reduces the frame inset from 8px to 4px and changes the handler to read the lexical
`wallpaperCatalogProcess` QML id rather than a nonexistent `root.wallpaperCatalogProcess` property.

After installing v2166, retest the frame inset and switch selected connectors repeatedly while watching
the Quickshell log. Confirm the frame remains on the intended physical output and that the `running`-
property warnings no longer occur. This user-provided v2165 feedback is partial runtime evidence; it
does not by itself complete all steps below (hotplug, click-through, apply isolation, persistence).

### Confirmed feedback received (2026-12-15)

- [x] The user confirmed that searching Settings for `Обои` now highlights the Launcher → Search → Wallpapers route and subtab.
- [x] The user confirmed that the accent frame appears and follows the selected monitor.
- [x] The user accepted v2166 as stable after the Process warning fix and 4px frame inset adjustment (`всё ок`). No separate captured log was supplied, so this is recorded as user acceptance rather than an independently inspected log trace.
- [ ] Physical apply isolation across both monitors, actual disconnect/reconnect, Plasma-native wallpaper persistence after restart, and click-through under the final v2166 build have not been individually reported yet.

## Setup

1. Note each monitor's exact connector name as shown in Launcher (for example,
   `DP-2` and `HDMI-A-1`). Do not use model names or positional labels.
2. Create two folders with visibly different images. Include at least one file
   with the same basename in both folders but different image content.
3. In Settings → Launcher → Search → Wallpapers, set a distinct directory for
   each connector and keep a separate global fallback folder configured.
4. Save the active profile. Reopen the page and confirm both connector paths
   remain unchanged.

## Catalogue selection and live edits

5. Open `>wallpaper`, select the first connector and confirm only its folder's
   files are listed. Confirm the repeated basename shows the image from that
   folder, not the other monitor's folder.
6. Select the second connector and confirm its catalogue changes to the second
   folder, including its different version of the repeated basename.
7. While `>wallpaper` remains open, edit the selected connector's path in
   Settings, return to Launcher and confirm the catalogue refreshes. Edit an
   unrelated connector's path and confirm it does not cause an unnecessary
   rescan when the selected output's effective path remains unchanged.
8. Clear the selected connector's field. Confirm the global folder becomes the
   catalogue. Clear both overrides and confirm the global fallback still works.
9. Temporarily set one override to a nonexistent directory. Confirm that
   connector displays a directory error and an empty catalogue; it must not
   silently show the global folder's images. Restore the valid path afterward.

## Physical target indication

10. Open `>wallpaper` while the Launcher is displayed on one monitor and choose
    the other monitor in the output selector. Confirm that a thin accent-color
    frame appears around the selected physical monitor, not around the Launcher
    window's monitor.
11. Switch the selected output several times. Confirm that the frame moves to
    the newly selected monitor and is never shown on both outputs at once.
12. Click and move the pointer near the frame, interact with the wallpaper
    tiles and output selector, and confirm the overlay does not intercept mouse
    input or keyboard focus. Close the wallpaper picker and confirm the frame
    disappears immediately. Duplicate, missing or ambiguous connector names
    must not produce a guessed frame.

## Output targeting, persistence and hotplug

13. Apply one unmistakable image to the first connector and a different image
    to the second. Verify physically that only the selected monitor changes.
14. Reorder displays in KDE settings or reconnect an output. Confirm the same
    connector name still selects the same physical output and that the catalogue
    follows its own override after `Quickshell.screens` changes.
15. Disconnect one monitor. Confirm its saved override remains in the
    disconnected section. Reconnect it and confirm the override becomes active
    again only for the matching exact connector name.
16. Change the active profile, save it, then use Launcher page Reset. Confirm
    the override map follows the active profile and that unrelated entries are
    not silently merged or deleted.
17. Restart Quickshell and verify that opening Launcher does not overwrite
    Plasma's native wallpapers. Reapply distinct images to both outputs.
18. Confirm the UI has one catalogue loading state and that changing outputs
    does not create additional per-monitor worker processes.

## Safe-identity cases

19. If possible, test a runtime that reports duplicate connector names. Those
    outputs must be non-actionable, the ambiguous override must remain visible,
    and neither the picker nor the accent frame may choose the first match.
20. If an output has no connector name, it may have a descriptive disabled
    label but must not use the model name or list position as a backend target.

## Settings search route and highlighting

21. In Settings, search for `Обои`. Confirm the breadcrumb identifies
    `Лаунчер → Поиск → Обои`, the Wallpapers subtab is outlined with the search
    highlight, and the matching wallpaper SettingsGroup/controls are highlighted.
22. Search for a different known setting on another page with subtabs. Confirm
    the matching subtab is highlighted there as well; the route fix applies to
    SettingsGroup page roots generally, not only the Launcher wallpaper page.

Record the Plasma version, connector names, pass/fail for each section, and any
Quickshell/Plasma logs for failures. Do not mark live acceptance complete from
static tests alone.
