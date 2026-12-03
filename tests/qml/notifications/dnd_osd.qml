import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsApplyBehaviour.js" as ApplyBehaviour
import "../../../js/AnimationCurves.js" as Curves
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: osd; path: Qt.resolvedUrl("../../../components/osd/SystemOsd.qml"); blockLoading: true; printErrors: false }
    FileView { id: config; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaults; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistence; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: apply; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyBehaviour.js"); blockLoading: true; printErrors: false }
    FileView { id: resets; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: section; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsOsdSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: checks; path: Qt.resolvedUrl("../../../CHECK.sh"); blockLoading: true; printErrors: false }

    function has(source, token, label) { Test.check(String(source).indexOf(token) >= 0, label || token) }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("DND OSD uses its own mode, settings, profile bounds and startup-safe state synchronization", function() {
            var osdText = osd.text(), configText = config.text(), defaultText = defaults.text()
            var persistText = persistence.text(), applyText = apply.text(), resetText = resets.text()
            var navigationText = navigation.text(), sectionText = section.text()
            var checkText = checks.text()
            for (var tokenIndex = 0; tokenIndex < 4; ++tokenIndex) {
                var key = ["notificationsDndOsdEnabled", "notificationsDndOsdHideDelay", "notificationsDndOsdAnimationDuration", "animationNotificationsDndOsdMorphProfile"][tokenIndex]
                has(configText, key, key + " Config declaration")
                has(defaultText, key, key + " default")
                has(navigationText, key, key + " dirty scope")
                has(applyText, key, key + " load/clamp path")
                has(persistText, key, key + ": config." + key + " persisted snapshot")
                has(resetText, key, key + " dedicated OSD reset")
            }
            var runtimeTokens = [
                "function onNotificationsDoNotDisturbChanged() { root.syncDndState() }",
                "Config.notificationsDoNotDisturb === true",
                "if (!Settings.loaded)", "if (!root.dndStateInitialized)", "function onLoadedChanged()",
                "if (nextEnabled === root.dndEnabled)", "root.showDndOsd(nextEnabled)",
                "PanelWindow {", "focusable: false", "Primitives.AnimatedVisibility", "presentationMode === \"dnd\"",
                "Не беспокоить включён", "Не беспокоить выключен", "Всплывающие уведомления фильтруются",
                "if (!Settings.notifications || !Config.notificationsDndOsdEnabled)", "onNotificationsDndOsdEnabledChanged()",
                "Config.animationNotificationsDndOsdMorphProfile", "Config.notificationsDndOsdAnimationDuration", "Config.notificationsDndOsdHideDelay"
            ]
            for (var i = 0; i < runtimeTokens.length; ++i)
                has(osdText, runtimeTokens[i], "DND OSD runtime contract: " + runtimeTokens[i])
            has(sectionText, "notificationsDndOsdEnabledCheck", "OSD settings expose DND enable");
            has(sectionText, "notificationsDndOsdHideDelay", "OSD settings expose display duration")
            has(sectionText, "selectedMode === 2", "DND OSD has a dedicated mode")
            has(sectionText, "SettingsAnimationGroup", "DND OSD animation uses shared animation controls")
            has(sectionText, "notifications-dnd-osd-animation-profile", "DND animation profile is searchable")
            has(sectionText, "notificationsDndOsdAnimationDuration", "DND animation duration is configurable")
            has(navigationText, '"osd": [', "DND OSD belongs to dedicated OSD dirty/reset scope")
            has(resetText, "function resetOsdSettings", "dedicated OSD reset exists")
            has(checkText, 'test_notifications_dnd_osd.sh', "Node baseline remains registered until batch PASS")

            var legacyFull = Schema.normalizeProfile({ notificationsDoNotDisturb: false }, false)
            Test.same(legacyFull.notificationsDndOsdEnabled, true, "legacy full profiles receive enabled DND OSD default")
            Test.same(legacyFull.notificationsDndOsdHideDelay, 1800, "legacy full profiles receive default hide delay")
            Test.same(legacyFull.notificationsDndOsdAnimationDuration, 180, "legacy full profiles receive default animation duration")
            Test.same(legacyFull.animationNotificationsDndOsdMorphProfile, "ease-in-out", "legacy full profiles receive default morph profile")
            var sparseEmpty = Schema.normalizeProfile({}, true)
            Test.same(Object.prototype.hasOwnProperty.call(sparseEmpty, "notificationsDndOsdEnabled"), false, "empty sparse profile does not gain DND override")
            var sparse = Schema.normalizeProfile({
                notificationsDndOsdEnabled: false, notificationsDndOsdHideDelay: 25000,
                notificationsDndOsdAnimationDuration: -10, animationNotificationsDndOsdMorphProfile: "invalid"
            }, true)
            Test.same(sparse.notificationsDndOsdEnabled, false, "explicit sparse false override survives")
            Test.same(sparse.notificationsDndOsdHideDelay, 10000, "hide delay is capped at 10 seconds")
            Test.same(sparse.notificationsDndOsdAnimationDuration, 0, "negative animation duration clamps to zero")
            Test.same(Object.prototype.hasOwnProperty.call(sparse, "animationNotificationsDndOsdMorphProfile"), false, "invalid sparse morph profile is removed")

            var configObject = { notificationsDndOsdEnabled: true, notificationsDndOsdHideDelay: 1800, notificationsDndOsdAnimationDuration: 180, animationNotificationsDndOsdMorphProfile: "ease-in-out", normalizeAnimationProfile: Curves.normalizeProfile }
            ApplyBehaviour.apply(configObject, { notificationsDndOsdEnabled: false, notificationsDndOsdHideDelay: 25000, notificationsDndOsdAnimationDuration: -10, animationNotificationsDndOsdMorphProfile: "none" })
            Test.same(configObject.notificationsDndOsdEnabled, false, "DND OSD enable flag restores from saved profile")
            Test.same(configObject.notificationsDndOsdHideDelay, 10000, "DND OSD hide delay is normalized by apply")
            Test.same(configObject.notificationsDndOsdAnimationDuration, 0, "DND OSD animation duration clamps on load")
            Test.same(configObject.animationNotificationsDndOsdMorphProfile, "none", "DND OSD morph profile loads independently")
        })
        Test.finish("notifications-dnd-osd", 1)
    }
}
