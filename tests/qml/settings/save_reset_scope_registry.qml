import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsScopeRegistry.js" as ScopeRegistry
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsResetVisibility.js" as ResetVisibility
import "../../../js/settings/SettingsResets.js" as Resets
import "../lib/TestAssertions.js" as Test

ShellRoot {
    function makeOwner(overrides, paths) {
        return {
            activeProfile: "Work",
            profiles: { Work: ({}) },
            moduleNames: ["cava", "player", "notifications", "calendar", "dashboard"],
            moduleOverviewNames: ["cava", "player", "notifications", "calendar", "dashboard", "launcher"],
            resetOverrides: overrides || ({}),
            resetOverridePaths: paths || [],
            save: function() {},
            expandedProfileData: function() { return ({}) }
        }
    }

    function verifyParity(owner, scope, argument, expected, label) {
        // Real Settings owners refresh this cached path list when resetOverrides
        // changes. Keep the fixture in sync so Save observes the same delta.
        owner.resetOverridePaths = Profiles.changedPathsFromDelta(owner.resetOverrides || {})
        var registryResult = ScopeRegistry.hasChanges(owner, scope, argument)
        var saveResult = Profiles.hasSaveChanges(owner, scope, argument)
        var resetResult = ResetVisibility.hasResetChanges(
            owner, owner.activeProfile, owner.profiles, [], scope, argument)
        Test.same(registryResult, expected, label + " (catalog)")
        Test.same(saveResult, expected, label + " (Save)")
        Test.same(resetResult, expected, label + " (Reset)")
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("Settings-window scale and search fields share Save/Reset ownership", function() {
            var owner = makeOwner({ settingsFontScale: 112 }, [["settingsFontScale"]])
            verifyParity(owner, "settingsWindow", null, true, "Settings font scale is owned by Settings window")
            verifyParity(owner, "general", null, false, "Settings font scale is excluded from Interface")
            owner.resetOverrides = { settingsSearchVisible: false }
            owner.resetOverridePaths = [["settingsSearchVisible"]]
            verifyParity(owner, "settingsWindow", null, true, "Search visibility belongs to Settings window")
            owner.resetOverrides = { settingsShowDescriptions: false }
            owner.resetOverridePaths = [["settingsShowDescriptions"]]
            verifyParity(owner, "settingsWindow", null, true, "Settings descriptions toggle belongs to Settings window")
        })

        Test.runCase("OSD fields do not leak into their source module pages", function() {
            var owner = makeOwner({ volumeOsdEnabled: false }, [["volumeOsdEnabled"]])
            verifyParity(owner, "osd", null, true, "Volume OSD field belongs to OSD")
            verifyParity(owner, "volume", null, false, "Volume OSD field is excluded from Volume page")
            owner.resetOverrides = { notificationsDndOsdHideDelay: 900 }
            owner.resetOverridePaths = [["notificationsDndOsdHideDelay"]]
            verifyParity(owner, "osd", null, true, "DND OSD timeout belongs to OSD")
            verifyParity(owner, "notifications", null, false, "DND OSD timeout is excluded from Notifications page")
        })

        Test.runCase("nested module row maps share one ownership definition", function() {
            var owner = makeOwner({ moduleBlurEnabled: { cava: true } }, [["moduleBlurEnabled", "cava"]])
            verifyParity(owner, "moduleRow", "cava", true, "CAVA overview row owns its blur toggle")
            verifyParity(owner, "modules", null, true, "Modules page owns visible CAVA row values")
            verifyParity(owner, "moduleRow", "player", false, "Player row does not own CAVA blur")
            verifyParity(owner, "module", "cava", true, "CAVA module page includes shared CAVA module controls")
        })

        Test.runCase("detailed module preferences stay outside overview row scopes", function() {
            var owner = makeOwner({ cavaBars: 48 }, [["cavaBars"]])
            verifyParity(owner, "moduleRow", "cava", false, "CAVA details do not belong to CAVA overview row")
            verifyParity(owner, "modules", null, false, "CAVA details do not belong to Modules page")
            verifyParity(owner, "cava", null, true, "CAVA details belong to CAVA page")
        })

        Test.runCase("overview excludes Settings blur but includes Calendar geometry", function() {
            var owner = makeOwner({ moduleBlurEnabled: { settings: true } }, [["moduleBlurEnabled", "settings"]])
            verifyParity(owner, "modules", null, false, "Settings-window blur is outside Modules page")
            owner.resetOverrides = { geometry: { calendar: [10, 20, 400, 500] } }
            owner.resetOverridePaths = [["geometry", "calendar"]]
            verifyParity(owner, "modules", null, true, "Calendar is a visible Modules row")
            verifyParity(owner, "moduleRow", "calendar", true, "Calendar row owns its geometry")
        })

        Test.runCase("palette subscopes use the canonical path matcher", function() {
            var owner = makeOwner({ colors: { topAppsCpuBarColor: "#123456" } },
                [["colors", "topAppsCpuBarColor"]])
            verifyParity(owner, "cpu", null, true, "CPU page owns Top Apps bar color")
            owner = makeOwner({ clockTimeColor: "#abcdef" }, [["clockTimeColor"]])
            verifyParity(owner, "clock", null, true, "Clock page owns clock color")
            owner = makeOwner({ colors: { topAppsCpuBarColor: "#123456" } },
                [["colors", "topAppsCpuBarColor"]])
            verifyParity(owner, "colors", ["topAppsCpuBarColor"], true, "CPU color group owns selected color")
            verifyParity(owner, "colors", ["settingsBackground"], false, "unrelated color group does not light up")
        })

        Test.runCase("deleted nested keys retain their exact owning row", function() {
            var owner = makeOwner({ geometry: { cava: { __reset_deleted__: true } } }, [["geometry", "cava"]])
            verifyParity(owner, "moduleRow", "cava", true, "deleted CAVA geometry belongs to CAVA row")
            verifyParity(owner, "moduleRow", "player", false, "deleted CAVA geometry does not affect Player")
            verifyParity(owner, "modules", null, true, "deleted visible-row geometry belongs to Modules")
        })

        Test.runCase("key-based subtab selectors remain supported by the same catalog", function() {
            var owner = makeOwner({ launcherProjects: [{ name: "Demo" }], notificationsHistoryLimit: 50 },
                [["launcherProjects"], ["notificationsHistoryLimit"]])
            verifyParity(owner, "keys", { keys: ["launcherProjects"] }, true, "launcher project selector")
            verifyParity(owner, "keys", { keys: ["hotkeyBindings"] }, false, "unrelated key selector")
            verifyParity(owner, "all", null, true, "All scope includes any persisted change")
        })

        Test.runCase("themes, Dashboard, and notifications page ownership is consistent", function() {
            var owner = makeOwner({ activeTheme: "Nord" }, [["activeTheme"]])
            verifyParity(owner, "themes", null, true, "theme identity is tracked")
            verifyParity(owner, "colors", ["text"], false, "theme identity is not a color value")
            owner.resetOverrides = { dashboardCardSizes: { today: "expanded" } }
            owner.resetOverridePaths = [["dashboardCardSizes"]]
            verifyParity(owner, "dashboard", null, true, "Dashboard card size belongs to Dashboard")
            verifyParity(owner, "notifications", null, false, "Dashboard card size is not a Notifications setting")
            owner.resetOverrides = { notificationsHistoryLimit: 40 }
            owner.resetOverridePaths = [["notificationsHistoryLimit"]]
            verifyParity(owner, "notifications", null, true, "history limit belongs to Notifications")
            owner.resetOverrides = { calendarAlwaysVisible: true }
            owner.resetOverridePaths = [["calendarAlwaysVisible"]]
            verifyParity(owner, "calendar", null, true, "always-visible Calendar control belongs to Calendar")
            verifyParity(owner, "modules", null, false, "Calendar page options do not belong to the Modules overview")
        })


        Test.runCase("actual Reset handlers filter their writes through the canonical scope", function() {
            var profile = { cavaBars: 48, playerSilenceText: "profile value" }
            var owner = makeOwner({ cavaBars: 12, playerSilenceText: "draft" })
            owner.expandedProfileData = function() { return profile }
            var config = { cavaBars: 12, playerSilenceText: "draft" }
            Resets.resetCavaSettings(owner, config)
            Test.same(config.cavaBars, 48, "CAVA Reset restores its owned field")
            Test.same(config.playerSilenceText, "draft", "CAVA Reset cannot write a Player field")
            Test.same(Resets.resetScopeContext(owner), null, "Reset scope context is cleared after the operation")
        })

        Test.runCase("module-row Reset restores only its selected row and preserves detailed settings", function() {
            var profile = {
                modules: { cava: true, player: false },
                geometry: { cava: [10, 20, 420, 240], player: [30, 40, 520, 300] },
                moduleFrames: { cava: true, player: true },
                moduleBackgrounds: { cava: false, player: false },
                moduleBlurEnabled: { cava: true, player: true },
                moduleMonitors: { cava: "DP-1", player: "DP-2" }
            }
            var owner = makeOwner({})
            owner.moduleOverviewNames = ["cava", "player", "notifications", "calendar", "dashboard", "launcher"]
            owner.expandedProfileData = function() { return profile }
            owner.defaultModules = { cava: false, player: true }
            owner.defaultGeometry = { cava: [0, 0, 400, 200], player: [0, 0, 500, 280] }
            owner.defaultModuleFrames = { cava: false, player: false }
            owner.defaultModuleBackgrounds = { cava: true, player: true }
            owner.defaultModuleBlurEnabled = { cava: false, player: false }
            owner.defaultModuleMonitors = {}
            owner.cava = false
            owner.player = true
            owner.geometry = { cava: [1, 2, 3, 4], player: [5, 6, 7, 8] }
            owner.moduleFrames = { cava: false, player: false }
            owner.moduleBackgrounds = { cava: true, player: true }
            owner.moduleBlurEnabled = { cava: false, player: false }
            owner.moduleMonitors = { cava: "DP-3", player: "DP-4" }
            var config = { cavaBars: 12, playerSilenceText: "draft" }
            Resets.resetModuleRow(owner, config, "cava")
            Test.same(owner.cava, true, "selected CAVA row enablement is restored")
            Test.deepSame(owner.geometry.cava, [10, 20, 420, 240], "selected CAVA row geometry is restored")
            Test.deepSame(owner.geometry.player, [5, 6, 7, 8], "Player row geometry remains untouched")
            Test.same(owner.moduleMonitors.cava, "DP-1", "selected CAVA monitor is restored")
            Test.same(owner.moduleMonitors.player, "DP-4", "Player monitor remains untouched")
            Test.same(config.cavaBars, 12, "overview Reset does not change detailed CAVA settings")
            Test.same(config.playerSilenceText, "draft", "overview Reset does not change Player settings")
        })


        Test.runCase("Settings Window and Calendar Reset restore all catalog-owned persisted controls", function() {
            var settingsProfile = {
                settingsShowDescriptions: false,
                settingsFontScale: 112,
                moduleBlurEnabled: { settings: true }
            }
            var owner = makeOwner({})
            owner.expandedProfileData = function() { return settingsProfile }
            owner.defaultConfig = {
                monitorName: "DP-1",
                settingsSearchHighlightColor: "#ffbf47",
                settingsSearchHighlightBorderWidth: 2,
                settingsSearchMatchCountFontSize: 8,
                settingsSearchVisible: true,
                settingsShowDescriptions: true
            }
            owner.moduleBlurEnabled = { settings: false, player: false }
            owner.defaultModuleBlurEnabled = { settings: false }
            owner.settingsGeometry = [1, 2, 3, 4]
            owner.settingsMonitorName = "DP-2"
            var settingsConfig = {
                monitorName: "DP-1",
                settingsShowDescriptions: true,
                settingsFontScale: 100,
                settingsSearchHighlightColor: "#ffbf47",
                settingsSearchHighlightBorderWidth: 2,
                settingsSearchMatchCountFontSize: 8,
                settingsSearchVisible: true
            }
            Resets.resetSettingsWindowFromProfile(owner, settingsConfig)
            Test.same(settingsConfig.settingsShowDescriptions, false, "Settings descriptions Reset restores the active profile value")
            Test.same(settingsConfig.settingsFontScale, 112, "Settings font scale Reset still works")
            Test.same(owner.moduleBlurEnabled.settings, true, "Settings Window Reset restores its blur map entry")
            Test.same(owner.moduleBlurEnabled.player, false, "Settings Window Reset preserves unrelated Player blur")

            var calendarProfile = { calendarAlwaysVisible: true }
            owner.expandedProfileData = function() { return calendarProfile }
            var calendarConfig = { calendarAlwaysVisible: false }
            Resets.resetCalendarSettings(owner, calendarConfig)
            Test.same(calendarConfig.calendarAlwaysVisible, true, "Calendar Reset restores its always-visible control")
        })


        Test.runCase("Themes page Reset restores palette and active theme through the themes scope", function() {
            var profile = { activeTheme: "Nord", colors: { accent: "#89b4fa", background: "#1e1e2e" } }
            var owner = makeOwner({})
            owner.expandedProfileData = function() { return profile }
            owner.customThemes = ({})
            owner.activeTheme = "Dracula"
            owner.themeDraftRevision = 0
            owner.themeStateRevision = 0
            owner.themeDraft = ({})
            owner.themeDraftSource = "Dracula"
            var themes = {
                builtinThemeNames: ["Nord", "Dracula"],
                palette: function(name) {
                    return name === "Nord"
                        ? { accent: "#89b4fa", background: "#1e1e2e" }
                        : { accent: "#bd93f9", background: "#282a36" }
                }
            }
            var config = { accent: "#bd93f9", background: "#282a36" }
            Resets.resetThemesSettings(owner, config, themes, ["accent", "background"])
            Test.same(config.accent, "#89b4fa", "Themes Reset restores palette colors")
            Test.same(config.background, "#1e1e2e", "Themes Reset restores the complete palette")
            Test.same(owner.activeTheme, "Nord", "Themes Reset restores active theme identity")
            Test.same(owner.themeDraftSource, "Nord", "Themes Reset realigns the draft to the active theme")
        })

        Test.runCase("Power Window scoped Save persists action and window-visibility animation without Hotkeys", function() {
            var navigationOrder = {
                groupOrder: ["appearance", "modules", "dashboard", "launcher", "notifications", "general"],
                pagesByGroup: {
                    appearance: ["themes", "interface", "settingsWindow"],
                    modules: ["modules", "time", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "osd", "calendar"],
                    dashboard: ["dashboard"],
                    launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"],
                    notifications: ["notifications", "notificationsDnd"],
                    general: ["general", "hotkeys", "powerWindow"]
                }
            }
            var defaults = {
                powerWindowEnabledActions: ["lock", "suspend", "hibernate", "reboot", "poweroff"],
                powerWindowActionOrder: ["lock", "suspend", "hibernate", "reboot", "poweroff"],
                powerWindowHibernateIcon: "hibernate-default",
                powerWindowHibernateIconSize: 25,
                powerWindowHibernateIconColor: "",
                powerWindowHibernateIconX: 0,
                powerWindowHibernateIconY: 0,
                powerWindowHibernateIconEnabled: true,
                animationPowerWindowVisibilityStyle: "auto",
                animationPowerWindowVisibilityProfile: "ease-out",
                animationPowerWindowVisibilityDuration: 300,
                hotkeyBindings: { "shell.togglePowerWindow": ["Meta", "P"] },
                settingsNavigationOrder: navigationOrder
            }
            var current = JSON.parse(JSON.stringify(defaults))
            current.powerWindowEnabledActions = ["lock", "reboot"]
            current.powerWindowActionOrder = ["reboot", "lock", "suspend", "poweroff", "hibernate"]
            current.powerWindowHibernateIcon = "custom-hibernate"
            current.powerWindowHibernateIconSize = 31
            current.powerWindowHibernateIconColor = "#89b4fa"
            current.powerWindowHibernateIconX = 3
            current.powerWindowHibernateIconY = -2
            current.powerWindowHibernateIconEnabled = false
            current.animationPowerWindowVisibilityStyle = "slideRight"
            current.animationPowerWindowVisibilityProfile = "ease-in-out"
            current.animationPowerWindowVisibilityDuration = 420
            current.hotkeyBindings = { "shell.togglePowerWindow": ["Meta", "Shift", "P"] }
            var owner = {
                profileDefaults: defaults,
                profileStorageFormat: "sparse-v1",
                profiles: { Work: ({}) },
                activeProfile: "Work",
                profilesRevision: 0,
                profileList: ["Work"],
                colorNames: [],
                resetOverrides: Profiles.diffValue(defaults, current) || ({}),
                snapshotObject: function() { return current },
                save: function() { this.saveCount = Number(this.saveCount || 0) + 1 }
            }

            Test.same(Profiles.hasSaveChanges(owner, "powerWindow"), true,
                "Power Window scope detects its own unsaved arrays")
            Test.same(Profiles.hasSaveChanges(owner, "hotkeys"), true,
                "Hotkeys scope independently detects its unsaved binding")
            Test.same(Profiles.saveProfileScope(owner, "Work", "powerWindow"), true,
                "Power Window scoped Save succeeds")

            var savedProfile = Profiles.expandedProfileByName(owner, "Work")
            Test.deepSame(savedProfile.powerWindowEnabledActions, ["lock", "reboot"],
                "profile receives the enabled-action selection")
            Test.deepSame(savedProfile.powerWindowActionOrder, ["reboot", "lock", "suspend", "poweroff", "hibernate"],
                "profile receives the action order")
            Test.same(savedProfile.powerWindowHibernateIcon, "custom-hibernate", "profile receives the custom hibernation Glyph")
            Test.same(savedProfile.powerWindowHibernateIconSize, 31, "profile receives the custom hibernation icon size")
            Test.same(savedProfile.powerWindowHibernateIconColor, "#89b4fa", "profile receives the custom hibernation icon color")
            Test.same(savedProfile.powerWindowHibernateIconEnabled, false, "profile receives the hidden-icon preference")
            Test.same(savedProfile.animationPowerWindowVisibilityStyle, "slideRight",
                "profile receives the Power Window entrance/exit direction")
            Test.same(savedProfile.animationPowerWindowVisibilityProfile, "ease-in-out",
                "profile receives the Power Window entrance/exit curve")
            Test.same(savedProfile.animationPowerWindowVisibilityDuration, 420,
                "profile receives the Power Window entrance/exit duration")
            Test.deepSame(savedProfile.hotkeyBindings, defaults.hotkeyBindings,
                "scoped Save does not copy the unsaved Hotkeys edit")
            Test.same(Profiles.hasSaveChanges(owner, "powerWindow"), false,
                "Power Window Save clears only its own dirty state")
            Test.same(Profiles.hasSaveChanges(owner, "hotkeys"), true,
                "unrelated Hotkeys dirty state remains available for its own Save")
            Test.same(owner.saveCount, 1, "scoped Save writes exactly once")
        })

        Test.runCase("Power Window scoped Save is a no-op when only another page changed", function() {
            var defaults = {
                powerWindowEnabledActions: ["lock", "suspend", "hibernate", "reboot", "poweroff"],
                powerWindowActionOrder: ["lock", "suspend", "hibernate", "reboot", "poweroff"],
                powerWindowHibernateIcon: "default-hibernate",
                powerWindowHibernateIconSize: 25,
                powerWindowHibernateIconColor: "",
                powerWindowHibernateIconX: 0,
                powerWindowHibernateIconY: 0,
                powerWindowHibernateIconEnabled: true,
                animationPowerWindowVisibilityStyle: "auto",
                animationPowerWindowVisibilityProfile: "ease-out",
                animationPowerWindowVisibilityDuration: 300,
                hotkeyBindings: { "shell.togglePowerWindow": ["Meta", "P"] }
            }
            var current = JSON.parse(JSON.stringify(defaults))
            current.hotkeyBindings = { "shell.togglePowerWindow": ["Meta", "Shift", "P"] }
            var owner = {
                profileDefaults: defaults,
                profileStorageFormat: "sparse-v1",
                profiles: { Work: ({}) },
                activeProfile: "Work",
                profilesRevision: 0,
                profileList: ["Work"],
                colorNames: [],
                resetOverrides: Profiles.diffValue(defaults, current) || ({}),
                snapshotObject: function() { return current },
                save: function() { this.saveCount = Number(this.saveCount || 0) + 1 }
            }

            Test.same(Profiles.saveProfileScope(owner, "Work", "powerWindow"), false,
                "Power Window scoped Save refuses to fall back to all-profile Save")
            Test.same(owner.saveCount || 0, 0, "no-op scoped Save does not write the profile")
            Test.same(Profiles.hasSaveChanges(owner, "hotkeys"), true,
                "unrelated change remains pending")
        })

        Test.runCase("Power Window Reset restores profile values and preserves every unrelated setting", function() {
            var profile = {
                powerWindowEnabledActions: ["lock", "suspend"],
                powerWindowActionOrder: ["suspend", "lock", "reboot", "poweroff", "hibernate"],
                powerWindowHibernateIcon: "profile-hibernate",
                powerWindowHibernateIconSize: 34,
                powerWindowHibernateIconColor: "#a6e3a1",
                powerWindowHibernateIconX: -4,
                powerWindowHibernateIconY: 5,
                powerWindowHibernateIconEnabled: false,
                animationPowerWindowVisibilityStyle: "slideUp",
                animationPowerWindowVisibilityProfile: "ease-in-out",
                animationPowerWindowVisibilityDuration: 610
            }
            var owner = makeOwner({})
            owner.expandedProfileData = function() { return profile }
            owner.defaultConfig = {
                powerWindowEnabledActions: ["lock", "suspend", "hibernate", "reboot", "poweroff"],
                powerWindowActionOrder: ["lock", "suspend", "hibernate", "reboot", "poweroff"],
                animationPowerWindowVisibilityStyle: "auto",
                animationPowerWindowVisibilityProfile: "ease-out",
                animationPowerWindowVisibilityDuration: 300
            }
            owner.save = function() { this.saveCount = Number(this.saveCount || 0) + 1 }
            var config = {
                powerWindowEnabledActions: ["reboot", "poweroff"],
                powerWindowActionOrder: ["poweroff", "reboot", "suspend", "lock", "hibernate"],
                powerWindowHibernateIcon: "unsaved-hibernate",
                powerWindowHibernateIconSize: 12,
                powerWindowHibernateIconColor: "#f38ba8",
                powerWindowHibernateIconX: 8,
                powerWindowHibernateIconY: -8,
                powerWindowHibernateIconEnabled: true,
                animationPowerWindowVisibilityStyle: "fade",
                animationPowerWindowVisibilityProfile: "linear",
                animationPowerWindowVisibilityDuration: 110,
                hotkeyBindings: { "shell.togglePowerWindow": ["Meta", "Shift", "P"] },
                activeTheme: "Nord"
            }

            Resets.resetPowerWindowSettings(owner, config)
            Test.deepSame(config.powerWindowEnabledActions, ["lock", "suspend"],
                "Reset restores the active profile's enabled actions")
            Test.deepSame(config.powerWindowActionOrder, ["suspend", "lock", "reboot", "poweroff", "hibernate"],
                "Reset restores the active profile's action order")
            Test.same(config.powerWindowHibernateIcon, "profile-hibernate", "Reset restores the profile's hibernation Glyph")
            Test.same(config.powerWindowHibernateIconSize, 34, "Reset restores the profile's hibernation icon size")
            Test.same(config.powerWindowHibernateIconColor, "#a6e3a1", "Reset restores the profile's hibernation icon color")
            Test.same(config.powerWindowHibernateIconX, -4, "Reset restores the profile's hibernation icon X offset")
            Test.same(config.powerWindowHibernateIconY, 5, "Reset restores the profile's hibernation icon Y offset")
            Test.same(config.powerWindowHibernateIconEnabled, false, "Reset restores the profile's icon visibility")
            Test.same(config.animationPowerWindowVisibilityStyle, "slideUp",
                "Reset restores the active profile's window direction")
            Test.same(config.animationPowerWindowVisibilityProfile, "ease-in-out",
                "Reset restores the active profile's window easing curve")
            Test.same(config.animationPowerWindowVisibilityDuration, 610,
                "Reset restores the active profile's window duration")
            Test.deepSame(config.hotkeyBindings, { "shell.togglePowerWindow": ["Meta", "Shift", "P"] },
                "Reset leaves unsaved Hotkeys bindings untouched")
            Test.same(config.activeTheme, "Nord", "Reset leaves unrelated theme settings untouched")
            Test.same(owner.saveCount, 1, "Reset persists the refreshed settings snapshot")
            Test.same(Resets.resetScopeContext(owner), null, "Reset scope context is cleared after completion")
        })

        Test.runCase("Bar frame dirty markers isolate the edited nested option group", function() {
            var selectors = {
                layout: { nested: { barSettings: ["orientation"] } },
                order: { nested: { barSettings: ["widgetOrder"] } },
                indicators: { nested: { barSettings: ["showApplications", "showKeyboardLayout", "showUpdates", "showGmail"] } },
                applications: { nested: { barSettings: ["showMinimized", "currentDesktopOnly", "groupApplications", "showWindowCount", "showActiveIndicator"] } },
                keyboard: { nested: { barSettings: ["keyboardIcons", "keyboardIconFonts", "keyboardIconSize", "keyboardIconColor", "keyboardIconX", "keyboardIconY"] } },
                updates: { nested: { barSettings: ["updatesIcon", "updatesIconEnabled", "updatesIconSize", "updatesIconColor", "updatesIconX", "updatesIconY"] } },
                gmail: { nested: { barSettings: ["gmailIcon", "gmailIconEnabled", "gmailIconSize", "gmailIconColor", "gmailIconX", "gmailIconY", "gmailCountFont", "gmailCountFontSize", "gmailCountTextColor", "gmailCountTextX", "gmailCountTextY"] } },
                gmailCount: { nested: { barSettings: ["gmailCountFont", "gmailCountFontSize", "gmailCountTextColor", "gmailCountTextX", "gmailCountTextY"] } }
            }
            var owner = makeOwner({ barSettings: { currentDesktopOnly: true } })
            verifyParity(owner, "keys", selectors.applications, true, "current-desktop option marks the application-list frame")
            verifyParity(owner, "keys", selectors.layout, false, "current-desktop option does not mark Layout")
            verifyParity(owner, "keys", selectors.order, false, "current-desktop option does not mark Widget order")
            verifyParity(owner, "keys", selectors.indicators, false, "current-desktop option does not mark Indicators")
            verifyParity(owner, "keys", selectors.keyboard, false, "current-desktop option does not mark Keyboard layout")
            verifyParity(owner, "keys", selectors.updates, false, "current-desktop option does not mark Updates")
            verifyParity(owner, "keys", selectors.gmail, false, "current-desktop option does not mark Gmail")
            verifyParity(owner, "keys", selectors.gmailCount, false, "current-desktop option does not mark unread-count text")
            verifyParity(owner, "bar", null, true, "page-level Bar Save/Reset still sees the nested option")

            owner.resetOverrides = { barSettings: { gmailCountTextY: 4 } }
            verifyParity(owner, "keys", selectors.gmail, true, "unread-count text marks its containing Gmail frame")
            verifyParity(owner, "keys", selectors.gmailCount, true, "unread-count text marks its own inner frame")
            verifyParity(owner, "keys", selectors.applications, false, "unread-count text does not mark application settings")
            verifyParity(owner, "keys", selectors.updates, false, "unread-count text does not mark Updates")

            owner.resetOverrides = { barSettings: { orientation: "vertical" } }
            verifyParity(owner, "keys", selectors.layout, true, "orientation marks Layout")
            verifyParity(owner, "keys", selectors.order, false, "orientation does not mark Widget order")
        })

        Test.finish("settings-save-reset-scope-registry", 17)
    }
}
