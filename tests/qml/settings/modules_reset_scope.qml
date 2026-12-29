import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsResetVisibility.js" as ResetVisibility
import "../../../js/settings/SettingsResets.js" as Resets
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsMetadata.js" as Metadata
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: modulesSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: resetVisibilitySource; path: Qt.resolvedUrl("../../../js/settings/SettingsResetVisibility.js"); blockLoading: true; printErrors: false }
    FileView { id: scopeRegistrySource; path: Qt.resolvedUrl("../../../js/settings/SettingsScopeRegistry.js"); blockLoading: true; printErrors: false }
    FileView { id: resetFunctionsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }

    function makeOwner(profile) {
        return {
            activeProfile: "Work",
            profiles: { Work: profile },
            expandedProfileData: function() { return profile },
            defaultConfig: { launcherEnabled: true, launcherWidth: 720, launcherHeight: 640, notificationsCardWidth: 380 },
            defaultModules: { cava: true, notifications: true, dashboard: true, powerWindow: true },
            moduleNames: ["cava", "notifications", "dashboard", "powerWindow"],
            defaultGeometry: { cava: [330, 588, 300, 80], notifications: [-999999, 16, 380, 0], launcher: [-999999, -999999, 720, 640], dashboard: [-999999, -999999, 560, 0], powerWindow: [-999999, -999999, 560, 0] },
            defaultModuleFrames: { cava: true, notifications: true, dashboard: true, launcher: true, powerWindow: true },
            defaultModuleBackgrounds: { cava: true, notifications: true, dashboard: true, launcher: true, powerWindow: true },
            defaultModuleBlurEnabled: { cava: false, notifications: false, dashboard: false, launcher: false, powerWindow: false, settings: false },
            defaultModuleMonitors: {},
            moduleOverviewNames: ["cava", "notifications", "dashboard", "powerWindow", "launcher"],
            geometry: {}, moduleFrames: {}, moduleBackgrounds: {}, moduleBlurEnabled: {}, moduleMonitors: {},
            resetOverrides: {},
            saveCount: 0,
            save: function() { this.saveCount++ },
            resetUnavailable: function(message) { throw new Error(message) }
        }
    }

    function has(owner, scope, argument) {
        return ResetVisibility.hasResetChanges(owner, owner.activeProfile, owner.profiles, [], scope, argument)
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("CAVA page edits do not light a Modules-row Reset", function() {
            var owner = makeOwner({})
            owner.resetOverrides = { cavaBars: 42, cavaFramerate: 60, animationCavaMorphDuration: 500 }
            Test.same(has(owner, "cava"), true, "CAVA page keeps its own dirty state")
            Test.same(has(owner, "module", "cava"), true, "legacy full CAVA module scope remains available to Save")
            Test.same(has(owner, "moduleRow", "cava"), false, "CAVA row Reset ignores dedicated CAVA-page settings")
            Test.same(has(owner, "modules"), false, "Modules page Reset ignores dedicated CAVA-page settings")
        })

        Test.runCase("module row Reset follows every visible row control", function() {
            var owner = makeOwner({})
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            var mapRoots = ["moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]
            for (var i = 0; i < Metadata.moduleOverviewNames.length; ++i) {
                var name = Metadata.moduleOverviewNames[i]
                if (name !== "launcher") {
                    owner.resetOverrides = { modules: (function() { var value = {}; value[name] = false; return value })() }
                    Test.same(has(owner, "moduleRow", name), true, name + " enablement enables its row Reset")
                } else {
                    owner.resetOverrides = { launcherEnabled: false }
                    Test.same(has(owner, "moduleRow", name), true, "Launcher enablement enables its row Reset")
                    owner.resetOverrides = { launcherWidth: 900 }
                    Test.same(has(owner, "moduleRow", name), true, "Launcher width enables its row Reset")
                    owner.resetOverrides = { launcherHeight: 800 }
                    Test.same(has(owner, "moduleRow", name), true, "Launcher height enables its row Reset")
                }
                for (var j = 0; j < mapRoots.length; ++j) {
                    var override = {}
                    var nested = {}
                    nested[name] = mapRoots[j] === "geometry" ? [10, 20, 300, 80] : true
                    override[mapRoots[j]] = nested
                    owner.resetOverrides = override
                    Test.same(has(owner, "moduleRow", name), true,
                        name + " row tracks " + mapRoots[j] + " overview control")
                }
            }
            owner.resetOverrides = { cavaBars: 42, calendarNoteMarkerStyle: "dot", playerArtworkMode: "mpris" }
            Test.same(has(owner, "moduleRow", "cava"), false, "CAVA page settings do not enable CAVA row Reset")
            Test.same(has(owner, "moduleRow", "calendar"), false, "Calendar page settings do not enable Calendar row Reset")
            Test.same(has(owner, "moduleRow", "player"), false, "Player page settings do not enable Player row Reset")
        })

        Test.runCase("other module-page edits do not light their Modules-row Reset", function() {
            var owner = makeOwner({})
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            var detailCases = [
                ["time", { clockFormat: "24h" }],
                ["calendar", { calendarNoteMarkerStyle: "dot" }],
                ["cpu", { cpuUpdateInterval: 750 }],
                ["cpuGraph", { cpuGraphMode: "history" }],
                ["topAppsCpu", { topAppsRowSpacing: 5 }],
                ["topAppsRam", { topAppsRowSpacing: 6 }],
                ["networkStat", { networkSpacing: 8 }],
                ["weatherNow", { weatherUnits: "imperial" }],
                ["weatherHourly", { weatherForecastHours: 18 }],
                ["weatherDaily", { weatherForecastDays: 10 }],
                ["timer", { timerPresetDefaults: { work: 30 } }],
                ["volumes", { volumeHorizontalPadding: 12 }],
                ["player", { playerArtworkMode: "mpris" }],
                ["mopidy", { mopidyReconnectInterval: 3000 }],
                ["cava", { cavaBars: 48 }],
                ["networks", { networksAlwaysVisible: true }],
                ["notifications", { notificationsBodyFont: "Noto Sans", notificationsDefaultTimeout: 9000 }],
                ["dashboard", { dashboardCardSizes: { today: "expanded" } }],
                ["powerWindow", { animationPowerWindowVisibilityDuration: 420 }]
            ]
            for (var i = 0; i < detailCases.length; ++i) {
                owner.resetOverrides = detailCases[i][1]
                Test.same(has(owner, "moduleRow", detailCases[i][0]), false,
                    detailCases[i][0] + " detail preferences do not light its overview-row Reset")
                Test.same(has(owner, detailCases[i][0] === "powerWindow" ? "powerWindow" : "module", detailCases[i][0]), true,
                    detailCases[i][0] + " own settings scope still detects its detail preference")
                Test.same(has(owner, "modules"), false,
                    detailCases[i][0] + " detail preferences do not light Modules page Reset")
            }
        })

        Test.runCase("Launcher row scope includes its overview controls but excludes Launcher page preferences", function() {
            var owner = makeOwner({})
            owner.resetOverrides = { launcherSearchFontSize: 18, launcherWallpaperDirectory: "/wallpapers" }
            Test.same(has(owner, "moduleRow", "launcher"), false, "Launcher preferences do not light the overview row Reset")
            owner.resetOverrides = { launcherEnabled: false }
            Test.same(has(owner, "moduleRow", "launcher"), true, "Launcher enablement lights the row Reset")
            owner.resetOverrides = { launcherWidth: 900 }
            Test.same(has(owner, "modules"), true, "Launcher width participates in the page-level Modules Reset")
        })

        Test.runCase("CAVA row Reset restores overview controls without touching CAVA page preferences", function() {
            var profile = {
                modules: { cava: true },
                geometry: { cava: [330, 588, 300, 80] },
                moduleFrames: { cava: true },
                moduleBackgrounds: { cava: false },
                moduleBlurEnabled: { cava: false },
                moduleMonitors: { cava: "DP-2" },
                cavaBars: 32
            }
            var owner = makeOwner(profile)
            owner.cava = false
            owner.geometry = { cava: [10, 20, 400, 120] }
            owner.moduleFrames = { cava: false }
            owner.moduleBackgrounds = { cava: true }
            owner.moduleBlurEnabled = { cava: true }
            owner.moduleMonitors = { cava: "DP-1" }
            var config = { cavaBars: 50 }

            Resets.resetModuleRow(owner, config, "cava")
            Test.same(owner.cava, true, "CAVA enabled state is restored")
            Test.deepSame(owner.geometry.cava, [330, 588, 300, 80], "CAVA geometry is restored")
            Test.same(owner.moduleFrames.cava, true, "CAVA frame flag is restored")
            Test.same(owner.moduleBackgrounds.cava, false, "CAVA background flag is restored")
            Test.same(owner.moduleBlurEnabled.cava, false, "CAVA blur flag is restored")
            Test.same(owner.moduleMonitors.cava, "DP-2", "CAVA monitor is restored")
            Test.same(config.cavaBars, 50, "CAVA page settings are deliberately left untouched")
            Test.same(owner.saveCount, 1, "row reset persists once")
        })

        Test.runCase("Launcher row Reset restores only enablement, dimensions and overview maps", function() {
            var profile = {
                launcherEnabled: true, launcherWidth: 720, launcherHeight: 640,
                geometry: { launcher: [-999999, -999999, 720, 640] },
                moduleFrames: { launcher: true }, moduleBackgrounds: { launcher: true },
                moduleBlurEnabled: { launcher: false }, moduleMonitors: {}
            }
            var owner = makeOwner(profile)
            owner.moduleFrames.launcher = false
            owner.moduleBackgrounds.launcher = false
            owner.moduleBlurEnabled.launcher = true
            owner.geometry.launcher = [10, 20, 900, 800]
            var config = { launcherEnabled: false, launcherWidth: 900, launcherHeight: 800, launcherTitleFontSize: 21 }

            Resets.resetModuleRow(owner, config, "launcher")
            Test.same(config.launcherEnabled, true, "Launcher enablement is restored")
            Test.same(config.launcherWidth, 720, "Launcher width is restored")
            Test.same(config.launcherHeight, 640, "Launcher height is restored")
            Test.deepSame(owner.geometry.launcher, [-999999, -999999, 720, 640], "Launcher position is restored")
            Test.same(owner.moduleFrames.launcher, true, "Launcher frame is restored")
            Test.same(owner.moduleBackgrounds.launcher, true, "Launcher background is restored")
            Test.same(owner.moduleBlurEnabled.launcher, false, "Launcher blur is restored")
            Test.same(config.launcherTitleFontSize, 21, "Launcher page preferences are left untouched")
        })

        Test.runCase("Modules page Reset restores Launcher overview fields and stays page-scoped", function() {
            var profile = {
                modules: { cava: true }, moduleFrames: { cava: true, launcher: true },
                moduleBackgrounds: { cava: true, launcher: true }, moduleBlurEnabled: { cava: false, launcher: false },
                moduleMonitors: {}, geometry: { cava: [330, 588, 300, 80], launcher: [-999999, -999999, 720, 640] },
                launcherEnabled: true, launcherWidth: 720, launcherHeight: 640
            }
            var owner = makeOwner(profile)
            owner.moduleNames = ["cava"]
            owner.moduleFrames = { cava: false, launcher: false }
            owner.moduleBackgrounds = { cava: false, launcher: false }
            owner.moduleBlurEnabled = { cava: true, launcher: true, settings: true }
            owner.geometry = { cava: [1, 2, 3, 4], launcher: [10, 20, 900, 800] }
            var config = { launcherEnabled: false, launcherWidth: 900, launcherHeight: 800, playerBlurEnabled: false, notificationsCardWidth: 380, cavaBars: 49 }

            Resets.resetModules(owner, config)
            Test.same(config.launcherEnabled, true, "page reset restores Launcher enablement")
            Test.same(config.launcherWidth, 720, "page reset restores Launcher width")
            Test.same(config.launcherHeight, 640, "page reset restores Launcher height")
            Test.same(owner.moduleFrames.launcher, true, "page reset restores Launcher frame")
            Test.same(owner.moduleBlurEnabled.settings, true, "page reset preserves Settings-window blur")
            Test.same(config.cavaBars, 49, "page reset does not replace CAVA page settings")
            Test.same(owner.saveCount, 1, "page reset persists once")
        })

        Test.runCase("Modules page Reset ignores fields owned by other pages", function() {
            var owner = makeOwner({})
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            owner.resetOverrides = {
                geometry: { timerOptions: [1, 2, 3, 4] },
                moduleBlurEnabled: { settings: true },
                cavaBars: 48,
                playerArtworkMode: "mpris",
                calendarNoteMarkerStyle: "dot"
            }
            Test.same(has(owner, "modules"), false, "page-specific settings and non-row geometry do not enable the Modules Reset")
            Test.same(has(owner, "moduleRow", "calendar"), false, "Calendar row Reset stays disabled for Calendar-page preferences")
            owner.resetOverrides = { geometry: { calendar: [10, 20, 300, 200] } }
            Test.same(has(owner, "modules"), true, "Calendar geometry is included because Calendar has a visible row")
            Test.same(has(owner, "moduleRow", "calendar"), true, "the Calendar row Reset follows its visible geometry controls")
            Test.same(has(owner, "moduleRow", "cpu"), false, "an unrelated row Reset stays disabled")

            var mapRoots = ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]
            for (var i = 0; i < Metadata.moduleOverviewNames.length; ++i) {
                var name = Metadata.moduleOverviewNames[i]
                for (var j = 0; j < mapRoots.length; ++j) {
                    var nested = {}
                    nested[name] = mapRoots[j] === "geometry" ? [10, 20, 300, 80] : true
                    var override = {}
                    override[mapRoots[j]] = nested
                    owner.resetOverrides = override
                    if (name === "launcher" && mapRoots[j] === "modules") {
                        Test.same(has(owner, "modules"), false, "Launcher state is stored outside the modules map")
                        Test.same(has(owner, "moduleRow", name), false, "Launcher row does not watch a nonexistent modules.launcher value")
                    } else {
                        Test.same(has(owner, "modules"), true, "page Reset detects " + mapRoots[j] + " for visible row " + name)
                        Test.same(has(owner, "moduleRow", name), true, "row Reset detects its own " + mapRoots[j] + " value for " + name)
                    }
                }
            }
            owner.resetOverrides = { notificationsCardWidth: 450 }
            Test.same(has(owner, "modules"), true, "Notifications card width enables Modules page Reset")
            Test.same(has(owner, "moduleRow", "notifications"), true, "Notifications width enables its row Reset")
            owner.resetOverrides = { moduleBlurEnabled: { settings: true } }
            Test.same(has(owner, "modules"), false, "Settings-window blur is outside Modules page Reset")
            owner.resetOverrides = { geometry: { timerOptions: [1, 2, 3, 4] } }
            Test.same(has(owner, "modules"), false, "Timer Options geometry is outside Modules page Reset")
        })

        Test.runCase("Modules page Reset restores every visible row and preserves non-overview state", function() {
            var profile = {
                modules: { cpu: false, mopidy: true, calendar: false },
                moduleFrames: { cava: false, player: true, calendar: false },
                moduleBackgrounds: { notifications: false, networkStat: true, calendar: false },
                moduleBlurEnabled: { player: true, cava: true, calendar: true, settings: false },
                moduleMonitors: { cava: "DP-2", launcher: "DP-3", calendar: "DP-9" },
                geometry: { cava: [10, 20, 320, 90], launcher: [40, 50, 800, 700], calendar: [1, 2, 3, 4], timerOptions: [5, 6, 7, 8] },
                launcherEnabled: false, launcherWidth: 840, launcherHeight: 720,
                notificationsCardWidth: 420
            }
            var owner = makeOwner(profile)
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            owner.defaultModules = Metadata.defaultModules
            owner.defaultGeometry = Metadata.defaultGeometry
            owner.defaultModuleFrames = Metadata.defaultModuleFrames
            owner.defaultModuleBackgrounds = Metadata.defaultModuleBackgrounds
            owner.defaultModuleBlurEnabled = Metadata.defaultModuleBlurEnabled
            owner.defaultModuleMonitors = Metadata.defaultModuleMonitors
            owner.geometry = JSON.parse(JSON.stringify(Metadata.defaultGeometry))
            owner.moduleFrames = Object.assign({}, Metadata.defaultModuleFrames)
            owner.moduleBackgrounds = Object.assign({}, Metadata.defaultModuleBackgrounds)
            owner.moduleBlurEnabled = Object.assign({}, Metadata.defaultModuleBlurEnabled, { settings: true })
            owner.moduleMonitors = { time: "OLD-1", cava: "OLD-2", launcher: "OLD-3", calendar: "OLD-4" }
            for (var i = 0; i < owner.moduleNames.length; ++i) {
                var name = owner.moduleNames[i]
                owner[name] = !Metadata.defaultModules[name]
                owner.moduleFrames[name] = !Metadata.defaultModuleFrames[name]
                owner.moduleBackgrounds[name] = !Metadata.defaultModuleBackgrounds[name]
                owner.moduleBlurEnabled[name] = !Metadata.defaultModuleBlurEnabled[name]
                owner.geometry[name] = [11, 22, 333, 44]
            }
            owner.calendar = false
            owner.moduleFrames.calendar = true
            owner.moduleBackgrounds.calendar = true
            owner.moduleBlurEnabled.calendar = false
            owner.moduleMonitors.calendar = "CURRENT-CALENDAR"
            owner.geometry.calendar = [91, 92, 93, 94]
            owner.geometry.timerOptions = [81, 82, 83, 84]
            owner.moduleFrames.launcher = false
            owner.moduleBackgrounds.launcher = false
            owner.moduleBlurEnabled.launcher = true
            owner.geometry.launcher = [70, 80, 900, 800]
            var config = {
                launcherEnabled: true, launcherWidth: 1000, launcherHeight: 900,
                notificationsCardWidth: 380, playerBlurEnabled: false,
                cavaBars: 49, playerArtworkMode: "current"
            }

            Resets.resetModules(owner, config)

            for (var j = 0; j < owner.moduleNames.length; ++j) {
                var rowName = owner.moduleNames[j]
                Test.same(owner[rowName], profile.modules[rowName] !== undefined
                    ? !!profile.modules[rowName] : !!Metadata.defaultModules[rowName], rowName + " enablement restored")
                Test.same(owner.moduleFrames[rowName], profile.moduleFrames[rowName] !== undefined
                    ? !!profile.moduleFrames[rowName] : !!Metadata.defaultModuleFrames[rowName], rowName + " frame restored")
                Test.same(owner.moduleBackgrounds[rowName], profile.moduleBackgrounds[rowName] !== undefined
                    ? !!profile.moduleBackgrounds[rowName] : !!Metadata.defaultModuleBackgrounds[rowName], rowName + " background restored")
                Test.same(owner.moduleBlurEnabled[rowName], profile.moduleBlurEnabled[rowName] !== undefined
                    ? !!profile.moduleBlurEnabled[rowName] : !!Metadata.defaultModuleBlurEnabled[rowName], rowName + " blur restored")
                var expectedGeometry = (profile.geometry[rowName] || Metadata.defaultGeometry[rowName]).slice()
                if (rowName === "notifications") expectedGeometry[2] = 420
                Test.deepSame(owner.geometry[rowName], expectedGeometry, rowName + " geometry restored")
            }
            Test.same(owner.moduleMonitors.cava, "DP-2", "saved monitor assignment restored")
            Test.same(owner.moduleMonitors.time, undefined, "missing monitor assignment cleared to default")
            Test.same(owner.moduleMonitors.launcher, "DP-3", "Launcher monitor assignment restored")
            Test.same(config.launcherEnabled, false, "Launcher enabled state restored")
            Test.same(config.launcherWidth, 840, "Launcher width restored")
            Test.same(config.launcherHeight, 720, "Launcher height restored")
            Test.same(config.notificationsCardWidth, 420, "Notifications width restored")
            Test.same(owner.geometry.notifications[2], 420, "Notifications geometry width kept in sync")
            Test.same(owner.calendar, false, "Calendar enablement restored from profile")
            Test.same(owner.moduleFrames.calendar, false, "Calendar frame restored from profile")
            Test.same(owner.moduleBackgrounds.calendar, false, "Calendar background restored from profile")
            Test.same(owner.moduleBlurEnabled.calendar, true, "Calendar blur restored from profile")
            Test.same(owner.moduleMonitors.calendar, "DP-9", "Calendar monitor restored from profile")
            Test.deepSame(owner.geometry.calendar, [1, 2, 3, 4], "Calendar geometry restored from profile")
            Test.deepSame(owner.geometry.timerOptions, [81, 82, 83, 84], "Timer options geometry remains untouched")
            Test.same(owner.moduleBlurEnabled.settings, true, "Settings-window blur remains untouched")
            Test.same(config.cavaBars, 49, "CAVA detail settings remain untouched")
            Test.same(config.playerArtworkMode, "current", "Player detail settings remain untouched")
            Test.same(owner.saveCount, 1, "all overview fields persist in one save")
        })

        Test.runCase("individual row Reset works for every visible Modules row", function() {
            var profile = {
                modules: {}, moduleFrames: {}, moduleBackgrounds: {}, moduleBlurEnabled: {},
                moduleMonitors: {}, geometry: {},
                launcherEnabled: true, launcherWidth: 720, launcherHeight: 640,
                notificationsCardWidth: 410
            }
            for (var i = 0; i < Metadata.moduleOverviewNames.length; ++i) {
                var name = Metadata.moduleOverviewNames[i]
                profile.modules[name] = name === "launcher" ? undefined : !!Metadata.defaultModules[name]
                profile.moduleFrames[name] = !!Metadata.defaultModuleFrames[name]
                profile.moduleBackgrounds[name] = !!Metadata.defaultModuleBackgrounds[name]
                profile.moduleBlurEnabled[name] = !!Metadata.defaultModuleBlurEnabled[name]
                profile.geometry[name] = (Metadata.defaultGeometry[name] || [0, 0, 100, 100]).slice()
            }
            delete profile.modules.launcher
            profile.moduleMonitors = { cava: "DP-2", launcher: "DP-3" }
            profile.geometry.notifications[2] = 410

            var owner = makeOwner(profile)
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            owner.defaultModules = Metadata.defaultModules
            owner.defaultGeometry = Metadata.defaultGeometry
            owner.defaultModuleFrames = Metadata.defaultModuleFrames
            owner.defaultModuleBackgrounds = Metadata.defaultModuleBackgrounds
            owner.defaultModuleBlurEnabled = Metadata.defaultModuleBlurEnabled
            owner.defaultModuleMonitors = Metadata.defaultModuleMonitors
            owner.geometry = JSON.parse(JSON.stringify(Metadata.defaultGeometry))
            owner.moduleFrames = Object.assign({}, Metadata.defaultModuleFrames)
            owner.moduleBackgrounds = Object.assign({}, Metadata.defaultModuleBackgrounds)
            owner.moduleBlurEnabled = Object.assign({}, Metadata.defaultModuleBlurEnabled)
            owner.moduleMonitors = {}
            for (var j = 0; j < Metadata.moduleOverviewNames.length; ++j) {
                var rowName = Metadata.moduleOverviewNames[j]
                if (rowName !== "launcher") owner[rowName] = !profile.modules[rowName]
                owner.moduleFrames[rowName] = !profile.moduleFrames[rowName]
                owner.moduleBackgrounds[rowName] = !profile.moduleBackgrounds[rowName]
                owner.moduleBlurEnabled[rowName] = !profile.moduleBlurEnabled[rowName]
                owner.moduleMonitors[rowName] = "CURRENT-" + rowName
                owner.geometry[rowName] = [9, 8, 7, 6]
            }
            var config = { launcherEnabled: false, launcherWidth: 900, launcherHeight: 800,
                notificationsCardWidth: 380, playerBlurEnabled: false, launcherTitleFontSize: 21 }

            for (var k = 0; k < Metadata.moduleOverviewNames.length; ++k) {
                var targetName = Metadata.moduleOverviewNames[k]
                Resets.resetModuleRow(owner, config, targetName)
                if (targetName !== "launcher")
                    Test.same(owner[targetName], profile.modules[targetName], targetName + " enabled state restored")
                Test.same(owner.moduleFrames[targetName], profile.moduleFrames[targetName], targetName + " frame restored")
                Test.same(owner.moduleBackgrounds[targetName], profile.moduleBackgrounds[targetName], targetName + " background restored")
                Test.same(owner.moduleBlurEnabled[targetName], profile.moduleBlurEnabled[targetName], targetName + " blur restored")
                Test.deepSame(owner.geometry[targetName], profile.geometry[targetName], targetName + " geometry restored")
                Test.same(owner.moduleMonitors[targetName], profile.moduleMonitors[targetName], targetName + " monitor restored or cleared")
            }
            Test.same(config.launcherEnabled, true, "Launcher enabled state restored")
            Test.same(config.launcherWidth, 720, "Launcher width restored")
            Test.same(config.launcherHeight, 640, "Launcher height restored")
            Test.same(config.notificationsCardWidth, 410, "Notifications width restored")
            Test.same(config.launcherTitleFontSize, 21, "Launcher detail settings untouched")
        })

        Test.runCase("Bar row Reset and Save own its complete geometry and appearance", function() {
            var profile = {
                modules: { bar: false },
                moduleFrames: { bar: false }, moduleBackgrounds: { bar: false },
                moduleBlurEnabled: { bar: false }, moduleMonitors: { bar: "DP-9" },
                geometry: { bar: [1, 2, 3, 4] }
            }
            var owner = makeOwner(profile)
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            owner.defaultModules = Metadata.defaultModules
            owner.bar = true
            owner.moduleFrames = { bar: true }
            owner.moduleBackgrounds = { bar: true }
            owner.moduleBlurEnabled = { bar: true }
            owner.moduleMonitors = { bar: "CURRENT" }
            owner.geometry = { bar: [10, 20, 30, 40] }
            var config = {}

            Resets.resetModuleRow(owner, config, "bar")
            Test.same(owner.bar, false, "Bar enablement restores from the active profile")
            Test.same(owner.moduleFrames.bar, false, "Bar frame restores from the active profile")
            Test.same(owner.moduleBackgrounds.bar, false, "Bar background restores from the active profile")
            Test.same(owner.moduleBlurEnabled.bar, false, "Bar blur restores from the active profile")
            Test.same(owner.moduleMonitors.bar, "DP-9", "Bar monitor restores from the active profile")
            Test.deepSame(owner.geometry.bar, [1, 2, 3, 4], "Bar geometry restores from the active profile")
            Test.same(owner.saveCount, 1, "Bar overview Reset saves once")

            var migratedNavigation = Profiles.fallbackNavigationOrder({
                groupOrder: ["general", "appearance", "modules", "dashboard", "launcher", "notifications"],
                pagesByGroup: { general: ["general", "hotkeys"], launcher: ["launcher"] }
            })
            Test.same(migratedNavigation.groupOrder.join(","),
                "general,appearance,modules,dashboard,launcher,bar,notifications",
                "profile fallback migrates v2268 navigation beside Launcher without reordering existing groups")
            Test.deepSame(migratedNavigation.pagesByGroup.bar,
                ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"],
                "profile fallback adds the Bar overview and all dedicated settings pages")

            Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "bar", ["modules", "bar"]), true,
                "Bar row Save includes modules.bar")
            var widgetMaps = ["moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]
            for (var i = 0; i < widgetMaps.length; ++i)
                Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "bar", [widgetMaps[i], "bar"]), true,
                    "Bar row Save includes " + widgetMaps[i])

            var snapshot = {
                modules: { bar: false }, moduleFrames: { bar: false }, moduleBackgrounds: { bar: false },
                moduleBlurEnabled: { bar: false }, moduleMonitors: { bar: "DP-9" }, geometry: { bar: [1, 2, 3, 4] }
            }
            var expanded = []
            Profiles.expandRootReplacementPaths(owner, "moduleRow", "bar", ["geometry"], snapshot, expanded)
            Test.same(expanded.length, 1, "Bar row root replacement generates its geometry path")
            Test.deepSame(expanded[0], ["geometry", "bar"], "Bar row replacement selects its geometry")
            Profiles.expandRootReplacementPaths(owner, "moduleRow", "bar", ["modules"], snapshot, expanded)
            Test.same(expanded.length, 2, "Bar row root replacement emits enabled path after existing geometry path")
            Test.deepSame(expanded[1], ["modules", "bar"], "Bar row replacement selects the enabled flag")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["geometry", "bar"]), true,
                "page-level Modules Save includes Bar geometry")
            for (var mapIndex = 0; mapIndex < widgetMaps.length; ++mapIndex)
                Test.same(Profiles.profileSavePathMatches(owner, "modules", null, [widgetMaps[mapIndex], "bar"]), true,
                    "page-level Modules Save includes Bar " + widgetMaps[mapIndex])

            var pageOwner = makeOwner(profile)
            pageOwner.moduleNames = Metadata.moduleNames
            pageOwner.moduleOverviewNames = Metadata.moduleOverviewNames
            pageOwner.defaultModules = Metadata.defaultModules
            pageOwner.defaultGeometry = Metadata.defaultGeometry
            pageOwner.defaultModuleFrames = Metadata.defaultModuleFrames
            pageOwner.defaultModuleBackgrounds = Metadata.defaultModuleBackgrounds
            pageOwner.defaultModuleBlurEnabled = Metadata.defaultModuleBlurEnabled
            pageOwner.defaultModuleMonitors = Metadata.defaultModuleMonitors
            pageOwner.defaultModuleBottomOrder = []
            pageOwner.bar = true
            pageOwner.moduleFrames = { bar: true }
            pageOwner.moduleBackgrounds = { bar: true }
            pageOwner.moduleBlurEnabled = { bar: true }
            pageOwner.moduleMonitors = { bar: "CURRENT" }
            pageOwner.geometry = { bar: [10, 20, 30, 40] }
            Resets.resetModules(pageOwner, {})
            Test.same(pageOwner.bar, false, "page-level Modules Reset restores Bar enablement")
            Test.same(pageOwner.moduleFrames.bar, false, "page-level Modules Reset restores Bar frame data")
            Test.same(pageOwner.moduleBackgrounds.bar, false, "page-level Modules Reset restores Bar background data")
            Test.same(pageOwner.moduleBlurEnabled.bar, false, "page-level Modules Reset restores Bar blur data")
            Test.same(pageOwner.moduleMonitors.bar, "DP-9", "page-level Modules Reset restores Bar monitor data")
            Test.deepSame(pageOwner.geometry.bar, [1, 2, 3, 4], "page-level Modules Reset restores Bar geometry")
        })

        Test.runCase("Notifications row Reset falls back to profile or defaults and rejects unknown rows", function() {
            var owner = makeOwner({})
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            owner.defaultGeometry = Metadata.defaultGeometry
            owner.geometry = Object.assign({}, Metadata.defaultGeometry, {
                notifications: [-999999, 16, 540, 0]
            })
            var config = { notificationsCardWidth: 540 }
            Resets.resetModuleRow(owner, config, "notifications")
            Test.same(config.notificationsCardWidth, 380, "legacy profile without width restores the built-in width")
            Test.same(owner.geometry.notifications[2], 380, "legacy Notifications geometry is synchronized to its default width")
            Test.same(owner.saveCount, 1, "valid Notifications row reset saves once")

            var secondOwner = makeOwner({ geometry: { notifications: [-999999, 16, 410, 0] } })
            secondOwner.moduleNames = Metadata.moduleNames
            secondOwner.moduleOverviewNames = Metadata.moduleOverviewNames
            secondOwner.geometry = Object.assign({}, Metadata.defaultGeometry, {
                notifications: [-999999, 16, 550, 0]
            })
            var secondConfig = { notificationsCardWidth: 550 }
            Resets.resetModuleRow(secondOwner, secondConfig, "notifications")
            Test.same(secondConfig.notificationsCardWidth, 410, "legacy profile geometry width takes precedence over defaults")
            Test.same(secondOwner.geometry.notifications[2], 410, "legacy profile geometry is restored consistently")

            Resets.resetModuleRow(secondOwner, secondConfig, "timerOptions")
            Test.same(secondOwner.saveCount, 1, "unknown non-row reset is ignored without saving")
        })

        Test.runCase("Modules Save scope matches only the visible overview controls", function() {
            var owner = makeOwner({})
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            var mapRoots = ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]
            for (var i = 0; i < mapRoots.length; ++i) {
                Test.same(Profiles.profileSavePathMatches(owner, "modules", null, [mapRoots[i], "cava"]), true,
                    mapRoots[i] + " visible row path is included in page Save")
                Test.same(Profiles.profileSavePathMatches(owner, "modules", null, [mapRoots[i], "calendar"]), true,
                    mapRoots[i] + " Calendar visible-row path is included in page Save")
                Test.same(Profiles.profileSavePathMatches(owner, "modules", null, [mapRoots[i], "launcher"]), mapRoots[i] !== "modules",
                    mapRoots[i] + " Launcher path follows its separate config storage")
            }
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["geometry", "timerOptions"]), false,
                "Timer options geometry is excluded from page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["moduleFrames", "timerOptions"]), false,
                "non-row module frame entries are excluded from page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["geometry", "unknownWidget"]), false,
                "unknown geometry entries are excluded from page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["moduleBlurEnabled", "settings"]), false,
                "Settings-window blur is excluded from page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["launcherWidth"]), true,
                "Launcher width is included in page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["launcherHeight"]), true,
                "Launcher height is included in page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["launcherEnabled"]), true,
                "Launcher enablement is included in page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["cavaBars"]), false,
                "CAVA detail settings are excluded from page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["calendarNoteMarkerStyle"]), false,
                "Calendar detail settings are excluded from page Save")
            Test.same(Profiles.profileSavePathMatches(owner, "modules", null, ["playerArtworkMode"]), false,
                "Player detail settings are excluded from page Save")

            var expanded = []
            var snapshot = {}
            for (var r = 0; r < mapRoots.length; ++r) {
                var map = { timerOptions: [1, 2, 3, 4] }
                for (var m = 0; m < Metadata.moduleOverviewNames.length; ++m) {
                    var row = Metadata.moduleOverviewNames[m]
                    map[row] = mapRoots[r] === "geometry" ? [1, 2, 3, 4] : true
                }
                if (mapRoots[r] === "moduleBlurEnabled") map.settings = true
                snapshot[mapRoots[r]] = map
            }
            for (var x = 0; x < mapRoots.length; ++x) {
                expanded = []
                Profiles.expandRootReplacementPaths(owner, "modules", null, [mapRoots[x]], snapshot, expanded)
                for (var y = 0; y < Metadata.moduleOverviewNames.length; ++y) {
                    var visibleName = Metadata.moduleOverviewNames[y]
                    var expected = mapRoots[x] === "modules" ? visibleName !== "launcher" : true
                    Test.same(expanded.some(function(path) { return path[1] === visibleName }), expected,
                        "root " + mapRoots[x] + " replacement expands visible row " + visibleName + " according to storage")
                }
                Test.same(expanded.some(function(path) { return path[1] === "timerOptions" }), false,
                    "root " + mapRoots[x] + " replacement excludes non-row Timer Options")
                if (mapRoots[x] === "moduleBlurEnabled")
                    Test.same(expanded.some(function(path) { return path[1] === "settings" }), false,
                        "root blur replacement excludes Settings-window blur")
            }
        })

        Test.runCase("Modules row Save uses exactly the same overview-only scope as row Reset", function() {
            var owner = makeOwner({})
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            var mapRoots = ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]
            for (var i = 0; i < Metadata.moduleOverviewNames.length; ++i) {
                var row = Metadata.moduleOverviewNames[i]
                for (var j = 0; j < mapRoots.length; ++j) {
                    var root = mapRoots[j]
                    var path = [root, row]
                    var expected = root === "modules" ? row !== "launcher" : true
                    Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", row, path), expected,
                        row + " row Save includes its " + root + " overview value")
                    var otherRow = row === "cava" ? "player" : "cava"
                    Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", row, [root, otherRow]), false,
                        row + " row Save excludes another row's " + root + " value")
                }
            }
            Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "launcher", ["launcherEnabled"]), true,
                "Launcher row Save includes enablement")
            Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "launcher", ["launcherWidth"]), true,
                "Launcher row Save includes width")
            Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "launcher", ["launcherHeight"]), true,
                "Launcher row Save includes height")
            Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "notifications", ["notificationsCardWidth"]), true,
                "Notifications row Save includes its width")
            var detailCases = [
                ["cava", ["cavaBars"]], ["calendar", ["calendarNoteMarkerStyle"]],
                ["player", ["playerArtworkMode"]], ["notifications", ["notificationsDefaultTimeout"]],
                ["launcher", ["launcherSearchFontSize"]], ["dashboard", ["dashboardCardSizes"]]
            ]
            for (var d = 0; d < detailCases.length; ++d)
                Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", detailCases[d][0], detailCases[d][1]), false,
                    detailCases[d][0] + " row Save excludes detailed page settings")
            Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "launcher", ["moduleBlurEnabled", "settings"]), false,
                "Launcher row Save excludes Settings-window blur")
            Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "timerOptions", ["geometry", "timerOptions"]), false,
                "unknown non-row Save scope is rejected")
        })

        Test.runCase("Modules row scoped Save persists only its row and retains sibling edits", function() {
            var baseline = {
                settingsNavigationOrder: Profiles.fallbackNavigationOrder(null),
                modules: { cava: true, player: true, notifications: true, dashboard: true, powerWindow: true },
                moduleFrames: { cava: true, player: true, notifications: true, dashboard: true, powerWindow: true },
                moduleBackgrounds: { cava: true, player: true, notifications: true, dashboard: true, powerWindow: true },
                moduleBlurEnabled: { cava: false, player: false, notifications: false, dashboard: false, powerWindow: false },
                moduleMonitors: { cava: "DP-1", player: "DP-1", powerWindow: "DP-3" },
                geometry: { cava: [10, 20, 300, 80], player: [30, 40, 320, 100], notifications: [-999999, 16, 380, 0], powerWindow: [-999999, -999999, 560, 0] },
                launcherEnabled: true, launcherWidth: 720, launcherHeight: 640,
                notificationsCardWidth: 380, cavaBars: 30, playerArtworkMode: "auto"
            }
            var current = JSON.parse(JSON.stringify(baseline))
            current.geometry.cava = [110, 120, 300, 80]
            current.geometry.player = [330, 340, 320, 100]
            current.cavaBars = 48
            current.playerArtworkMode = "mpris"
            var owner = {
                activeProfile: "Work", profiles: { Work: {} }, profileStorageFormat: "sparse-v1",
                profileDefaults: baseline, moduleNames: ["cava", "player", "notifications", "dashboard", "powerWindow"],
                moduleOverviewNames: ["cava", "player", "notifications", "dashboard", "powerWindow", "launcher"],
                colorNames: [], profileList: ["Work"], profilesRevision: 0, resetOverrides: {}, saveCount: 0,
                snapshotObject: function() { return current },
                save: function() { this.saveCount++ }
            }
            Test.same(Profiles.saveProfileScope(owner, "Work", "moduleRow", "cava"), true,
                "CAVA overview Save accepts changed row geometry")
            var saved = Profiles.expandedProfileByName(owner, "Work")
            Test.same(saved.geometry.cava[0], 110, "CAVA row geometry is persisted")
            Test.same(saved.geometry.player[0], 30, "Player row geometry remains at the previous profile value")
            Test.same(saved.cavaBars, 30, "CAVA page settings remain unsaved by the overview row")
            Test.same(saved.playerArtworkMode, "auto", "Player page settings remain unsaved by another row")
            Test.same(owner.resetOverrides.geometry.player[0], 330, "sibling row changes remain dirty after scoped Save")
            Test.same(owner.resetOverrides.cavaBars, 48, "CAVA detail changes remain dirty after overview Save")
            Test.same(owner.resetOverrides.playerArtworkMode, "mpris", "Player detail changes remain dirty after CAVA Save")
            Test.same(owner.saveCount, 1, "row scoped Save writes exactly once")

            var powerCurrent = JSON.parse(JSON.stringify(baseline))
            powerCurrent.modules.powerWindow = false
            powerCurrent.moduleFrames.powerWindow = false
            powerCurrent.moduleBackgrounds.powerWindow = false
            powerCurrent.moduleBlurEnabled.powerWindow = true
            powerCurrent.moduleMonitors.powerWindow = "DP-4"
            powerCurrent.geometry.powerWindow = [70, 80, 640, 420]
            var powerOwner = {
                activeProfile: "Work", profiles: { Work: {} }, profileStorageFormat: "sparse-v1",
                profileDefaults: baseline, moduleNames: ["cava", "player", "notifications", "dashboard", "powerWindow"],
                moduleOverviewNames: ["cava", "player", "notifications", "dashboard", "powerWindow", "launcher"],
                colorNames: [], profileList: ["Work"], profilesRevision: 0, resetOverrides: {}, saveCount: 0,
                snapshotObject: function() { return powerCurrent },
                save: function() { this.saveCount++ }
            }
            Test.same(Profiles.saveProfileScope(powerOwner, "Work", "moduleRow", "powerWindow"), true,
                "Power Window row Save accepts module enablement and visual/layout values")
            var powerSaved = Profiles.expandedProfileByName(powerOwner, "Work")
            Test.same(powerSaved.modules.powerWindow, false, "Power Window enablement is persisted by its row")
            Test.same(powerSaved.moduleFrames.powerWindow, false, "Power Window frame toggle is persisted by its row")
            Test.same(powerSaved.moduleBackgrounds.powerWindow, false, "Power Window background toggle is persisted by its row")
            Test.same(powerSaved.moduleBlurEnabled.powerWindow, true, "Power Window blur toggle is persisted by its row")
            Test.same(powerSaved.moduleMonitors.powerWindow, "DP-4", "Power Window monitor assignment is persisted by its row")
            Test.deepSame(powerSaved.geometry.powerWindow, [70, 80, 640, 420], "Power Window geometry is persisted by its row")
            Test.same(powerOwner.saveCount, 1, "Power Window row Save writes exactly once")
        })

        Test.runCase("Modules row Save expands map replacements including removed row values", function() {
            var owner = makeOwner({})
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames
            var snapshot = { moduleMonitors: { player: "DP-2" } }
            var expanded = []
            Profiles.expandRootReplacementPaths(owner, "moduleRow", "cava", ["moduleMonitors"], snapshot, expanded)
            Test.same(expanded.length, 1, "one row replacement produces one selected path")
            Test.same(expanded[0][0], "moduleMonitors", "removed monitor map uses the correct root")
            Test.same(expanded[0][1], "cava", "removed monitor child remains selected for persistence")
            Test.same(Profiles.profileSavePathMatches(owner, "moduleRow", "cava", ["moduleMonitors", "cava"]), true,
                "removed CAVA monitor is a valid row Save path")

            var baseline = { settingsNavigationOrder: Profiles.fallbackNavigationOrder(null), moduleMonitors: { cava: "DP-1", player: "DP-2" } }
            var current = { settingsNavigationOrder: Profiles.fallbackNavigationOrder(null), moduleMonitors: { player: "DP-2" } }
            var saveOwner = {
                activeProfile: "Work", profiles: { Work: {} }, profileStorageFormat: "sparse-v1",
                profileDefaults: baseline, moduleNames: Metadata.moduleNames,
                moduleOverviewNames: Metadata.moduleOverviewNames,
                profileList: ["Work"], profilesRevision: 0, colorNames: [], resetOverrides: {},
                snapshotObject: function() { return current }, save: function() {}
            }
            Test.same(Profiles.saveProfileScope(saveOwner, "Work", "moduleRow", "cava"), true,
                "row Save commits a removed override instead of silently retaining it")
            var savedProfile = Profiles.expandedProfileByName(saveOwner, "Work")
            Test.same(Object.prototype.hasOwnProperty.call(savedProfile.moduleMonitors, "cava"), false,
                "saved row profile clears the removed CAVA monitor")
            Test.same(savedProfile.moduleMonitors.player, "DP-2",
                "saving CAVA leaves the sibling Player monitor untouched")
        })

        Test.runCase("Removed module-map keys stay scoped in dirty-state visibility", function() {
            var baseline = { moduleMonitors: { cava: "DP-1", player: "DP-2" } }
            var current = { moduleMonitors: { player: "DP-2" } }
            var owner = {
                activeProfile: "Work", profiles: { Work: baseline }, profileStorageFormat: "legacy",
                profileDefaults: {}, resetOverrides: {}, moduleNames: Metadata.moduleNames,
                moduleOverviewNames: Metadata.moduleOverviewNames,
                snapshotObject: function() { return current }
            }
            owner.resetOverrides = Persistence.resetVisibilityOverrides(owner, {})
            Test.same(owner.resetOverrides.moduleMonitors.cava.__reset_deleted__, true,
                "removed monitor override is represented as a row-specific dirty path")
            Test.same(has(owner, "moduleRow", "cava"), true,
                "CAVA row Save/Reset becomes available for its removed monitor")
            Test.same(has(owner, "moduleRow", "player"), false,
                "Player row Save/Reset stays inactive for CAVA monitor removal")
            Test.same(has(owner, "modules"), true,
                "page-level Modules Save/Reset sees the removed visible-row value")
        })

        Test.runCase("Modules Save visibility follows only paths accepted by scoped Save", function() {
            var owner = makeOwner({})
            owner.moduleNames = Metadata.moduleNames
            owner.moduleOverviewNames = Metadata.moduleOverviewNames

            owner.resetOverrides = { cavaBars: 48, playerArtworkMode: "mpris", calendarNoteMarkerStyle: "dot" }
            Test.same(Profiles.hasSaveChanges(owner, "modules"), false,
                "detail edits from CAVA, Player and Calendar do not enable Modules page Save")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "cava"), false,
                "CAVA detail edits do not enable CAVA overview-row Save")

            owner.resetOverrides = { geometry: { cava: [110, 120, 300, 80] } }
            Test.same(Profiles.hasSaveChanges(owner, "modules"), true,
                "a visible row geometry edit enables Modules page Save")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "cava"), true,
                "the changed row geometry enables only CAVA row Save")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "player"), false,
                "a CAVA geometry edit does not enable Player row Save")

            owner.resetOverrides = { moduleMonitors: { cava: { __reset_deleted__: true } } }
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "cava"), true,
                "a deleted CAVA monitor remains a Save-worthy row change")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "player"), false,
                "a deleted CAVA monitor does not enable Player row Save")

            owner.resetOverrides = { moduleBlurEnabled: { settings: true }, geometry: { timerOptions: [1, 2, 3, 4] } }
            Test.same(Profiles.hasSaveChanges(owner, "modules"), false,
                "Settings-window blur and Timer Options geometry do not enable Modules page Save")

            owner.resetOverrides = { launcherWidth: 900 }
            Test.same(Profiles.hasSaveChanges(owner, "modules"), true,
                "Launcher width enables Modules page Save")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "launcher"), true,
                "Launcher width enables only Launcher row Save")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "cava"), false,
                "Launcher width does not enable another row Save")

            owner.resetOverrides = { notificationsCardWidth: 440 }
            Test.same(Profiles.hasSaveChanges(owner, "modules"), true,
                "Notifications width enables Modules page Save")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "notifications"), true,
                "Notifications width enables its row Save")
        })

        Test.runCase("Modules row Save visibility clears only the committed row", function() {
            var baseline = {
                settingsNavigationOrder: Profiles.fallbackNavigationOrder(null),
                modules: { cava: true, player: true, notifications: true },
                moduleFrames: { cava: true, player: true },
                moduleBackgrounds: { cava: true, player: true },
                moduleBlurEnabled: { cava: false, player: false },
                moduleMonitors: { cava: "DP-1", player: "DP-1", powerWindow: "DP-3" },
                geometry: { cava: [10, 20, 300, 80], player: [30, 40, 320, 100] },
                launcherEnabled: true, launcherWidth: 720, launcherHeight: 640,
                cavaBars: 30, playerArtworkMode: "auto"
            }
            var current = JSON.parse(JSON.stringify(baseline))
            current.geometry.cava = [110, 120, 300, 80]
            current.geometry.player = [330, 340, 320, 100]
            current.cavaBars = 48
            current.playerArtworkMode = "mpris"
            var owner = {
                activeProfile: "Work", profiles: { Work: {} }, profileStorageFormat: "sparse-v1",
                profileDefaults: baseline, moduleNames: Metadata.moduleNames,
                moduleOverviewNames: Metadata.moduleOverviewNames, colorNames: [],
                profileList: ["Work"], profilesRevision: 0, resetOverrides: {
                    geometry: { cava: [110, 120, 300, 80], player: [330, 340, 320, 100] },
                    cavaBars: 48, playerArtworkMode: "mpris"
                }, saveCount: 0,
                snapshotObject: function() { return current },
                save: function() { this.saveCount++ }
            }

            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "cava"), true,
                "CAVA row Save is initially available")
            Test.same(Profiles.saveProfileScope(owner, "Work", "moduleRow", "cava"), true,
                "CAVA row Save commits its overview controls")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "cava"), false,
                "CAVA row Save disappears after its own changes are committed")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "player"), true,
                "Player row Save remains available for its unrelated geometry change")
            Test.same(Profiles.hasSaveChanges(owner, "modules"), true,
                "Modules page Save remains available for other overview-row changes")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "cava"), false,
                "CAVA detail-page changes do not keep CAVA overview-row Save visible")
            Test.same(Profiles.hasSaveChanges(owner, "moduleRow", "player"), true,
                "Player detail edits do not change the Player overview-row Save decision")
            Test.same(owner.saveCount, 1, "scoped Save writes exactly once")
        })

        Test.runCase("Modules row Reset UI uses the dedicated local scope and reset adapter", function() {
            var source = modulesSection.text()
            Test.includesText(source, 'canResetScope("moduleRow", moduleRow.moduleName)', "widget rows use the local module-row dirty scope")
            Test.includesText(source, 'canSaveScope("moduleRow", moduleRow.moduleName)', "widget row Save follows the local module-row dirty scope")
            Test.includesText(source, 'saveScope("moduleRow", moduleRow.moduleName)', "widget row Save persists only local overview fields")
            Test.includesText(source, 'settings.resetModuleRow(moduleRow.moduleName)', "widget rows invoke the local row-reset adapter")
            Test.includesText(source, 'canResetScope("moduleRow", "launcher")', "Launcher uses the same row-reset scope")
            Test.includesText(source, 'canSaveScope("moduleRow", "launcher")', "Launcher Save follows the local row scope")
            Test.includesText(source, 'saveScope("moduleRow", "launcher")', "Launcher Save persists only overview fields")
            Test.includesText(source, 'settings.resetModuleRow("launcher")', "Launcher invokes the row-reset adapter")
            Test.includesText(source, 'saveScope("moduleRow", "bar")', "Bar Save uses its dedicated row scope")
            Test.includesText(source, 'settings.resetModuleRow("bar")', "Bar invokes its dedicated row Reset")
            Test.includesText(settingsSource.text(), 'function resetModuleRow(moduleName)', "Settings exposes the row-reset adapter")
            Test.includesText(resetFunctionsSource.text(), 'function resetModuleRow(owner, config, moduleName)', "row reset is implemented in the production reset module")
            Test.includesText(scopeRegistrySource.text(), 'if (scope === "moduleRow")', "row dirty-state logic is a production scope")
        })

        Test.finish("settings-modules-reset-scope", 20)
    }
}
