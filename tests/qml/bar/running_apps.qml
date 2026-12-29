import Quickshell
import QtQml
import "../lib/TestAssertions.js" as Test
import "../../../js/bar/BarModel.js" as BarModel
import "../../../js/bar/BarSettings.js" as BarSettings
import "../../../js/bar/CustomBarOutput.js" as CustomBarOutput

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var firstScreen = ({ name: "DP-1" })
        var secondScreen = ({ name: "HDMI-A-1" })
        var first = { appId: "org.mozilla.firefox", screens: [firstScreen], activated: false }
        var second = { appId: "org.mozilla.firefox", screens: [firstScreen], activated: true }
        var terminal = { appId: "org.kde.konsole", screens: [secondScreen], activated: false }
        var unknown = { appId: "", screens: [firstScreen], activated: false }

        Test.runCase("windows are grouped by app id on their visible monitor", function() {
            var result = BarModel.runningApplications([first, second, terminal, unknown], firstScreen, firstScreen)
            Test.same(result.length, 1, "only the Firefox app group belongs to the primary screen")
            Test.same(result[0].appId, "org.mozilla.firefox", "the desktop app id is retained")
            Test.same(result[0].count, 2, "multiple windows are represented by one icon and a count")
            Test.same(result[0].active, true, "active state is retained if any grouped window is active")
        })

        Test.runCase("application activation prefers the active window on the Bar monitor", function() {
            var otherScreenWindow = { appId: "org.mozilla.firefox", screens: [secondScreen], activated: true }
            var preferredWindow = BarModel.toplevelForApplication(
                [first, second, otherScreenWindow], "org.mozilla.firefox", firstScreen, firstScreen)
            Test.same(preferredWindow, second, "the active Firefox window visible on this output is selected")
        })

        Test.runCase("application activation uses a visible fallback and accepts case-insensitive app IDs", function() {
            var fallbackWindow = { appId: "org.kde.konsole", screens: [secondScreen], activated: false }
            var selected = BarModel.toplevelForApplication(
                [terminal, fallbackWindow], "ORG.KDE.KONSOLE", secondScreen, firstScreen)
            Test.same(selected, terminal, "the first visible window is selected if none is active")
        })

        Test.runCase("application activation resolves modal children before inactive root windows", function() {
            var rootWindow = { appId: "org.mozilla.firefox", screens: [firstScreen], activated: false }
            var modalWindow = { appId: "org.mozilla.firefox", parent: rootWindow, screens: [firstScreen], activated: true }
            var selected = BarModel.toplevelForApplication(
                [rootWindow, modalWindow], "org.mozilla.firefox", firstScreen, firstScreen)
            Test.same(selected, modalWindow, "an active modal dialog receives the activation request")
        })

        Test.runCase("secondary monitor receives only windows visible there", function() {
            var result = BarModel.runningApplications([first, second, terminal], secondScreen, firstScreen)
            Test.deepSame(result, [{ appId: "org.kde.konsole", count: 1, active: false }],
                          "windows are not duplicated across monitor bars")
        })

        Test.runCase("windows without screen metadata are assigned only to primary output", function() {
            var noScreen = { appId: "org.example.app", screens: [], activated: false }
            var primaryResult = BarModel.runningApplications([noScreen], firstScreen, firstScreen)
            var secondaryResult = BarModel.runningApplications([noScreen], secondScreen, firstScreen)
            Test.same(primaryResult.length, 1, "unknown screen placement appears on the first configured output")
            Test.same(secondaryResult.length, 0, "unknown screen placement is not duplicated on another output")
        })

        Test.runCase("modal child windows are grouped under their root application", function() {
            var modal = { appId: "org.example.dialog", parent: first, screens: [], activated: true }
            var result = BarModel.runningApplications([first, modal], firstScreen, firstScreen)
            Test.same(result.length, 1, "a modal dialog does not create a second application entry")
            Test.same(result[0].appId, "org.mozilla.firefox", "the root application identity owns its dialog")
            Test.same(result[0].count, 1, "a modal dialog does not inflate the independent window count")
            Test.same(result[0].active, true, "an active dialog keeps its root application marked active")
        })

        Test.runCase("a child dialog can inherit application identity and screen from an unlisted parent", function() {
            var parent = { appId: "org.kde.dolphin", screens: [secondScreen], activated: false }
            var dialog = { appId: "", parent: parent, screens: [], activated: true }
            var secondDialog = { appId: "org.kde.dolphin", parent: parent, screens: [], activated: false }
            var result = BarModel.runningApplications([dialog, secondDialog], secondScreen, firstScreen)
            Test.same(result.length, 1, "a dialog remains visible when its parent is not in the current model snapshot")
            Test.same(result[0].appId, "org.kde.dolphin", "the dialog inherits the root application ID")
            Test.same(result[0].count, 1, "multiple dialogs do not count the same unlisted root window more than once")
            Test.same(result[0].active, true, "the dialog activation is retained")
        })

        Test.runCase("a modal dialog on another monitor keeps its root application visible there", function() {
            var parent = { appId: "org.mozilla.firefox", screens: [firstScreen], activated: false }
            var dialog = { appId: "org.example.dialog", parent: parent, screens: [secondScreen], activated: true }
            var result = BarModel.runningApplications([parent, dialog], secondScreen, firstScreen)
            Test.same(result.length, 1, "the dialog is shown on its own monitor even when the parent window is elsewhere")
            Test.same(result[0].appId, "org.mozilla.firefox", "the dialog remains grouped under its root application")
            Test.same(result[0].count, 1, "the dialog counts as one visible app presence on the second monitor")
            Test.same(result[0].active, true, "the active dialog marks the grouped application active")
        })

        Test.runCase("Plasma application groups map to one icon with aggregated window state", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.mozilla.firefox", isGroupParent: true, childCount: 2, active: true },
                { appId: "org.kde.konsole", isWindow: true, childCount: 1, active: false }
            ])
            Test.same(result.length, 2, "each TaskManager application group becomes one Bar entry")
            Test.same(result[0].appId, "org.mozilla.firefox", "group parent keeps the Firefox application identity")
            Test.same(result[0].appName, "", "group parent keeps an empty readable-name fallback")
            Test.same(result[0].count, 2, "group parent contributes its child-window count")
            Test.same(result[0].active, true, "group parent contributes its aggregated active state")
            Test.check(!Object.prototype.hasOwnProperty.call(result[0], "taskIcon"),
                       "missing task icon is omitted instead of creating an undefined model role")
            Test.same(result[1].appId, "org.kde.konsole", "standalone window keeps its application identity")
            Test.same(result[1].appName, "", "standalone window keeps an empty readable-name fallback")
            Test.same(result[1].count, 1, "a standalone window remains one application entry")
            Test.same(result[1].active, false, "standalone window keeps its active state")
            Test.check(!Object.prototype.hasOwnProperty.call(result[1], "taskIcon"),
                       "standalone window omits its unavailable task icon")
        })

        Test.runCase("Plasma startup and launcher rows are excluded from running applications", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.mozilla.firefox", isStartup: true, active: true },
                { appId: "org.kde.dolphin", isLauncher: true, active: false },
                { appId: "org.example.empty", isGroupParent: true, childCount: 0, active: false },
                { appId: "", isWindow: true, childCount: 1, active: false }
            ])
            Test.same(result.length, 0, "startup, launcher, empty groups, and unidentified windows are omitted")
        })

        Test.runCase("Plasma launcher URL resolves missing app ID and merges case-insensitive groups", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "", launcherUrl: "applications:org.kde.dolphin.desktop?icon=system-file-manager",
                  appName: "Dolphin", isWindow: true, active: true },
                { appId: "ORG.KDE.DOLPHIN", isWindow: true, active: false }
            ])
            Test.same(result.length, 1, "equivalent TaskManager app identities merge into one group")
            Test.same(result[0].appId, "org.kde.dolphin", "launcher URL fallback is normalized to the desktop ID")
            Test.same(result[0].count, 2, "merged standalone windows contribute to the same count")
            Test.same(result[0].active, true, "active state survives group merging")
        })

        Test.runCase("Plasma app identity prefers a desktop ID and safely falls back to app name", function() {
            Test.same(BarModel.plasmaApplicationId("org.mozilla.firefox", "applications:other.desktop", "Firefox"),
                      "org.mozilla.firefox", "the native AppId remains the strongest application identity")
            Test.same(BarModel.plasmaApplicationId("", "file:///usr/share/applications/org.kde.dolphin.desktop", "Dolphin"),
                      "org.kde.dolphin", "a desktop-file URL is reduced to its ID")
            Test.same(BarModel.plasmaApplicationId("", "", "Dolphin"), "Dolphin",
                      "the readable application name is the final safe fallback")
        })

        Test.runCase("Plasma native AppId keeps a legitimate .desktop suffix", function() {
            Test.same(BarModel.plasmaApplicationId("org.telegram.desktop", "applications:org.telegram.desktop.desktop", "Telegram Desktop"),
                      "org.telegram.desktop", "the AppId is a storage ID, not a filename, so its suffix is preserved")
            Test.same(BarModel.plasmaLauncherDesktopId("applications:org.telegram.desktop.desktop?icon=telegram"),
                      "org.telegram.desktop", "the launcher URL removes only the actual filename extension")
        })

        Test.runCase("Plasma DecorationRole QIcons are retained for KDE-native rendering", function() {
            var windowIcon = ({ token: "taskmanager-qicon" })
            var grouped = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.example.browser", isGroupParent: true, childCount: 2,
                  active: true, taskRow: 3, taskIcon: windowIcon }
            ], true)
            Test.same(grouped[0].taskIcon, windowIcon,
                      "a grouped task carries its native DecorationRole QIcon into the Bar delegate")

            var ungrouped = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.example.ide", isWindow: true, childCount: 1,
                  active: false, taskRow: 8, taskIcon: windowIcon }
            ], false)
            Test.same(ungrouped[0].taskIcon, windowIcon,
                      "an individual window keeps its own DecorationRole QIcon when grouping is disabled")
        })

        Test.runCase("Telegram icon lookup uses exact app and launcher desktop IDs", function() {
            var candidates = BarModel.plasmaDesktopEntryCandidates(
                "org.telegram.desktop", "applications:org.telegram.desktop.desktop?icon=telegram")
            Test.deepSame(candidates, ["org.telegram.desktop", "org.telegram.desktop.desktop"],
                          "exact lookup tries the native KService ID and its desktop-file form without fuzzy guessing")
            Test.same(candidates.indexOf("org.telegram"), -1,
                      "the Telegram app ID is never truncated to an unrelated fuzzy-search term")
        })

        Test.runCase("desktop entry absolute PNG and SVG icon paths bypass theme lookup", function() {
            Test.same(BarModel.isDesktopEntryIconPath("/home/user/.local/share/tor-browser/Browser/browser/chrome/icons/default/default128.png"), true,
                      "Tor Browser absolute PNG icon paths are passed directly to Image.source")
            Test.same(BarModel.isDesktopEntryIconPath("/opt/GoLand/bin/goland.svg"), true,
                      "GoLand absolute SVG icon paths are passed directly to Image.source")
            Test.same(BarModel.isDesktopEntryIconPath("file:///opt/GoLand/bin/goland.svg"), true,
                      "file URLs remain direct image sources")
            Test.same(BarModel.isDesktopEntryIconPath("qrc:/icons/example.svg"), true,
                      "Qt resource image URLs remain direct image sources")
        })

        Test.runCase("desktop entry theme icon names continue through Quickshell icon resolution", function() {
            Test.same(BarModel.isDesktopEntryIconPath("firefox"), false,
                      "standard icon-theme names are not treated as filesystem paths")
            Test.same(BarModel.isDesktopEntryIconPath("system-file-manager"), false,
                      "KDE theme icon identifiers continue to use Quickshell.iconPath")
            Test.same(BarModel.isDesktopEntryIconPath(""), false,
                      "an empty desktop icon does not become an invalid direct path")
        })

        Test.runCase("Plasma app groups retain their TaskManager row for activation", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.mozilla.firefox", isGroupParent: true, childCount: 2, active: true, taskRow: 4, taskTitle: "Firefox — Active Tab" },
                { appId: "org.kde.konsole", isWindow: true, childCount: 1, active: false, taskRow: 7, taskTitle: "konsole" }
            ])
            Test.same(result[0].taskRow, 4, "the grouped application retains its TaskManager parent row")
            Test.same(result[0].taskTitle, "Firefox — Active Tab", "the active child title is preserved for the KWin activation fallback")
            Test.same(result[1].taskRow, 7, "a standalone window retains its own TaskManager row")
            Test.same(result[1].taskTitle, "konsole", "a standalone window retains its display title")
        })

        Test.runCase("Plasma AppIds that end in .desktop remain intact for activation identity", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.telegram.desktop", launcherUrl: "applications:org.telegram.desktop.desktop",
                  isWindow: true, childCount: 1, active: false, taskRow: 9, taskTitle: "Telegram — Chat" }
            ], false)
            Test.same(result[0].appId, "org.telegram.desktop", "the application ID suffix remains part of the identity")
            Test.same(result[0].launcherUrl, "applications:org.telegram.desktop.desktop", "the launcher URL remains available to desktop-file matching")
            Test.same(result[0].taskTitle, "Telegram — Chat", "the individual window title remains available for activation")
        })

        Test.runCase("Plasma ungrouped application entries retain individual TaskManager rows", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.mozilla.firefox", isWindow: true, active: true, taskRow: 2, taskTitle: "Window A" },
                { appId: "org.mozilla.firefox", isWindow: true, active: false, taskRow: 5, taskTitle: "Window B" }
            ], false)
            Test.same(result[0].taskRow, 2, "the first individual window retains its row")
            Test.same(result[0].taskTitle, "Window A", "the first individual window keeps its display title")
            Test.same(result[1].taskRow, 5, "the second individual window retains its row")
            Test.same(result[1].taskTitle, "Window B", "the second individual window keeps its display title")
        })

        Test.runCase("Plasma app model retains launcher URL for precise icon lookup", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.telegram.desktop", launcherUrl: "applications:org.telegram.desktop.desktop",
                  isWindow: true, active: true },
                { appId: "org.telegram.desktop", launcherUrl: "", isWindow: true, active: false }
            ])
            Test.same(result.length, 1, "Telegram windows remain one application group")
            Test.same(result[0].appId, "org.telegram.desktop", "the complete Telegram KService ID is preserved")
            Test.same(result[0].launcherUrl, "applications:org.telegram.desktop.desktop",
                      "the exact KDE launcher identity survives conversion into the Bar model")
            Test.same(result[0].count, 2, "all Telegram windows remain counted")
        })

        Test.runCase("Gmail unread badge X offset can overlap the icon without clipping", function() {
            var natural = BarModel.gmailBadgeLayout(13, 4, 9, 0)
            Test.same(natural.iconX, 0, "the default Gmail icon keeps the leading edge")
            Test.same(natural.countX, 17, "the unread count keeps its normal four-pixel gap")
            Test.same(natural.width, 26, "the default group width includes icon, gap, and count")

            var overlap = BarModel.gmailBadgeLayout(13, 4, 9, -8)
            Test.same(overlap.iconX, 0, "moderate negative offsets do not move the icon")
            Test.same(overlap.countX, 9, "negative text X moves the count left by the requested amount")
            Test.same(overlap.width, 18, "overlapping the icon reduces the group width instead of preserving a fake gap")
            Test.check(overlap.countX < 13, "the unread count actually overlaps the thirteen-pixel icon")

            var beyondLeadingEdge = BarModel.gmailBadgeLayout(13, 4, 9, -20)
            Test.same(beyondLeadingEdge.countX, 0, "a count moved beyond the group's leading edge stays inside the clip bounds")
            Test.same(beyondLeadingEdge.iconX, 3, "the icon shifts only by the minimum amount needed to keep the count visible")
            Test.same(beyondLeadingEdge.width, 16, "the visible union includes both the shifted icon and the full count")

            var positive = BarModel.gmailBadgeLayout(13, 4, 9, 5)
            Test.same(positive.countX, 22, "positive offsets continue to move the count right")
            Test.same(positive.width, 31, "positive offsets extend the trailing edge without clipping")
        })

        Test.runCase("gmail indicator hides unconfigured account without inventing a zero count", function() {
            Test.same(BarModel.safeUnreadCount({ unreadCount: null }), -1, "null is an unknown count, not zero")
            Test.same(BarModel.gmailIndicatorVisible({ state: "not_configured", connected: false, unreadCount: null }), false,
                      "unconfigured Gmail remains hidden")
            Test.same(BarModel.gmailIndicatorVisible({ state: "gmail_api_permission_denied", connected: false, unreadCount: null, stale: false }), true,
                      "a configured account with an initial API failure remains visible as a warning")
        })

        Test.runCase("gmail indicator retains stale unread count and exposes connected zero", function() {
            Test.same(BarModel.gmailIndicatorVisible({ state: "gmail_scope_not_granted", connected: false, unreadCount: 4, stale: true }), true,
                      "last known unread count remains visible while stale")
            Test.same(BarModel.gmailIndicatorVisible({ state: "connected", connected: true, unreadCount: 0, stale: false }), true,
                      "connected Gmail remains identifiable when the Inbox is empty")
        })

        Test.runCase("application strip keeps the active app visible and adds a compact overflow slot", function() {
            var apps = [
                { appId: "org.mozilla.firefox", count: 1, active: false },
                { appId: "org.kde.konsole", count: 2, active: false },
                { appId: "org.kde.dolphin", count: 1, active: false },
                { appId: "org.telegram.desktop", count: 1, active: true }
            ]
            var fitted = BarModel.fitRunningApplications(apps, 3)
            Test.same(fitted.length, 3, "the result never exceeds available slots")
            Test.same(fitted[0].appId, "org.mozilla.firefox", "the first application keeps its normal order")
            Test.same(fitted[1].appId, "org.telegram.desktop", "the active application replaces an inactive overflow candidate")
            Test.same(fitted[2].overflow, true, "the last slot represents the hidden application groups")
            Test.same(fitted[2].count, 2, "overflow count reports the number of hidden app groups")
        })

        Test.runCase("single application slot prioritizes the active app and annotates hidden groups", function() {
            var apps = [
                { appId: "org.mozilla.firefox", count: 1, active: false },
                { appId: "org.kde.konsole", count: 1, active: true },
                { appId: "org.kde.dolphin", count: 1, active: false }
            ]
            var fitted = BarModel.fitRunningApplications(apps, 1)
            Test.same(fitted.length, 1, "only one slot is returned")
            Test.same(fitted[0].appId, "org.kde.konsole", "the active app remains visible in a single slot")
            Test.same(fitted[0].overflowCount, 2, "the active icon indicates how many groups are hidden")
        })

        Test.runCase("application capacity accounts for capsule margins and indicator width", function() {
            Test.same(BarModel.applicationSlotsForWidth(1366, 100, true), 26,
                      "indicator and divider space is reserved before allocating icon slots")
            Test.same(BarModel.applicationSlotsForWidth(1366, 0, false), 29,
                      "the apps-only capsule reserves both outer insets")
            Test.same(BarModel.applicationSlotsForWidth(460, 80, true), 0,
                      "apps are hidden rather than clipped when indicators leave no full icon slot")
            Test.same(BarModel.applicationSlotsForWidth(500, 80, true), 1,
                      "a narrow screen still gets one complete application slot when it fits")
        })

        Test.runCase("status-only capsule keeps its keyboard indicator inside both frame insets", function() {
            Test.same(BarModel.capsuleInsetProgress(0, 1), 1,
                      "the left inset remains while status indicators are visible after the app strip is disabled")
            Test.same(BarModel.capsulePreferredWidth(0, 0, 1, 42), 62,
                      "a status-only capsule reserves ten pixels on both sides of its indicator row")
            Test.same(BarModel.capsulePreferredWidth(135, 1, 0, 0), 155,
                      "an app-only capsule retains its two outer insets")
            Test.same(BarModel.capsulePreferredWidth(135, 1, 1, 42), 218,
                      "the combined capsule reserves both outer insets and the app-divider-status gap")
            Test.same(BarModel.capsuleInsetProgress(0, 0.4), 0.4,
                      "the outer inset follows the status-only exit or entry animation")
        })

        Test.runCase("application strip leaves untruncated lists unchanged and handles invalid capacity", function() {
            var apps = [
                { appId: "org.mozilla.firefox", count: 1, active: true },
                { appId: "org.kde.konsole", count: 1, active: false }
            ]
            Test.deepSame(BarModel.fitRunningApplications(apps, 2), apps, "all groups remain in source order when they fit")
            Test.same(BarModel.fitRunningApplications(apps, 0).length, 0, "zero capacity does not invent application slots")
            Test.same(BarModel.fitRunningApplications(null, 4).length, 0, "invalid application models are safe")
        })

        Test.runCase("Gmail count distinguishes unknown, stale, disconnected and fresh values", function() {
            Test.same(BarModel.gmailDisplayText({ connected: true, unreadCount: null, stale: false }), "…",
                      "a pending first count is unknown rather than zero")
            Test.same(BarModel.gmailDisplayText({ connected: false, unreadCount: null, stale: false }), "!",
                      "a disconnected account without a known count displays a warning")
            Test.same(BarModel.gmailDisplayText({ connected: false, unreadCount: 3, stale: true }), "3!",
                      "a stale cached count retains its value and warning suffix")
            Test.same(BarModel.gmailDisplayText({ connected: true, unreadCount: 0, stale: false }), "0",
                      "a successful empty inbox displays a real zero")
            Test.same(BarModel.gmailNeedsAttention({ connected: true, unreadCount: null, stale: false }), true,
                      "an unknown count is visually distinguished from a fresh count")
        })

        Test.runCase("KDE keyboard layout D-Bus events trigger refresh without reacting to unrelated signals", function() {
            Test.same(BarModel.isKeyboardLayoutSignalLine("signal path=/Layouts; interface=org.kde.KeyboardLayouts; member=layoutChanged"), true,
                      "active keyboard layout changes are recognized")
            Test.same(BarModel.isKeyboardLayoutSignalLine("signal path=/Layouts; interface=org.kde.KeyboardLayouts; member=layoutListChanged"), true,
                      "keyboard layout list changes are recognized")
            Test.same(BarModel.isKeyboardLayoutSignalLine("signal path=/Layouts; interface=org.kde.kglobalaccel.Component; member=layoutChanged"), false,
                      "unrelated D-Bus interfaces are ignored")
            Test.same(BarModel.isKeyboardLayoutSignalLine("method call path=/Layouts; interface=org.kde.KeyboardLayouts; member=getLayout"), false,
                      "method calls do not trigger layout refreshes")
            Test.same(BarModel.isKeyboardLayoutSignalLine("signal path=/Layouts; interface=org.kde.KeyboardLayouts; member=layoutChangedExtra"), false,
                      "similarly named non-layout signals are ignored")
        })


        Test.runCase("Plasma app positions stay stable when the active window changes", function() {
            var apps = [
                { appId: "org.jetbrains.goland", appName: "GoLand", count: 1, active: false },
                { appId: "org.mozilla.firefox", appName: "Firefox", count: 1, active: false },
                { appId: "org.telegram.desktop", appName: "Telegram", count: 1, active: false }
            ]
            var before = BarModel.fitRunningApplications(apps, 3).map(function(app) { return app.appId })
            apps[2].active = true
            apps[0].active = false
            var after = BarModel.fitRunningApplications(apps, 3).map(function(app) { return app.appId })
            Test.deepSame(after, before,
                          "changing active state does not reorder a list that fits the Bar")
        })

        Test.runCase("Plasma application names survive model aggregation for diagnostics", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.torproject.torbrowser", appName: "Tor Browser", launcherUrl: "applications:torbrowser.desktop",
                  isGroupParent: true, childCount: 2, active: false },
                { appId: "org.torproject.torbrowser", appName: "", launcherUrl: "",
                  isWindow: true, active: true }
            ])
            Test.same(result.length, 1, "the same app remains a single group")
            Test.same(result[0].appName, "Tor Browser", "the readable KDE application name is retained")
            Test.same(result[0].count, 3, "the aggregated window count remains intact")
        })

        Test.runCase("resume refresh respects provider freshness and clock rollback", function() {
            Test.same(BarModel.shouldRefreshAfterResume(0, 2000, 300), true,
                      "missing provider timestamp forces a fresh snapshot")
            Test.same(BarModel.shouldRefreshAfterResume(1700, 2000, 300), true,
                      "expired provider snapshots refresh after resume")
            Test.same(BarModel.shouldRefreshAfterResume(1850, 2000, 300), false,
                      "recent provider snapshots are not needlessly queried")
            Test.same(BarModel.shouldRefreshAfterResume(2100, 2000, 300), true,
                      "wall-clock rollback forces a refresh")
        })


        Test.runCase("Plasma ungrouped mode keeps one app entry per window", function() {
            var result = BarModel.runningApplicationsFromPlasmaGroups([
                { appId: "org.mozilla.firefox", appName: "Firefox", isWindow: true, active: true },
                { appId: "org.mozilla.firefox", appName: "Firefox", isWindow: true, active: false }
            ], false)
            Test.same(result.length, 2, "disabling grouping preserves separate window entries")
            Test.same(result[0].count, 1, "each independent window is represented exactly once")
            Test.same(result[1].count, 1, "the second independent window is represented separately")
            Test.same(result[0].active, true, "active state remains attached to its own window")
            Test.same(result[1].active, false, "inactive state remains attached to its own window")
        })

        Test.runCase("Bar option normalization preserves defaults and ignores unknown keys", function() {
            var defaults = BarSettings.defaults()
            Test.same(defaults.showMinimized, true, "minimized windows stay visible by default")
            Test.same(defaults.groupApplications, true, "application windows stay grouped by default")
            Test.same(defaults.showGmail, true, "Gmail indicator remains enabled by default")
            Test.same(defaults.gmailIcon, "✉", "Gmail keeps a familiar default envelope glyph")
            Test.same(defaults.gmailCountFontSize, 11, "Gmail unread count has a compact default text size")
            var normalized = BarSettings.normalize({ showMinimized: false, groupApplications: false, unknownOption: true })
            Test.same(normalized.showMinimized, false, "explicit minimized-window preference survives normalization")
            Test.same(normalized.groupApplications, false, "explicit application grouping preference survives normalization")
            Test.same(normalized.showKeyboardLayout, true, "missing options inherit their stable defaults")
            Test.same(Object.prototype.hasOwnProperty.call(normalized, "unknownOption"), false,
                      "unknown option keys do not leak into persisted settings")
            Test.same(BarSettings.withValue(normalized, "showWindowCount", false).showWindowCount, false,
                      "individual Bar preferences can be updated immutably")
        })

        Test.runCase("current virtual desktop filtering is opt-in and profile-backed", function() {
            var defaults = BarSettings.defaults()
            Test.same(defaults.currentDesktopOnly, false,
                      "existing profiles continue to show applications from every virtual desktop")
            var options = BarSettings.normalize({ currentDesktopOnly: true })
            Test.same(options.currentDesktopOnly, true,
                      "the current-desktop preference survives profile normalization")
            options = BarSettings.withValue(options, "currentDesktopOnly", false)
            Test.same(options.currentDesktopOnly, false,
                      "the current-desktop preference can be disabled without changing other Bar options")
        })

        Test.runCase("application icon size is profile-backed, bounded, and changes app capacity", function() {
            var defaults = BarSettings.defaults()
            Test.same(defaults.applicationIconSize, 21,
                      "the default 21px app icon preserves the established Bar appearance")
            Test.same(BarSettings.normalize({ applicationIconSize: 5 }).applicationIconSize, 12,
                      "profile normalization clamps app icons to the smallest supported size")
            Test.same(BarSettings.normalize({ applicationIconSize: 99 }).applicationIconSize, 26,
                      "profile normalization clamps app icons to the largest supported size")
            var options = BarSettings.withValue({}, "applicationIconSize", 24)
            Test.same(options.applicationIconSize, 24,
                      "the regular Bar setting writer persists the selected icon size")
            Test.same(BarSettings.isDefaultValue("applicationIconSize", 21), true,
                      "the unchanged default remains sparse in saved profiles")

            var widths = { keyboard: 20, updates: 30, gmail: 40 }
            var heights = { keyboard: 22, updates: 22, gmail: 22 }
            var progress = { applications: 1, keyboard: 1, updates: 1, gmail: 1 }
            var order = ["applications", "keyboard", "updates", "gmail"]
            var defaultHorizontal = BarModel.applicationSlotsForBarWidgetOrder(1366, widths, order, progress, 21)
            var largeHorizontal = BarModel.applicationSlotsForBarWidgetOrder(1366, widths, order, progress, 26)
            Test.check(largeHorizontal < defaultHorizontal,
                    "larger horizontal app icons consume more space and reduce the visible slot count")
            var defaultVertical = BarModel.applicationSlotsForVerticalBarWidgetOrder(500, heights, order, progress, 21)
            var largeVertical = BarModel.applicationSlotsForVerticalBarWidgetOrder(500, heights, order, progress, 26)
            Test.check(largeVertical < defaultVertical,
                    "larger vertical app icons reserve more length before fitting app slots")
        })

        Test.runCase("updates indicator Glyph settings keep their default and normalize presentation", function() {
            var defaults = BarSettings.defaults()
            Test.same(defaults.updatesIcon, "↑", "updates indicator keeps its familiar default arrow")
            Test.same(defaults.updatesIconEnabled, true, "updates glyph remains enabled by default")
            Test.same(defaults.updatesIconSize, 15, "updates glyph keeps its current visual size by default")
            var options = BarSettings.normalize({ updatesIcon: "  ⟳\n", updatesIconEnabled: false,
                updatesIconSize: 80, updatesIconColor: "#12ab34", updatesIconX: -99, updatesIconY: 99 })
            Test.same(options.updatesIcon, "⟳", "custom updates Glyph is trimmed and control characters are removed")
            Test.same(options.updatesIconEnabled, false, "the Glyph can be hidden without changing the update availability state")
            Test.same(options.updatesIconSize, 32, "updates Glyph size is bounded")
            Test.same(options.updatesIconColor, "#12ab34", "custom updates Glyph color is preserved")
            Test.same(options.updatesIconX, -10, "updates Glyph horizontal offset is bounded")
            Test.same(options.updatesIconY, 10, "updates Glyph vertical offset is bounded")
        })

        Test.runCase("keyboard glyphs are stored per detected layout including XKB variants", function() {
            var settings = BarSettings.withKeyboardIcon({}, "ru:phonetic", "Й")
            settings = BarSettings.withKeyboardIcon(settings, "us", "EN")
            Test.same(BarSettings.keyboardGlyph(settings, "ru:phonetic", "RU"), "Й",
                      "a custom glyph is resolved by the exact code and variant key")
            Test.same(BarSettings.keyboardGlyph(settings, "us", "EN"), "EN",
                      "a second configured layout keeps its independent glyph")
            Test.same(BarSettings.keyboardGlyph(settings, "ru", "RU"), "RU",
                      "a layout without the selected variant uses its detected fallback label")
        })

        Test.runCase("keyboard layout glyph input is normalized and empty values restore the fallback", function() {
            var settings = BarSettings.withKeyboardIcon({}, "RU", "  Рус\n ")
            Test.same(settings.keyboardIcons.ru, "Рус", "glyph input is trimmed and control characters are removed")
            settings = BarSettings.withKeyboardIcon(settings, "ru", "")
            Test.same(Object.keys(settings.keyboardIcons).length, 0, "an empty glyph deletes its override")
            Test.same(BarSettings.isDefaultValue("keyboardIcons", settings.keyboardIcons), true,
                      "an empty custom glyph map stays sparse in profile storage")
        })

        Test.runCase("keyboard Glyph font overrides remain independent by layout and variant", function() {
            var settings = BarSettings.withKeyboardIconFont({}, "ru:phonetic", "Noto Sans")
            settings = BarSettings.withKeyboardIconFont(settings, "us", "DejaVu Sans")
            Test.same(BarSettings.keyboardGlyphFont(settings, "ru:phonetic"), "Noto Sans",
                      "the Russian phonetic variant resolves its own Glyph font")
            Test.same(BarSettings.keyboardGlyphFont(settings, "us"), "DejaVu Sans",
                      "the English layout keeps a separate Glyph font")
            Test.same(BarSettings.keyboardGlyphFont(settings, "ru"), "",
                      "a different XKB variant does not inherit another variant's font")
        })

        Test.runCase("keyboard Glyph font overrides normalize and clear back to the system font", function() {
            var settings = BarSettings.withKeyboardIconFont({}, "US", "  Noto\tSans  ")
            Test.same(settings.keyboardIconFonts.us, "Noto Sans",
                      "font family values are trimmed and control characters are removed")
            settings = BarSettings.withKeyboardIconFont(settings, "us", "")
            Test.same(Object.keys(settings.keyboardIconFonts).length, 0,
                      "an empty font deletes its per-layout override")
            Test.same(BarSettings.isDefaultValue("keyboardIconFonts", settings.keyboardIconFonts), true,
                      "an empty keyboard font map stays sparse in profile storage")
        })

        Test.runCase("keyboard and Gmail style values are clamped to safe display ranges", function() {
            var settings = BarSettings.normalize({ keyboardIconSize: 200, keyboardIconX: -99,
                gmailIconSize: 2, gmailCountFontSize: 100, gmailCountTextY: 99 })
            Test.same(settings.keyboardIconSize, 32, "keyboard glyph size is bounded")
            Test.same(settings.keyboardIconX, -10, "keyboard glyph offsets are bounded")
            Test.same(settings.gmailIconSize, 6, "Gmail icon size is bounded")
            Test.same(settings.gmailCountFontSize, 48, "Gmail count text size is bounded")
            Test.same(settings.gmailCountTextY, 20, "Gmail count offsets are bounded")
        })

        Test.runCase("keyboard indicator resolves the configured glyph for the active KDE layout", function() {
            var options = { keyboardIcons: { "ru:phonetic": "Й", us: "EN" } }
            Test.same(BarModel.keyboardIndicatorGlyph(options,
                { keyboardLayoutKey: "ru:phonetic", keyboardLayout: "RU" }), "Й",
                "the active variant selects its own configured glyph")
            Test.same(BarModel.keyboardIndicatorGlyph(options,
                { keyboardLayoutKey: "us", keyboardLayout: "EN" }), "EN",
                "the active English layout selects its own glyph")
            Test.same(BarModel.keyboardIndicatorGlyph(options,
                { keyboardLayoutKey: "de", keyboardLayout: "DE" }), "DE",
                "unknown configured layouts use the detected language code")
        })

        Test.runCase("keyboard indicator resolves the font for the active KDE layout", function() {
            var options = { keyboardIconFonts: { "ru:phonetic": "Noto Sans", us: "DejaVu Sans" } }
            Test.same(BarModel.keyboardIndicatorFont(options,
                { keyboardLayoutKey: "ru:phonetic" }), "Noto Sans",
                "the active Russian variant selects its own Glyph font")
            Test.same(BarModel.keyboardIndicatorFont(options,
                { keyboardLayoutKey: "us" }), "DejaVu Sans",
                "the active English layout selects its own Glyph font")
            Test.same(BarModel.keyboardIndicatorFont(options,
                { keyboardLayoutKey: "de" }), "",
                "layouts without a font override use the normal Bar font")
        })

        Test.runCase("Bar orientation defaults to horizontal for existing profiles", function() {
            var options = BarSettings.normalize({})
            Test.same(options.orientation, "horizontal", "legacy profiles keep the established horizontal Bar")
            Test.same(BarSettings.isDefaultValue("orientation", "horizontal"), true,
                      "default orientation stays sparse in profile storage")
        })

        Test.runCase("Bar orientation persists vertical mode and rejects unknown values", function() {
            var options = BarSettings.normalize({ orientation: "vertical" })
            Test.same(options.orientation, "vertical", "vertical orientation survives profile normalization")
            Test.same(BarSettings.isDefaultValue("orientation", "vertical"), false,
                      "vertical orientation is retained as a non-default profile value")
            Test.same(BarSettings.normalize({ orientation: "diagonal" }).orientation, "horizontal",
                      "unknown orientations safely fall back to horizontal")
            Test.same(BarSettings.withValue({}, "orientation", "vertical").orientation, "vertical",
                      "the normal Bar setter stores the selected orientation")
        })

        Test.runCase("vertical Bar keeps the configured widget sequence as a top-to-bottom axis", function() {
            var layout = BarModel.barWidgetLayout(["applications", "separator-1", "keyboard", "updates", "gmail"],
                { applications: 0, keyboard: 22, updates: 22, gmail: 22 },
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 })
            Test.deepSame(layout.visibleOrder, ["applications", "separator-1", "keyboard", "updates", "gmail"],
                          "the saved order, including its standalone divider, is reused as the vertical stack order")
            Test.same(layout.positions.applications, 0, "the first vertical widget begins at the top axis origin")
            Test.same(layout.positions.keyboard, 15, "the standalone app divider occupies its own compact slot")
            Test.same(layout.positions.updates, 50, "later status widgets follow in vertical order")
            Test.same(layout.positions.gmail, 85, "Gmail follows the preceding status widgets")
            Test.same(layout.totalWidth, 107, "the complete vertical stack length includes divider and widget heights")
        })

        Test.runCase("vertical Bar app capacity reserves indicator heights and divider spacing", function() {
            var heights = { keyboard: 22, updates: 22, gmail: 22 }
            var progress = { applications: 1, keyboard: 1, updates: 1, gmail: 1 }
            Test.same(BarModel.applicationSlotsForVerticalBarWidgetOrder(500, heights,
                ["applications", "keyboard", "updates", "gmail"], progress), 10,
                "the vertical application column fits only within the remaining panel length")
            Test.same(BarModel.applicationSlotsForVerticalBarWidgetOrder(500, heights,
                ["gmail", "updates", "keyboard", "applications"], progress), 10,
                "moving the app column does not change the reserved status height")
        })

        Test.runCase("vertical Bar cross size follows the widest visible item and its progress", function() {
            var widths = { applications: 27, keyboard: 40, updates: 36, gmail: 52 }
            Test.same(BarModel.barWidgetCrossSize(widths,
                { applications: 1, keyboard: 0.5, updates: 1, gmail: 0.25 }), 36,
                "cross-axis width follows the largest currently visible widget width")
            Test.same(BarModel.barWidgetCrossSize(widths,
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 }), 52,
                "the full vertical capsule accommodates its widest indicator")
        })

        Test.runCase("vertical Bar explicit thickness is exact while zero remains content-sized", function() {
            Test.same(BarModel.barWidgetConfiguredCrossSize(35, 47, 300), 35,
                "an explicit thickness below the natural content width is respected")
            Test.same(BarModel.barWidgetConfiguredCrossSize(42, 47, 300), 42,
                "changing the explicit thickness changes the resolved capsule width")
            Test.same(BarModel.barWidgetConfiguredCrossSize(0, 47, 300), 47,
                "zero selects automatic thickness based on the content and inset")
            Test.same(BarModel.barWidgetConfiguredCrossSize(80, 47, 60), 60,
                "explicit thickness remains bounded by the available screen width")
        })

        Test.runCase("zero Bar height selects content-sized thickness", function() {
            var heights = { applications: 28, keyboard: 22, updates: 18, gmail: 24 }
            Test.same(BarModel.barWidgetCrossSize(heights,
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 }), 28,
                "automatic horizontal thickness follows the tallest visible child")
            Test.same(BarModel.barWidgetCrossSize(heights,
                { applications: 0, keyboard: 1, updates: 1, gmail: 0.5 }), 22,
                "automatic thickness follows animated visibility progress")
            Test.same(BarModel.barWidgetCrossSize(heights,
                { applications: 0, keyboard: 0, updates: 0, gmail: 0 }), 0,
                "fully hidden content contributes no automatic thickness")
        })

        Test.runCase("Bar widget order defaults to the established left-to-right arrangement", function() {
            var options = BarSettings.normalize({})
            Test.deepSame(options.widgetOrder,
                ["applications", "separator-1", "systemTray", "separator-2", "keyboard", "updates", "gmail", "custom"],
                "default Bar order includes explicit separators, the tray, status indicators and custom widgets")
        })

        Test.runCase("Bar widget order removes invalid and duplicate IDs while retaining every widget", function() {
            var options = BarSettings.normalize({ widgetOrder: ["gmail", "unknown", "applications", "gmail"] })
            Test.deepSame(options.widgetOrder, ["gmail", "applications", "systemTray", "keyboard", "updates", "custom"],
                          "profile normalization retains the selected order and appends every missing widget once")
            Test.same(BarSettings.isDefaultValue("widgetOrder", ["applications", "systemTray", "keyboard", "updates", "gmail"]), true,
                      "the new default order is omitted from sparse profile storage")
            Test.same(BarSettings.isDefaultValue("widgetOrder", options.widgetOrder), false,
                      "a custom order is retained in the active profile")
            Test.same(BarSettings.isDefaultValue("widgetOrder", ["applications", "systemTray", "keyboard", "updates", "gmail", "custom"]), false,
                      "removing the default separators is retained as a non-default profile choice")
            var stored = BarSettings.withValue({}, "widgetOrder", options.widgetOrder)
            Test.deepSame(stored.widgetOrder, options.widgetOrder,
                          "the general Bar profile setter persists the custom widget order")
        })

        Test.runCase("Bar layout places all four widgets in the configured order", function() {
            var layout = BarModel.barWidgetLayout(["applications", "keyboard", "updates", "gmail"],
                { applications: 100, keyboard: 20, updates: 30, gmail: 40 },
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 })
            Test.same(layout.positions.applications, 0, "the app strip starts the default arrangement")
            Test.same(layout.positions.keyboard, 113, "keyboard follows the app strip with the ordinary inter-widget gap")
            Test.same(layout.positions.updates, 146, "updates follow keyboard with a status-widget gap")
            Test.same(layout.positions.gmail, 189, "Gmail follows updates with a status-widget gap")
            Test.same(layout.totalWidth, 229, "total width includes all animated inter-widget gaps")
            Test.same(layout.dividerPositions["separator-1"], undefined, "no standalone divider is invented when the order does not contain one")
        })

        Test.runCase("Bar separators are independent ordered entities and migrate legacy settings", function() {
            var migrated = BarSettings.normalize({ separatorApplications: true, separatorSystemTray: true,
                separatorKeyboard: true, separatorUpdates: true, separatorGmail: true, separatorCustom: true,
                widgetOrder: ["applications", "systemTray", "keyboard", "updates", "gmail", "custom"] })
            Test.deepSame(migrated.widgetOrder, ["applications", "separator-1", "systemTray", "separator-2",
                "keyboard", "separator-3", "updates", "separator-4", "gmail", "separator-5", "custom", "separator-6"],
                "all six legacy per-block separators migrate into the order without duplication")
            var custom = BarSettings.normalize({ widgetOrder: ["gmail", "separator-7", "applications", "separator-8", "systemTray"] })
            Test.deepSame(custom.widgetOrder, ["gmail", "separator-7", "applications", "separator-8", "systemTray", "keyboard", "updates", "custom"],
                          "custom separators keep their independently chosen positions")
            var layout = BarModel.barWidgetLayout(["applications", "separator-1", "systemTray", "separator-2", "keyboard", "updates"],
                { applications: 30, systemTray: 20, keyboard: 12, updates: 14 },
                { applications: 1, systemTray: 1, keyboard: 1, updates: 1 })
            Test.same(layout.widths["separator-1"], 15, "standalone separators reserve a compact symmetric slot")
            Test.same(layout.dividerPositions["separator-1"], 37, "first standalone separator is centered with seven-pixel spacing on each side")
            Test.same(layout.dividerPositions["separator-2"], 72, "second standalone separator is centered with seven-pixel spacing on each side")
            Test.same(layout.positions.keyboard, 80, "keyboard follows the second separator")
            Test.same(layout.totalWidth, 119, "separator entities reserve their own geometry in the shared layout")
        })

        Test.runCase("Bar layout moves the app divider before the app strip when apps are last", function() {
            var layout = BarModel.barWidgetLayout(["gmail", "updates", "keyboard", "separator-1", "applications"],
                { applications: 100, keyboard: 20, updates: 30, gmail: 40 },
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 })
            Test.same(layout.positions.gmail, 0, "Gmail can be the leftmost widget")
            Test.same(layout.positions.updates, 53, "updates follow Gmail in the selected order")
            Test.same(layout.positions.keyboard, 96, "keyboard follows updates in the selected order")
            Test.same(layout.positions.applications, 131, "the app strip can be the rightmost widget")
            Test.same(layout.dividerPositions["separator-1"], 123, "the separator moves to the preceding app boundary")
        })

        Test.runCase("Bar divider moves to the visible side when the next reordered widget is hidden", function() {
            var layout = BarModel.barWidgetLayout(["keyboard", "applications", "separator-1", "updates", "gmail"],
                { applications: 100, keyboard: 20, updates: 0, gmail: 40 },
                { applications: 1, keyboard: 1, updates: 0, gmail: 1 })
            Test.check(layout.dividerPositions["separator-1"] !== undefined, "the app group keeps its standalone separator beside a visible neighbour")
            Test.deepSame(layout.visibleOrder, ["keyboard", "applications", "separator-1", "gmail"],
                          "a hidden updates widget collapses out while the standalone separator remains between visible groups")
            Test.same(layout.dividerPositions["separator-1"], 140, "the separator stays after the app strip beside the next visible widget")
            Test.same(layout.gaps[0].width, 13, "the preceding status group keeps its ordinary gap")
        })

        Test.runCase("Bar widget gaps follow neighbouring visibility progress", function() {
            var layout = BarModel.barWidgetLayout(["applications", "keyboard", "updates", "gmail"],
                { applications: 100, keyboard: 10, updates: 0, gmail: 40 },
                { applications: 1, keyboard: 0.5, updates: 0, gmail: 1 })
            Test.same(layout.gaps[0].width, 6.5, "the app-to-keyboard gap follows both widgets' progress")
            Test.same(layout.gaps.length, 2, "the hidden updates widget collapses out of the visual sequence")
            Test.same(layout.gaps[1].width, 6.5, "the remaining keyboard-to-Gmail gap follows both visible neighbours")
            Test.same(layout.totalWidth, 163, "the ordered row shrinks with the animated widgets and retained neighbours")
        })

        Test.runCase("Bar app capacity reserves the status widgets in any configured order", function() {
            var widths = { keyboard: 20, updates: 30, gmail: 40 }
            var progress = { applications: 1, keyboard: 1, updates: 1, gmail: 1 }
            Test.same(BarModel.applicationSlotsForBarWidgetOrder(1366, widths,
                ["applications", "keyboard", "updates", "gmail"], progress), 26,
                "the default arrangement reserves the full status cluster and ordinary inter-widget gaps")
            Test.same(BarModel.applicationSlotsForBarWidgetOrder(1366, widths,
                ["gmail", "updates", "keyboard", "applications"], progress), 26,
                "reordering does not change the space reserved for visible widgets")
        })


        Test.runCase("system tray is profile-backed and enabled by default", function() {
            var defaults = BarSettings.defaults()
            Test.same(defaults.showSystemTray, true,
                      "new profiles show registered StatusNotifierItem icons by default")
            var options = BarSettings.withValue({}, "showSystemTray", false)
            Test.same(options.showSystemTray, false,
                      "the tray visibility option persists through the regular Bar setting writer")
            Test.same(BarSettings.isDefaultValue("showSystemTray", true), true,
                      "the default enabled state stays sparse in saved profiles")
        })

        Test.runCase("system tray menu typography and offset are profile-backed", function() {
            var defaults = BarSettings.normalize({})
            Test.same(defaults.systemTrayMenuFont, "", "empty font follows the active theme font")
            Test.same(defaults.systemTrayMenuFontSize, 12, "menu text uses the established 12px default")
            Test.same(defaults.systemTrayMenuHorizontalPadding, 5, "menu rows preserve the established 5px side padding")
            Test.same(defaults.systemTrayMenuVerticalPadding, 8, "menu rows preserve their established default height")
            Test.same(defaults.systemTrayMenuOffset, 0, "zero offset preserves the existing anchor position")
            var custom = BarSettings.normalize({
                systemTrayMenuFont: "Noto Sans", systemTrayMenuFontSize: 17,
                systemTrayMenuHorizontalPadding: 11, systemTrayMenuVerticalPadding: 13,
                systemTrayMenuOffset: 24
            })
            Test.same(custom.systemTrayMenuFont, "Noto Sans", "custom menu font persists in the Bar profile")
            Test.same(custom.systemTrayMenuFontSize, 17, "custom menu font size persists in the Bar profile")
            Test.same(custom.systemTrayMenuHorizontalPadding, 11, "side padding persists in the Bar profile")
            Test.same(custom.systemTrayMenuVerticalPadding, 13, "vertical padding persists in the Bar profile")
            Test.same(custom.systemTrayMenuOffset, 24, "custom menu offset persists in the Bar profile")
            var clamped = BarSettings.normalize({
                systemTrayMenuFontSize: 99, systemTrayMenuHorizontalPadding: 40,
                systemTrayMenuVerticalPadding: -5, systemTrayMenuOffset: -8
            })
            Test.same(clamped.systemTrayMenuFontSize, 24, "menu font size is clamped to the supported maximum")
            Test.same(clamped.systemTrayMenuHorizontalPadding, 24, "side padding is clamped to the supported maximum")
            Test.same(clamped.systemTrayMenuVerticalPadding, 0, "vertical padding is clamped to the supported minimum")
            Test.same(clamped.systemTrayMenuOffset, 0, "menu offset cannot pull the popup into the panel")
            Test.same(BarModel.systemTrayMenuEntryContentHeight(12), 14,
                      "menu text/icon content uses a font-sized inner box")
            Test.same(BarModel.systemTrayMenuEntryContentHeight(24), 24,
                      "larger menu text expands the content box without using padding")
            Test.same(BarModel.systemTrayMenuEntryHeight(12, 8), 30,
                      "default vertical padding preserves the established row height")
            Test.same(BarModel.systemTrayMenuEntryHeight(24, 8), 40,
                      "default vertical padding preserves larger-font row height")
            Test.same(BarModel.systemTrayMenuEntryHeight(12, 0), 14,
                      "zero vertical padding removes both inner vertical insets")
            Test.same(BarModel.systemTrayMenuEntryHeight(12, 13), 40,
                      "vertical padding adds equal top and bottom spacing around the label")
            Test.same(BarModel.systemTrayMenuEntryHeight(17, 13), 43,
                      "vertical padding preserves the larger configured text content area")
            var bottom = BarModel.systemTrayMenuAnchorOffset(12, "horizontal", false, true)
            var top = BarModel.systemTrayMenuAnchorOffset(12, "horizontal", false, false)
            var right = BarModel.systemTrayMenuAnchorOffset(12, "vertical", true, true)
            var left = BarModel.systemTrayMenuAnchorOffset(12, "vertical", false, true)
            Test.same(bottom.y, -12, "bottom horizontal Bar moves the popup upward on Y")
            Test.same(top.y, 12, "top horizontal Bar moves the popup downward on Y")
            Test.same(right.x, -12, "right vertical Bar moves the popup leftward on X")
            Test.same(left.x, 12, "left vertical Bar moves the popup rightward on X")
        })

        Test.runCase("tray check markers use configured side padding before reserving a leading column", function() {
            Test.same(BarModel.systemTrayMenuCheckIndicatorWidth(13), 12,
                      "a 13px menu font needs a 12px check marker area")
            Test.same(BarModel.systemTrayMenuHasLeadingColumn(false, true, 13, 13), false,
                      "a checkable microphone row uses its 13px configured padding instead of adding a 21px gutter")
            Test.same(BarModel.systemTrayMenuHasLeadingColumn(false, true, 5, 13), true,
                      "a narrow padding still reserves a proper indicator column")
            Test.same(BarModel.systemTrayMenuHasLeadingColumn(true, false, 13, 13), true,
                      "a real visible icon keeps its leading column")
            Test.same(BarModel.systemTrayMenuHasLeadingColumn(false, false, 13, 13), false,
                      "plain text rows do not reserve an empty leading column")
            Test.same(BarModel.systemTrayMenuCheckFitsPadding(13, 24), false,
                      "large check markers reserve a column when the selected padding is too narrow")
        })

        Test.runCase("themed tray menu uses compact content-based width", function() {
            var shortMenu = BarModel.systemTrayMenuWidth(5, 12, false, false)
            var textOnly = BarModel.systemTrayMenuWidth(18, 12, false, false)
            var withIconsAndSubmenus = BarModel.systemTrayMenuWidth(18, 12, true, true)
            var largerText = BarModel.systemTrayMenuWidth(18, 18, true, true)
            var capped = BarModel.systemTrayMenuWidth(90, 24, true, true)
            var compactSides = BarModel.systemTrayMenuWidth(30, 12, false, false, 0)
            var wideSides = BarModel.systemTrayMenuWidth(30, 12, false, false, 12)
            var leadingOnly = BarModel.systemTrayMenuWidth(30, 12, true, false, 0)
            var submenuOnly = BarModel.systemTrayMenuWidth(30, 12, false, true, 0)
            Test.same(shortMenu, 124, "short menus use a compact 124px minimum width")
            Test.same(compactSides, 202,
                      "text-only menus do not reserve hidden leading/submenu columns or their gaps")
            Test.same(leadingOnly, 223,
                      "a visible leading column reserves only its 16px slot and 5px label gap")
            Test.same(submenuOnly, 219,
                      "a visible submenu column reserves only its 12px slot and 5px label gap")
            Test.check(textOnly < withIconsAndSubmenus,
                       "leading icon/check and submenu columns are reserved only when needed")
            Test.check(withIconsAndSubmenus > textOnly,
                       "menus with icons and submenu arrows receive only those extra columns")
            Test.check(largerText > withIconsAndSubmenus,
                       "menu width expands with the selected text size")
            Test.check(wideSides > compactSides,
                       "menu width accounts for the configured horizontal padding")
            Test.same(capped, 420, "very long menu labels remain capped to a usable maximum")
        })

        Test.runCase("tray right-click uses an exposed menu handle even when hasMenu is false", function() {
            var microphoneWithHandle = {
                id: "org.kde.plasma.volume", title: "Microphone",
                hasMenu: false, menu: {}
            }
            var microphoneWithoutHandle = {
                id: "org.kde.plasma.volume", title: "Microphone",
                hasMenu: false, menu: null
            }
            Test.same(BarModel.systemTrayHasMenuHandle(microphoneWithHandle), true,
                      "an exposed DBusMenu handle is sufficient for the custom right-click renderer")
            Test.same(BarModel.systemTrayHasMenuHandle(microphoneWithoutHandle), false,
                      "items without a DBusMenu handle do not attempt custom menu rendering")
            Test.same(BarModel.systemTrayUsesMenuOnPrimary(microphoneWithHandle), false,
                      "the microphone left-click mute action remains independent of right-click menu availability")
        })

        Test.runCase("Steam primary click opens its themed menu while normal tray items activate", function() {
            var steam = { id: "com.valvesoftware.Steam", title: "Steam", hasMenu: true, onlyMenu: false }
            var steamByTitle = { id: "org.example.tray", title: "Steam", hasMenu: true, onlyMenu: false }
            var microphone = { id: "microphone", title: "Microphone", hasMenu: false, onlyMenu: false }
            var regularMenuItem = { id: "org.example.clipboard", title: "Clipboard", hasMenu: true, onlyMenu: false }
            var menuOnlyItem = { id: "org.example.menu", title: "Menu", hasMenu: true, onlyMenu: true }

            Test.same(BarModel.systemTrayUsesMenuOnPrimary(steam), true,
                      "Steam's inert primary activation is replaced with its exported native menu")
            Test.same(BarModel.systemTrayUsesMenuOnPrimary(steamByTitle), true,
                      "Steam is also recognized when its application identity is exposed as the title")
            Test.same(BarModel.systemTrayUsesMenuOnPrimary(microphone), false,
                      "microphone primary click retains its mute-toggle activation")
            Test.same(BarModel.systemTrayUsesMenuOnPrimary(regularMenuItem), false,
                      "other menu-bearing applications retain their own primary activation")
            Test.same(BarModel.systemTrayUsesMenuOnPrimary(menuOnlyItem), true,
                      "explicit menu-only SNI items keep the generic menu behavior")
        })

        Test.runCase("system tray participates in the ordered layout and reserves app capacity", function() {
            var order = ["applications", "systemTray", "keyboard", "updates", "gmail"]
            var widths = { applications: 100, systemTray: 74, keyboard: 20, updates: 30, gmail: 40 }
            var progress = { applications: 1, systemTray: 1, keyboard: 1, updates: 1, gmail: 1 }
            var layout = BarModel.barWidgetLayout(order, widths, progress)
            Test.same(layout.positions.systemTray, 113,
                      "the tray follows the application group with the ordinary inter-widget gap")
            Test.same(layout.positions.keyboard, 200,
                      "keyboard follows the complete tray group")
            Test.same(layout.totalWidth, 316,
                      "the ordered Bar includes tray width and all inter-widget gaps")
            Test.check(BarModel.applicationSlotsForBarWidgetOrder(1366,
                { systemTray: 74, keyboard: 20, updates: 30, gmail: 40 }, order, progress) <
                BarModel.applicationSlotsForBarWidgetOrder(1366,
                { keyboard: 20, updates: 30, gmail: 40 }, ["applications", "keyboard", "updates", "gmail"],
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 }),
                "visible tray icons reserve horizontal capacity before app overflow is calculated")
            Test.same(BarModel.barWidgetCrossSize({ systemTray: 24 }, { systemTray: 1 }), 24,
                      "tray icon height contributes to automatic Bar cross-axis sizing")
        })

        Test.runCase("system tray can be reordered without losing the application divider", function() {
            var layout = BarModel.barWidgetLayout(["gmail", "systemTray", "applications", "separator-7", "keyboard", "updates"],
                { applications: 100, systemTray: 48, keyboard: 20, updates: 30, gmail: 40 },
                { applications: 1, systemTray: 1, keyboard: 1, updates: 1, gmail: 1 })
            Test.same(layout.positions.systemTray, 53,
                      "the tray can move independently within the saved widget order")
            Test.same(layout.dividerPositions["separator-7"], 221,
                      "the standalone separator is centered in its 15px slot immediately after the app group")
        })

        Test.runCase("system tray has its own separator from status indicators", function() {
            var layout = BarModel.barWidgetLayout(
                ["applications", "separator-1", "systemTray", "separator-2", "keyboard", "updates", "gmail"],
                { applications: 100, systemTray: 48, keyboard: 20, updates: 30, gmail: 40 },
                { applications: 1, systemTray: 1, keyboard: 1, updates: 1, gmail: 1 })
            Test.check(layout.dividerPositions["separator-1"] !== undefined,
                      "the application separator is an independent ordered item before the tray")
            Test.check(layout.dividerPositions["separator-2"] !== undefined,
                      "the tray gets a second independent separator before status indicators")
            Test.same(layout.dividerPositions["separator-2"], 170,
                      "the tray separator is centered after the tray")

            var onlyTwoGroups = BarModel.barWidgetLayout(
                ["applications", "separator-1", "systemTray"], { applications: 100, systemTray: 48 },
                { applications: 1, systemTray: 1 })
            Test.check(onlyTwoGroups.dividerPositions["separator-1"] !== undefined,
                      "the shared application/tray boundary remains visible")
            Test.same(Object.keys(onlyTwoGroups.dividerPositions).length, 1,
                      "a shared boundary is drawn only once")

            var trayHidden = BarModel.barWidgetLayout(
                ["applications", "separator-1", "systemTray", "separator-2", "keyboard"],
                { applications: 100, systemTray: 48, keyboard: 20 },
                { applications: 1, systemTray: 0, keyboard: 1 })
            Test.same(trayHidden.visibleOrder.indexOf("separator-2"), 2,
                      "the tray separator relocates to the boundary between the remaining visible groups")
        })

        Test.runCase("custom widget output limits count UTF-8 bytes", function() {
            Test.same(CustomBarOutput.utf8ByteLength("plain ASCII"), 11,
                      "ASCII output consumes one byte per character")
            Test.same(CustomBarOutput.utf8ByteLength("é"), 2,
                      "two-byte UTF-8 characters are counted by encoded size")
            Test.same(CustomBarOutput.utf8ByteLength("😀"), 4,
                      "supplementary Unicode characters consume four UTF-8 bytes")
        })

        Test.runCase("custom widget output accepts chunks up to the exact byte limit", function() {
            var first = CustomBarOutput.appendChunk("", "Aé", 0, 7)
            Test.same(first.accepted, true, "the first UTF-8 chunk fits the byte budget")
            Test.same(first.bytes, 3, "the cumulative byte count includes multibyte content")
            var second = CustomBarOutput.appendChunk(first.text, "😀", first.bytes, 7)
            Test.same(second.accepted, true, "a chunk that reaches the exact limit is accepted")
            Test.same(second.bytes, 7, "the accepted output never exceeds the configured budget")
            Test.same(second.text, "Aé😀", "accepted chunks preserve their original JSON text")
        })

        Test.runCase("custom widget output rejects oversized and invalid Unicode chunks before appending", function() {
            var first = CustomBarOutput.appendChunk("", "abc", 0, 4)
            var oversized = CustomBarOutput.appendChunk(first.text, "é", first.bytes, 4)
            Test.same(oversized.accepted, false, "a chunk that would cross the byte limit is rejected")
            Test.same(oversized.error, "output_limit", "oversized output reports the output-limit failure")
            Test.same(oversized.text, "abc", "rejected data is never appended to the retained buffer")
            Test.same(oversized.bytes, 3, "rejected data does not increase the retained byte count")
            var invalid = CustomBarOutput.appendChunk("", "\uD800", 0, 256)
            Test.same(invalid.accepted, false, "invalid Unicode is rejected without buffering")
            Test.same(invalid.error, "invalid_unicode", "invalid Unicode preserves the existing error classification")
        })

        Test.finish("bar-running-apps", 74)
    }
}
