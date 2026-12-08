import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationTimeout.js" as NotificationTimeout
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../../../js/settings/SettingsApplyCore.js" as SettingsApplyCore
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: notificationsSource
        path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: settingsSource
        path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: osdSource
        path: Qt.resolvedUrl("../../../components/osd/SystemOsd.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("Background mode and direction are normalized and restored", function() {
            var background = SettingsSchema.normalizeProfile({
                notificationsTimeoutIndicatorStyle: "background",
                notificationsTimeoutBackgroundMode: "fade",
                notificationsTimeoutBackgroundDirection: "bottom-to-top"
            }, false)
            var legacy = SettingsSchema.normalizeProfile({ notificationsShowTimeoutIndicator: true }, false)
            var invalid = SettingsSchema.normalizeProfile({
                notificationsTimeoutIndicatorStyle: "gradient",
                notificationsTimeoutBackgroundMode: "slide",
                notificationsTimeoutBackgroundDirection: "diagonal"
            }, false)
            var sparse = SettingsSchema.normalizeProfile({}, true)
            Test.same(background.notificationsTimeoutIndicatorStyle, "background", "Background is retained in full profiles")
            Test.same(background.notificationsTimeoutBackgroundMode, "fade", "Fade mode is retained in full profiles")
            Test.same(background.notificationsTimeoutBackgroundDirection, "bottom-to-top", "Background direction is retained in full profiles")
            Test.same(legacy.notificationsTimeoutBackgroundMode, "shrink", "legacy profiles preserve the previous shrinking fill")
            Test.same(legacy.notificationsTimeoutBackgroundDirection, "left-to-right", "legacy profiles preserve the previous left-to-right direction")
            Test.same(invalid.notificationsTimeoutBackgroundMode, "shrink", "invalid Background mode falls back safely")
            Test.same(invalid.notificationsTimeoutBackgroundDirection, "left-to-right", "invalid Background direction falls back safely")
            Test.same(Object.prototype.hasOwnProperty.call(sparse, "notificationsTimeoutBackgroundMode"), false, "sparse profiles inherit Background mode")
            Test.same(Object.prototype.hasOwnProperty.call(sparse, "notificationsTimeoutBackgroundDirection"), false, "sparse profiles inherit Background direction")

            var loaded = {}
            SettingsApplyCore.apply({}, loaded, {
                notificationsTimeoutIndicatorStyle: "background",
                notificationsTimeoutBackgroundMode: "fade",
                notificationsTimeoutBackgroundDirection: "right-to-left"
            })
            Test.same(loaded.notificationsTimeoutBackgroundMode, "fade", "profile apply restores Fade")
            Test.same(loaded.notificationsTimeoutBackgroundDirection, "right-to-left", "profile apply restores direction")

            var scope = SettingsSubTabScopes.changeSpec("notifications", 0)
            Test.check(scope.keys.indexOf("notificationsTimeoutBackgroundMode") >= 0, "Background mode belongs to Notifications behavior dirty scope")
            Test.check(scope.keys.indexOf("notificationsTimeoutBackgroundDirection") >= 0, "Background direction belongs to Notifications behavior dirty scope")
        })
        Test.runCase("Background geometry covers Shrink, Fade and all four directions", function() {
            var left = NotificationTimeout.backgroundIndicatorGeometry(200, 80, 0.5, "shrink", "left-to-right")
            var right = NotificationTimeout.backgroundIndicatorGeometry(200, 80, 0.5, "shrink", "right-to-left")
            var top = NotificationTimeout.backgroundIndicatorGeometry(200, 80, 0.5, "shrink", "top-to-bottom")
            var bottom = NotificationTimeout.backgroundIndicatorGeometry(200, 80, 0.5, "shrink", "bottom-to-top")
            Test.same(left.x, 0, "left-to-right starts at left")
            Test.same(left.width, 100, "left-to-right shrinks width")
            Test.same(right.x, 100, "right-to-left anchors the shrinking fill at right")
            Test.same(right.width, 100, "right-to-left shrinks width")
            Test.same(top.y, 0, "top-to-bottom starts at top")
            Test.same(top.height, 40, "top-to-bottom shrinks height")
            Test.same(bottom.y, 40, "bottom-to-top anchors shrinking fill at bottom")
            Test.same(bottom.height, 40, "bottom-to-top shrinks height")
            Test.same(bottom.opacity, 1, "Shrink remains fully opaque")

            var fade = NotificationTimeout.backgroundIndicatorGeometry(200, 80, 0.5, "fade", "bottom-to-top")
            Test.same(fade.x, 0, "Fade remains full-width")
            Test.same(fade.y, 0, "Fade remains full-height")
            Test.same(fade.width, 200, "Fade does not shrink width")
            Test.same(fade.height, 80, "Fade does not shrink height")
            Test.close(fade.opacity, 0.23, 1e-9, "Fade opacity follows remaining time")
            var clamped = NotificationTimeout.backgroundIndicatorGeometry(200, 80, 2, "unknown", "diagonal")
            Test.same(clamped.width, 200, "invalid mode falls back to Shrink using clamped full progress")
            Test.same(clamped.height, 80, "invalid direction falls back to left-to-right")
        })
        Test.runCase("Notification QML and settings are wired to the same controls", function() {
            var qml = notificationsSource.text()
            var settings = settingsSource.text()
            var osd = osdSource.text()
            Test.includesText(qml, 'String(Config.notificationsTimeoutIndicatorStyle || "bar") === "background"', "full-card background remains a separate visual style")
            Test.includesText(qml, "NotificationTimeout.backgroundIndicatorGeometry(", "notification rendering uses shared Background geometry")
            Test.includesText(qml, "Config.notificationsTimeoutBackgroundMode", "notification rendering reads the selected Fade/Shrink mode")
            Test.includesText(qml, "Config.notificationsTimeoutBackgroundDirection", "notification rendering reads the selected direction")
            Test.includesText(osd, "OsdTimeoutIndicator.backgroundGeometry(", "OSD retains its independent Background implementation")
            Test.includesText(settings, 'model: ["Полоса", "Рамка", "Фон"]', "settings expose the three visual options")
            Test.includesText(settings, 'model: ["Уменьшение", "Затухание"]', "settings expose both Background modes")
            Test.includesText(settings, 'model: ["Слева направо", "Справа налево", "Сверху вниз", "Снизу вверх"]', "settings expose all four Shrink directions")
        })
        Test.finish("notifications-background-timeout-indicator", 3)
    }
}
