# KDE NotificationServer ownership — manual checks

1. In KDE System Tray Settings, set the built-in **Notifications** entry under **Entries → System Services** to **Disabled**.
2. Disable Dunst autostart if Dunst is installed. Do not kill `plasmashell` as a setup workaround.
3. Log out of Plasma and log back in, then start the Quickshell configuration.
4. Run `busctl --user status org.freedesktop.Notifications`; `Comm` must identify `quickshell`.
5. Send a test notification with `notify-send "Quickshell test" "NotificationServer ownership check"`; it should appear as a Quickshell notification card.
6. Trigger Discover's update notification when available. It should use the regular Notifications card layout, not a separate System OSD mode.
7. Disable and re-enable the Quickshell Notifications module. Confirm that the D-Bus owner does not change; the module toggle controls presentation, not service ownership.
8. Exit Quickshell and verify the D-Bus name becomes available. Do not expect another daemon to receive the name until it starts or is activated.

To restore Plasma notifications, re-enable the built-in System Tray Notifications entry and log out/in. Ensure Quickshell is not still running when Plasma starts its notification service.
