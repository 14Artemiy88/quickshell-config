import Quickshell
import QtQml
import "../lib/TestAssertions.js" as Test
import "../../../js/bar/BarModel.js" as BarModel
import "../../../js/bar/BarSettings.js" as BarSettings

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
            Test.deepSame(result[0], { appId: "org.mozilla.firefox", count: 2, active: true },
                          "group parent contributes its child-window count and aggregated active state")
            Test.deepSame(result[1], { appId: "org.kde.konsole", count: 1, active: false },
                          "a standalone window remains one application entry")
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

        Test.runCase("Telegram icon lookup uses exact app and launcher desktop IDs", function() {
            var candidates = BarModel.plasmaDesktopEntryCandidates(
                "org.telegram.desktop", "applications:org.telegram.desktop.desktop?icon=telegram")
            Test.deepSame(candidates, ["org.telegram.desktop", "org.telegram.desktop.desktop"],
                          "exact lookup tries the native KService ID and its desktop-file form without fuzzy guessing")
            Test.same(candidates.indexOf("org.telegram"), -1,
                      "the Telegram app ID is never truncated to an unrelated fuzzy-search term")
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

        Test.runCase("updates indicator Glyph settings keep their default and normalize presentation", function() {
            var defaults = BarSettings.defaults()
            Test.same(defaults.updatesIcon, "↑", "updates indicator keeps its familiar default arrow")
            Test.same(defaults.updatesIconEnabled, true, "updates glyph remains enabled by default")
            Test.same(defaults.updatesIconSize, 15, "updates glyph keeps its current visual size by default")
            var options = BarSettings.normalize({ updatesIcon: "  ⟳\n", updatesIconEnabled: false,
                updatesIconSize: 80, updatesIconColor: "#12ab34", updatesIconX: -99, updatesIconY: 99 })
            Test.same(options.updatesIcon, "⟳", "custom updates Glyph is trimmed and control characters are removed")
            Test.same(options.updatesIconEnabled, false, "the Glyph can be hidden independently of the update count")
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
            var layout = BarModel.barWidgetLayout(["applications", "keyboard", "updates", "gmail"],
                { applications: 0, keyboard: 22, updates: 22, gmail: 22 },
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 })
            Test.deepSame(layout.visibleOrder, ["applications", "keyboard", "updates", "gmail"],
                          "the saved order is reused as the vertical stack order")
            Test.same(layout.positions.applications, 0, "the first vertical widget begins at the top axis origin")
            Test.same(layout.positions.keyboard, 21, "the app divider gap remains between the first two items")
            Test.same(layout.positions.updates, 56, "later status widgets follow in vertical order")
            Test.same(layout.positions.gmail, 91, "Gmail follows the preceding status widgets")
            Test.same(layout.totalWidth, 113, "the complete vertical stack length includes gaps and all widget heights")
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

        Test.runCase("Bar widget order defaults to the established left-to-right arrangement", function() {
            var options = BarSettings.normalize({})
            Test.deepSame(options.widgetOrder, ["applications", "keyboard", "updates", "gmail"],
                          "legacy profiles keep the familiar application, keyboard, updates, Gmail order")
        })

        Test.runCase("Bar widget order removes invalid and duplicate IDs while retaining every widget", function() {
            var options = BarSettings.normalize({ widgetOrder: ["gmail", "unknown", "applications", "gmail"] })
            Test.deepSame(options.widgetOrder, ["gmail", "applications", "keyboard", "updates"],
                          "profile normalization retains valid order and appends missing widgets once")
            Test.same(BarSettings.isDefaultValue("widgetOrder", ["applications", "keyboard", "updates", "gmail"]), true,
                      "the established default order is omitted from sparse profile storage")
            Test.same(BarSettings.isDefaultValue("widgetOrder", options.widgetOrder), false,
                      "a custom order is retained in the active profile")
            var stored = BarSettings.withValue({}, "widgetOrder", options.widgetOrder)
            Test.deepSame(stored.widgetOrder, options.widgetOrder,
                          "the general Bar profile setter persists the custom widget order")
        })

        Test.runCase("Bar layout places all four widgets in the configured order", function() {
            var layout = BarModel.barWidgetLayout(["applications", "keyboard", "updates", "gmail"],
                { applications: 100, keyboard: 20, updates: 30, gmail: 40 },
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 })
            Test.same(layout.positions.applications, 0, "the app strip starts the default arrangement")
            Test.same(layout.positions.keyboard, 121, "keyboard follows the app strip and its divider gap")
            Test.same(layout.positions.updates, 154, "updates follow keyboard with a status-widget gap")
            Test.same(layout.positions.gmail, 197, "Gmail follows updates with a status-widget gap")
            Test.same(layout.totalWidth, 237, "total width includes all three animated inter-widget gaps")
            Test.same(layout.divider.x, 110, "the app divider remains centered in the apps-to-status gap")
        })

        Test.runCase("Bar layout moves the app divider before the app strip when apps are last", function() {
            var layout = BarModel.barWidgetLayout(["gmail", "updates", "keyboard", "applications"],
                { applications: 100, keyboard: 20, updates: 30, gmail: 40 },
                { applications: 1, keyboard: 1, updates: 1, gmail: 1 })
            Test.same(layout.positions.gmail, 0, "Gmail can be the leftmost widget")
            Test.same(layout.positions.updates, 53, "updates follow Gmail in the selected order")
            Test.same(layout.positions.keyboard, 96, "keyboard follows updates in the selected order")
            Test.same(layout.positions.applications, 137, "the app strip can be the rightmost widget")
            Test.same(layout.divider.x, 126, "the divider moves to the preceding app boundary")
        })

        Test.runCase("Bar divider moves to the visible side when the next reordered widget is hidden", function() {
            var layout = BarModel.barWidgetLayout(["keyboard", "applications", "updates", "gmail"],
                { applications: 100, keyboard: 20, updates: 0, gmail: 40 },
                { applications: 1, keyboard: 1, updates: 0, gmail: 1 })
            Test.same(layout.divider.visible, true, "the app group keeps a divider against a visible neighbour")
            Test.deepSame(layout.visibleOrder, ["keyboard", "applications", "gmail"],
                          "a hidden updates widget collapses out and the next visible status group follows the app strip")
            Test.same(layout.divider.x, 143, "the divider stays after the app strip beside the next visible widget")
            Test.same(layout.gaps[0].width, 13, "the preceding status group keeps its ordinary gap")
            Test.same(layout.gaps[1].width, 21, "the active app boundary keeps the full divider gap")
        })

        Test.runCase("Bar widget gaps follow neighbouring visibility progress", function() {
            var layout = BarModel.barWidgetLayout(["applications", "keyboard", "updates", "gmail"],
                { applications: 100, keyboard: 10, updates: 0, gmail: 40 },
                { applications: 1, keyboard: 0.5, updates: 0, gmail: 1 })
            Test.same(layout.gaps[0].width, 10.5, "the app-to-keyboard gap follows both widgets' progress")
            Test.same(layout.gaps.length, 2, "the hidden updates widget collapses out of the visual sequence")
            Test.same(layout.gaps[1].width, 6.5, "the remaining keyboard-to-Gmail gap follows both visible neighbours")
            Test.same(layout.totalWidth, 167, "the ordered row shrinks with the animated widgets and retained neighbours")
        })

        Test.runCase("Bar app capacity reserves the status widgets in any configured order", function() {
            var widths = { keyboard: 20, updates: 30, gmail: 40 }
            var progress = { applications: 1, keyboard: 1, updates: 1, gmail: 1 }
            Test.same(BarModel.applicationSlotsForBarWidgetOrder(1366, widths,
                ["applications", "keyboard", "updates", "gmail"], progress), 25,
                "the default arrangement reserves the full status cluster and app divider")
            Test.same(BarModel.applicationSlotsForBarWidgetOrder(1366, widths,
                ["gmail", "updates", "keyboard", "applications"], progress), 25,
                "reordering does not change the space reserved for visible widgets")
        })

        Test.finish("bar-running-apps", 47)
    }
}
