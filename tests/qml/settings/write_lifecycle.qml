import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsResets.js" as Resets
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: settings; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: general; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsGeneralSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: controller; path: Qt.resolvedUrl("../../../components/settings/SettingsProfileController.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: heading; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsPageHeading.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageHost; path: Qt.resolvedUrl("../../../components/settings/SettingsPageHost.qml"); blockLoading: true; printErrors: false }
    FileView { id: registry; path: Qt.resolvedUrl("../../../js/settings/SettingsPageRegistry.js"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }

    function cloneValue(value) {
        return value === undefined ? undefined : JSON.parse(JSON.stringify(value))
    }

    function payloadOverrides(payload) {
        var value = payload && payload.profileOverrides ? payload.profileOverrides : ({})
        return value && value.__profile_replace__ ? value.__profile_replace__ : value
    }

    function initialSettings() {
        return {
            font: "Nerd Font", fontSize: 12, fontScale: 1, uiScale: 1, playerFont: "Nerd Font",
            weatherIconSize: 30, weatherToken: "token-before-write", timerRowSpacing: 4,
            activeTheme: "Default", colors: { accent: "#00aacc", text: "#ffffff" },
            settingsNavigationOrder: { groupOrder: ["appearance", "modules", "dashboard", "launcher", "notifications", "general"], pagesByGroup: { appearance: ["themes", "interface", "settingsWindow"], modules: ["modules", "time", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "osd", "calendar"], dashboard: ["dashboard"], launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"], notifications: ["notifications", "notificationsDnd"], general: ["general", "hotkeys"] } },
            settingsNavigationCollapsedGroups: { appearance: false, modules: false, launcher: false, notifications: false, general: false },
            settingsLastActivePageId: "interface",
            launcherEnabled: true, launcherWidth: 720, launcherHeight: 640,
            launcherItemHeight: 42, launcherItemRadius: 8, launcherRadius: 12,
            launcherBackdropOpacity: 0.72, launcherBackground: "#22334455",
            launcherTitleText: "LAUNCHER", launcherTitleFont: "", launcherTitleFontSize: 18,
            launcherTitleX: 3, launcherTitleY: -4, launcherTitleColor: "#aabbcc", launcherTitleLetterSpacing: 0,
            launcherTitleBold: true, launcherSearchFont: "", launcherSearchFontSize: 14,
            launcherSearchTextColor: "#eeeeee", launcherSearchTextX: -5, launcherSearchTextY: 2,
            launcherSearchHeight: 34, launcherSearchRadius: 8, launcherSearchBackground: "#11223344",
            launcherSearchPlaceholder: "Search", launcherDefaultMode: 0, launcherShowResultCount: true,
            launcherVimKeybinds: false, launcherShowNavigationHints: true,
            launcherNavigationHintsHeight: 24, launcherNavigationHintsFont: "", launcherNavigationHintsFontSize: 11,
            launcherNavigationHintsColor: "", launcherNavigationHintsTextX: 0,
            launcherNavigationHintsTextY: 0, launcherFuzzySearchApps: true,
            launcherFuzzySearchActions: true, launcherFuzzySearchSchemes: true,
            launcherFuzzySearchWallpapers: true, launcherDynamicSchemeVariant: "scheme-tonal-spot",
            launcherWallpaperDirectory: "", launcherCrossSearchProjects: true,
            launcherCrossSearchRunHistory: true, launcherCrossSearchCalculator: true,
            launcherTabOrder: [0,1,2,3,4,5,6,7,8,9],
            launcherTabVisible: [true,true,true,true,true,true,true,true,true,true],
            launcherTabLabels: ["Apps", "Run", "Windows", "Clipboard", "Power", "Network", "Packages", "Pass", "Projects", "Calculator"],
            launcherTabIcons: ["a","b","c","d","e","f","g","h","i","j"],
            launcherDisabledBuiltinActions: [], launcherProjects: [], launcherCustomActions: [],
            launcherFavoriteApps: [], launcherHiddenApps: [],
            geometry: { launcher: [-999999,-999999,720,640], player: [5,6,300,200] },
            moduleFrames: { launcher: false, player: true },
            moduleBackgrounds: { launcher: true, player: true },
            moduleBlurEnabled: { launcher: false, player: false, settings: false },
            moduleMonitors: { launcher: "DP-1" },
            settingsGeometry: [640,40,560,850], settingsMonitorName: "DP-1"
        }
    }

    function makeState(loaded, writerBusy, usePersistenceSave) {
        var current = initialSettings()
        var writer = {
            running: !!writerBusy, processExited: false, tokenOutputFinished: false,
            writerExitCode: -1, commandMode: "set-json-ui", payload: "inflight-original",
            tokenBaseline: "token-before-write", tokenRequested: "token-before-write", tokenResult: ""
        }
        var owner = {
            loaded: !!loaded, pendingWriteRequested: false, writer: writer,
            writerComponent: { createObject: function() {
                return { running: false, processExited: false, tokenOutputFinished: false, writerExitCode: -1, commandMode: "", payload: "", tokenBaseline: "", tokenRequested: "", tokenResult: "" }
            } },
            savedCount: 0, saveCount: 0,
            saved: function() { this.savedCount++ },
            profileStorageFormat: "sparse-v1", profileDefaults: cloneValue(current),
            profiles: {}, activeProfile: "", profileList: [], profilesRevision: 0,
            colorNames: ["accent", "text"], themeManagedColorNames: ["accent", "text"], moduleNames: [],
            timerPresetDefaults: [5,7,15], customThemes: {}, activeTheme: "Default",
            themeDraft: {}, themeDraftSource: "Default", themeDraftRevision: 0, themeStateRevision: 0,
            moduleFrames: cloneValue(current.moduleFrames), moduleBackgrounds: cloneValue(current.moduleBackgrounds),
            moduleBlurEnabled: cloneValue(current.moduleBlurEnabled), moduleMonitors: cloneValue(current.moduleMonitors),
            geometry: cloneValue(current.geometry), settingsGeometry: cloneValue(current.settingsGeometry),
            settingsMonitorName: current.settingsMonitorName, defaultConfig: cloneValue(current),
            defaultGeometry: cloneValue(current.geometry), defaultModuleBlurEnabled: cloneValue(current.moduleBlurEnabled),
            resetOverrides: {}, weatherToken: "token-before-write", persistedWeatherToken: "token-before-write",
            snapshotObject: function() {
                var snapshot = cloneValue(current)
                snapshot.weatherToken = this.weatherToken
                snapshot.activeTheme = this.activeTheme
                snapshot.geometry = cloneValue(this.geometry)
                snapshot.moduleFrames = cloneValue(this.moduleFrames)
                snapshot.moduleBackgrounds = cloneValue(this.moduleBackgrounds)
                snapshot.moduleBlurEnabled = cloneValue(this.moduleBlurEnabled)
                snapshot.moduleMonitors = cloneValue(this.moduleMonitors)
                snapshot.settingsGeometry = cloneValue(this.settingsGeometry)
                snapshot.settingsMonitorName = this.settingsMonitorName
                return snapshot
            },
            applyObject: function(value) {
                current = cloneValue(value)
                if (value.weatherToken !== undefined) this.weatherToken = String(value.weatherToken || "")
                if (value.activeTheme !== undefined) this.activeTheme = value.activeTheme
                if (value.geometry !== undefined) this.geometry = cloneValue(value.geometry)
                if (value.moduleFrames !== undefined) this.moduleFrames = cloneValue(value.moduleFrames)
                if (value.moduleBackgrounds !== undefined) this.moduleBackgrounds = cloneValue(value.moduleBackgrounds)
                if (value.moduleBlurEnabled !== undefined) this.moduleBlurEnabled = cloneValue(value.moduleBlurEnabled)
                if (value.moduleMonitors !== undefined) this.moduleMonitors = cloneValue(value.moduleMonitors)
                if (value.settingsGeometry !== undefined) this.settingsGeometry = cloneValue(value.settingsGeometry)
                if (value.settingsMonitorName !== undefined) this.settingsMonitorName = value.settingsMonitorName
            },
            rebuildProfileList: function() { Profiles.rebuildProfileList(this) },
            profileNames: function() { return Profiles.profileNames(this) },
            expandedProfileData: function(name) { return Profiles.expandedProfileByName(this, name) },
            resetUnavailable: function(message) { this.resetMessage = message },
            save: function() {
                if (usePersistenceSave) return Persistence.save(this, {})
                this.saveCount++
            }
        }
        return { owner: owner, writer: writer, getCurrent: function() { return current }, setCurrent: function(value) { current = cloneValue(value) } }
    }

    Component.onCompleted: {
        Test.begin()

        // test_settings_save_before_initial_load.sh
        Test.runCase("startup saves wait for the initial disk load and flush the newest state", function() {
            var state = makeState(false, false, true)
            var owner = state.owner
            var writer = state.writer
            var current = state.getCurrent()
            current.launcherItemRadius = 7
            Persistence.save(owner, {})
            Test.same(writer.running, false, "pre-load save does not start the writer")
            Test.same(writer.payload, "inflight-original", "pre-load save preserves unknown disk state")
            Test.same(owner.pendingWriteRequested, true, "pre-load save queues a pending snapshot")
            Test.same(owner.savedCount, 1, "pre-load save still emits feedback")
            owner.loaded = true
            current.launcherItemRadius = 13
            owner.activeProfile = "night"
            owner.profiles.night = { fontSize: 14 }
            Test.same(Persistence.flushPendingWrite(owner, {}), true, "queued snapshot flushes after initial load")
            Test.same(writer.running, true, "flush starts exactly one writer")
            Test.same(owner.pendingWriteRequested, false, "successful flush clears pending state")
            var payload = JSON.parse(writer.payload)
            Test.same(payload.settingsPersistenceFormat, "profile-overrides-v1", "compact profile overlay format is written")
            Test.same(payload.profileStorageFormat, "sparse-v1", "canonical sparse profile format is written")
            Test.same(payload.activeProfile, "night", "latest active profile is persisted")
            Test.same(payloadOverrides(payload).launcherItemRadius, 13, "latest UI value is captured")
            current.launcherItemRadius = 19
            Persistence.save(owner, {})
            Test.same(owner.pendingWriteRequested, true, "save during the new write queues a follow-up")
            Test.same(payloadOverrides(JSON.parse(writer.payload)).launcherItemRadius, 13, "in-flight payload stays immutable")
            writer.running = false
            Test.same(Persistence.flushPendingWrite(owner, {}), true, "latest queued snapshot launches after writer completes")
            Test.same(payloadOverrides(JSON.parse(writer.payload)).launcherItemRadius, 19, "follow-up contains newest UI value")
            Test.same(owner.pendingWriteRequested, false, "follow-up clears pending flag")
        })

        // test_settings_ui_save_coalescing.sh
        Test.runCase("rapid settings saves coalesce without mutating an in-flight payload", function() {
            var state = makeState(true, true, true)
            var owner = state.owner
            var writer = state.writer
            var current = state.getCurrent()
            current.font = "A"
            current.launcherItemRadius = 4
            owner.profiles = { day: { fontSize: 12 }, night: { fontSize: 14 } }
            owner.activeProfile = "day"
            owner.savedCount = 0
            var originalPayload = writer.payload
            Persistence.save(owner, {})
            current.font = "B"; current.launcherItemRadius = 8; owner.activeProfile = "night"
            Persistence.save(owner, {})
            current.font = "C"; current.launcherItemRadius = 11; owner.activeProfile = "day"
            Persistence.save(owner, {})
            Test.same(owner.pendingWriteRequested, true, "burst of saves collapses to one pending snapshot")
            Test.same(writer.payload, originalPayload, "first in-flight payload is immutable")
            writer.running = false
            Test.same(Persistence.flushPendingWrite(owner, {}), true, "latest burst launches once writer is idle")
            var payload = JSON.parse(writer.payload)
            Test.same(payload.settingsPersistenceFormat, "profile-overrides-v1", "coalesced write uses overlay format")
            Test.same(payloadOverrides(payload).launcherItemRadius, 11, "coalesced payload contains latest launcher radius")
            Test.same(payloadOverrides(payload).font, "C", "coalesced payload contains latest font")
            Test.same(payload.activeProfile, "day", "coalesced payload contains latest profile")
            Test.same(owner.pendingWriteRequested, false, "first coalesced flush clears pending flag")
            writer.running = true
            current.launcherItemRadius = 15; owner.activeProfile = "night"
            Persistence.save(owner, {})
            current.launcherItemRadius = 19; owner.activeProfile = "day"
            Persistence.save(owner, {})
            Test.same(owner.pendingWriteRequested, true, "second save burst is queued behind active write")
            writer.running = false
            Test.same(Persistence.flushPendingWrite(owner, {}), true, "second burst starts after completion")
            payload = JSON.parse(writer.payload)
            Test.same(payloadOverrides(payload).launcherItemRadius, 19, "second burst persists its final value")
            Test.same(payload.activeProfile, "day", "second burst persists final profile")
            Test.same(owner.savedCount, 5, "each save request still emits feedback")
            Test.same(settings.text().indexOf('if (String(root.weatherToken || "").trim() === requestedToken)') >= 0, true, "late writer responses cannot overwrite a newer token edit")
        })

        // test_settings_writer_completion_signal_race.sh
        Test.runCase("Process exit and stdout completion can arrive in either order", function() {
            var orders = ["process-exit-first", "stdout-first"]
            for (var i = 0; i < orders.length; ++i) {
                var state = makeState(true, false, true)
                var owner = state.owner
                var writer = state.writer
                writer.payload = JSON.stringify({ revision: 1 })
                writer.tokenBaseline = "baseline-1"
                writer.tokenRequested = "baseline-1"
                if (orders[i] === "process-exit-first") writer.processExited = true
                else writer.tokenOutputFinished = true
                var current = state.getCurrent()
                current.font = "newest-" + orders[i]
                Persistence.save(owner, {})
                Test.same(owner.pendingWriteRequested, true, orders[i] + " queues a save until both signals arrive")
                Test.same(writer.payload, JSON.stringify({ revision: 1 }), orders[i] + " preserves the first payload")
                Test.same(writer.tokenBaseline, "baseline-1", orders[i] + " preserves the token baseline")
                Test.same(Persistence.flushPendingWrite(owner, {}), false, orders[i] + " cannot flush before both callbacks")
                writer.processExited = false
                writer.tokenOutputFinished = false
                Test.same(Persistence.flushPendingWrite(owner, {}), true, orders[i] + " flushes after both callbacks finalize")
                Test.same(payloadOverrides(JSON.parse(writer.payload)).font, "newest-" + orders[i], orders[i] + " persists newest font")
                Test.same(writer.running, true, orders[i] + " starts the queued writer")
            }
        })

        // test_settings_profile_scoped_save.sh
        Test.runCase("profile-scoped saves capture only their selected settings section", function() {
            var state = makeState(true, false, false)
            var owner = state.owner
            var current = state.getCurrent()
            owner.profileDefaults = cloneValue(current)
            owner.profiles = { Work: Profiles.sparseProfile(owner, cloneValue(current)) }
            owner.activeProfile = "Work"
            owner.resetOverrides = {}
            current.weatherIconSize = 42
            current.timerRowSpacing = 9
            current.weatherToken = "new-global-token"
            Test.same(Profiles.saveProfileScope(owner, "Work", "weather"), true, "weather scope saves changed weather fields")
            var saved = Profiles.expandedProfileByName(owner, "Work")
            Test.same(saved.weatherIconSize, 42, "weather icon size is captured")
            Test.same(saved.timerRowSpacing, 4, "unrelated unsaved timer value remains at profile baseline")
            Test.same(current.timerRowSpacing, 9, "live timer value is not altered by weather save")
            Test.same(saved.weatherToken, undefined, "installation token is not saved into named profile")
            Test.same(owner.resetOverrides.weatherIconSize, undefined, "saved weather edit leaves reset cache")
            Test.same(owner.resetOverrides.timerRowSpacing, 9, "unrelated unsaved timer edit remains in reset cache")
            Test.same(Profiles.saveProfileScope(owner, "Work", "timer"), true, "timer scope then saves its own edits")
            saved = Profiles.expandedProfileByName(owner, "Work")
            Test.same(saved.timerRowSpacing, 9, "timer scope captures the pending timer value")
            Test.same(saved.weatherIconSize, 42, "timer save preserves the previously saved weather value")
            current.fontSize = 14
            current.playerFont = "Custom Player Font"
            Test.same(Profiles.saveProfileScope(owner, "Work", "general"), true, "general scope saves general settings")
            saved = Profiles.expandedProfileByName(owner, "Work")
            Test.same(saved.fontSize, 14, "general scope captures font size")
            Test.same(saved.playerFont, "Nerd Font", "general scope leaves player font unsaved")
            current.colors.accent = "#123456"
            current.colors.text = "#eeeeee"
            current.activeTheme = "Changed Theme"
            Test.same(Profiles.saveProfileScope(owner, "Work", "colors", ["accent"]), true, "single-color group saves")
            saved = Profiles.expandedProfileByName(owner, "Work")
            Test.same(saved.colors.accent, "#123456", "selected color is saved")
            Test.same(saved.colors.text, "#ffffff", "unselected color remains at baseline")
            Test.same(saved.activeTheme, "Default", "color-group save does not change theme identity")
        })

        // Legacy profile lifecycle regression coverage.
        Test.runCase("profile save/load/delete lifecycle and Reset All preserve active profile semantics", function() {
            var state = makeState(true, false, false)
            var owner = state.owner
            var current = state.getCurrent()
            owner.profileDefaults = {
                fontSize: 12, activeTheme: "Default", colors: { accent: "#00aacc", text: "#ffffff" },
                settingsNavigationOrder: { groupOrder: ["appearance", "modules", "dashboard", "launcher", "general"], pagesByGroup: { appearance: ["themes", "settingsWindow"], modules: ["timers", "player"], dashboard: ["dashboard"], launcher: ["launcher"], general: ["general"] } }
            }
            state.setCurrent(cloneValue(owner.profileDefaults))
            owner.customThemes = {}
            owner.themeDraft = {}
            owner.themeDraftSource = "Default"
            owner.themeDraftRevision = 0
            owner.themeStateRevision = 0
            owner.profiles = {}
            owner.activeProfile = ""
            current = state.getCurrent()
            Test.same(Profiles.saveProfile(owner, "Work"), true, "first profile saves")
            current.fontSize = 20
            Test.same(Profiles.saveProfile(owner, "Travel"), true, "second profile saves")
            Test.same(owner.activeProfile, "Travel", "latest saved profile becomes active")
            for (var cycle = 0; cycle < 40; ++cycle) {
                var name = cycle % 2 === 0 ? "Work" : "Travel"
                Test.same(Profiles.loadProfile(owner, name), true, "repeated profile load succeeds " + cycle)
                Test.same(owner.activeProfile, name, "active profile follows loaded profile " + cycle)
                Test.same(state.getCurrent().fontSize, cycle % 2 === 0 ? 12 : 20, "loaded value matches profile " + cycle)
            }
            Test.same(Profiles.loadProfile(owner, "Work"), true, "Work is active before inactive deletion")
            Test.same(Profiles.deleteProfile(owner, "Travel"), true, "inactive profile can be deleted")
            Test.same(owner.activeProfile, "Work", "deleting inactive profile preserves active profile")
            Test.deepSame(Profiles.profileNames(owner), ["Work"], "profile list refreshes after inactive deletion")
            current = state.getCurrent()
            current.fontSize = 17
            Test.same(Profiles.deleteProfile(owner, "Work"), true, "active profile can be deleted")
            Test.same(owner.activeProfile, "", "deleting active profile clears its name")
            Test.same(state.getCurrent().fontSize, 17, "deleting profile preserves live settings")
            Test.deepSame(Profiles.profileNames(owner), [], "profile list is empty after deletion")
            current = state.getCurrent()
            current.fontSize = 14
            Test.same(Profiles.saveProfile(owner, "Reset Target"), true, "reset target profile saves")
            state.getCurrent().fontSize = 28
            var themes = { builtinThemeNames: ["Default"], palette: function(name) { return name === "Default" ? { accent: "#00aacc", text: "#ffffff" } : {} } }
            var beforeReset = owner.saveCount
            Resets.resetAllSettings(owner, themes, ["accent", "text"])
            Test.same(state.getCurrent().fontSize, 14, "Reset All restores active profile baseline")
            Test.same(owner.activeProfile, "Reset Target", "Reset All retains active profile identity")
            Test.same(owner.saveCount, beforeReset + 1, "Reset All persists exactly once")
            owner.activeProfile = ""
            state.getCurrent().fontSize = 31
            var withoutProfileSaves = owner.saveCount
            Resets.resetAllSettings(owner, themes, ["accent", "text"])
            Test.same(state.getCurrent().fontSize, 31, "Reset All without profile leaves settings unchanged")
            Test.same(owner.saveCount, withoutProfileSaves, "Reset All without profile does not persist")
            Test.same(owner.resetMessage, "Сначала сохраните профиль", "user receives missing-profile message")
            var generalText = general.text()
            var pageLine = generalText.split("\n").filter(function(line) { return line.indexOf("function onCurrentPageIdChanged()") >= 0 })[0] || ""
            var subtabLine = generalText.split("\n").filter(function(line) { return line.indexOf("function onCurrentPageSubTabIndexChanged()") >= 0 })[0] || ""
            Test.check(pageLine.indexOf("pendingDeleteProfileName = \"\"") >= 0 && pageLine.indexOf("loadProfile(") < 0 && pageLine.indexOf("saveProfile(") < 0 && pageLine.indexOf("deleteProfile(") < 0, "page navigation dismisses delete confirmation without mutating profiles")
            Test.check(subtabLine.indexOf("pendingDeleteProfileName = \"\"") >= 0 && subtabLine.indexOf("loadProfile(") < 0 && subtabLine.indexOf("saveProfile(") < 0 && subtabLine.indexOf("deleteProfile(") < 0, "subtab navigation dismisses delete confirmation without mutating profiles")
            Test.same(controller.text().indexOf("function refreshProfileModel()") >= 0, true, "profile controller rebuilds its model")
            Test.same(controller.text().indexOf("function indexOfProfile(name)") >= 0, true, "profile controller resolves profile selection")
            Test.same(heading.text().indexOf("readonly property bool canResetAll:") >= 0
                      && heading.text().indexOf("root.host.requestTotalResetConfirmation()") >= 0, true,
                      "Total Reset availability is shared by every page heading")
            Test.same(widget.text().indexOf("function requestTotalResetConfirmation()") >= 0
                      && widget.text().indexOf("onAccepted: root.performTotalReset()") >= 0, true,
                      "Total Reset is guarded by an explicit confirmation dialog")
            Test.same(pageHost.text().indexOf("root.host.currentPageSubTabs") >= 0, true, "page host renders the current profile-aware subtab model")
            Test.same(registry.text().indexOf('{ id: "general", saveScope: "", subTabs: ["Профили", "Хранилища"] }') >= 0, true, "General profile page retains its explicit subtabs")
            Test.same(windowSection.text().indexOf('currentPageId === "general"') < 0, true, "Settings Window section does not own General profile controls")
        })

        // test_settings_profile_reset_during_pending_write.sh
        Test.runCase("profile load and launcher reset coalesce behind an active write without reverting external token", function() {
            var state = makeState(true, true, true)
            var owner = state.owner
            var writer = state.writer
            var current = state.getCurrent()
            owner.profileDefaults = Profiles.captureDefaults(owner)
            writer.payload = JSON.stringify(Persistence.payloadObject(owner, {}))
            var originalInflight = writer.payload
            Test.same(Profiles.saveProfile(owner, "Work"), true, "known-good profile saves while previous writer is active")
            Test.same(owner.pendingWriteRequested, true, "profile save queues behind active write")
            var expectedProfile = owner.expandedProfileData("Work")
            current.launcherWidth = 980; current.launcherHeight = 790; current.launcherItemRadius = 29
            owner.geometry = { launcher: [120,240,980,790] }
            owner.moduleFrames = { launcher: true, player: true }
            owner.moduleBackgrounds = { launcher: false, player: true }
            owner.moduleMonitors = { launcher: "DP-2" }
            Test.same(Profiles.loadProfile(owner, "Work"), true, "loading profile while writer is active succeeds")
            current = state.getCurrent()
            current.launcherWidth = 999; current.launcherHeight = 888; current.launcherItemRadius = 30
            owner.geometry = { launcher: [500,400,999,888] }
            owner.moduleFrames = { launcher: true, player: true }
            owner.moduleBackgrounds = { launcher: false, player: true }
            owner.moduleMonitors = { launcher: "DP-3" }
            Resets.resetLauncherSettings(owner, current)
            current = state.getCurrent()
            Test.same(current.launcherWidth, expectedProfile.launcherWidth, "launcher width resets to active profile")
            Test.same(current.launcherHeight, expectedProfile.launcherHeight, "launcher height resets to active profile")
            Test.same(owner.pendingWriteRequested, true, "reset remains queued until both completion signals finish")
            Test.same(writer.payload, originalInflight, "active payload remains immutable during profile actions")
            var externalToken = "token-from-external-writer"
            writer.running = false; writer.processExited = true; writer.tokenOutputFinished = true
            writer.writerExitCode = 0; writer.tokenResult = externalToken
            if (String(owner.weatherToken || "").trim() === String(writer.tokenRequested || "").trim()) owner.weatherToken = externalToken
            owner.persistedWeatherToken = externalToken
            writer.processExited = false; writer.tokenOutputFinished = false; writer.writerExitCode = -1
            Test.same(Persistence.flushPendingWrite(owner, {}), true, "queued reset writes after the old process and stdout callbacks finalize")
            var finalPayload = JSON.parse(writer.payload)
            Test.same(finalPayload.activeProfile, "Work", "final payload retains active profile")
            Test.same(finalPayload.weatherToken, externalToken, "profile reset does not revert externally committed weather token")
            Test.same(finalPayload.profiles.Work !== undefined, true, "saved profile remains in final payload")
            Test.same(owner.pendingWriteRequested, false, "pending state clears after launching coalesced snapshot")
            var effective = Profiles.mergeValue(expectedProfile, payloadOverrides(finalPayload))
            Test.same(effective.launcherWidth, expectedProfile.launcherWidth, "final persisted launcher width matches profile baseline")
            Test.same(effective.launcherHeight, expectedProfile.launcherHeight, "final persisted launcher height matches profile baseline")
            Test.same(effective.launcherItemRadius, expectedProfile.launcherItemRadius, "final persisted launcher radius matches profile baseline")
            Test.deepSame(effective.geometry.launcher, expectedProfile.geometry.launcher, "launcher geometry matches profile")
            Test.same(effective.moduleFrames.launcher, expectedProfile.moduleFrames.launcher, "launcher frame setting matches profile")
            Test.same(effective.moduleBackgrounds.launcher, expectedProfile.moduleBackgrounds.launcher, "launcher background setting matches profile")
            Test.same(effective.moduleMonitors.launcher, expectedProfile.moduleMonitors.launcher, "launcher monitor matches profile")
        })

        Test.finish("settings-write-lifecycle", 6)
    }
}
