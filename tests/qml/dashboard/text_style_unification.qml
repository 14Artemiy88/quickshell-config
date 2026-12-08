import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQml
import "../../../js/settings/SettingsApplySystemVisual.js" as SystemVisual
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: dashboardSource; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsDashboardSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: resetSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("Dashboard text styles clamp and preserve explicit overrides", function() {
            var config = {}
            SystemVisual.apply(config, {
                dashboardHeaderFont: "  Noto\nSans ", dashboardHeaderFontSize: 99,
                dashboardHeaderColor: "#112233", dashboardHeaderX: 120, dashboardHeaderY: -120,
                dashboardCardTitleFontSize: 7, dashboardTodayTimeFontSize: 45,
                dashboardTodayDateFontSize: 14, dashboardCardPrimaryFontSize: 20,
                dashboardCardSecondaryFontSize: 10, dashboardCardPrimaryX: -33,
                dashboardCardMicroFont: "Mono", dashboardCardMicroFontSize: 99,
                dashboardCardMicroColor: "#223344", dashboardCardMicroX: -24, dashboardCardMicroY: 17,
                dashboardCardDetailFont: "Sans", dashboardCardDetailFontSize: 4,
                dashboardCardDetailColor: "#334455", dashboardCardDetailX: 32, dashboardCardDetailY: -18,
                dashboardCardMetricFont: "Metric Mono", dashboardCardMetricFontSize: 99,
                dashboardCardMetricColor: "#445566", dashboardCardMetricX: -36, dashboardCardMetricY: 24
            })
            Test.same(config.dashboardHeaderFont, "Noto Sans", "font override is normalized")
            Test.same(config.dashboardHeaderFontSize, 48, "header size clamps to upper bound")
            Test.same(config.dashboardHeaderColor, "#112233", "explicit color override is retained")
            Test.same(config.dashboardHeaderX, 100, "header X clamps to upper bound")
            Test.same(config.dashboardHeaderY, -100, "header Y clamps to lower bound")
            Test.same(config.dashboardCardTitleFontSize, 7, "card-title size is independent")
            Test.same(config.dashboardTodayTimeFontSize, 45, "Today time size is independent")
            Test.same(config.dashboardTodayDateFontSize, 14, "Today date size is independent")
            Test.same(config.dashboardCardPrimaryFontSize, 20, "primary summary size is independent")
            Test.same(config.dashboardCardSecondaryFontSize, 10, "secondary summary size is independent")
            Test.same(config.dashboardCardPrimaryX, -33, "card summary X offset is retained")
            Test.same(config.dashboardCardMicroFont, "Mono", "micro-label font override is retained")
            Test.same(config.dashboardCardMicroFontSize, 24, "micro-label size clamps to upper bound")
            Test.same(config.dashboardCardMicroColor, "#223344", "micro-label color override is retained")
            Test.same(config.dashboardCardMicroX, -24, "micro-label X offset is retained")
            Test.same(config.dashboardCardMicroY, 17, "micro-label Y offset is retained")
            Test.same(config.dashboardCardDetailFont, "Sans", "detail font override is retained")
            Test.same(config.dashboardCardDetailFontSize, 6, "detail size clamps to lower bound")
            Test.same(config.dashboardCardDetailColor, "#334455", "detail color override is retained")
            Test.same(config.dashboardCardDetailX, 32, "detail X offset is retained")
            Test.same(config.dashboardCardDetailY, -18, "detail Y offset is retained")
            Test.same(config.dashboardCardMetricFont, "Metric Mono", "large metric font override is retained")
            Test.same(config.dashboardCardMetricFontSize, 48, "large metric size clamps to upper bound")
            Test.same(config.dashboardCardMetricColor, "#445566", "large metric color override is retained")
            Test.same(config.dashboardCardMetricX, -36, "large metric X offset is retained")
            Test.same(config.dashboardCardMetricY, 24, "large metric Y offset is retained")
        })

        Test.runCase("Legacy Dashboard profiles restore neutral typography defaults", function() {
            var config = {
                dashboardHeaderFont: "Other", dashboardHeaderFontSize: 44, dashboardHeaderColor: "#ffffff", dashboardHeaderX: 40, dashboardHeaderY: -40,
                dashboardCardTitleFont: "Other", dashboardCardTitleFontSize: 30, dashboardCardTitleColor: "#ffffff", dashboardCardTitleX: 40, dashboardCardTitleY: -40,
                dashboardTodayTimeFont: "Other", dashboardTodayTimeFontSize: 66, dashboardTodayTimeColor: "#ffffff", dashboardTodayTimeX: 40, dashboardTodayTimeY: -40,
                dashboardTodayDateFont: "Other", dashboardTodayDateFontSize: 30, dashboardTodayDateColor: "#ffffff", dashboardTodayDateX: 40, dashboardTodayDateY: -40,
                dashboardCardPrimaryFont: "Other", dashboardCardPrimaryFontSize: 44, dashboardCardPrimaryColor: "#ffffff", dashboardCardPrimaryX: 40, dashboardCardPrimaryY: -40,
                dashboardCardSecondaryFont: "Other", dashboardCardSecondaryFontSize: 30, dashboardCardSecondaryColor: "#ffffff", dashboardCardSecondaryX: 40, dashboardCardSecondaryY: -40,
                dashboardCardMicroFont: "Other", dashboardCardMicroFontSize: 18, dashboardCardMicroColor: "#ffffff", dashboardCardMicroX: 40, dashboardCardMicroY: -40,
                dashboardCardDetailFont: "Other", dashboardCardDetailFontSize: 20, dashboardCardDetailColor: "#ffffff", dashboardCardDetailX: 40, dashboardCardDetailY: -40,
                dashboardCardMetricFont: "Other", dashboardCardMetricFontSize: 40, dashboardCardMetricColor: "#ffffff", dashboardCardMetricX: 40, dashboardCardMetricY: -40
            }
            SystemVisual.apply(config, {
                dashboardVisibleCards: ["today", "system", "network", "weather", "media"],
                dashboardCardOrder: ["today", "system", "network", "weather", "media"],
                dashboardColumnsMode: "auto", dashboardCardSizes: {}
            })
            Test.same(config.dashboardHeaderFont, "", "legacy header font inherits system font")
            Test.same(config.dashboardHeaderFontSize, 23, "legacy header restores default size")
            Test.same(config.dashboardHeaderColor, "", "legacy header inherits theme color")
            Test.same(config.dashboardHeaderX, 0, "legacy header X is neutral")
            Test.same(config.dashboardHeaderY, 0, "legacy header Y is neutral")
            Test.same(config.dashboardTodayTimeFont, "", "legacy Today time inherits LED font")
            Test.same(config.dashboardTodayTimeFontSize, 34, "legacy Today time restores default size")
            Test.same(config.dashboardCardSecondaryColor, "", "legacy secondary text inherits theme tone")
            Test.same(config.dashboardCardSecondaryY, 0, "legacy secondary text Y is neutral")
            Test.same(config.dashboardCardMicroFont, "", "legacy micro-label font inherits system font")
            Test.same(config.dashboardCardMicroFontSize, 8, "legacy micro-label size restores default")
            Test.same(config.dashboardCardMicroColor, "", "legacy micro-label color inherits theme tone")
            Test.same(config.dashboardCardMicroX, 0, "legacy micro-label X is neutral")
            Test.same(config.dashboardCardMicroY, 0, "legacy micro-label Y is neutral")
            Test.same(config.dashboardCardDetailFont, "", "legacy detail font inherits system font")
            Test.same(config.dashboardCardDetailFontSize, 10, "legacy detail size restores default")
            Test.same(config.dashboardCardDetailColor, "", "legacy detail color inherits theme tone")
            Test.same(config.dashboardCardDetailX, 0, "legacy detail X is neutral")
            Test.same(config.dashboardCardDetailY, 0, "legacy detail Y is neutral")
            Test.same(config.dashboardCardMetricFont, "", "legacy metric font preserves each value's inherited font")
            Test.same(config.dashboardCardMetricFontSize, 17, "legacy metric size restores visual baseline")
            Test.same(config.dashboardCardMetricColor, "", "legacy metric color inherits theme")
            Test.same(config.dashboardCardMetricX, 0, "legacy metric X is neutral")
            Test.same(config.dashboardCardMetricY, 0, "legacy metric Y is neutral")
        })

        Test.runCase("Dashboard editor and visible text roles use independent five-field styles", function() {
            var section = sectionSource.text()
            var dashboard = dashboardSource.text()
            var resets = resetSource.text()
            Test.includesText(section, 'heading: "Оформление текста Dashboard"', "dedicated Dashboard text group exists")
            Test.includesText(section, 'changeKeys: ({ keys:', "Dashboard group is profile-reset aware")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardHeaderX; y: Config.dashboardHeaderY }', "header text has independent position")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardCardTitleX; y: Config.dashboardCardTitleY }', "card titles have independent position")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardTodayTimeX; y: Config.dashboardTodayTimeY }', "Today time has independent position")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardTodayDateX; y: Config.dashboardTodayDateY }', "Today date has independent position")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardCardPrimaryX; y: Config.dashboardCardPrimaryY }', "primary text has independent position")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardCardSecondaryX; y: Config.dashboardCardSecondaryY }', "secondary text has independent position")
            Test.includesText(section, 'fontFamilyProperty: "dashboardCardMicroFont"', "micro-label editor uses shared font field")
            Test.includesText(section, 'fontFamilyProperty: "dashboardCardDetailFont"', "detail editor uses shared font field")
            Test.includesText(section, 'fontFamilyProperty: "dashboardCardMetricFont"', "large metric editor uses shared font field")
            Test.includesText(dashboard, 'Config.dashboardCardMetricFontSize', "large metric values use the shared size")
            Test.includesText(dashboard, 'Config.dashboardCardMetricColor', "large metric values use the shared color")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }', "large metric values have independent position")
            Test.includesText(dashboard, 'Config.dashboardCardMicroFontSize * (infoCard.narrow ? 7 / 8 : 1)', "micro labels preserve narrow-card scaling")
            Test.includesText(dashboard, 'Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1)', "details preserve narrow-card scaling")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardCardMicroX; y: Config.dashboardCardMicroY }', "micro labels have independent position")
            Test.includesText(dashboard, 'transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }', "details have independent position")
            Test.includesText(resets, 'resetConfigKeys(owner, config, dashboardTextKeys)', "reset path restores added defaults")
        })

        Test.finish("dashboard-text-style-unification", 3)
    }
}
