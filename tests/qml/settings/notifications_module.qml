import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsResets.js" as Resets
import "../../../js/settings/SettingsPageRegistry.js" as NavigationRegistry
import "../../../js/NotificationsGeometry.js" as Geometry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaults; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: metadata; path: Qt.resolvedUrl("../../../js/settings/SettingsMetadata.js"); blockLoading: true; printErrors: false }
    FileView { id: applySource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyCore.js"); blockLoading: true; printErrors: false }
    FileView { id: persistenceSource; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: cliSettings; path: Qt.resolvedUrl("../../../scripts/settings"); blockLoading: true; printErrors: false }
    FileView { id: profilesSource; path: Qt.resolvedUrl("../../../js/settings/SettingsProfiles.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: settings; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: dirtyState; path: Qt.resolvedUrl("../../../js/settings/SettingsDirtyState.js"); blockLoading: true; printErrors: false }
    FileView { id: subTabScopes; path: Qt.resolvedUrl("../../../js/settings/SettingsSubTabScopes.js"); blockLoading: true; printErrors: false }
    FileView { id: pageContent; path: Qt.resolvedUrl("../../../components/settings/SettingsPageContent.qml"); blockLoading: true; printErrors: false }
    FileView { id: registry; path: Qt.resolvedUrl("../../../js/settings/SettingsPageRegistry.js"); blockLoading: true; printErrors: false }
    FileView { id: section; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: modulesSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: geometrySource; path: Qt.resolvedUrl("../../../js/NotificationsGeometry.js"); blockLoading: true; printErrors: false }
    FileView { id: shell; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: checkSource; path: Qt.resolvedUrl("../../../CHECK.sh"); blockLoading: true; printErrors: false }

    function absent(source, token, label) { Test.check(String(source).indexOf(token) < 0, label || token) }
    function containsAll(source, tokens, label) {
        for (var i = 0; i < tokens.length; ++i) Test.includesText(source, tokens[i], label + ": " + tokens[i])
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("Notifications remains a dedicated hierarchical settings page with canonical module geometry, profile scope and reset behavior", function() {
            var configText = configSource.text(), defaultText = defaults.text(), metadataText = metadata.text()
            var applyText = applySource.text(), persistText = persistenceSource.text(), cliText = cliSettings.text()
            var profileText = profilesSource.text(), resetText = resetsSource.text(), settingsText = settings.text()
            var widgetText = widget.text(), navText = navigation.text(), dirtyText = dirtyState.text(), scopesText = subTabScopes.text(), pageText = pageContent.text()
            var registryText = registry.text(), sectionText = section.text(), modulesText = modulesSection.text()
            var runtimeText = notifications.text(), shellText = shell.text(), checkText = checkSource.text()

            var fields = [
                "notificationsDefaultTimeout", "notificationsCriticalTimeout", "notificationsCardWidth", "notificationsCardSpacing",
                "notificationsImageHeight", "notificationsBackgroundColor", "notificationsSummaryFont", "notificationsSummaryFontSize",
                "notificationsSummaryColor", "notificationsSummaryX", "notificationsSummaryY", "notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameX", "notificationsAppNameY",
                "notificationsAppNameBold", "notificationsShowAppName", "notificationsLeadingVisualSize", "notificationsLeadingVisualRadius", "notificationsCardPadding",
                "notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY", "notificationsTimeoutIndicatorColor",
                "notificationsTimeoutIndicatorStyle", "notificationsTimeoutIndicatorDirection", "notificationsShowAppIcon",
                "notificationsShowAppIconBackground", "notificationsShowBodyImages", "notificationsShowProgress"
            ]
            var boolFields = ["notificationsAppNameBold", "notificationsShowAppName", "notificationsShowAppIcon", "notificationsShowAppIconBackground", "notificationsShowBodyImages", "notificationsShowProgress"]
            var stringFields = ["notificationsSummaryFont", "notificationsSummaryColor", "notificationsAppNameFont", "notificationsAppNameColor", "notificationsBodyFont", "notificationsBodyColor", "notificationsTimeoutIndicatorColor", "notificationsTimeoutIndicatorStyle", "notificationsTimeoutIndicatorDirection"]
            for (var fieldIndex = 0; fieldIndex < fields.length; ++fieldIndex) {
                var field = fields[fieldIndex]
                var fieldType = boolFields.indexOf(field) >= 0 ? "bool" : (field === "notificationsBackgroundColor" ? "color" : (stringFields.indexOf(field) >= 0 ? "string" : "int"))
                Test.includesText(configText, "property " + fieldType + " " + field + ":", "Config declares " + field + " with its canonical type")
                Test.includesText(defaultText, field + ":", field + " is present in profile defaults")
                var snapshotValue = ["notificationsBackgroundColor", "notificationsSummaryColor", "notificationsAppNameColor", "notificationsBodyColor"].indexOf(field) >= 0 ? "String(config." + field + ")" : "config." + field
                Test.includesText(persistText, field + ": " + snapshotValue, "settings snapshot persists " + field)
                Test.includesText(applyText, "o." + field, "settings loader restores " + field)
                Test.includesText(runtimeText, "Config." + field, "notification runtime consumes " + field)
            }

            absent(configText, "property string notificationsPosition:", "legacy corner is not an active Config setting")
            Test.includesText(configText, 'property string notificationsVerticalAnchor: SettingsDefaults.value("notificationsVerticalAnchor")', "only vertical top/bottom anchoring remains active")
            Test.includesText(defaultText, 'notificationsVerticalAnchor: "top"', "profile defaults establish vertical anchoring")
            Test.includesText(persistText, "notificationsVerticalAnchor: config.notificationsVerticalAnchor", "vertical anchor is persisted")
            Test.includesText(applyText, "o.notificationsVerticalAnchor", "saved vertical anchor is loaded")
            Test.includesText(applyText, 'legacyPosition.indexOf("bottom-") === 0', "old bottom corners migrate to bottom anchoring")
            absent(configText, "property int notificationsOffsetX:", "legacy X offset is not active")
            absent(configText, "property int notificationsOffsetY:", "legacy Y offset is not active")
            containsAll(configText, ["notificationsLegacyPosition", "notificationsLegacyOffsetX", "notificationsLegacyOffsetY"], "one-time legacy migration inputs remain")
            absent(defaultText, "notificationsPosition:", "corner mode is not a profile default")
            absent(defaultText, "notificationsOffsetX:", "old X offset is not a default")
            absent(defaultText, "notificationsOffsetY:", "old Y offset is not a default")
            absent(persistText, "notificationsPosition: config.", "corner mode is absent from current snapshots")
            absent(persistText, "notificationsOffsetX: config.", "old X offset is absent from snapshots")
            absent(persistText, "notificationsOffsetY: config.", "old Y offset is absent from snapshots")
            for (var pruneIndex = 0; pruneIndex < 4; ++pruneIndex)
                Test.includesText(persistText, '"' + ["notificationsPosition", "notificationsOffsetX", "notificationsOffsetY", "notificationsMargin"][pruneIndex] + '"', "legacy setting is pruned from old snapshots")

            Test.includesText(registryText, '{ id: "notifications", defaultLabel: "Уведомления", groupId: "notifications", description:', "Notifications page has its dedicated folder")
            Test.includesText(registryText, '{ id: "notificationsDnd", defaultLabel: "Правила и история", groupId: "notifications", description:', "DND/history is a separate Notifications page")
            Test.includesText(registryText, 'subTabs: ["Приложения", "История"]', "DND page contains app rules and history subtabs")
            Test.includesText(configText, "property var settingsNavigationOrder: SettingsDefaults.value(\"settingsNavigationOrder\")", "Config stores hierarchical navigation order")
            Test.includesText(defaultText, "settingsNavigationOrder: ({", "profiles use hierarchical navigation order")
            absent(configText, "property var settingsTabOrder:", "obsolete flat runtime order is removed")
            absent(defaultText, "settingsTabOrder:", "new profiles omit obsolete flat order")
            Test.same(NavigationRegistry.navigationGroupIdForTabId("notifications"), "notifications", "Notifications belongs to its own navigation folder")
            Test.same(NavigationRegistry.navigationGroupIdForTabId("notificationsDnd"), "notifications", "DND belongs to the Notifications folder")
            Test.same(NavigationRegistry.navigationGroupIdForTabId("settingsWindow"), "appearance", "Settings Window belongs to Appearance")
            var defaultNavigation = NavigationRegistry.defaultNavigationOrder()
            Test.check(defaultNavigation.pagesByGroup.notifications.indexOf("notifications") >= 0, "default navigation includes Notifications page")
            Test.check(defaultNavigation.pagesByGroup.notifications.indexOf("notificationsDnd") >= 0, "default navigation includes separate DND page")
            Test.includesText(registryText, '{ id: "notifications", saveScope: "notifications", subTabs: ["Поведение", "Внешний вид", "Размещение", "Анимация"] }', "Notifications page exposes four subtabs")
            Test.check(dirtyText.indexOf('notifications: "notifications"') >= 0 && dirtyText.indexOf('notificationsDnd: "notifications"') >= 0, "both notification pages share the reset scope")
            Test.includesText(navText, "settings.resetNotificationsSettings()", "page reset invokes notification reset adapter")
            Test.includesText(dirtyText, 'pageId === "notifications" || pageId === "notificationsDnd"', "dirty state aggregates notification pages")
            Test.includesText(pageText, "SettingsNotificationsSection {", "SettingsPageContent renders notification section")
            Test.includesText(sectionText, 'pageId === "notificationsDnd"', "section renders the dedicated DND page")
            Test.includesText(sectionText, "settings.save()", "section saves edits immediately")
            containsAll(sectionText, ["notificationsDefaultTimeout", "notificationsCriticalTimeout"], "normal and critical timeout controls remain separate")
            absent(sectionText, "notificationsPosition", "legacy corner control is removed")
            absent(sectionText, "notificationsOffsetX", "legacy X control is removed")
            absent(sectionText, "notificationsOffsetY", "legacy Y control is removed")
            absent(sectionText, "notificationsMargin", "legacy margin control is removed")
            containsAll(sectionText, ["currentPageSubTabIndex === 2", "Вертикальная привязка", "Сверху", "Снизу", "setNotificationsVerticalAnchor"], "placement subtab owns top/bottom-only anchoring")
            absent(sectionText, "notificationsCardWidth", "module width control is moved out of Notifications page")
            Test.includesText(sectionText, "notificationsCardSpacing", "Notifications page retains queue spacing")
            Test.includesText(modulesText, 'moduleRow.moduleName === "notifications"', "Modules page has a shared Notifications geometry row")
            Test.includesText(modulesText, "modulesSection.writeNotificationsGeometry(index, n)", "Modules page writes notification geometry through common handler")
            containsAll(sectionText, ["notificationsShowAppName", "notificationsShowAppIcon", "notificationsShowAppIconBackground", "notificationsShowBodyImages", "notificationsShowProgress"], "Notification display toggles remain exposed")
            containsAll(sectionText, ['heading: "Фон уведомлений"', 'targetProperty: "notificationsBackgroundColor"'], "independent notification background color control")

            Test.includesText(settingsText, "notifications: [-999999,16,380,0]", "Settings singleton uses absolute notification geometry defaults")
            Test.includesText(metadataText, '"notifications":[-999999,16,380,0]', "profile metadata contains notification absolute geometry")
            containsAll(modulesText, ["text: settings.moduleLabels[moduleRow.moduleName]", "checked: settings[moduleRow.moduleName]"], "Modules page uses shared enable row")
            containsAll(modulesText, ["notificationsGeometryValue(index)", "writeNotificationsGeometry(index, n)"], "module geometry uses shared read/write helpers")
            Test.includesText(modulesText, 'host.profileController.saveScope("moduleRow", moduleRow.moduleName)', "notification overview geometry saves through row-only scope")
            Test.includesText(modulesText, 'canResetScope("moduleRow", moduleRow.moduleName)', "module row Reset tracks only overview controls")
            Test.includesText(modulesText, "settings.resetModuleRow(moduleRow.moduleName)", "module row uses the overview-only reset action")
            containsAll(modulesText, ['text: "Фон"', 'text: "Рамка"', 'text: "Блюр"'], "module row exposes independent background/frame/blur toggles")
            containsAll(modulesText, ["settings.moduleBackgrounds[moduleRow.moduleName] !== false", "settings.moduleFrames[moduleRow.moduleName] !== false"], "background/frame toggles default to enabled")
            Test.includesText(modulesText, "settings.setModuleBlurEnabled(moduleRow.moduleName, checked)", "blur toggle uses shared module setter")
            containsAll(modulesText, ["settings.moduleFrames[moduleRow.moduleName]", "settings.moduleBackgrounds[moduleRow.moduleName]", "settings.moduleBlurEnabled[moduleRow.moduleName]"], "appearance options use common module maps")
            Test.includesText(runtimeText, "Settings.moduleBackgrounds.notifications !== false ? Config.background : Config.transparent", "background toggle changes card fill but not the frame")
            containsAll(runtimeText, ["readonly property int notificationFrameBorderWidth: Settings.moduleFrames.notifications !== false && Config.cardBordersEnabled", "Math.max(1, Math.round(Config.frameBorderWidth * notificationUiScale))"], "frame toggle and global border setting share the scaled width")
            Test.same((runtimeText.match(/border\.width: root\.notificationFrameBorderWidth/g) || []).length, 2, "both notification card and smart-edit preview use common frame width")
            containsAll(runtimeText, ["Settings.moduleBlurEnabled.notifications === true", "root.layoutEditMode ? layoutEditPreview : null", "? notificationList"], "blur target follows active queue or explicit layout preview")
            Test.includesText(cliText, '"notifications":true', "CLI defaults enable Notifications module")
            containsAll(runtimeText, ["Settings.geometry", "margins.left: root.notificationCoordinate(0)", "margins.bottom:"], "toast window uses module geometry and vertical inset")
            containsAll(runtimeText, ["anchors.left: true", 'anchors.top: String(Config.notificationsVerticalAnchor || "top") !== "bottom"', 'anchors.bottom: String(Config.notificationsVerticalAnchor || "top") === "bottom"'], "toast window is left anchored and supports top/bottom edge")
            var popupStart = runtimeText.indexOf("PanelWindow {\n        id: popupWindow")
            var contentStart = runtimeText.indexOf("Item {\n            id: notificationContent")
            var popupBlock = popupStart >= 0 && contentStart > popupStart ? runtimeText.substring(popupStart, contentStart) : ""
            absent(popupBlock, "anchors.right:", "runtime removes horizontal right anchoring")
            Test.includesText(popupBlock, "anchors.bottom:", "runtime retains bottom anchoring")
            absent(runtimeText, "Config.notificationsPosition", "runtime no longer reads old corner setting")
            absent(runtimeText, "Config.notificationsOffsetX", "runtime no longer reads old horizontal offset")
            absent(runtimeText, "Config.notificationsOffsetY", "runtime no longer reads old vertical offset")
            containsAll(runtimeText, ["notificationTargetScreen()", "migrateLegacyNotificationCoordinates"], "notification geometry is monitor-aware and migrates legacy coordinates once")
            containsAll(shellText, ["id: notificationsModuleLoader", "active: Settings.loaded && shell.notificationSessionBusReady", "notificationSessionBusProbe"], "notification bridge loader waits for a ready session bus after Settings loads")
            Test.includesText(shellText, "process-wide C++ singleton", "notification server bridge stays loaded after Settings initialize")
            containsAll(runtimeText, ["notificationsModuleEnabled: Settings.notifications === true", "root.dismissTrackedNotifications()"], "module toggle gates runtime and dismisses existing cards")
            Test.includesText(shellText, "NotificationComponents.Notifications {}", "shell constructs the native notification component")
            absent(widgetText, "notificationsMargin", "legacy margin is absent from Notifications appearance dirty tracking")
            containsAll(sectionText, ["onNotificationsShowAppIconChanged()", "onNotificationsShowBodyImagesChanged()", "onNotificationsShowProgressChanged()"], "display toggles synchronize after profile switch")
            Test.includesText(settingsText, "function resetNotificationsSettings()", "Settings exposes notification reset adapter")
            Test.includesText(settingsText, 'notifications: ["notifications", "animationNotifications"]', "reset visibility includes notification page scope")
            Test.includesText(resetText, "function resetNotificationsSettings(owner, config)", "page reset helper is implemented")
            Test.includesText(resetText, '"notificationsVerticalAnchor"', "page reset includes vertical anchor")
            absent(resetText, "geometry.notifications = profile.geometry && profile.geometry.notifications", "Notifications content reset does not overwrite module geometry")
            Test.includesText(profileText, 'notifications: ["notifications", "animationNotifications"]', "save profile scope includes notification preferences")
            Test.includesText(scopesText, 'keys: ["notificationsDoNotDisturb", "notificationsDefaultTimeout", "notificationsCriticalTimeout"', "Behavior subtab dirty keys include DND and timeouts")
            Test.includesText(scopesText, 'keys: ["notificationsCardSpacing", "notificationsImageHeight", "notificationsBackgroundColor", "notificationsSummaryFont", "notificationsSummaryFontSize", "notificationsSummaryColor", "notificationsSummaryX", "notificationsSummaryY", "notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameX", "notificationsAppNameY", "notificationsAppNameBold", "notificationsShowAppName", "notificationsLeadingVisualSize", "notificationsLeadingVisualRadius", "notificationsCardPadding", "notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY", "notificationsShowAppIcon", "notificationsShowAppIconBackground", "notificationsShowBodyImages", "notificationsShowProgress"]', "Appearance subtab dirty keys cover typography, image and body settings")
            containsAll(sectionText, ['heading: "Оформление текста уведомлений"', 'fontFamilyProperty: "notificationsSummaryFont"', 'fontSizeProperty: "notificationsSummaryFontSize"', 'colorProperty: "notificationsSummaryColor"', 'offsetXProperty: "notificationsSummaryX"', 'offsetYProperty: "notificationsSummaryY"', 'fontFamilyProperty: "notificationsAppNameFont"', 'fontFamilyProperty: "notificationsBodyFont"', 'targetProperty: "notificationsLeadingVisualSize"'], "Appearance exposes the shared text table and separate leading visual size")
            Test.includesText(sectionText, 'changeKeys: ({ keys: ["notificationsVerticalAnchor"] })', "Placement subtab tracks only its own anchor")

            // Execute the production SettingsApplyCore loader on legacy saved values.
            var loaded = {}
            ApplyCore.apply({}, loaded, {
                notificationsSummaryFont: "  JetBrains Mono\n", notificationsSummaryFontSize: 99, notificationsSummaryColor: "#7f12ab34", notificationsSummaryX: 12, notificationsSummaryY: -7,
                notificationsAppNameFont: "  JetBrains Mono\n", notificationsAppNameFontSize: 1, notificationsAppNameColor: "#AABBCCDD", notificationsAppNameX: -4, notificationsAppNameY: 5, notificationsAppNameBold: 1,
                notificationsLeadingVisualSize: 100, notificationsLeadingVisualRadius: 99, notificationsCardPadding: -5,
                notificationsBodyFont: "  Notice\nBody Font  ", notificationsBodyFontSize: 99, notificationsBodyColor: "#DDEEFF", notificationsBodyX: 150, notificationsBodyY: -150,
                notificationsDefaultTimeout: 135000, notificationsCriticalTimeout: -50, notificationsPosition: "bottom-left",
                notificationsOffsetX: 22, notificationsOffsetY: 24, notificationsMargin: 999,
                notificationsCardWidth: 210, notificationsCardSpacing: 40, notificationsImageHeight: 400,
                notificationsBackgroundColor: "#7f182838", notificationsShowAppName: 0, notificationsShowAppIcon: 0, notificationsShowAppIconBackground: 0,
                notificationsShowBodyImages: 1, notificationsShowProgress: false
            })
            Test.same(loaded.notificationsDefaultTimeout, 120000, "normal timeout clamps to 120 seconds")
            Test.same(loaded.notificationsCriticalTimeout, 0, "critical timeout clamps to zero")
            Test.same(loaded.notificationsLegacyPosition, "bottom-left", "legacy corner remains only as migration input")
            Test.same(loaded.notificationsVerticalAnchor, "bottom", "legacy bottom corner migrates to bottom anchor")
            Test.same(loaded.notificationsLegacyOffsetX, 22, "legacy X offset remains as one-time input")
            Test.same(loaded.notificationsLegacyOffsetY, 24, "legacy Y offset remains as one-time input")
            Test.same(loaded.notificationsCardWidth, 280, "notification card width clamps to minimum")
            Test.same(loaded.notificationsCardSpacing, 32, "queue spacing clamps to maximum")
            Test.same(loaded.notificationsImageHeight, 320, "preview image height clamps to maximum")
            Test.same(loaded.notificationsBackgroundColor, "#7f182838", "independent notification background is restored")
            Test.same(loaded.notificationsSummaryFont, "JetBrains Mono", "summary font strips line breaks")
            Test.same(loaded.notificationsSummaryFontSize, 32, "summary font size clamps")
            Test.same(loaded.notificationsSummaryColor, "#7f12ab34", "summary color is normalized")
            Test.same(loaded.notificationsSummaryX, 12, "summary X offset is restored")
            Test.same(loaded.notificationsSummaryY, -7, "summary Y offset is restored")
            Test.same(loaded.notificationsAppNameFont, "JetBrains Mono", "application font strips line breaks")
            Test.same(loaded.notificationsAppNameFontSize, 8, "application font size clamps")
            Test.same(loaded.notificationsAppNameColor, "#aabbccdd", "application color canonicalizes")
            Test.same(loaded.notificationsAppNameX, -4, "application X offset is restored")
            Test.same(loaded.notificationsAppNameY, 5, "application Y offset is restored")
            Test.same(loaded.notificationsAppNameBold, true, "application bold toggle restores boolean")
            Test.same(loaded.notificationsLeadingVisualSize, 72, "leading visual size clamps")
            Test.same(loaded.notificationsLeadingVisualRadius, 36, "leading visual radius clamps")
            Test.same(loaded.notificationsCardPadding, 0, "negative card padding clamps to zero")
            Test.same(loaded.notificationsBodyFont, "Notice Body Font", "body font is normalized")
            Test.same(loaded.notificationsBodyFontSize, 32, "body font size clamps")
            Test.same(loaded.notificationsBodyColor, "#ddeeff", "body color canonicalizes")
            Test.same(loaded.notificationsBodyX, 100, "body X offset clamps to 100")
            Test.same(loaded.notificationsBodyY, -100, "body Y offset clamps to -100")
            Test.same(loaded.notificationsShowAppName, false, "app-name visibility restores boolean")
            Test.same(loaded.notificationsShowAppIcon, false, "app icon visibility restores boolean")
            Test.same(loaded.notificationsShowAppIconBackground, false, "app icon background visibility restores boolean")
            Test.same(loaded.notificationsShowBodyImages, true, "body image visibility restores boolean")
            Test.same(loaded.notificationsShowProgress, false, "progress visibility restores boolean")
            var marginOnly = {}
            ApplyCore.apply({}, marginOnly, { notificationsMargin: 90 })
            Test.same(marginOnly.notificationsLegacyOffsetX, 90, "legacy symmetric margin migrates to X input")
            Test.same(marginOnly.notificationsLegacyOffsetY, 90, "legacy symmetric margin migrates to Y input")
            Test.same(marginOnly.notificationsLegacyPosition, "top-right", "margin-only legacy layout defaults to former top-right anchor")

            var snapshotConfig = {
                notificationsDefaultTimeout: 6000, notificationsCriticalTimeout: 1000, notificationsCardWidth: 420,
                notificationsCardSpacing: 12, notificationsImageHeight: 150, notificationsBackgroundColor: "#7f182838",
                notificationsSummaryFont: "Inter", notificationsSummaryFontSize: 16, notificationsSummaryColor: "#7f12ab34", notificationsSummaryX: 3, notificationsSummaryY: -2,
                notificationsAppNameFont: "Noto Sans", notificationsAppNameFontSize: 13, notificationsAppNameColor: "#ffaa2211", notificationsAppNameX: 4, notificationsAppNameY: 5, notificationsAppNameBold: true,
                notificationsLeadingVisualSize: 56, notificationsLeadingVisualRadius: 14, notificationsCardPadding: 16,
                notificationsBodyFont: "Noto Sans", notificationsBodyFontSize: 15, notificationsBodyColor: "#ff112233", notificationsBodyX: -6, notificationsBodyY: 8,
                notificationsShowAppName: false, notificationsShowAppIcon: false, notificationsShowAppIconBackground: false, notificationsShowBodyImages: true,
                notificationsShowProgress: false, notificationsVerticalAnchor: "bottom"
            }
            var snapshot = Persistence.snapshotObject({ weatherToken: "", moduleNames: ["notifications"], colorNames: [], notifications: false, geometry: { notifications: [123,456,380,0] } }, snapshotConfig)
            for (var fieldIndex = 0; fieldIndex < fields.length; ++fieldIndex)
                Test.same(snapshot[fields[fieldIndex]], snapshotConfig[fields[fieldIndex]], "snapshot persists " + fields[fieldIndex])
            Test.deepSame(snapshot.geometry.notifications, [123,456,380,0], "snapshot persists X/Y/width/height in shared module geometry")
            Test.same(snapshot.modules.notifications, false, "snapshot persists module enable flag")
            Test.same(snapshot.notificationsVerticalAnchor, "bottom", "snapshot persists selected vertical anchor")
            Test.same(Object.prototype.hasOwnProperty.call(snapshot, "notificationsPosition"), false, "snapshot omits obsolete corner mode")

            Test.same(Profiles.profileSavePathMatches({}, "notifications", null, ["notificationsCardWidth"]), false, "Notifications page scope excludes moved module width")
            Test.same(Profiles.profileSavePathMatches({}, "notifications", null, ["notificationsBackgroundColor"]), true, "Notifications page scope includes custom background")
            Test.same(Profiles.profileSavePathMatches({}, "notifications", null, ["notificationsShowAppIconBackground"]), true, "Notifications page scope includes app icon background toggle")
            Test.same(Profiles.profileSavePathMatches({}, "notifications", null, ["notificationsShowAppName"]), true, "Notifications page scope includes app-name visibility toggle")
            Test.same(Profiles.profileSavePathMatches({}, "module", "notifications", ["notificationsShowAppName"]), true, "Notifications module scope includes app-name visibility toggle")
            Test.same(Profiles.profileSavePathMatches({}, "module", "notifications", ["notificationsShowAppIconBackground"]), true, "module scope includes app icon background toggle")
            var scopedFields = ["notificationsSummaryX", "notificationsSummaryY", "notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameX", "notificationsAppNameY", "notificationsAppNameBold", "notificationsShowAppName", "notificationsLeadingVisualRadius", "notificationsCardPadding", "notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY"]
            for (var scopedIndex = 0; scopedIndex < scopedFields.length; ++scopedIndex) {
                Test.same(Profiles.profileSavePathMatches({}, "notifications", null, [scopedFields[scopedIndex]]), true, "Notifications page scope includes " + scopedFields[scopedIndex])
                Test.same(Profiles.profileSavePathMatches({}, "module", "notifications", [scopedFields[scopedIndex]]), true, "Notifications module scope includes " + scopedFields[scopedIndex])
            }
            Test.same(Profiles.profileSavePathMatches({}, "module", "notifications", ["notificationsBackgroundColor"]), true, "module scope includes independent background")
            Test.same(Profiles.profileSavePathMatches({}, "modules", null, ["notificationsCardWidth"]), true, "Modules scope includes moved card width")
            Test.same(Profiles.profileSavePathMatches({}, "notifications", null, ["launcherWidth"]), false, "Notifications scope excludes Launcher preferences")
            Test.same(Profiles.profileSavePathMatches({}, "module", "notifications", ["modules", "notifications"]), true, "module scope includes enabled state")
            Test.same(Profiles.profileSavePathMatches({}, "module", "notifications", ["geometry", "notifications"]), true, "module scope includes geometry")

            var profileValues = {
                notificationsDefaultTimeout: 9000, notificationsCriticalTimeout: 2000, notificationsTimeoutIndicatorColor: "#123456",
                notificationsTimeoutIndicatorStyle: "border", notificationsTimeoutIndicatorDirection: "counterclockwise", notificationsCardWidth: 440,
                notificationsCardSpacing: 14, notificationsImageHeight: 160, notificationsBackgroundColor: "#aa332211",
                notificationsSummaryFont: "Noto Sans", notificationsSummaryFontSize: 18, notificationsSummaryColor: "#ccffffff", notificationsSummaryX: 8, notificationsSummaryY: 4,
                notificationsAppNameFont: "Noto Sans", notificationsAppNameFontSize: 13, notificationsAppNameColor: "#aa112233", notificationsAppNameX: -3, notificationsAppNameY: 7, notificationsAppNameBold: true,
                notificationsLeadingVisualSize: 64, notificationsLeadingVisualRadius: 18, notificationsCardPadding: 17,
                notificationsBodyFont: "Noto Sans", notificationsBodyFontSize: 16, notificationsBodyColor: "#bb223344", notificationsBodyX: 6, notificationsBodyY: -8,
                notificationsShowAppName: false, notificationsShowAppIcon: false, notificationsShowAppIconBackground: false, notificationsShowBodyImages: false, notificationsShowProgress: false,
                notificationsVerticalAnchor: "bottom"
            }
            var profileSettings = Object.assign({}, profileValues)
            var resetConfig = {}
            for (var resetFieldIndex = 0; resetFieldIndex < fields.length; ++resetFieldIndex) resetConfig[fields[resetFieldIndex]] = "changed"
            resetConfig.notificationsVerticalAnchor = "top"
            var saveCount = 0
            var resetOwner = {
                activeProfile: "Work", profiles: { Work: {} }, defaultConfig: { notificationsTimeoutIndicatorColor: "", notificationsTimeoutIndicatorStyle: "bar", notificationsTimeoutIndicatorDirection: "clockwise" },
                expandedProfileData: function() { return Object.assign({}, profileSettings, { geometry: { notifications: [41,52,440,0] } }) },
                geometry: { notifications: [8,9,380,0] }, defaultGeometry: { notifications: [-999999,16,380,0] },
                save: function() { saveCount++ }, resetUnavailable: function(message) { throw new Error(message) }
            }
            Resets.resetNotificationsSettings(resetOwner, resetConfig)
            for (var resetCheckIndex = 0; resetCheckIndex < fields.length; ++resetCheckIndex) {
                var resetKey = fields[resetCheckIndex]
                if (resetKey === "notificationsCardWidth") continue
                Test.same(resetConfig[resetKey], profileSettings[resetKey], "page reset restores " + resetKey)
            }
            Test.same(resetConfig.notificationsCardWidth, "changed", "Notifications page reset leaves module width untouched")
            Test.same(resetConfig.notificationsVerticalAnchor, "bottom", "Notifications page reset restores vertical anchor")
            Test.same(resetConfig.notificationsTimeoutIndicatorColor, "#123456", "Notifications page reset restores timeout indicator color")
            Test.same(resetConfig.notificationsTimeoutIndicatorStyle, "border", "Notifications page reset restores timeout indicator style")
            Test.same(resetConfig.notificationsTimeoutIndicatorDirection, "counterclockwise", "Notifications page reset restores timeout indicator direction")
            Test.same(resetConfig.notificationsBackgroundColor, "#aa332211", "Notifications page reset restores background color")
            Test.deepSame(resetOwner.geometry.notifications, [8,9,380,0], "Notifications page reset leaves module geometry unchanged")
            Test.same(saveCount, 1, "Notifications page reset persists once")

            var moduleProfile = {
                modules: { notifications: false }, notificationsCardWidth: 460, notificationsVerticalAnchor: "bottom", notificationsBackgroundColor: "#aa332211",
                notificationsSummaryFont: "Noto Sans", notificationsSummaryFontSize: 18, notificationsSummaryColor: "#ccffffff", notificationsSummaryX: 8, notificationsSummaryY: 4,
                notificationsAppNameFont: "Noto Sans", notificationsAppNameFontSize: 13, notificationsAppNameColor: "#aa112233", notificationsAppNameX: -3, notificationsAppNameY: 7, notificationsAppNameBold: true, notificationsShowAppName: false,
                notificationsLeadingVisualSize: 64, notificationsLeadingVisualRadius: 18, notificationsCardPadding: 17,
                notificationsBodyFont: "Noto Sans", notificationsBodyFontSize: 16, notificationsBodyColor: "#bb223344", notificationsBodyX: 6, notificationsBodyY: -8,
                geometry: { notifications: [71,82,440,320] }
            }
            var moduleOwner = {
                activeProfile: "Work", profiles: { Work: {} }, defaultConfig: { notificationsTimeoutIndicatorColor: "", notificationsTimeoutIndicatorStyle: "bar", notificationsTimeoutIndicatorDirection: "clockwise" },
                expandedProfileData: function() { return moduleProfile }, notifications: true, geometry: {},
                defaultGeometry: { notifications: [-999999,16,380,0] }, moduleFrames: {}, moduleBackgrounds: {}, moduleBlurEnabled: {}, moduleMonitors: {},
                defaultModuleBlurEnabled: {}, save: function() { saveCount++ }
            }
            var moduleConfig = {
                notificationsCardWidth: 380, notificationsVerticalAnchor: "top", notificationsBackgroundColor: "#4d000000",
                notificationsSummaryFont: "", notificationsSummaryFontSize: 14, notificationsSummaryColor: "#ffffff", notificationsSummaryX: 0, notificationsSummaryY: 0,
                notificationsAppNameFont: "", notificationsAppNameFontSize: 11, notificationsAppNameColor: "", notificationsAppNameX: 0, notificationsAppNameY: 0, notificationsAppNameBold: false, notificationsShowAppName: true,
                notificationsLeadingVisualSize: 48, notificationsLeadingVisualRadius: 10, notificationsCardPadding: 12,
                notificationsBodyFont: "", notificationsBodyFontSize: 12, notificationsBodyColor: "", notificationsBodyX: 0, notificationsBodyY: 0
            }
            Resets.resetModule(moduleOwner, moduleConfig, "notifications")
            Test.same(moduleOwner.notifications, false, "module reset restores Notifications enabled state")
            Test.deepSame(moduleOwner.geometry.notifications, [71,82,460,320], "module reset restores absolute position and dimensions")
            Test.same(moduleConfig.notificationsCardWidth, 460, "module reset synchronizes legacy scalar width")
            Test.same(moduleConfig.notificationsVerticalAnchor, "bottom", "module reset restores vertical anchor")
            Test.same(moduleConfig.notificationsBackgroundColor, "#aa332211", "module reset restores background color")
            Test.same(moduleConfig.notificationsShowAppName, false, "module reset restores app-name visibility")
            Test.same(moduleConfig.notificationsSummaryFont, "Noto Sans", "module reset restores summary font")
            Test.same(moduleConfig.notificationsBodyFont, "Noto Sans", "module reset restores body font")

            Test.same(Geometry.resolvedCoordinate([-999999,16,380,0], 0, 1920, 380, 16), 1524, "auto X resolves previous top-right default")
            Test.same(Geometry.resolvedCoordinate([123,456,380,0], 0, 1920, 380, 16), 123, "explicit X remains absolute")
            Test.same(Geometry.resolvedCoordinate([123,456,380,0], 1, 1920, 380, 16), 456, "explicit Y remains absolute")
            Test.deepSame(Geometry.migrateLegacyPlacement("bottom-left", 41, 27, 1920, 1080, 380, 180), [41,873,380,0], "legacy bottom-left converts to absolute X/Y")
            Test.deepSame(Geometry.normalizeGeometry([12,24,400,200], 380), [12,24,380,200], "geometry normalization keeps optional maximum height")
            Test.includesText(geometrySource.text(), "function normalizeGeometry(value, cardWidth)", "runtime geometry helper is available to module settings")
        })
        Test.finish("settings-notifications-module", 1)
    }
}
