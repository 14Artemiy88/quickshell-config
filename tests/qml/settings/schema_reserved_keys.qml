import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsThemes.js" as Themes
import "../../../js/settings/SettingsApplyState.js" as ApplyState
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: schemaSource; path: Qt.resolvedUrl("../../../js/settings/SettingsSchema.js"); blockLoading: true; printErrors: false }
    FileView { id: applyStateSource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyState.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        var reservedNames = ["__proto__", "constructor", "toString"]
        var rawProfiles = JSON.parse('{"__proto__":{"fontSize":17},"constructor":{"fontSize":18},"toString":{"fontSize":19}}')
        var rawThemes = JSON.parse('{"__proto__":{"accent":"#abcdef"},"constructor":{"accent":"#123456"},"toString":{"accent":"#654321"}}')
        var fallback = { accent: "#000000", text: "#ffffff" }

        Test.runCase("profile normalization preserves prototype-sensitive catalog names", function() {
            var normalized = Schema.normalizeProfiles(rawProfiles, false)
            Test.deepSame(Object.keys(normalized).sort(), reservedNames,
                          "all reserved names remain enumerable profile keys")
            for (var i = 0; i < reservedNames.length; ++i) {
                var name = reservedNames[i]
                Test.check(Object.prototype.hasOwnProperty.call(normalized, name),
                           "profile catalog retains own key " + name)
            }
            Test.same(Object.getPrototypeOf(normalized).fontSize, undefined,
                      "profile names do not mutate the normalized catalog prototype")
            Test.same(normalized["__proto__"].fontSize, 17, "__proto__ profile data survives normalization")
            Test.same(normalized.constructor.fontSize, 18, "constructor profile data survives normalization")
            Test.same(normalized.toString.fontSize, 19, "toString profile data survives normalization")
        })

        Test.runCase("custom theme normalization preserves reserved keys and rejects array catalogs", function() {
            var normalized = Schema.normalizeCustomThemes(rawThemes, fallback)
            Test.deepSame(Object.keys(normalized).sort(), reservedNames,
                          "all reserved theme names remain enumerable catalog keys")
            for (var i = 0; i < reservedNames.length; ++i)
                Test.check(Object.prototype.hasOwnProperty.call(normalized, reservedNames[i]),
                           "theme catalog retains own key " + reservedNames[i])
            Test.same(Object.getPrototypeOf(normalized).accent, undefined,
                      "theme names do not mutate the normalized catalog prototype")
            Test.same(normalized["__proto__"].accent, "#abcdef", "__proto__ theme palette survives")
            Test.same(normalized.constructor.accent, "#123456", "constructor theme palette survives")
            Test.same(normalized.toString.accent, "#654321", "toString theme palette survives")
            Test.deepSame(Object.keys(Schema.normalizeCustomThemes([], fallback)), [],
                          "array input is rejected as a theme catalog")
        })

        function ownerForApply() {
            return {
                profileDefaults: { fontSize: 12, colors: { accent: "#000000" } },
                profileStorageFormat: "", profiles: {}, profileList: [], profilesRevision: 0,
                activeProfile: "", customThemes: {}, activeTheme: "14 Theme",
                moduleFrames: {}, moduleBackgrounds: {}, moduleMonitors: {}, geometry: {},
                settingsGeometry: [0, 0, 500, 700], settingsMonitorName: "", themeStateRevision: 0,
                loaded: false, profileMigrationPending: false,
                rebuildProfileList: function() { this.profileList = Object.keys(this.profiles || {}).sort() },
                changed: function() {}
            }
        }

        function applyReservedProfileCatalog(storageFormat) {
            var owner = ownerForApply()
            var config = Object.assign({}, Themes.palette("14 Theme", {}), { fontSize: 12 })
            var profileData = JSON.parse('{"__proto__":{"fontSize":17},"constructor":{"fontSize":18},"toString":{"fontSize":19}}')
            var settings = {
                profiles: profileData, profileStorageFormat: storageFormat, settingsSchemaVersion: 1,
                modules: {}, moduleFrames: {}, moduleBackgrounds: {}, moduleMonitors: {}, geometry: {},
                colors: { accent: "#000000" }, customThemes: {}, activeTheme: "14 Theme"
            }
            ApplyState.apply(owner, config, settings, [], {}, {}, ["accent"])
            Test.deepSame(Object.keys(owner.profiles).sort(), reservedNames,
                          storageFormat + " startup migration retains the full reserved catalog")
            for (var i = 0; i < reservedNames.length; ++i)
                Test.check(Object.prototype.hasOwnProperty.call(owner.profiles, reservedNames[i]),
                           storageFormat + " profile catalog retains " + reservedNames[i])
            Test.same(Object.getPrototypeOf(owner.profiles).fontSize, undefined,
                      storageFormat + " startup migration leaves the catalog prototype intact")
            Test.deepSame(owner.profileList, reservedNames,
                          storageFormat + " profile list is rebuilt from own reserved keys")
            Test.same(owner.profileMigrationPending, true,
                      storageFormat + " schedules required one-time startup writeback")
        }

        Test.runCase("sparse startup migration pins and retains reserved profile catalog names", function() {
            applyReservedProfileCatalog("sparse-v1")
        })

        Test.runCase("legacy startup migration converts and retains reserved profile catalog names", function() {
            applyReservedProfileCatalog("legacy")
        })

        Test.runCase("invalid array-shaped catalogs and records remain empty or rejected", function() {
            Test.deepSame(Object.keys(Schema.normalizeProfiles([], false)), [],
                          "array input is not accepted as a profile catalog")
            Test.same(Schema.normalizeProfile([], false), null,
                      "array input is not accepted as an individual profile record")
            Test.deepSame(Object.keys(Schema.normalizeCustomThemes([], fallback)), [],
                          "array input is not accepted as a custom theme catalog")
            Test.same(Schema.normalizeProfiles(null, false) !== null, true,
                      "missing profile catalog safely normalizes to an empty object")
            Test.check(schemaSource.text().indexOf('Object.defineProperty(object, String(key)') >= 0,
                       "dynamic catalog keys use a safe own-property definition")
            Test.check(schemaSource.text().indexOf('if (p) setOwn(clean, name, p)') >= 0,
                       "profile catalog normalization inserts names through the schema safe setter")
            Test.check(schemaSource.text().indexOf('setOwn(result, String(themeName), normalized)') >= 0,
                       "custom theme catalog normalization inserts names through the schema safe setter")
            Test.check(applyStateSource.text().indexOf('Profiles.setOwn(pinnedProfiles, sparseProfileName') >= 0,
                       "startup migration preserves sparse profile names through the safe setter")
        })

        Test.finish("settings-schema-reserved-keys", 5)
    }
}
