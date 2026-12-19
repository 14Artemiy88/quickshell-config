import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationAnimation.js" as Animation
import "../../../js/settings/SettingsApplyBehaviour.js" as ApplyBehaviour
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsSubTabScopes.js" as SubTabScopes
import "../../../js/AnimationCurves.js" as Curves
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaults; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistence; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: applySource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyBehaviour.js"); blockLoading: true; printErrors: false }
    FileView { id: resets; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: registry; path: Qt.resolvedUrl("../../../js/settings/SettingsPageRegistry.js"); blockLoading: true; printErrors: false }
    FileView { id: section; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }


    Component.onCompleted: {
        Test.begin()

        // Port of test_notifications_animation_direction.sh.
        Test.runCase("Notification card transitions preserve directional movement, fade isolation and profile overrides", function() {
            var configText = configSource.text()
            var defaultText = defaults.text()
            var persistText = persistence.text()
            var sectionText = section.text()
            var source = notifications.text()
            Test.includesText(configText, 'property string animationNotificationsVisibilityStyle: SettingsDefaults.value("animationNotificationsVisibilityStyle")', "notification style defaults to fade")
            Test.includesText(defaultText, 'animationNotificationsVisibilityStyle: "fade"', "new profiles default to fade")
            Test.includesText(persistText, 'animationNotificationsVisibilityStyle: config.animationNotificationsVisibilityStyle', "notification style is persisted")
            Test.includesText(applySource.text(), 'allowedNotificationsVisibilityStyles = ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]', "all six notification visibility styles are valid")
            Test.includesText(applySource.text(), "Config.animationNotificationsVisibilityStyle = notificationsVisibilityStyle", "valid notification style applies to Config")
            Test.includesText(resets.text(), "animationNotificationsVisibilityStyle", "visibility style participates in reset")
            var notificationAnimationScope = SubTabScopes.changeSpec("notifications", 3)
            Test.check(notificationAnimationScope && notificationAnimationScope.keys.indexOf("animationNotificationsVisibilityStyle") >= 0,
                       "visibility style participates in the Notifications Animation dirty scope")
            Test.includesText(sectionText, 'settingsSearchId: "notifications-animation-visibility-style"',
                              "visibility style remains individually searchable")
            Test.includesText(sectionText, 'model: ["Нет", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]', "UI exposes all six visibility labels")
            Test.includesText(sectionText, 'property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]', "UI values map to all six styles")
            Test.includesText(sectionText, "root.settings.save()", "visibility changes save settings")
            var runtimeTokens = [
                "readonly property string notificationCardAnimationStyle:", "readonly property int notificationCardVisibilityDuration:",
                "function startNotificationEntry()", "ListView.onAdd: card.startNotificationEntry()", "NotificationAnimation.effectiveStyle(",
                "property string activeTransitionStyle: \"none\"", "activeTransitionPhase = \"enter\"", "activeTransitionPhase = \"exit\"",
                "property: \"transitionProgress\"", "opacity: animatedOpacity", "NotificationAnimation.opacityForProgress(",
                "NotificationAnimation.motionOffsetXForProgress(", "NotificationAnimation.motionOffsetYForProgress(",
                "ListView.onRemove: card.startNotificationExit(\"listview-remove\")", "ListView.delayRemove = true",
                "ListView.delayRemove = false", "root.activeNotificationExitCount += 1", "root.isBulkDismissNotification(notification)"
            ]
            for (var ti = 0; ti < runtimeTokens.length; ++ti)
                Test.includesText(source, runtimeTokens[ti], "notification animation runtime: " + runtimeTokens[ti])
            Test.check(source.indexOf("populate: Transition {") < 0 && source.indexOf("add: Transition {") < 0 && source.indexOf("remove: Transition {") < 0,
                       "card entry/exit are delegate-owned rather than duplicate ListView transitions")

            var config = { normalizeAnimationProfile: Curves.normalizeProfile }
            var styles = ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
            for (var si = 0; si < styles.length; ++si) {
                ApplyBehaviour.apply(config, { animationNotificationsVisibilityStyle: styles[si] })
                Test.same(config.animationNotificationsVisibilityStyle, styles[si], "valid notification style loads: " + styles[si])
            }
            ApplyBehaviour.apply(config, { animationNotificationsVisibilityStyle: "invalid" })
            Test.same(config.animationNotificationsVisibilityStyle, "slideDown", "invalid style preserves the last valid selection")

            var expected = [["none", 0, 0], ["fade", 0, 0], ["slideLeft", -380, 0], ["slideRight", 380, 0], ["slideUp", 0, -84], ["slideDown", 0, 84]]
            for (var ei = 0; ei < expected.length; ++ei) {
                var item = expected[ei]
                Test.same(Animation.motionOffsetX(item[0], 380), item[1], item[0] + " horizontal direction")
                Test.same(Animation.motionOffsetY(item[0], 84), item[2], item[0] + " vertical direction")
            }
            Test.same(Animation.shouldAnimate("none", 180), false, "none disables entry and exit animation")
            Test.same(Animation.shouldAnimate("slideUp", 0), false, "zero duration disables animation")
            Test.same(Animation.shouldAnimate("fade", 180), true, "fade animates with positive duration")
            Test.same(Animation.shouldAnimate("slideDown", 180), true, "directional style animates with positive duration")
            Test.same(Animation.effectiveStyle("none", "slideLeft"), "none", "none profile overrides directional style")
            Test.same(Animation.effectiveStyle("expressive", "slideleft"), "slideLeft", "style names normalize case-insensitively")
            for (var si2 = 0; si2 < styles.length; ++si2)
                Test.same(Animation.effectiveStyle("expressive", styles[si2]), styles[si2], "style remains selected: " + styles[si2])
            Test.same(Animation.visibilityDuration("none", 180), 0, "none style removes queue reflow duration")
            Test.same(Animation.visibilityDuration("fade", 0), 0, "zero duration removes queue reflow")
            Test.same(Animation.visibilityDuration("slideDown", 180), 180, "enabled style keeps queue reflow duration")
            for (var noFade = 0; noFade < 5; ++noFade) {
                var noFadeStyle = ["slideLeft", "slideRight", "slideUp", "slideDown", "none"][noFade]
                Test.same(Animation.opacityForProgress(noFadeStyle, "enter", 0.5), 1, noFadeStyle + " entry does not fade")
                Test.same(Animation.opacityForProgress(noFadeStyle, "exit", 0.5), 1, noFadeStyle + " exit does not fade")
            }
            Test.same(Animation.opacityForProgress("fade", "enter", 0), 0, "fade entry begins transparent")
            Test.same(Animation.opacityForProgress("fade", "enter", 1), 1, "fade entry ends opaque")
            Test.same(Animation.opacityForProgress("fade", "exit", 0), 1, "fade exit begins opaque")
            Test.same(Animation.opacityForProgress("fade", "exit", 1), 0, "fade exit ends transparent")
            Test.same(Animation.motionOffsetXForProgress("slideLeft", 380, "enter", 0), -380, "slide-left entry starts off-screen")
            Test.same(Animation.motionOffsetXForProgress("slideLeft", 380, "enter", 1), 0, "slide-left entry reaches final X")
            Test.same(Animation.motionOffsetXForProgress("slideLeft", 380, "exit", 0), 0, "slide-left exit starts at final X")
            Test.same(Animation.motionOffsetXForProgress("slideLeft", 380, "exit", 1), -380, "slide-left exit leaves to the left")
            Test.same(Animation.motionOffsetYForProgress("slideDown", 84, "enter", 0), 84, "slide-down entry starts below")
            Test.same(Animation.motionOffsetYForProgress("slideDown", 84, "enter", 1), 0, "slide-down entry reaches final Y")
            Test.same(Animation.motionOffsetYForProgress("slideDown", 84, "exit", 0), 0, "slide-down exit starts at final Y")
            Test.same(Animation.motionOffsetYForProgress("slideDown", 84, "exit", 1), 84, "slide-down exit moves below")
        })

        // Port of test_notifications_animation_settings.sh.
        Test.runCase("Notification morph animation is profile-backed, bounded and independently searchable", function() {
            var configText = configSource.text()
            var defaultText = defaults.text()
            var persistText = persistence.text()
            var applyText = applySource.text()
            var resetText = resets.text()
            var notificationAnimationScope = SubTabScopes.changeSpec("notifications", 3)
            var registryText = registry.text()
            var uiText = section.text()
            var runtime = notifications.text()
            for (var i = 0; i < 4; ++i) {
                var source = [configText, defaultText, persistText, applyText][i]
                Test.includesText(source, "animationNotificationsMorphDuration", "morph duration is declared in Config/defaults/persistence/apply")
                Test.includesText(source, "animationNotificationsMorphProfile", "morph profile is declared in Config/defaults/persistence/apply")
            }
            Test.includesText(configText, 'property int animationNotificationsMorphDuration: SettingsDefaults.value("animationNotificationsMorphDuration")',
                              "Config resolves morph duration from centralized defaults")
            Test.includesText(configText, 'property string animationNotificationsMorphProfile: SettingsDefaults.value("animationNotificationsMorphProfile")',
                              "Config resolves morph profile from centralized defaults")
            Test.includesText(defaultText, 'animationNotificationsMorphDuration: 180', "profile morph duration default")
            Test.includesText(defaultText, 'animationNotificationsMorphProfile: "ease-in-out"', "profile morph profile default")
            Test.includesText(applyText, 'Math.max(0, Math.min(5000, Math.round(notificationsMorphDuration)))', "morph duration clamps to 0..5000ms")
            Test.includesText(applyText, 'applyMorphProfile(Config, o, "animationNotificationsMorphProfile")', "morph curve normalizes during settings load")
            Test.check(Profiles.modulePathMatches(["animationNotificationsMorphProfile"], "notifications"),
                       "Notifications module profile scope includes animation settings")
            Test.includesText(registryText, 'subTabs: ["Поведение", "Внешний вид", "Размещение", "Анимация"]', "Notifications registry exposes Animation subtab")
            Test.same(notificationAnimationScope && notificationAnimationScope.keys ? notificationAnimationScope.keys.join("|") : "",
                      "animationNotificationsMorphDuration|animationNotificationsMorphProfile|animationNotificationsVisibilityStyle|animationNotificationsVisibilityProfile",
                      "Animation subtab has independent dirty keys")
            Test.includesText(uiText, "SettingsAnimationGroup {", "Animation controls use shared SettingsAnimationGroup")
            Test.includesText(uiText, "currentPageSubTabIndex === 3", "Animation controls occupy the fourth subtab")
            Test.includesText(uiText, "onDurationEdited:", "duration edits are wired")
            Test.includesText(uiText, "onProfileEdited:", "profile edits are wired")
            var config = { animationNotificationsMorphDuration: 180, animationNotificationsMorphProfile: "expressive", normalizeAnimationProfile: Curves.normalizeProfile }
            ApplyBehaviour.apply(config, { animationNotificationsMorphDuration: 240, animationNotificationsMorphProfile: "none" })
            Test.same(config.animationNotificationsMorphDuration, 240, "valid morph duration applies")
            Test.same(config.animationNotificationsMorphProfile, "none", "valid no-animation profile applies")
            ApplyBehaviour.apply(config, { animationNotificationsMorphDuration: 9000, animationNotificationsMorphProfile: "invalid" })
            Test.same(config.animationNotificationsMorphDuration, 5000, "morph duration is clamped to 5000ms")
            Test.same(config.animationNotificationsMorphProfile, "none", "invalid curve retains previous valid profile")
            Test.check(Profiles.profileSavePathMatches({}, "notifications", null, ["animationNotificationsMorphProfile"]), "Notifications page save scope includes morph profile")
            Test.check(Profiles.profileSavePathMatches({}, "notifications", null, ["animationNotificationsMorphDuration"]), "Notifications page save scope includes morph duration")
            Test.check(Profiles.modulePathMatches(["animationNotificationsMorphProfile"], "notifications"), "module reset scope includes morph profile")
            Test.same(Profiles.profileSavePathMatches({}, "notifications", null, ["notificationsCardWidth"]), false, "moved module width is not saved on Notifications page")
            Test.includesText(runtime, "notificationTransitionDuration: Config.animationDurationForProfile(", "card transition duration uses the configured profile")
            Test.includesText(runtime, "ListView.onAdd: card.startNotificationEntry()", "notification entries are animated by their delegate")
            Test.includesText(runtime, "ListView.delayRemove = true", "exit animation retains the delegate until completion")
            Test.includesText(runtime, "ListView.delayRemove = false", "delegate is released after exit animation")
            Test.check(runtime.indexOf("populate: Transition {") < 0 && runtime.indexOf("add: Transition {") < 0 && runtime.indexOf("remove: Transition {") < 0,
                       "entry/exit transitions are not duplicated at ListView level")
        })

        // Port of test_notifications_blur_region_and_queue_reflow.sh.
        Test.runCase("Notification blur region follows active content and queue reflow uses effective duration", function() {
            var source = notifications.text()
            var blurStart = source.indexOf("BackgroundEffect.blurRegion: Region {")
            var blurEnd = blurStart >= 0 ? source.indexOf("\n        }", blurStart) : -1
            var blur = blurStart >= 0 && blurEnd > blurStart ? source.substring(blurStart, blurEnd) : ""
            var blurTokens = ["Settings.moduleBlurEnabled.notifications === true", "? notificationList", "root.notificationBlurRegionActive", "root.layoutEditMode ? layoutEditPreview : null", " : null"]
            for (var bi = 0; bi < blurTokens.length; ++bi)
                Test.includesText(blur, blurTokens[bi], "blur region contract: " + blurTokens[bi])
            Test.check(blur.indexOf("activeNotificationExitCount > 0") < 0, "exit-only delegates do not prolong blur lifetime")
            Test.check(blur.indexOf(" : layoutEditPreview") < 0, "idle hidden preview is not a blur target")
            var displacedStart = source.indexOf("displaced: Transition {")
            var displacedEnd = source.indexOf("\n                }", displacedStart)
            var displaced = displacedStart >= 0 && displacedEnd > displacedStart ? source.substring(displacedStart, displacedEnd) : ""
            Test.includesText(displaced, 'property: "y"', "queue reflow animates vertical displacement")
            Test.includesText(displaced, "duration: root.notificationCardVisibilityDuration", "queue reflow uses effective visibility duration")
            Test.check(displaced.indexOf("duration: root.notificationTransitionDuration") < 0, "queue reflow does not use profile-only duration")
            Test.includesText(source, "readonly property int notificationCardVisibilityDuration:", "effective card visibility duration exists")
            Test.includesText(source, "NotificationAnimation.visibilityDuration(", "effective duration uses the shared helper")
            var activeStart = source.indexOf("readonly property bool notificationBlurRegionActive:")
            var activeEnd = source.indexOf("readonly property int layoutPreviewHeight", activeStart)
            var activeBlock = activeStart >= 0 && activeEnd > activeStart ? source.substring(activeStart, activeEnd) : ""
            Test.includesText(activeBlock, "visibleNotificationCount > 0", "blur remains while visible notifications exist")
            Test.check(activeBlock.indexOf("activeNotificationExitCount") < 0, "exit retention does not keep blur active")
            Test.same(Animation.visibilityDuration("none", 180), 0, "none style disables queue reflow duration")
            Test.same(Animation.visibilityDuration("fade", 0), 0, "zero duration disables queue reflow")
            Test.same(Animation.visibilityDuration("slideDown", 180), 180, "enabled directional style retains queue reflow duration")
            Test.same(Animation.shouldAnimate("none", 180), false, "none style disables card motion")
            Test.same(Animation.shouldAnimate("slideDown", 180), true, "enabled style animates delegates")
        })

        Test.runCase("OSD transition settings apply without aborting the remaining profile load", function() {
            var config = {
                animationMopidyMorphDuration: 240,
                volumeOsdShowAnimationStyle: "fade",
                volumeOsdHideAnimationStyle: "fade",
                playerOsdShowAnimationStyle: "fade",
                playerOsdHideAnimationStyle: "fade",
                notificationsDndOsdShowAnimationStyle: "fade",
                notificationsDndOsdHideAnimationStyle: "fade"
            }
            ApplyBehaviour.apply(config, {
                animationMopidyMorphDuration: 1900,
                volumeOsdShowAnimationStyle: "slideLeft",
                volumeOsdHideAnimationStyle: "slideDown",
                playerOsdShowAnimationStyle: "none",
                playerOsdHideAnimationStyle: "fade",
                notificationsDndOsdShowAnimationStyle: "slideUp",
                notificationsDndOsdHideAnimationStyle: "slideRight"
            })
            Test.same(config.animationMopidyMorphDuration, 1900, "unrelated animation settings continue applying after OSD transition handling")
            Test.same(config.volumeOsdShowAnimationStyle, "slideLeft", "volume entrance transition applies")
            Test.same(config.volumeOsdHideAnimationStyle, "slideDown", "volume exit transition applies")
            Test.same(config.playerOsdShowAnimationStyle, "none", "player entrance transition applies")
            Test.same(config.playerOsdHideAnimationStyle, "fade", "player exit transition applies")
            Test.same(config.notificationsDndOsdShowAnimationStyle, "slideUp", "DND entrance transition applies")
            Test.same(config.notificationsDndOsdHideAnimationStyle, "slideRight", "DND exit transition applies")
        })

        Test.finish("notifications-animation", 4)
    }
}
