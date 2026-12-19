import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsResets.js" as Resets
import "../../../js/notifications/NotificationMarkup.js" as Markup
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaults; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistence; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: applyCore; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyCore.js"); blockLoading: true; printErrors: false }
    FileView { id: schemaSource; path: Qt.resolvedUrl("../../../js/settings/SettingsSchema.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: subTabScopes; path: Qt.resolvedUrl("../../../js/settings/SettingsSubTabScopes.js"); blockLoading: true; printErrors: false }
    FileView { id: section; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: runtime; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: settings; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: modulesSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: checks; path: Qt.resolvedUrl("../../../CHECK.sh"); blockLoading: true; printErrors: false }


    Component.onCompleted: {
        Test.begin()

        // Port of test_notifications_app_icon_background_clip.sh.
        Test.runCase("Notification app-icon background is independently configurable and leading visuals stay clipped", function() {
            var key = "notificationsShowAppIconBackground"
            var configText = configSource.text(), defaultText = defaults.text(), persistText = persistence.text()
            var applyText = applyCore.text(), resetText = resetsSource.text(), sectionText = section.text()
            var navText = subTabScopes.text(), runtimeText = runtime.text()
            Test.includesText(configText, "property bool " + key + ": true", "Config keeps the app-icon background enabled by default")
            Test.includesText(defaultText, key + ": true", "new profiles keep the visible app-icon background")
            Test.includesText(persistText, key + ": config." + key, "snapshot persists the background toggle")
            Test.includesText(applyText, "o." + key + " !== undefined) Config." + key + " = !!o." + key, "profile load restores the boolean toggle")
            Test.includesText(resetText, '"' + key + '"', "reset includes the toggle")
            Test.includesText(navText, '"' + key + '"', "appearance dirty/search metadata includes the toggle")
            Test.includesText(sectionText, 'text: "Показывать фон под иконкой приложения"', "Settings exposes the background checkbox")
            Test.includesText(sectionText, "checked: Config." + key, "checkbox reflects current Config")
            Test.includesText(sectionText, "Config." + key + " = checked", "checkbox updates Config")
            Test.includesText(sectionText, "enabled: Config.notificationsShowAppIcon", "background option disables when app icons are hidden")
            Test.includesText(sectionText, 'settingsSearchId: "notifications-show-app-icon-background"', "background toggle is indexed by Settings Search")
            Test.includesText(runtimeText, "card.hasAppIcon && !Config.notificationsShowAppIconBackground", "transparent background affects app icons only")
            Test.includesText(runtimeText, 'color: card.hasAppIcon && !Config.notificationsShowAppIconBackground\n                            ? "transparent" : Config.baseColor', "avatar/image surfaces keep their own background")
            Test.includesText(runtimeText, "id: notificationVisualViewport", "leading visual has a dedicated viewport")
            Test.includesText(runtimeText, "anchors.fill: parent\n                            clip: true", "viewport clips leading visuals")
            Test.includesText(runtimeText, "sourceSize: Qt.size(Math.max(1, Math.round(width * 2)), Math.max(1, Math.round(height * 2)))", "decoded image size follows display geometry")
            Test.includesText(runtimeText, "Image.PreserveAspectCrop : Image.PreserveAspectFit", "messenger images crop while other visuals preserve aspect")

            Test.same(Schema.normalizeProfile({}, false)[key], true, "legacy full profiles retain the visible background default")
            Test.same(Schema.normalizeProfile((function() { var value = {}; value[key] = false; return value })(), false)[key], false, "full profile preserves an explicit transparent background")
            var invalidFull = {}; invalidFull[key] = "invalid"
            Test.same(Schema.normalizeProfile(invalidFull, false)[key], true, "invalid full-profile value falls back safely")
            var sparse = {}; sparse[key] = false
            Test.same(Schema.normalizeProfile(sparse, true)[key], false, "sparse false override is retained")
            Test.same(Object.prototype.hasOwnProperty.call(Schema.normalizeProfile({}, true), key), false, "empty sparse profile does not acquire a default override")
            var invalidSparse = {}; invalidSparse[key] = "invalid"
            Test.same(Object.prototype.hasOwnProperty.call(Schema.normalizeProfile(invalidSparse, true), key), false, "invalid sparse override is removed")
            var profile = {}; profile[key] = false
            var owner = { activeProfile: "Work", profiles: { Work: {} }, expandedProfileData: function() { return profile },
                          defaultConfig: {}, geometry: { notifications: [8, 9, 380, 0] }, defaultGeometry: { notifications: [-999999, 16, 380, 0] },
                          save: function() {}, resetUnavailable: function(message) { throw new Error(message) } }
            var config = {}; config[key] = true
            Resets.resetNotificationsSettings(owner, config)
            Test.same(config[key], false, "Notifications Reset restores the active profile override")
        })

        // Port of test_notifications_appearance_controls.sh.
        Test.runCase("Notification typography and leading visual appearance normalize full and sparse profile values", function() {
            var keys = ["notificationsSummaryX", "notificationsSummaryY", "notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameX", "notificationsAppNameY", "notificationsAppNameBold", "notificationsShowAppName",
                        "notificationsLeadingVisualRadius", "notificationsCardPadding", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY"]
            var sourceFiles = [configSource.text(), defaults.text(), persistence.text(), applyCore.text(), resetsSource.text(), navigation.text(), section.text(), runtime.text()]
            for (var ki = 0; ki < keys.length; ++ki) {
                for (var fi = 0; fi < sourceFiles.length; ++fi)
                    Test.includesText(sourceFiles[fi], keys[ki], "notification appearance field is wired: " + keys[ki])
            }
            Test.includesText(section.text(), 'heading: "Оформление текста уведомлений"', "shared notifications text table exists")
            Test.includesText(section.text(), 'fontFamilyProperty: "notificationsSummaryFont"', "summary uses shared text editor")
            Test.includesText(section.text(), 'fontFamilyProperty: "notificationsAppNameFont"', "app name uses shared text editor")
            Test.includesText(section.text(), 'text: "Показывать название приложения"', "app-name visibility toggle is exposed")
            Test.includesText(runtime.text(), 'visible: Config.notificationsShowAppName !== false', "app-name label can be hidden without removing metadata")
            Test.includesText(runtime.text(), 'const hasAppName = Config.notificationsShowAppName !== false', "card height omits the hidden app-name row")
            Test.includesText(section.text(), 'fontFamilyProperty: "notificationsBodyFont"', "body uses shared text editor")
            Test.includesText(section.text(), 'offsetXProperty: "notificationsSummaryX"', "summary X coordinate is exposed")
            Test.includesText(section.text(), 'offsetYProperty: "notificationsSummaryY"', "summary Y coordinate is exposed")
            Test.includesText(section.text(), 'heading: "Скругление иконки / аватара"', "leading visual radius group exists")
            Test.includesText(section.text(), 'heading: "Внутренние отступы карточки"', "card padding group exists")
            Test.includesText(runtime.text(), "font.family: Config.resolveFontFamily(Config.notificationsAppNameFont)", "app-name family uses shared font resolution")
            Test.includesText(runtime.text(), "font.bold: Config.notificationsAppNameBold", "app-name bold style applies")
            Test.includesText(runtime.text(), "Config.notificationsAppNameColor || Config.text", "app-name color inherits theme text when unset")
            Test.includesText(runtime.text(), "Translate { x: Config.notificationsAppNameX; y: Config.notificationsAppNameY }", "notification app-name position is independently translated")
            Test.includesText(runtime.text(), "Translate { x: Config.notificationsSummaryX; y: Config.notificationsSummaryY }", "notification summary position is independently translated")
            Test.includesText(runtime.text(), "Translate { x: Config.notificationsBodyX; y: Config.notificationsBodyY }", "notification body position is independently translated")
            Test.includesText(runtime.text(), "root.notificationLeadingVisualRadius", "leading visual radius affects rendering")
            Test.includesText(runtime.text(), "root.notificationCardPadding", "card padding affects layout")
            Test.includesText(runtime.text(), "? root.notificationImageGap : root.notificationCardPadding", "standalone image respects the top inset")
            Test.includesText(runtime.text(), "root.notificationCardWidth - root.notificationCardPadding * 2", "body-image width accounts for both horizontal insets")
            Test.includesText(runtime.text(), "font.pixelSize: Config.uiFontSize(root.notificationBodyFontSize)", "body size uses global module font scaling")
            Test.includesText(runtime.text(), "Config.notificationsBodyColor || Config.text", "body color inherits active theme text")

            var full = Schema.normalizeProfile({}, false)
            Test.same(full.notificationsAppNameFont, "", "full profile app-name font defaults to inherited")
            Test.same(full.notificationsAppNameFontSize, 11, "full profile app-name size default")
            Test.same(full.notificationsAppNameColor, "", "full profile app-name color defaults to inherited")
            Test.same(full.notificationsAppNameBold, false, "full profile app-name weight default")
            Test.same(full.notificationsShowAppName, true, "full profile shows app name by default")
            Test.same(Schema.normalizeProfile({ notificationsShowAppName: false }, false).notificationsShowAppName, false, "full profile preserves hidden app-name override")
            Test.same(Schema.normalizeProfile({ notificationsShowAppName: false }, true).notificationsShowAppName, false, "sparse profile preserves hidden app-name override")
            Test.same(Object.prototype.hasOwnProperty.call(Schema.normalizeProfile({}, true), "notificationsShowAppName"), false, "sparse profile does not acquire app-name default")
            Test.same(full.notificationsLeadingVisualRadius, 10, "full profile leading radius default")
            Test.same(full.notificationsCardPadding, 12, "full profile card padding default")
            Test.same(full.notificationsBodyFontSize, 12, "full profile body size default")
            Test.same(full.notificationsBodyColor, "", "full profile body color defaults to inherited")
            Test.same(full.notificationsSummaryX, 0, "full profile summary X defaults to neutral")
            Test.same(full.notificationsSummaryY, 0, "full profile summary Y defaults to neutral")
            Test.same(full.notificationsAppNameX, 0, "full profile app-name X defaults to neutral")
            Test.same(full.notificationsAppNameY, 0, "full profile app-name Y defaults to neutral")
            Test.same(full.notificationsBodyX, 0, "full profile body X defaults to neutral")
            Test.same(full.notificationsBodyY, 0, "full profile body Y defaults to neutral")
            var bounded = Schema.normalizeProfile({ notificationsAppNameFontSize: 999, notificationsLeadingVisualRadius: -5,
                notificationsCardPadding: 500, notificationsBodyFontSize: 1, notificationsAppNameColor: "#AABBCCDD", notificationsBodyColor: "#DDEEFF" }, false)
            Test.same(bounded.notificationsAppNameFontSize, 24, "app-name font size clamps to 24")
            Test.same(bounded.notificationsLeadingVisualRadius, 0, "leading radius clamps to square")
            Test.same(bounded.notificationsCardPadding, 32, "card padding clamps to 32")
            Test.same(bounded.notificationsBodyFontSize, 8, "body font size clamps to 8")
            Test.same(bounded.notificationsAppNameColor, "#aabbccdd", "app-name color canonicalizes hex")
            Test.same(bounded.notificationsBodyColor, "#ddeeff", "body color canonicalizes hex")
            var boundedOffsets = Schema.normalizeProfile({ notificationsSummaryX: 140, notificationsSummaryY: -140, notificationsAppNameX: -12, notificationsAppNameY: 16, notificationsBodyX: 7, notificationsBodyY: -9 }, false)
            Test.same(boundedOffsets.notificationsSummaryX, 100, "summary X clamps to 100")
            Test.same(boundedOffsets.notificationsSummaryY, -100, "summary Y clamps to -100")
            Test.same(boundedOffsets.notificationsAppNameX, -12, "application X remains within range")
            Test.same(boundedOffsets.notificationsAppNameY, 16, "application Y remains within range")
            Test.same(boundedOffsets.notificationsBodyX, 7, "body X remains within range")
            Test.same(boundedOffsets.notificationsBodyY, -9, "body Y remains within range")
            var sparse = Schema.normalizeProfile({}, true)
            for (var si = 0; si < keys.length; ++si)
                Test.same(sparse[keys[si]], undefined, "sparse profile inherits " + keys[si])
            var overrides = Schema.normalizeProfile({ notificationsAppNameBold: false, notificationsLeadingVisualRadius: 0 }, true)
            Test.same(overrides.notificationsAppNameBold, false, "sparse false boolean override survives")
            Test.same(overrides.notificationsLeadingVisualRadius, 0, "sparse square radius override survives")
        })

        // Port of test_notifications_background_color_settings.sh.
        Test.runCase("Notification background color is canonicalized, inherited sparsely and controlled by module surface state", function() {
            var key = "notificationsBackgroundColor"
            Test.includesText(configSource.text(), 'property color notificationsBackgroundColor: SettingsDefaults.value("notificationsBackgroundColor")', "Config defines notification-specific ARGB surface")
            Test.includesText(defaults.text(), 'notificationsBackgroundColor: "#4d000000"', "new profiles receive the same surface default")
            Test.includesText(persistence.text(), "notificationsBackgroundColor: String(config.notificationsBackgroundColor)", "snapshot stores notification surface color")
            Test.includesText(applyCore.text(), 'Schema.normalizeSavedColor(o.notificationsBackgroundColor, "#4d000000")', "settings loader validates surface color")
            Test.includesText(schemaSource.text(), 'p.notificationsBackgroundColor = normalizeSavedColor(p.notificationsBackgroundColor, "#4d000000")', "profile schema rejects invalid surface colors")
            Test.includesText(resetsSource.text(), '"notificationsImageHeight", "notificationsBackgroundColor"', "reset scope includes the custom surface")
            Test.includesText(section.text(), 'heading: "Фон уведомлений"', "Settings exposes a background color section")
            Test.includesText(section.text(), 'targetProperty: "notificationsBackgroundColor"', "color control targets the notification background")
            Test.includesText(section.text(), "allowAlpha: true", "background color supports alpha")
            Test.includesText(section.text(), "allowTransparent: true", "background color supports transparency")
            Test.includesText(navigation.text(), '"notificationsBackgroundColor"', "search and dirty tracking include the color")
            Test.includesText(runtime.text(), "Settings.moduleBackgrounds.notifications !== false ? Config.notificationsBackgroundColor : Config.transparent", "module background toggle controls custom card surface")
            Test.same(Schema.normalizeProfile({ notificationsBackgroundColor: "#AABBCCDD" }, false).notificationsBackgroundColor, "#aabbccdd", "full profile canonicalizes ARGB")
            Test.same(Schema.normalizeProfile({ notificationsBackgroundColor: "not-a-color" }, false).notificationsBackgroundColor, "#4d000000", "invalid full color falls back to default surface")
            Test.same(Schema.normalizeProfile({ notificationsBackgroundColor: "transparent" }, true).notificationsBackgroundColor, "transparent", "sparse profile retains transparent override")
            Test.same(Schema.normalizeProfile({}, false).notificationsBackgroundColor, "#4d000000", "legacy full profile receives built-in surface color")
            Test.same(Object.prototype.hasOwnProperty.call(Schema.normalizeProfile({}, true), key), false, "empty sparse profile inherits instead of storing default")
        })

        // Port of test_notifications_body_font_override.sh.
        Test.runCase("Notification body font override validates, persists, searches and resets through the Notifications scope", function() {
            var configText = configSource.text()
            var defaultText = defaults.text()
            var persistText = persistence.text()
            var runtimeText = runtime.text()
            var sectionText = section.text()
            var navText = subTabScopes.text()
            Test.includesText(configText, 'property string notificationsBodyFont: SettingsDefaults.value("notificationsBodyFont")', "empty body font inherits system/application default")
            Test.includesText(defaultText, 'notificationsBodyFont: ""', "profile body font default is inherited")
            Test.includesText(persistText, "notificationsBodyFont: config.notificationsBodyFont", "body font is persisted")
            var bodyBinding = 'font.family: Config.resolveFontFamily(Config.notificationsBodyFont)'
            Test.same(runtimeText.split(bodyBinding).length - 1, 2, "visible and hidden-measure text resolve body font through same fallback")
            Test.includesText(configText, "function resolveFontFamily(overrideFamily)", "Config exposes shared generic font resolver")
            Test.includesText(sectionText, 'fontFamilyProperty: "notificationsBodyFont"', "Settings exposes body font through shared editor")
            Test.includesText(sectionText, 'searchPrefix: "notifications-body-text"', "body font is discoverable in Settings Search")
            Test.includesText(sectionText, 'fontPlaceholderText: "Системный шрифт"', "empty value explains system inheritance")
            Test.includesText(sectionText, '"notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY"', "body font participates in dirty state")
            Test.includesText(navText, '"notificationsBodyFont", "notificationsBodyFontSize"', "Notifications appearance dirty scope tracks body font and size")
            var live = {}
            ApplyCore.apply({}, live, { notificationsBodyFont: "  Notice\nBody\tFont  " })
            Test.same(live.notificationsBodyFont, "Notice Body Font", "body font whitespace is normalized")
            ApplyCore.apply({}, live, { notificationsBodyFont: new Array(201).join("x") })
            Test.same(live.notificationsBodyFont.length, 128, "body font family is length-limited")
            ApplyCore.apply({}, live, { notificationsBodyFont: null })
            Test.same(live.notificationsBodyFont, "", "null body font returns to inherited default")
            Test.same(Schema.normalizeProfile({ notificationsBodyFontSize: 12 }, false).notificationsBodyFont, "", "legacy full profile inherits empty font override")
            Test.same(Object.prototype.hasOwnProperty.call(Schema.normalizeProfile({ notificationsBodyFontSize: 14 }, true), "notificationsBodyFont"), false, "sparse profile does not gain font override")
            Test.same(Schema.normalizeProfile({ notificationsBodyFont: "  Body\nFamily ", notificationsBodyFontSize: 13 }, true).notificationsBodyFont, "Body Family", "sparse font override is normalized")
            Test.same(Profiles.modulePathMatches(["notificationsBodyFont"], "notifications"), true, "font belongs to Notifications module scope")
            Test.same(Profiles.modulePathMatches(["notificationsBodyFont"], "player"), false, "font does not leak into Player scope")
            Test.same(Profiles.profileSavePathMatches({}, "notifications", null, ["notificationsBodyFont"]), true, "Notifications page can save body font")
            Test.same(Profiles.profileSavePathMatches({}, "general", null, ["notificationsBodyFont"]), false, "General page cannot save body font")
            var profile = { notificationsBodyFont: "Profile Notice Font" }
            function owner() {
                return { activeProfile: "Default", profiles: { Default: {} }, expandedProfileData: function() { return profile },
                         geometry: { notifications: [-999999, 16, 380, 0] }, moduleFrames: { notifications: true }, moduleBackgrounds: { notifications: true },
                         moduleBlurEnabled: { notifications: false }, moduleMonitors: {}, defaultModuleFrames: { notifications: true },
                         defaultModuleBackgrounds: { notifications: true }, defaultModuleBlurEnabled: { notifications: false },
                         moduleNames: [], notifications: true, saveCount: 0, save: function() { this.saveCount++ } }
            }
            var firstOwner = owner(), firstConfig = { notificationsBodyFont: "Edited Notice Font" }
            Resets.resetModule(firstOwner, firstConfig, "notifications")
            Test.same(firstConfig.notificationsBodyFont, profile.notificationsBodyFont, "module Reset restores body font")
            Test.same(firstOwner.saveCount, 1, "module Reset saves once")
            var secondOwner = owner(), secondConfig = { notificationsBodyFont: "Edited Notice Font" }
            Resets.resetNotificationsSettings(secondOwner, secondConfig)
            Test.same(secondConfig.notificationsBodyFont, profile.notificationsBodyFont, "page Reset restores body font")
            Test.same(secondOwner.saveCount, 1, "page Reset saves once")
        })

        // Port of test_notifications_markup_font_inheritance.sh. This executes
        // the production formatter module directly; no dynamic Function eval.
        Test.runCase("Notification markup cannot override inherited body font while safe emphasis and tt remain supported", function() {
            var root = {
                safeNotificationColor: function(value) { return String(value || "").trim() },
                escapeNotificationAttribute: function(value) { return String(value || "") },
                escapeNotificationText: function(value) { return String(value || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
            }
            Test.same(Markup.formatTag(root, '<span font_family="Arrows">', ""), "<span>", "sender icon font attribute is ignored")
            Test.same(Markup.formatTag(root, '<span foreground="red" font_family="Arrows">', ""), '<span style="color: red;">', "safe foreground survives while font family is ignored")
            Test.same(Markup.formatTag(root, "<tt>", ""), '<span style="font-family: monospace;">', "explicit tt remains monospace")
            Test.same(Markup.formatTag(root, "</tt>", ""), "</span>", "closing tt closes its controlled span")
            Test.same(Markup.formatTag(root, "<html>", ""), "", "outer HTML wrapper is stripped")
            var markupImportPresent = false
            var runtimeLines = String(runtime.text()).split("\n")
            for (var lineIndex = 0; lineIndex < runtimeLines.length; ++lineIndex) {
                var runtimeLine = runtimeLines[lineIndex].trim()
                if (runtimeLine.indexOf("import ") === 0 && runtimeLine.indexOf("NotificationMarkup.js") >= 0 && runtimeLine.indexOf(" as NotificationMarkup") >= 0)
                    markupImportPresent = true
            }
            Test.check(markupImportPresent, "Notifications imports the production markup helper")
            Test.includesText(runtime.text(), "return NotificationMarkup.formatTag(root, tag, linkStyle)", "QML notification component delegates tag conversion")
            Test.includesText(runtime.text(), "Config.resolveFontFamily(Config.notificationsBodyFont)", "visible text uses the body font setting")
            Test.check(runtime.text().indexOf("const familyMatch =") < 0, "sender font-family attributes are not parsed in the component")
            Test.check(Markup.formatTag(root, "<span font_family='Nerd Font'>", "").indexOf("font-family") < 0, "arbitrary sender family is never emitted")
        })

        Test.runCase("summary-only notifications center their title instead of leaving an empty body gap", function() {
            var source = runtime.text()
            Test.includesText(source, "readonly property bool summaryOnly:", "summary-only cards are recognized independently from body notifications")
            Test.includesText(source, "anchors.bottom: card.summaryOnly ? parent.bottom : undefined", "summary-only summary fills the remaining text column")
            Test.includesText(source, "horizontalAlignment: card.summaryOnly ? TextEdit.AlignHCenter : TextEdit.AlignLeft", "summary-only titles are centered horizontally")
            Test.includesText(source, "verticalAlignment: card.summaryOnly ? TextEdit.AlignVCenter : TextEdit.AlignTop", "summary-only titles are centered vertically")
            Test.includesText(source, "height: card.summaryOnly ? summaryText.height : summaryText.contentHeight", "summary outline follows the centered text geometry")
            var outlineStart = source.indexOf("id: summaryTextOutline")
            var outlineEnd = source.indexOf("id: summaryText\n", outlineStart)
            var outline = outlineStart >= 0 && outlineEnd > outlineStart ? source.slice(outlineStart, outlineEnd) : ""
            Test.same((outline.match(/horizontalAlignment:/g) || []).length, 1, "summary outline has one authoritative horizontal alignment")
            Test.same((outline.match(/verticalAlignment:/g) || []).length, 1, "summary outline has one authoritative vertical alignment")
            Test.includesText(source, "visible: root.notificationHasBody(card.notification)", "empty body text remains hidden")
        })

        Test.finish("notifications-appearance", 6)
    }
}
