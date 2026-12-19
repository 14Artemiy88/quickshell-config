import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationTimeout.js" as NotificationTimeout
import "../../../js/NotificationsGeometry.js" as NotificationsGeometry
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../../../js/settings/SettingsResets.js" as SettingsResets
import "../../../js/settings/SettingsApplyBehaviour.js" as SettingsApplyBehaviour
import "../../../js/AnimationCurves.js" as AnimationCurves
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: notificationsSource; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: notificationsPage; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: dndPage; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsDndSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: osdPage; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsOsdSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsContent; path: Qt.resolvedUrl("../../../components/settings/SettingsPageContent.qml"); blockLoading: true; printErrors: false }
    FileView { id: registry; path: Qt.resolvedUrl("../../../js/settings/SettingsPageRegistry.js"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerPage; path: Qt.resolvedUrl("../../../components/settings/pages/SettingsPlayerPage.qml"); blockLoading: true; printErrors: false }
    FileView { id: volumePage; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsVolumeSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: rootSettings; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_notifications_timeout_indicator.sh.
        Test.runCase("notification timeout remaining fraction clamps boundaries", function() {
            var cases = [[0, 5000, 1], [2500, 5000, 0.5], [5000, 5000, 0], [6000, 5000, 0], [-100, 5000, 1], [100, 0, 0], [100, -1, 0], [100, Infinity, 0], [NaN, 5000, 0]]
            for (var i = 0; i < cases.length; ++i)
                Test.close(NotificationTimeout.remainingFraction(cases[i][0], cases[i][1]), cases[i][2], 1e-9,
                            "remaining fraction case " + i)
            Test.same(NotificationTimeout.elapsedDelta(100, 250), 150, "elapsed time follows wall clock delta")
            Test.same(NotificationTimeout.elapsedDelta(250, 100), 0, "backwards timer samples are ignored")
            var qml = notificationsSource.text()
            Test.check(qml.indexOf("NotificationTimeout.remainingFraction(visibleTimeoutElapsed, effectiveTimeout)") >= 0,
                       "notification cards use shared timeout math")
            Test.check(qml.indexOf("NotificationTimeout.roundedPerimeterPoints") >= 0,
                       "border indicator uses rounded perimeter geometry")
            Test.check(notificationsPage.text().indexOf("notificationsTimeoutIndicatorDirection") >= 0,
                       "direction is exposed in notification settings")
        })

        // Port of test_notifications_settings_search.sh.
        Test.runCase("notification settings search IDs stay unique and scoped", function() {
            var sources = [notificationsPage.text(), dndPage.text()]
            var seen = ({})
            var duplicates = []
            for (var s = 0; s < sources.length; ++s) {
                var lines = sources[s].split("\n")
                for (var lineIndex = 0; lineIndex < lines.length; ++lineIndex) {
                    var marker = lines[lineIndex].indexOf("settingsSearchId")
                    if (marker < 0) continue
                    var firstQuote = lines[lineIndex].indexOf('"', marker)
                    var lastQuote = firstQuote >= 0 ? lines[lineIndex].indexOf('"', firstQuote + 1) : -1
                    if (firstQuote < 0 || lastQuote < 0) continue
                    var id = lines[lineIndex].slice(firstQuote + 1, lastQuote)
                    if (seen[id]) duplicates.push(id)
                    seen[id] = true
                }
            }
            Test.deepSame(duplicates, [], "static notification settings identities are unique across pages")
            Test.check(registry.text().indexOf('notifications: [') >= 0 && registry.text().indexOf('notificationsDnd: [') >= 0,
                       "Notifications and DND have distinct searchable page catalogs")
            Test.check(dndPage.text().indexOf("NotificationAppSearch.buildRows(") >= 0,
                       "DND settings use the shared application search adapter")
        })

        // Port of test_notifications_typography_visual_size.sh.
        Test.runCase("notification typography normalizes legacy and sparse profiles", function() {
            var full = SettingsSchema.normalizeProfile({}, false)
            Test.same(full.notificationsSummaryFont, "", "legacy full profile inherits system font")
            Test.same(full.notificationsSummaryFontSize, 14, "legacy full profile keeps heading size")
            Test.same(full.notificationsSummaryColor, "", "legacy full profile inherits theme text")
            Test.same(full.notificationsLeadingVisualSize, 48, "legacy full profile keeps leading visual size")
            var sparseEmpty = SettingsSchema.normalizeProfile({}, true)
            var sparseKeys = ["notificationsSummaryFont", "notificationsSummaryFontSize", "notificationsSummaryColor", "notificationsLeadingVisualSize"]
            for (var i = 0; i < sparseKeys.length; ++i)
                Test.same(sparseEmpty[sparseKeys[i]], undefined, "sparse profile omits " + sparseKeys[i])
            var sparse = SettingsSchema.normalizeProfile({
                notificationsSummaryFont: "  Inter\nUI ", notificationsSummaryFontSize: 99,
                notificationsSummaryColor: "#7FAABBCC", notificationsLeadingVisualSize: 12
            }, true)
            Test.same(sparse.notificationsSummaryFont, "Inter UI", "font family flattens controls")
            Test.same(sparse.notificationsSummaryFontSize, 32, "font size clamps to upper bound")
            Test.same(sparse.notificationsSummaryColor, "#7faabbcc", "ARGB color canonicalizes")
            Test.same(sparse.notificationsLeadingVisualSize, 24, "leading visual clamps to lower bound")
        })

        // Port of test_notifications_vertical_anchor.sh.
        Test.runCase("notification vertical anchor converts between edge coordinates", function() {
            Test.same(NotificationsGeometry.resolvedTopCoordinate("top", 16, 1080, 180), 16, "top anchor uses top inset")
            Test.same(NotificationsGeometry.resolvedTopCoordinate("bottom", 16, 1080, 180), 884, "bottom anchor uses bottom inset")
            Test.same(NotificationsGeometry.storedVerticalOffset("bottom", 884, 1080, 180), 16, "bottom drag stores bottom inset")
            Test.same(NotificationsGeometry.storedVerticalOffset("top", 884, 1080, 180), 884, "top drag stores screen coordinate")
            Test.same(NotificationsGeometry.convertVerticalOffset(884, 1080, 180), 16, "top coordinate converts to bottom inset")
            Test.same(NotificationsGeometry.convertVerticalOffset(16, 1080, 180), 884, "bottom inset converts to top coordinate")
            var runtimeQml = notificationsSource.text()
            var settingsQml = rootSettings.text()
            Test.check(runtimeQml.indexOf("NotificationsGeometry.storedVerticalOffset(") >= 0 && runtimeQml.indexOf("root.notificationTopCoordinate(") >= 0,
                       "notification runtime stores edge-aware offsets and resolves the visible panel coordinate")
            Test.check(settingsQml.indexOf("function setNotificationsVerticalAnchor(anchor)") >= 0 && settingsQml.indexOf("NotificationsGeometry.convertVerticalOffset(") >= 0,
                       "changing the vertical anchor converts the persisted offset between screen edges")
            Test.check(notificationsPage.text().indexOf('model: ["Сверху", "Снизу"]') >= 0,
                       "placement page exposes two vertical anchors")
        })

        // Port of test_osd_notifications_integration.sh.
        Test.runCase("OSD notification integration restores and scopes its toggle", function() {
            var config = { normalizeAnimationProfile: AnimationCurves.normalizeProfile }
            SettingsApplyBehaviour.apply(config, {
                volumeOsdIntegrateWithNotifications: false,
                playerOsdIntegrateWithNotifications: true,
                notificationsDndOsdIntegrateWithNotifications: true,
                notificationsDndOsdEnabled: true,
                animationNotificationsDndOsdMorphProfile: "expressive"
            })
            Test.same(config.volumeOsdIntegrateWithNotifications, false, "Volume integration restores independently")
            Test.same(config.playerOsdIntegrateWithNotifications, true, "Player integration restores independently")
            Test.same(config.notificationsDndOsdIntegrateWithNotifications, true, "DND integration restores independently")
            Test.same(config.notificationsDndOsdEnabled, true, "DND OSD flag restores")
            Test.same(config.animationNotificationsDndOsdMorphProfile, "ease-in-out", "OSD animation profile normalizes")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "osd", null, ["volumeOsdEnabled"]), true, "OSD page owns Volume OSD settings")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "volume", null, ["volumeOsdEnabled"]), false, "Volume page no longer owns OSD settings")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "osd", null, ["volumeUpdateInterval"]), false, "ordinary Volume setting stays out of OSD scope")
        })

        // Port of test_osd_settings_page.sh.
        Test.runCase("OSD settings page owns shared controls and reset routing", function() {
            var page = osdPage.text()
            var content = settingsContent.text()
            var registryText = registry.text()
            var nav = navigation.text()
            Test.check(content.indexOf("SettingsOsdSection {") >= 0, "OSD section mounts in shared settings content")
            Test.check(registryText.indexOf('{ id: "osd", defaultLabel: "OSD", groupId: "modules",') >= 0,
                       "OSD has its own Settings page registry entry")
            Test.check(nav.indexOf('case "osd": settings.resetOsdSettings(); break') >= 0,
                       "OSD tab routes to dedicated reset")
            Test.check(page.indexOf("volumeOsdEnabled") >= 0 && page.indexOf("playerOsdEnabled") >= 0,
                       "shared OSD page exposes Volume and Player controls")
            Test.check(playerPage.text().indexOf("SettingsPlayerOsdSection") < 0 && volumePage.text().indexOf("volumeOsdEnabled") < 0,
                       "source module pages do not duplicate OSD controls")
        })

        Test.finish("notifications-osd-countdown", 6)
    }
}
