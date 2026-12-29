# Bar geometry manual tests

1. Open Modules → Bar geometry and set Height to `0`.
3. Confirm the horizontal Bar sizes itself to the tallest currently visible child plus its normal inset, rather than reverting to 34px or clipping the icons.
4. Show or hide an indicator and confirm automatic thickness grows/shrinks with the same visibility animation instead of jumping to its final size.
5. Hide all Bar widgets and confirm the content-driven thickness collapses; restore a widget and confirm the capsule grows again.
6. Set an explicit non-zero height and confirm the fixed thickness is restored.
7. Switch to vertical orientation and confirm Width/Thickness `0` continues to mean content-driven width.
8. Set an explicit vertical Width/Thickness such as `35` or `40`; confirm the capsule follows that exact width even when the natural content-plus-inset width is around 47px. Confirm the centered content remains visible at widths that can contain its widest item, then set `0` and confirm automatic content sizing returns.


## Application icon size

1. Open Settings → Bar → Applications and change “Размер иконок” across the 12–26 range.
3. Confirm both KDE TaskManager QIcons and the non-Plasma image fallback scale together without changing their icon aspect ratio.
4. Confirm the application tiles, badges, active underline, and capsule thickness leave enough room at 26px.
5. Verify the app overflow count adjusts to the larger tile stride and restores at 21px.
6. Repeat in vertical orientation and with Bar Height set to 0; the automatic cross-axis size must follow the larger icons without clipping.
7. Save, restart Quickshell, and confirm the selected size is restored from the active profile; then use Reset and confirm 21px returns.


## System Tray

1. Open Settings → Bar → Лоток and confirm registered StatusNotifierItem icons appear in the Bar; disable the checkbox and confirm the tray host stops being displayed.
3. Test left click on Steam and confirm its custom menu opens using the active quickshell-widgets theme; Steam's Linux tray item may expose a no-op primary Activate request while keeping its actions in the DBusMenu. Other items must retain their own primary action (for example, microphone mute); menu-only items still open their menu.
4. Test right click and confirm the custom themed menu opens anchored to that icon.
5. Test middle click and mouse-wheel scrolling on suitable items (for example, a volume indicator) and confirm the action is forwarded to the owning application.
6. Start and stop a tray application and confirm its icon appears/disappears without restarting Quickshell. Test both horizontal and vertical Bar orientation and change the widget order.
7. Confirm the tray remains clickable while the rest of the informational Bar stays click-through, and that app overflow capacity accounts for the space used by tray icons.
8. Save the Bar profile, restart Quickshell and confirm tray visibility and custom widget order are restored.

The first implementation uses the Quickshell StatusNotifierItem/AppIndicator host. Legacy XEmbed-only tray applications are not supported by the Quickshell 0.3.1 SystemTray API.


## System Tray presentation

1. Hover over tray icons for several seconds and confirm no tooltip/popup appears; icons remain fully clickable.
3. Right-click a tray item to open the custom themed application menu; verify it appears only after the explicit click and follows the active project theme colors.
4. Open Steam's menu and verify its top-level rows, nested submenus, icons and click actions work; test a menu with checkboxes/radio buttons and disabled items when available.
5. Switch between built-in, custom and wallpaper-generated active themes while opening menus. Confirm background, border, text, muted text, disabled text, hover and checked states all follow the currently active project palette without restarting Quickshell.
6. Confirm the same thin divider used beside Applications appears between the System Tray group and keyboard/update/Gmail indicators.
7. Repeat with vertical Bar orientation and with the Tray moved before/after other groups. The divider should follow the tray's nearest status-side boundary and should not duplicate the Applications divider when only those two groups are visible.
8. Hide the Tray and confirm its divider disappears.

### System Tray menu presentation

1. In Bar → System Tray settings, disable the tray: keep the visibility checkbox and protocol description visible while menu typography, item padding, and popup-position controls collapse. Re-enable it and confirm all values return unchanged.
2. Click a Steam tray icon once; the themed menu must open on the first click. Click the same icon again; the menu must close. Open it again and click a different menu-bearing tray icon; the new menu must replace it.
3. Change the active shell theme and reopen a menu; background, border, text and hover colors must follow the active theme.
4. Change the System Tray menu font family and text size; labels, checkbox marks and submenu arrows must all use the selected font and size.
5. Change horizontal padding from 0 to 24; label insets, divider insets and content-based menu width must change together.
6. Open a tray menu immediately after a fresh Quickshell start: all menu entries must be visible in the first frame, without changing settings. Repeat with nested menus. Change vertical padding from 0 to 20; label/icon content must move within each row, leaving equal top and bottom gaps. Verify first, middle, and last rows. Popup and scroll heights must track the DBusMenu model without a blank first-open window.
7. Confirm menu width follows its labels and only reserves leading icon/check and submenu-arrow columns when needed.
8. Use a tray application whose DBusMenu label contains markup-like characters (for example, `<b>Label</b>`); confirm the characters are displayed literally and do not alter font weight, layout, or menu structure.
9. Hover rows: text/submenu chevron should switch to the theme accent without a filled row background, matching the shell's text-only hover treatment.
10. Set a positive menu offset: horizontal Bar moves the popup on Y, vertical Bar on X, always away from the panel.
11. Check top, bottom, left and right panel edges so PopupAdjustment keeps the menu on-screen.
