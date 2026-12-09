import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsResetVisibility.js" as ResetVisibility
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsMetadata.js" as Metadata
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: widgetSource; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }

    // Mirrors the production reactive bridge: save/reset bindings observe a
    // scalar QML revision while the sparse comparison remains in the JS helper.
    QtObject {
        id: reactiveOwner
        property string activeProfile: "Work"
        property var profiles: ({ Work: {} })
        property var colorNames: []
        property var resetOverrides: ({})
        property int resetOverridesRevision: 0
        onResetOverridesChanged: resetOverridesRevision++
        function hasChanges(scope) {
            var revision = resetOverridesRevision
            return revision >= 0 && ResetVisibility.hasResetChanges(
                reactiveOwner, activeProfile, profiles, colorNames, scope)
        }
    }
    QtObject {
        id: reactiveActionBindings
        property string pageScope: "clock"
        property bool pageSaveVisible: reactiveOwner.hasChanges(pageScope)
        property bool globalSaveVisible: reactiveOwner.hasChanges("all")
        property bool pageResetVisible: reactiveOwner.hasChanges(pageScope)
    }

    Component.onCompleted: {
        Test.begin()
        var owner = {
            activeProfile: "Work",
            profiles: { Work: {} },
            resetOverrides: {},
            moduleNames: Metadata.moduleNames,
            moduleOverviewNames: Metadata.moduleOverviewNames,
            colorNames: ["accent", "settingsBackground", "settingsBorder"]
        }
        function has(scope, argument) {
            return ResetVisibility.hasResetChanges(owner, owner.activeProfile, owner.profiles,
                                                   owner.colorNames, scope, argument)
        }
        function withOverrides(value) { owner.resetOverrides = value }

        Test.runCase("Settings delegates reset visibility to the production helper", function() {
            Test.check(settingsSource.text().indexOf(
                "SettingsResetVisibility.hasResetChanges(root, activeProfile, profiles, colorNames, scope, argument)") >= 0,
                "Settings.qml delegates to the tested reset visibility implementation")
            Test.check(settingsSource.text().indexOf(
                "property var resetOverridesSnapshotProbe: root.loaded") >= 0,
                "Settings.qml watches the complete persisted snapshot, not just editor save callbacks")
            Test.check(settingsSource.text().indexOf(
                "SettingsPersistence.refreshResetOverridesCache(root, Config)") >= 0,
                "snapshot changes rebuild the shared sparse profile diff")
        })

        Test.runCase("Live snapshot refresh exposes edits without relying on editor save callbacks", function() {
            var liveConfig = { fontSize: 12 }
            var liveOwner = {
                activeProfile: "Work",
                profiles: { Work: { fontSize: 12 } },
                profileDefaults: { fontSize: 12 },
                profileStorageFormat: "sparse-v1",
                customThemes: ({}),
                moduleNames: [], colorNames: [],
                resetOverrides: ({}),
                snapshotObject: function() { return { fontSize: liveConfig.fontSize } },
                expandedProfileData: function() { return { fontSize: 12 } }
            }
            Test.same(ResetVisibility.hasResetChanges(liveOwner, "Work", liveOwner.profiles, [], "all"), false,
                      "clean active profile begins without shared actions")
            liveConfig.fontSize = 18
            Persistence.refreshResetOverridesCache(liveOwner, liveConfig)
            Test.same(liveOwner.resetOverrides.fontSize, 18,
                      "the non-writing refresh computes the current sparse difference")
            Test.same(ResetVisibility.hasResetChanges(liveOwner, "Work", liveOwner.profiles, [], "all"), true,
                      "the shared dirty state becomes visible without calling save()")
            liveConfig.fontSize = 12
            Persistence.refreshResetOverridesCache(liveOwner, liveConfig)
            Test.same(ResetVisibility.hasResetChanges(liveOwner, "Work", liveOwner.profiles, [], "all"), false,
                      "returning to the profile baseline clears the shared dirty state")
        })

        Test.runCase("Shared Save/Reset bindings react when sparse overrides are replaced", function() {
            reactiveOwner.resetOverrides = ({})
            Test.same(reactiveActionBindings.pageSaveVisible, false, "page Save begins hidden without profile overrides")
            Test.same(reactiveActionBindings.globalSaveVisible, false, "Save All begins hidden without profile overrides")
            reactiveOwner.resetOverrides = ({ clockTimeOffsetX: 9 })
            Test.same(reactiveActionBindings.pageSaveVisible, true, "page Save reacts to a live clock edit")
            Test.same(reactiveActionBindings.pageResetVisible, true, "page Reset reacts to a live clock edit")
            Test.same(reactiveActionBindings.globalSaveVisible, true, "Save All reacts to a live edit in any page")
            reactiveOwner.resetOverrides = ({})
            Test.same(reactiveActionBindings.pageSaveVisible, false, "page Save hides after the sparse cache returns to baseline")
            Test.same(reactiveActionBindings.globalSaveVisible, false, "Save All hides after the sparse cache returns to baseline")
            reactiveActionBindings.pageScope = "player"
            reactiveOwner.resetOverrides = ({ playerFont: "Custom Font" })
            Test.same(reactiveActionBindings.pageSaveVisible, true, "the same shared binding reacts on another page")
            Test.same(reactiveActionBindings.pageResetVisible, true, "the shared Reset binding is not tied to Clock fields")
        })

        Test.runCase("Settings window refreshes profile dirty state while visible", function() {
            Test.check(widgetSource.text().indexOf("property bool profileDirtyMonitoringEnabled: false") >= 0,
                       "SettingsWidget exposes an explicit visibility gate for dirty-state polling")
            Test.check(widgetSource.text().indexOf("interval: 350") >= 0,
                       "the shared profile diff has a bounded refresh interval")
            Test.check(widgetSource.text().indexOf("running: root.profileDirtyMonitoringEnabled && root.settings && root.settings.loaded") >= 0,
                       "polling is limited to the open Settings window")
            Test.check(widgetSource.text().indexOf("root.settings.refreshResetOverridesNow()") >= 0,
                       "the polling fallback refreshes the canonical sparse profile diff")
            Test.check(shellSource.text().indexOf("profileDirtyMonitoringEnabled: shell.settingsVisible") >= 0,
                       "shell visibility is passed to the cached SettingsWidget")
            Test.check(settingsSource.text().indexOf("function refreshResetOverridesNow()") >= 0,
                       "Settings exposes the non-writing live profile diff refresh")
        })

        Test.runCase("Save All detects any persisted profile difference", function() {
            withOverrides({ futureSectionSetting: 17 })
            Test.same(has("all"), true,
                      "a newly added persisted key enables Save All without updating a scope registry")
            withOverrides({ futureSectionMap: { nestedSetting: true } })
            Test.same(has("all"), true,
                      "a nested future setting enables Save All")
            withOverrides({ futureSectionMap: {} })
            Test.same(has("all"), false,
                      "empty nested maps do not create false dirty state")
        })

        Test.runCase("Clock typography changes enable page, module and all-profile actions", function() {
            var clockKeys = ["clockTimeOffsetX", "clockDateOffsetY", "clockWeekdayOffsetX", "clockWeekdayOffsetY"]
            for (var i = 0; i < clockKeys.length; ++i) {
                var overrides = {}
                overrides[clockKeys[i]] = 7
                withOverrides(overrides)
                Test.same(has("clock"), true, clockKeys[i] + " enables Clock page Save/Reset")
                Test.same(has("module", "time"), true, clockKeys[i] + " enables Clock module Save/Reset")
                Test.same(has("all"), true, clockKeys[i] + " enables Save All")
            }
        })

        Test.runCase("Clock text edits populate the shared Save All, page Save and Reset state", function() {
            var defaults = {
                clockFont: "", clockFontSize: 55, clockTimeColor: "",
                clockTimeOffsetX: 0, clockTimeOffsetY: 0,
                clockDateFont: "", clockDateFontSize: 25, clockDateColor: "",
                clockDateOffsetX: 0, clockDateOffsetY: 0,
                clockWeekdayFont: "Ubuntu", clockWeekdayFontSize: 15, clockWeekdayColor: "",
                clockWeekdayOffsetX: 0, clockWeekdayOffsetY: 0
            }
            var current = JSON.parse(JSON.stringify(defaults))
            current.clockDateOffsetX = 13
            current.clockWeekdayOffsetY = -8
            var clockOwner = {
                activeProfile: "Work", profiles: { Work: {} },
                profileDefaults: JSON.parse(JSON.stringify(defaults)),
                profileStorageFormat: "sparse-v1", customThemes: ({}), weatherToken: "",
                resetOverrides: ({}),
                snapshotObject: function() { return JSON.parse(JSON.stringify(current)) },
                expandedProfileData: function(name) { return JSON.parse(JSON.stringify(defaults)) }
            }
            var payload = Persistence.payloadObject(clockOwner, {
                settingsNavigationCollapsedGroups: { appearance: false, modules: false, launcher: false, notifications: false, general: false },
                settingsLastActivePageId: "time"
            })
            Persistence.updateResetOverridesCache(clockOwner, payload.profileOverrides)
            Test.same(payload.profileOverrides.clockDateOffsetX, 13, "Clock X edit is included in the real persistence diff")
            Test.same(payload.profileOverrides.clockWeekdayOffsetY, -8, "weekday Y edit is included in the real persistence diff")
            Test.same(ResetVisibility.hasResetChanges(clockOwner, "Work", clockOwner.profiles, [], "clock"), true,
                      "the page-level Save and Reset actions become visible after an edit")
            Test.same(ResetVisibility.hasResetChanges(clockOwner, "Work", clockOwner.profiles, [], "all"), true,
                      "the global Save All action becomes visible after an edit")
            Test.same(Profiles.profileSavePathMatches(clockOwner, "clock", null, ["clockDateOffsetX"]), true,
                      "the page-level Save action includes the date X path")
            Test.same(Profiles.profileSavePathMatches(clockOwner, "clock", null, ["clockWeekdayOffsetY"]), true,
                      "the page-level Save action includes the weekday Y path")
        })

        Test.runCase("module and Settings-window reset scopes stay independent", function() {
            withOverrides({ moduleBlurEnabled: { settings: true } })
            Test.same(has("modules"), false, "module-list reset stays hidden for Settings-window blur alone")
            Test.same(has("settingsWindow"), true, "Settings-window reset detects its blur override")
            Test.same(has("all"), true, "reset-all includes Settings-window blur")
            withOverrides({ moduleBlurEnabled: { launcher: true } })
            Test.same(has("modules"), true, "module-list reset includes launcher module blur")
            Test.same(has("module", "launcher"), true, "launcher module reset detects launcher blur")
            withOverrides({ modules: { time: false }, moduleBlurEnabled: { settings: true } })
            Test.same(has("modules"), true, "a resettable module override keeps module-list Reset visible")
        })

        Test.runCase("nested palette colors and theme identity use the correct page scopes", function() {
            withOverrides({ colors: { settingsBackground: "#111111" } })
            Test.same(has("settingsWindow"), true, "Settings-window reset detects nested background color")
            Test.same(has("all"), true, "reset-all includes nested Settings-window background color")
            withOverrides({ colors: { settingsBorder: "#222222" } })
            Test.same(has("settingsWindow"), true, "Settings-window reset detects nested border color")
            withOverrides({ colors: { accent: "#123456" } })
            Test.same(has("settingsWindow"), false, "unrelated palette color does not enable Settings-window Reset")
            withOverrides({ colors: { topAppsCpuBarColor: "#123456" } })
            Test.same(has("cpu"), true, "CPU/RAM reset detects nested Top Apps CPU bar color")
            Test.same(has("module", "cpu"), false, "Top Apps palette does not mark CPU widget row")
            Test.same(has("all"), true, "reset-all includes Top Apps palette overrides")
            withOverrides({ colors: { topAppsRamBarTrackColor: "#654321" } })
            Test.same(has("cpu"), true, "CPU/RAM reset detects inactive RAM track color")
            withOverrides({ colors: { accent: "#abcdef" } })
            Test.same(has("cpu"), false, "unrelated theme color does not enable CPU/RAM Reset")
            withOverrides({ activeTheme: "Alternate Theme" })
            Test.same(has("themes"), true, "theme scope detects activeTheme identity changes")
            Test.same(has("all"), true, "reset-all detects activeTheme identity changes")
            withOverrides({ colors: { accent: "#123456" } })
            Test.same(has("themes"), true, "theme-level reset detects any palette color override")
        })

        Test.runCase("module rows exclude settings owned by sibling reset scopes", function() {
            withOverrides({ timerWheelStep: 3 })
            Test.same(has("module", "time"), false, "clock row does not claim timer settings")
            Test.same(has("module", "timer"), true, "timer row detects timer-prefixed settings")
            withOverrides({ animationTimerVisibilityStyle: "slide" })
            Test.same(has("module", "timer"), false, "timer row excludes timer animation settings it does not reset")
            Test.same(has("timer"), true, "Timer page reset includes animationTimer settings")
            withOverrides({ animationTimerOptionsVisibilityStyle: "slideUp" })
            Test.same(has("module", "timer"), false, "timer row excludes options-popup animation")
            Test.same(has("timer"), true, "Timer page reset includes options-popup animation")
            withOverrides({ topAppsProcessNameFontSize: 13 })
            Test.same(has("module", "cpu"), false, "CPU row excludes Top Apps-only settings")
            Test.same(has("module", "topAppsCpu"), true, "Top Apps CPU row detects its configuration")
            Test.same(has("cpu"), true, "CPU/RAM page reset includes Top Apps subsettings")
            withOverrides({ cpuGraphMode: "bars" })
            Test.same(has("module", "cpu"), false, "CPU row excludes graph-mode-only setting")
            Test.same(has("module", "cpuGraph"), true, "CPU Graph row detects graph mode")
            Test.same(has("cpu"), true, "CPU/RAM page reset detects graph mode")
            withOverrides({ cpuGraphBarWidth: 4 })
            Test.same(has("module", "cpu"), true, "CPU row also restores shared graph bar width")
            Test.same(has("module", "cpuGraph"), true, "CPU Graph row restores shared graph bar width")
        })

        Test.runCase("representative page scopes and empty states stay consistent", function() {
            var scopeSamples = [
                ["general", { fontSize: 15 }], ["timer", { timerWheelStep: 3 }],
                ["player", { playerFont: "Custom Font" }], ["weather", { weatherIconSize: 34 }],
                ["cava", { cavaBars: 32 }], ["cpu", { topAppsProcessValueFontSize: 12 }],
                ["network", { networkTopPadding: 9 }], ["volume", { volumeMainRowHeight: 22 }],
                ["calendar", { calendarDayFontSize: 12 }], ["mopidy", { mopidyHideTopPanel: true }],
                ["launcher", { launcherTitleText: "Run" }],
                ["settingsWindow", { settingsNavigationOrder: { groupOrder: ["general"], pagesByGroup: { general: ["general"] } } }],
                ["notifications", { notificationsHistoryLimit: 30 }], ["modules", { modules: { time: false } }]
            ]
            for (var i = 0; i < scopeSamples.length; ++i) {
                withOverrides(scopeSamples[i][1])
                Test.same(has(scopeSamples[i][0]), true, scopeSamples[i][0] + " detects a representative override")
                Test.same(has("all"), true, "reset-all includes " + scopeSamples[i][0] + " override")
            }
            withOverrides({ settingsTabLabels: { general: "Workspace" } })
            Test.same(has("settingsWindow"), true, "Settings-window Reset includes custom tab labels")
            withOverrides({})
            Test.same(has("settingsWindow"), false, "Settings-window Reset stays hidden with no relevant overrides")
            Test.same(has("all"), false, "reset-all stays hidden when sparse overrides are empty")
        })

        Test.finish("settings-reset-visibility", 11)
    }
}
