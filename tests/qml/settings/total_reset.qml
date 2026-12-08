import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsResets.js" as Resets
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: widgetSource; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: headingSource; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsPageHeading.qml"); blockLoading: true; printErrors: false }
    FileView { id: generalSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsGeneralSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: resetSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }

    function cloneValue(value) {
        return value === undefined ? undefined : JSON.parse(JSON.stringify(value))
    }

    function makeOwner(profile, writerBusy) {
        var current = {
            fontSize: 24,
            playerFontSize: 19,
            cavaBars: 12,
            notificationsDefaultTimeout: 9000,
            calendarAlwaysVisible: true,
            dashboardCardSizes: { today: "expanded" },
            geometry: { calendar: [20, 30, 700, 500] },
            activeTheme: "Draft theme",
            colors: { accent: "#ff0000", text: "#eeeeee" }
        }
        var writer = {
            running: !!writerBusy,
            processExited: false,
            tokenOutputFinished: false,
            writerExitCode: -1,
            commandMode: "set-json-ui",
            payload: "immutable-inflight-payload",
            tokenBaseline: "installation-token",
            tokenRequested: "installation-token",
            tokenResult: ""
        }
        var owner = {
            loaded: true,
            activeProfile: "Work",
            profiles: { Work: cloneValue(profile) },
            profileDefaults: cloneValue(profile),
            profileStorageFormat: "sparse-v1",
            customThemes: {},
            themeManagedColorNames: ["accent", "text"],
            activeTheme: "Draft theme",
            themeDraft: {},
            themeDraftSource: "Draft theme",
            themeDraftRevision: 0,
            themeStateRevision: 0,
            weatherToken: "installation-token",
            resetOverrides: {
                fontSize: 24,
                cavaBars: 12,
                notificationsDefaultTimeout: 9000
            },
            writer: writer,
            pendingWriteRequested: false,
            savedCount: 0,
            saveCount: 0,
            applyCount: 0,
            rebuildCount: 0,
            resetMessage: "",
            current: current,
            expandedProfileData: function(name) {
                return String(name) === "Work" ? cloneValue(this.profiles.Work) : null
            },
            applyObject: function(snapshot) {
                this.applyCount++
                this.current = cloneValue(snapshot)
                if (snapshot.weatherToken !== undefined)
                    this.weatherToken = String(snapshot.weatherToken || "")
            },
            snapshotObject: function() {
                var value = cloneValue(this.current)
                value.weatherToken = this.weatherToken
                return value
            },
            rebuildProfileList: function() { this.rebuildCount++ },
            save: function() { return Persistence.save(this, {}) },
            saved: function() { this.savedCount++ },
            resetUnavailable: function(message) { this.resetMessage = String(message || "") }
        }
        return owner
    }

    function themes() {
        return {
            builtinThemeNames: ["Default"],
            palette: function(name) {
                return name === "Default" ? { accent: "#00aacc", text: "#ffffff" } : {}
            }
        }
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("Total Reset restores the complete active profile without changing the saved profile", function() {
            var profile = {
                fontSize: 12,
                playerFontSize: 13,
                cavaBars: 48,
                notificationsDefaultTimeout: 6000,
                calendarAlwaysVisible: false,
                dashboardCardSizes: { today: "compact", media: "expanded" },
                geometry: { calendar: [5, 65, 315, 285] },
                activeTheme: "Default",
                colors: { accent: "#00aacc", text: "#ffffff" }
            }
            var owner = makeOwner(profile, false)
            var savedProfileBefore = cloneValue(owner.profiles.Work)
            var result = Resets.resetAllSettings(owner, themes(), ["accent", "text"])
            Test.same(result, true, "Total Reset reports success for an available active profile")
            Test.deepSame(owner.current, profile, "every profile-owned setting is restored from the expanded profile")
            Test.same(owner.activeProfile, "Work", "active profile identity is retained")
            Test.deepSame(owner.profiles.Work, savedProfileBefore, "saved profile data is never modified")
            Test.same(owner.weatherToken, "installation-token", "installation-only weather token is preserved")
            Test.same(owner.activeTheme, "Default", "active theme identity is restored")
            Test.same(owner.themeDraftSource, "Default", "theme draft follows the restored profile")
            Test.same(owner.applyCount, 1, "complete profile snapshot is applied exactly once")
            Test.same(owner.rebuildCount, 1, "profile list is refreshed after the reload")
            Test.same(owner.savedCount, 1, "settings persistence is requested exactly once")
        })

        Test.runCase("Total Reset refreshes dirty state even while a previous disk write is active", function() {
            var profile = {
                fontSize: 12,
                playerFontSize: 13,
                cavaBars: 48,
                notificationsDefaultTimeout: 6000,
                calendarAlwaysVisible: false,
                dashboardCardSizes: { today: "compact" },
                geometry: { calendar: [5, 65, 315, 285] },
                activeTheme: "Default",
                colors: { accent: "#00aacc", text: "#ffffff" }
            }
            var owner = makeOwner(profile, true)
            owner.applyObject(cloneValue(profile))
            // A busy writer queues the follow-up snapshot and cannot refresh the
            // dirty cache itself, so Settings.qml explicitly does this after Reset.
            owner.current = cloneValue(profile)
            Test.same(Persistence.save(owner, {}), undefined, "busy persistence writer accepts the queued follow-up")
            Test.same(owner.pendingWriteRequested, true, "follow-up persistence remains queued")
            Persistence.refreshResetOverridesCache(owner, {})
            Test.deepSame(owner.resetOverrides, {}, "dirty state is cleared immediately after applying the active profile")
        })

        Test.runCase("Total Reset without an active profile is a safe no-op", function() {
            var owner = makeOwner({ fontSize: 12 }, false)
            owner.activeProfile = ""
            owner.profiles = {}
            owner.current.fontSize = 24
            var before = cloneValue(owner.current)
            var result = Resets.resetAllSettings(owner, themes(), ["accent", "text"])
            Test.same(result, false, "missing active profile is reported as failure")
            Test.deepSame(owner.current, before, "settings remain untouched")
            Test.same(owner.applyCount, 0, "no profile snapshot is applied")
            Test.same(owner.savedCount, 0, "no persistence write is started")
            Test.same(owner.resetMessage, "Сначала сохраните профиль", "missing-profile explanation is preserved")
        })

        Test.runCase("Total Reset is available from shared page headings and requires confirmation", function() {
            var heading = headingSource.text()
            var widget = widgetSource.text()
            Test.check(heading.indexOf('canResetScope("all")') >= 0, "shared heading tracks all unsaved profile changes")
            Test.check(heading.indexOf('root.host.requestTotalResetConfirmation()') >= 0, "global Reset button requests confirmation from the page host")
            Test.check(widget.indexOf('function requestTotalResetConfirmation()') >= 0, "SettingsWidget owns the confirmation request")
            Test.check(widget.indexOf('title: "Тотальный сброс"') >= 0, "confirmation dialog has an explicit destructive title")
            Test.check(widget.indexOf('totalResetConfirmation.reject()') >= 0, "user can cancel without applying changes")
            Test.check(widget.indexOf('onAccepted: root.performTotalReset()') >= 0, "only confirmation invokes the Total Reset operation")
            Test.check(widget.indexOf('Все несохранённые изменения во всех разделах будут отменены') >= 0, "dialog explains the effect before confirming")
        })

        Test.runCase("Total Reset lives in the shared heading rather than General-only profile controls", function() {
            var general = generalSource.text()
            var settings = settingsSource.text()
            var reset = resetSource.text()
            Test.check(general.indexOf('settings.resetAllSettings()') < 0, "General no longer owns a duplicate reset action")
            Test.check(settings.indexOf('SettingsPersistence.refreshResetOverridesCache(root, Config)') >= 0, "Settings clears dirty-state immediately after Total Reset")
            Test.check(settings.indexOf('if (!reset) return false') >= 0, "failed reset is reported without pretending success")
            Test.check(reset.indexOf('var snapshot = JSON.parse(JSON.stringify(profile))') >= 0, "Reset applies a clone rather than mutating profile data")
            Test.check(reset.indexOf('return true') >= 0, "Reset returns a success result to the confirmation host")
        })

        Test.finish("settings-total-reset", 5)
    }
}
