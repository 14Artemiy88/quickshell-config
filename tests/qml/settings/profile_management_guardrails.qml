import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: controllerSource; path: Qt.resolvedUrl("../../../components/settings/SettingsProfileController.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsGeneralSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        var defaults = {
            fontSize: 12, font: "Nerd Font", colors: { accent: "#00aacc", text: "#ffffff" },
            modules: { time: true, calendar: true }, geometry: { time: [1, 2, 300, 60] },
            settingsNavigationOrder: {
                groupOrder: ["appearance", "modules", "dashboard", "launcher", "general"],
                pagesByGroup: {
                    appearance: ["themes", "settingsWindow"],
                    modules: ["modules", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "calendar", "notifications"],
                    dashboard: ["dashboard"], launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"],
                    general: ["general"]
                }
            }
        }
        function clone(value) { return JSON.parse(JSON.stringify(value)) }
        function makeOwner() {
            return {
                profileDefaults: clone(defaults), profileStorageFormat: "sparse-v1",
                profiles: ({}), activeProfile: "", profileList: [], profilesRevision: 0,
                resetOverrides: ({}), current: clone(defaults), saveCount: 0,
                colorNames: ["accent", "text"],
                snapshotObject: function() { return clone(this.current) },
                applyObject: function(value) { this.current = clone(value) },
                save: function() { this.saveCount++ },
                rebuildProfileList: function() {
                    this.profileList = Object.keys(this.profiles).sort(function(a, b) { return a.localeCompare(b) })
                    this.profilesRevision++
                },
                expandedProfileData: function(name) { return Profiles.expandedProfileByName(this, name) }
            }
        }

        Test.runCase("new profile names normalize safely and reject collisions", function() {
            var owner = makeOwner()
            Test.same(Profiles.saveProfile(owner, "  Work  "), true, "trimmed new profile saves")
            Test.same(owner.activeProfile, "Work", "normalized name becomes active")
            Test.deepSame(owner.profileList, ["Work"], "normalized catalog contains one name")
            var detachedNames = Profiles.profileNames(owner)
            detachedNames.push("not-a-real-profile")
            Test.same(owner.profileList.length, 1, "profileNames returns a defensive copy")
            owner.current.fontSize = 15
            Test.same(Profiles.saveProfile(owner, "Work"), true, "saving an existing name updates it")
            Test.same(owner.profileList.length, 1, "updating an existing profile does not duplicate it")
            Test.same(owner.expandedProfileData("Work").fontSize, 15, "updated profile expands the latest snapshot")
            var prefix = "A".repeat(32)
            Test.same(Profiles.saveProfile(owner, prefix), true, "32-character name is accepted")
            var before = clone(owner.profiles[prefix])
            Test.same(Profiles.saveProfile(owner, prefix + "-collision"), false, "long new name is rejected")
            Test.deepSame(owner.profiles[prefix], before, "rejected long name cannot overwrite the 32-character prefix")
            Test.same(Object.keys(owner.profiles).some(function(name) { return name.length > 32 }), false,
                      "new catalog entries never exceed the name limit")
            Test.same(Profiles.saveProfile(owner, "   "), false, "blank names are rejected")
        })

        Test.runCase("legacy long profile names remain editable without truncation", function() {
            var owner = makeOwner()
            var legacyName = "Legacy Profile Name Longer Than Thirty Two"
            Object.defineProperty(owner.profiles, legacyName, {
                value: Profiles.sparseProfile(owner, clone(defaults)), enumerable: true, configurable: true, writable: true
            })
            owner.activeProfile = legacyName
            owner.rebuildProfileList()
            owner.current.fontSize = 17
            Test.same(Profiles.saveProfileScope(owner, legacyName, "general"), true,
                      "scoped save accepts the exact legacy key")
            Test.same(Object.prototype.hasOwnProperty.call(owner.profiles, legacyName), true,
                      "scoped save retains the full legacy key")
            Test.same(Object.prototype.hasOwnProperty.call(owner.profiles, legacyName.slice(0, 32)), false,
                      "scoped save does not create a truncated collision")
            Test.same(owner.expandedProfileData(legacyName).fontSize, 17,
                      "scoped update is visible through the exact legacy key")
            owner.current.fontSize = 18
            Test.same(Profiles.saveProfile(owner, legacyName), true,
                      "full save also keeps an existing legacy name editable")
            Test.same(owner.profileList.includes(legacyName), true,
                      "profile list continues to expose the full legacy name")
        })

        Test.runCase("prototype-sensitive names remain ordinary own catalog keys", function() {
            var owner = makeOwner()
            Test.same(Profiles.loadProfile(owner, "toString"), false, "inherited prototype names are not profiles")
            Test.same(Profiles.deleteProfile(owner, "constructor"), false, "inherited constructor is not deletable")
            Test.same(Profiles.expandedProfileByName(owner, "toString"), null,
                      "inherited prototype data cannot be expanded as a profile")
            var reservedNames = ["__proto__", "constructor", "toString"]
            for (var i = 0; i < reservedNames.length; ++i) {
                var name = reservedNames[i]
                Test.same(Profiles.saveProfile(owner, name), true, "safe own-key write: " + name)
                Test.same(Object.prototype.hasOwnProperty.call(owner.profiles, name), true,
                          "catalog owns reserved name: " + name)
                Test.same(Profiles.loadProfile(owner, name), true, "safe own-key load: " + name)
            }
            Test.deepSame(Object.keys(owner.profiles).sort(), reservedNames,
                          "reserved names round-trip as own enumerable keys")
            Test.same(Profiles.deleteProfile(owner, "__proto__"), true, "reserved own key can be deleted")
            Test.same(Object.prototype.hasOwnProperty.call(owner.profiles, "__proto__"), false,
                      "deleting reserved own key removes it")

            var storedProfiles = ({})
            Object.defineProperty(storedProfiles, "__proto__", {
                value: Profiles.sparseProfile(owner, clone(defaults)), enumerable: true, configurable: true, writable: true
            })
            var expanded = Profiles.expandStoredSettings(owner, {
                settingsPersistenceFormat: "profile-overrides-v1", settingsSchemaVersion: 1,
                profileStorageFormat: "sparse-v1", profiles: storedProfiles, activeProfile: "__proto__",
                profileOverrides: ({}), customThemes: ({})
            })
            Test.same(Object.prototype.hasOwnProperty.call(expanded.profiles, "__proto__"), true,
                      "startup migration preserves unusual own profile keys")
            Test.same(expanded.activeProfile, "__proto__", "startup migration retains reserved active profile identity")
        })

        Test.runCase("deleting active and inactive profiles preserves live settings", function() {
            var owner = makeOwner()
            owner.current.fontSize = 14
            Test.same(Profiles.saveProfile(owner, "Active"), true, "active profile is created")
            owner.current.fontSize = 16
            Test.same(Profiles.saveProfile(owner, "Other"), true, "second profile is created")
            Test.same(Profiles.loadProfile(owner, "Active"), true, "active profile can be reselected")
            Test.same(Profiles.deleteProfile(owner, "Other"), true, "inactive profile can be removed")
            Test.same(owner.activeProfile, "Active", "deleting an inactive profile keeps the active identity")
            owner.current.fontSize = 19
            Test.same(Profiles.deleteProfile(owner, "Active"), true, "active profile can be removed")
            Test.same(owner.activeProfile, "", "deleting active profile clears only its identity")
            Test.same(owner.current.fontSize, 19, "deleting active profile retains the live settings snapshot")
            Test.same(Profiles.profileNames(owner).length, 0, "catalog is empty after both deletions")
        })

        Test.runCase("profile controller validation and explicit delete confirmation stay wired", function() {
            var controller = controllerSource.text()
            var section = sectionSource.text()
            Test.check(controller.indexOf("Object.prototype.hasOwnProperty.call(settings.profiles, name)") >= 0,
                       "controller requires an own active-profile key")
            Test.check(controller.indexOf("function profileNameError(name)") >= 0,
                       "controller exposes name validation feedback")
            Test.check(section.indexOf("pendingDeleteProfileName = profileCombo.currentText") >= 0,
                       "delete action requests confirmation before deleting")
            Test.check(section.indexOf("Подтвердить удаление профиля") >= 0,
                       "confirmation action is explicit")
            Test.check(section.indexOf("Отмена") >= 0, "profile deletion can be cancelled")
        })

        Test.finish("settings-profile-management-guardrails", 5)
    }
}
