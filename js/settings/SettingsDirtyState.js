.pragma library

// Sidebar dirty-state routing uses the same narrow selectors as page sections.
// Kept outside the QML controller so runtime parity tests exercise production logic.
function settingsTabHasChanges(root, settings, id) {
        if (!root.host || !root.host.profileController.hasActiveProfile)
            return false
        var pageId = String(id || "")
        if (["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"].indexOf(pageId) >= 0)
            return root.launcherPageHasChanges(pageId)
        if (pageId === "notifications" || pageId === "notificationsDnd") {
            var notificationSubTabCount = pageId === "notificationsDnd" ? 2 : 4
            for (var notificationSubTab = 0; notificationSubTab < notificationSubTabCount; ++notificationSubTab) {
                var notificationSpec = root.settingsSubTabChangeSpec(pageId, notificationSubTab)
                if (notificationSpec !== null && settings.hasResetChanges("keys", notificationSpec))
                    return true
            }
            return false
        }

        var barPageIds = ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"]
        if (barPageIds.indexOf(pageId) >= 0) {
            var barSpec = root.settingsSubTabChangeSpec(pageId, 0)
            return barSpec !== null && settings.hasResetChanges("keys", barSpec)
        }

        var scopes = {
            modules: "modules", dashboard: "dashboard", themes: "themes", interface: "general", hotkeys: "hotkeys", powerWindow: "powerWindow",
            timers: "timer", player: "player", mopidy: "mopidy",
            weather: "weather", cava: "cava", cpuRam: "cpu",
            network: "network", volume: "volume", osd: "osd", calendar: "calendar",
            time: "clock", notifications: "notifications", notificationsDnd: "notifications", settingsWindow: "settingsWindow"
        }
        var scope = scopes[pageId] || ""
        return scope !== "" && settings.hasResetChanges(scope)
    }

