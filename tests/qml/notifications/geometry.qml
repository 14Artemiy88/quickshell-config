import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/NotificationsGeometry.js" as Geometry
import "../../../js/settings/SettingsApplyState.js" as ApplyState
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: modulesSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: notificationsSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: applyStateSource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyState.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_notifications_absolute_geometry.sh.
        Test.runCase("Notifications geometry migrates legacy corners to absolute X/Y and anchors only vertically", function() {
            Test.same(Geometry.resolvedCoordinate([-999999, 16, 380, 0], 0, 1920, 380, 16), 1524, "automatic default X resolves from screen width")
            Test.same(Geometry.resolvedCoordinate([214, 125, 380, 0], 0, 1920, 380, 16), 214, "explicit X remains absolute")
            Test.same(Geometry.resolvedCoordinate([214, 125, 380, 0], 1, 1920, 380, 16), 125, "explicit Y remains absolute")
            Test.deepSame(Geometry.migrateLegacyPlacement("top-right", 16, 16, 1920, 1080, 380, 160), [1524, 16, 380, 0], "legacy top-right becomes absolute coordinates")
            Test.deepSame(Geometry.migrateLegacyPlacement("bottom-left", 41, 27, 1920, 1080, 380, 180), [41, 873, 380, 0], "legacy bottom-left becomes absolute coordinates")
            Test.deepSame(Geometry.normalizeGeometry([214, 125, 400, 200], 380), [214, 125, 380, 200], "optional maximum window height is retained")
            Test.deepSame(Geometry.normalizeGeometry([214, 125, 400, 0], 380), [214, 125, 380, 0], "zero height remains content-driven")

            var source = notifications.text()
            var popupStart = source.indexOf("PanelWindow {\n        id: popupWindow")
            var contentStart = source.indexOf("Item {\n            id: notificationContent")
            var popup = popupStart >= 0 && contentStart > popupStart ? source.substring(popupStart, contentStart) : ""
            Test.check(popup.indexOf("anchors.left: true") >= 0 && popup.indexOf('anchors.top: String(Config.notificationsVerticalAnchor || "top") !== "bottom"') >= 0, "notification surface is left-anchored with selectable top edge")
            Test.check(popup.indexOf("margins.left: root.notificationCoordinate(0)") >= 0 && popup.indexOf("margins.top:") >= 0 && popup.indexOf("margins.bottom:") >= 0, "window position uses X plus selected vertical inset")
            Test.check(popup.indexOf("anchors.right:") < 0 && popup.indexOf('anchors.bottom: String(Config.notificationsVerticalAnchor || "top") === "bottom"') >= 0, "bottom anchoring is retained while horizontal right anchoring is removed")
            Test.check(popup.indexOf("notificationsPosition") < 0 && popup.indexOf("notificationsOffset") < 0, "legacy corner and offset fields are not used at runtime")
            Test.check(source.indexOf("Settings.moduleMonitors") >= 0 && source.indexOf("notificationTargetScreen") >= 0, "geometry resolves against the module target monitor")
            Test.check(source.indexOf("migrateLegacyNotificationCoordinates") >= 0, "legacy coordinate conversion is one-time")

            var modules = modulesSection.text()
            Test.check(modules.indexOf("notificationsGeometryValue(index)") >= 0 && modules.indexOf("writeNotificationsGeometry(index, n)") >= 0, "Modules page edits notification geometry through shared rows")
            Test.check(modules.indexOf("Привязка к углу") < 0 && modules.indexOf("Отступ по горизонтали") < 0 && modules.indexOf("notificationsPositionCombo") < 0, "legacy corner controls are not duplicated")
            Test.check(modules.indexOf("model: settings.moduleNames") >= 0 && modules.indexOf("modulesSection.writeNotificationsGeometry(index, n)") >= 0, "notification geometry uses the common module row repeater")
            Test.check(modules.indexOf("? (index === 2 ? 280 : (index === 3 ? 0 : -10000))") >= 0 && modules.indexOf("? (index === 2 ? 600 : (index === 3 ? 10000 : 10000))") >= 0, "notification X/Y and width/height bounds are preserved in common fields")
        })

        // Port of test_notifications_module_size_controls.sh.
        Test.runCase("Notifications size controls migrate legacy width into common module geometry", function() {
            var modules = modulesSection.text()
            var tab = notificationsSection.text()
            var runtime = notifications.text()
            var config = { notificationsCardWidth: 460 }
            var owner = {
                geometry: { notifications: [30, 45, 380, 240] }, profiles: {}, customThemes: {}, activeProfile: "",
                activeTheme: "14 Theme", themeStateRevision: 0, loaded: false,
                rebuildProfileList: function() {}, changed: function() {}
            }
            ApplyState.apply(owner, config, { geometry: { notifications: [30, 45, 380, 240] } }, [], {}, {}, [], {})
            Test.deepSame(owner.geometry.notifications, [30, 45, 460, 240], "legacy scalar width moves into shared module geometry and keeps custom maximum height")
            Test.check(modules.indexOf('moduleRow.moduleName === "notifications"') >= 0 && modules.indexOf("modulesSection.notificationsGeometryValue(index)") >= 0, "notification dimensions use shared module geometry rows")
            Test.check(modules.indexOf("index === 2 ? 280") >= 0 && modules.indexOf("index === 2 ? 600") >= 0, "notification width bounds remain 280..600")
            Test.check(modules.indexOf("Максимальная высота окна; 0 — автоматически по содержимому") >= 0, "height control explains automatic content sizing")
            Test.check(modules.indexOf("model: settings.moduleNames") >= 0, "Notifications is part of the common Modules repeater")
            Test.check(tab.indexOf("Ширина карточки") < 0 && tab.indexOf("notificationsCardWidth") < 0, "Notifications content tab no longer duplicates the width control")
            Test.check(runtime.indexOf("notificationMaxHeight") >= 0 && runtime.indexOf("root.notificationMaxHeight > 0") >= 0, "runtime applies the optional queue maximum height")
            Test.check(runtime.indexOf("notificationCardWidth") >= 0 && runtime.indexOf("Settings.geometry") >= 0, "runtime reads width from shared module geometry")
        })

        Test.finish("notifications-geometry", 2)
    }
}
