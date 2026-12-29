import Quickshell
import QtQml
import "../../../js/power/PowerWindowActions.js" as PowerActions
import "../../../js/settings/SettingsDefaults.js" as Defaults
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var actionIds = ["lock", "suspend", "hibernate", "reboot", "poweroff"]
        var definitions = [
            { id: "lock", title: "Блокировка" },
            { id: "suspend", title: "Спящий режим" },
            { id: "hibernate", title: "Гибернация" },
            { id: "reboot", title: "Перезагрузка" },
            { id: "poweroff", title: "Выключение" }
        ]

        Test.runCase("legacy full profiles inherit Power Window defaults", function() {
            var legacy = Profiles.completeLegacySnapshot(Defaults.defaultConfig, {
                font: "Legacy Font",
                settingsTabOrder: ["general", "hotkeys"]
            })
            Test.deepSame(legacy.powerWindowEnabledActions, actionIds,
                          "legacy snapshots created before Power Window receive all default actions")
            Test.deepSame(legacy.powerWindowActionOrder, actionIds,
                          "legacy snapshots receive the canonical Power Window order")
            Test.same(legacy.powerWindowBackdropEnabled, true,
                      "legacy snapshots preserve the existing enabled screen backdrop")
            Test.same(legacy.font, "Legacy Font", "legacy user settings are retained")
        })

        Test.runCase("sparse profiles inherit missing Power Window keys", function() {
            var owner = {
                profileDefaults: Defaults.defaultConfig,
                profileStorageFormat: "sparse-v1"
            }
            var expanded = Profiles.expandProfile(owner, { font: "Sparse Legacy Font" })
            Test.check(!!expanded, "sparse profile expands")
            Test.deepSame(expanded.powerWindowEnabledActions, actionIds,
                          "missing visible actions inherit defaults")
            Test.deepSame(expanded.powerWindowActionOrder, actionIds,
                          "missing action order inherits defaults")
            Test.same(expanded.powerWindowBackdropEnabled, true,
                      "sparse profiles inherit the enabled screen-backdrop default")
        })

        Test.runCase("sparse profile retains explicit valid Power Window preferences", function() {
            var owner = {
                profileDefaults: Defaults.defaultConfig,
                profileStorageFormat: "sparse-v1"
            }
            var expanded = Profiles.expandProfile(owner, {
                powerWindowEnabledActions: ["poweroff", "lock"],
                powerWindowActionOrder: ["poweroff", "reboot", "lock", "suspend"],
                powerWindowBackdropEnabled: false
            })
            Test.deepSame(PowerActions.normalizeEnabledActions(expanded.powerWindowEnabledActions),
                          ["poweroff", "lock"], "explicit visible actions survive sparse expansion")
            Test.deepSame(PowerActions.normalizeActionOrder(expanded.powerWindowActionOrder),
                          ["poweroff", "reboot", "lock", "suspend", "hibernate"],
                          "explicit action order preserves its choices and appends the new action deterministically")
            Test.same(expanded.powerWindowBackdropEnabled, false,
                      "explicitly disabled screen backdrop survives sparse expansion")
        })

        Test.runCase("mixed malformed enabled-action arrays retain valid unique IDs", function() {
            Test.deepSame(PowerActions.normalizeEnabledActions([
                "obsolete", "reboot", "reboot", null, {}, "lock", ""
            ]), ["reboot", "lock"], "unknown, duplicate and non-string entries are discarded")
        })

        Test.runCase("empty or invalid enabled-action selections recover safe defaults", function() {
            Test.deepSame(PowerActions.normalizeEnabledActions(["lock", "suspend", "reboot", "poweroff"]),
                          ["lock", "suspend", "reboot", "poweroff"],
                          "runtime normalization preserves an explicitly disabled hibernation action")
            Test.deepSame(PowerActions.normalizeActionOrder(["lock", "suspend", "reboot", "poweroff"]), actionIds,
                          "legacy canonical order migrates without disturbing the familiar position")
            Test.deepSame(PowerActions.normalizeEnabledActions([]), actionIds,
                          "empty array cannot leave Power Window with no actions")
            Test.deepSame(PowerActions.normalizeEnabledActions(["unknown", null]), actionIds,
                          "unknown-only selection falls back to the default action set")
            Test.deepSame(PowerActions.normalizeEnabledActions("lock"), actionIds,
                          "non-array input falls back to defaults")
        })

        Test.runCase("five-action layout keeps the added card in the auto-sized window", function() {
            Test.same(PowerActions.panelHeight(5, false), 480, "five actions reserve a third row without immediately scrolling")
            Test.same(PowerActions.panelHeight(5, true), 540, "confirmation height remains additive")
        })

        Test.runCase("partial and malformed action orders are completed deterministically", function() {
            Test.deepSame(PowerActions.normalizeActionOrder(["poweroff", "reboot", "poweroff", "old"]),
                          ["poweroff", "reboot", "lock", "suspend", "hibernate"],
                          "valid user order is kept and missing actions append in canonical order")
            Test.deepSame(PowerActions.normalizeActionOrder([]), actionIds,
                          "empty action order restores canonical order")
            Test.deepSame(PowerActions.normalizeActionOrder({ invalid: true }), actionIds,
                          "non-array action order restores canonical order")
        })

        Test.runCase("visible action list combines normalized visibility and order", function() {
            var visible = PowerActions.visibleActions(definitions,
                ["poweroff", "lock", "unknown", "poweroff"],
                ["suspend", "poweroff", "lock", "reboot"])
            Test.deepSame(visible.map(function(action) { return action.id }),
                          ["poweroff", "lock"],
                          "runtime actions follow configured order and include only enabled IDs")
        })

        Test.runCase("last enabled action cannot be disabled and can be re-enabled", function() {
            var oneAction = PowerActions.setActionEnabled(["reboot"], "reboot", false)
            Test.deepSame(oneAction, ["reboot"], "the final action remains enabled")
            Test.deepSame(PowerActions.setActionEnabled(["lock", "reboot"], "lock", false),
                          ["reboot"], "a non-final action can be disabled")
            Test.deepSame(PowerActions.setActionEnabled(["reboot"], "poweroff", true),
                          ["reboot", "poweroff"], "an action can be re-enabled")
            var withoutHibernate = PowerActions.setActionEnabled(actionIds, "hibernate", false)
            Test.deepSame(withoutHibernate, ["lock", "suspend", "reboot", "poweroff"],
                          "the hibernation checkbox can remove only hibernation")
            Test.deepSame(PowerActions.normalizeEnabledActions(withoutHibernate), withoutHibernate,
                          "normalization does not silently re-enable hibernation after the user disables it")
        })

        Test.runCase("schema-v9 migrates the old four-action default exactly once", function() {
            var owner = {
                profileDefaults: Defaults.defaultConfig,
                profileStorageFormat: "sparse-v1",
                profileMigrationPending: false,
                resetOverrides: {},
                colorNames: [],
                normalizeSettingsNavigationOrder: function(value) { return value }
            }
            var migrated = Profiles.expandStoredSettings(owner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 8,
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: {
                    Work: { powerWindowEnabledActions: ["lock", "suspend", "reboot", "poweroff"] }
                },
                profileOverrides: { powerWindowEnabledActions: ["lock", "suspend", "reboot", "poweroff"] },
                customThemes: {}
            })
            var expandedProfile = Profiles.expandProfile(owner, migrated.profiles.Work)
            Test.deepSame(expandedProfile.powerWindowEnabledActions,
                          ["lock", "suspend", "reboot", "poweroff", "hibernate"],
                          "schema-v8 profiles receive the newly supported action once")
            Test.deepSame(migrated.powerWindowEnabledActions,
                          ["lock", "suspend", "reboot", "poweroff", "hibernate"],
                          "schema-v8 root overrides migrate into the effective settings snapshot")
            Test.same(owner.profileMigrationPending, true,
                      "the migration schedules a canonical schema-v9 writeback")

            var currentOwner = {
                profileDefaults: Defaults.defaultConfig,
                profileStorageFormat: "sparse-v1",
                profileMigrationPending: false,
                resetOverrides: {},
                colorNames: [],
                normalizeSettingsNavigationOrder: function(value) { return value }
            }
            var current = Profiles.expandStoredSettings(currentOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 9,
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: { Work: { powerWindowEnabledActions: ["lock", "suspend", "reboot", "poweroff"] } },
                customThemes: {}
            })
            Test.deepSame(Profiles.expandProfile(currentOwner, current.profiles.Work).powerWindowEnabledActions,
                          ["lock", "suspend", "reboot", "poweroff"],
                          "schema-v9 explicit hibernation-off preference is never re-migrated")
        })

        Test.runCase("schema-v4 profiles migrate the former shared Dashboard animation once", function() {
            var owner = {
                profileDefaults: Defaults.defaultConfig,
                profileStorageFormat: "sparse-v1",
                profileMigrationPending: false,
                resetOverrides: {},
                colorNames: [],
                normalizeSettingsNavigationOrder: function(value) { return value }
            }
            var migrated = Profiles.expandStoredSettings(owner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 4,
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: { Work: {
                    animationDashboardVisibilityStyle: "slideRight",
                    animationDashboardVisibilityProfile: "ease-in-out",
                    animationDashboardVisibilityDuration: 640
                } },
                profileOverrides: { animationDashboardVisibilityDuration: 820 },
                customThemes: {}
            })
            var expandedProfile = Profiles.expandProfile(owner, migrated.profiles.Work)
            Test.same(expandedProfile.animationPowerWindowVisibilityStyle, "slideRight",
                      "old profile keeps its former Dashboard direction")
            Test.same(expandedProfile.animationPowerWindowVisibilityProfile, "ease-in-out",
                      "old profile keeps its former Dashboard easing curve")
            Test.same(expandedProfile.animationPowerWindowVisibilityDuration, 640,
                      "old profile keeps its former Dashboard duration")
            Test.same(migrated.animationPowerWindowVisibilityDuration, 820,
                      "old sparse overrides preserve their independent precedence")
            Test.same(owner.profileMigrationPending, true,
                      "schema-v4 migration schedules one canonical writeback")
            Test.same(expandedProfile.powerWindowButtonAnimationStyle, undefined,
                      "mistaken v1986 button animation preference is discarded")
        })

        Test.runCase("schema-v5 Dashboard overrides do not leak into Power Window defaults", function() {
            var owner = {
                profileDefaults: Defaults.defaultConfig,
                profileStorageFormat: "sparse-v1",
                profileMigrationPending: false,
                resetOverrides: {},
                colorNames: [],
                normalizeSettingsNavigationOrder: function(value) { return value }
            }
            var current = Profiles.expandStoredSettings(owner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 5,
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: { Work: { animationDashboardVisibilityStyle: "slideDown" } },
                profileOverrides: {},
                customThemes: {}
            })
            var expandedProfile = Profiles.expandProfile(owner, current.profiles.Work)
            Test.same(expandedProfile.animationDashboardVisibilityStyle, "slideDown",
                      "Dashboard keeps its explicit current-schema override")
            Test.same(expandedProfile.animationPowerWindowVisibilityStyle, "auto",
                      "Power Window keeps its own default when not explicitly overridden")
            Test.same(owner.profileMigrationPending, false,
                      "current-schema profiles do not request unnecessary migration")
        })

        Test.runCase("Power Window visibility supports sparse overrides and clamps malformed settings", function() {
            var sparse = Schema.normalizeProfile({
                animationPowerWindowVisibilityStyle: "slideUp",
                animationPowerWindowVisibilityProfile: "linear",
                animationPowerWindowVisibilityDuration: 720
            }, true)
            Test.same(sparse.animationPowerWindowVisibilityStyle, "slideUp",
                      "explicit sparse direction survives normalization")
            Test.same(sparse.animationPowerWindowVisibilityProfile, "linear",
                      "explicit sparse easing curve survives normalization")
            Test.same(sparse.animationPowerWindowVisibilityDuration, 720,
                      "explicit sparse duration survives normalization")

            var invalid = Schema.normalizeProfile({
                animationPowerWindowVisibilityStyle: "unknown",
                animationPowerWindowVisibilityProfile: "not-an-easing",
                animationPowerWindowVisibilityDuration: 9000
            }, false)
            Test.same(invalid.animationPowerWindowVisibilityStyle, "auto",
                      "invalid direction falls back to the default style")
            Test.same(invalid.animationPowerWindowVisibilityProfile, "ease-out",
                      "invalid curve falls back to the default easing")
            Test.same(invalid.animationPowerWindowVisibilityDuration, 5000,
                      "duration is capped at five seconds")
        })

        Test.finish("power-window-profile-compatibility", 13)
    }
}
