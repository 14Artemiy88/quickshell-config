import QtQuick
import QtQuick.Controls
import "../primitives"
import "../../.."

// One concrete timeout-indicator editor per OSD presentation. The parent
// supplies explicit Config bindings, so switching subtabs never retargets a
// live control from one presentation's keys to another presentation's keys.
SettingsGroup {
    id: root

    property var host: null
    property string configPrefix: ""
    property int subTabIndex: -1
    property string presentationDescription: ""
    property bool indicatorEnabled: false
    property string indicatorColor: ""
    property string indicatorStyle: "bar"
    property string indicatorDirection: "clockwise"
    property string backgroundMode: "fade"
    property string backgroundDirection: "left-to-right"

    signal indicatorEnabledEdited(bool value)
    signal indicatorColorEdited(string value)
    signal indicatorStyleEdited(string value)
    signal indicatorDirectionEdited(string value)
    signal backgroundModeEdited(string value)
    signal backgroundDirectionEdited(string value)

    visible: root.host && root.host.currentPageId === "osd"
        && root.host.currentPageSubTabIndex === root.subTabIndex
    width: parent ? parent.width : 0
    showFrame: true
    heading: "Индикатор оставшегося времени"
    settingsSearchSubTabIndex: root.subTabIndex
    changeKeys: ({ keys: [
        root.configPrefix + "ShowTimeoutIndicator",
        root.configPrefix + "TimeoutIndicatorColor",
        root.configPrefix + "TimeoutIndicatorStyle",
        root.configPrefix + "TimeoutIndicatorDirection",
        root.configPrefix + "TimeoutBackgroundMode",
        root.configPrefix + "TimeoutBackgroundDirection"
    ] })
    padding: 8
    contentSpacing: 6

    SettingsCheckBox {
        id: timeoutIndicatorEnabledCheck
        width: parent.width
        height: 28
        text: "Показывать время до скрытия OSD"
        checked: root.indicatorEnabled
        settingsSearchId: "osd-timeout-indicator-visible-" + root.subTabIndex
        settingsSearchSubTabIndex: root.subTabIndex
        settingsSearchLabel: "Показывать индикатор оставшегося времени OSD"
        settingsSearchKeywords: "osd таймаут время скрытие обратный отсчёт полоса рамка progress countdown"
        onToggled: root.indicatorEnabledEdited(checked)
    }

    SettingsDescription {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.presentationDescription
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(9)
    }

    SettingsRow {
        width: parent.width
        height: 30
        spacing: 8
        label: "Вид индикатора"
        labelWidth: 220
        labelElide: Text.ElideRight
        SettingsComboBox {
            id: timeoutIndicatorStyleBox
            width: 140
            height: 30
            model: ["Полоса", "Рамка", "Фон"]
            currentIndex: ["bar", "border", "background"].indexOf(root.indicatorStyle)
            settingsSearchId: "osd-timeout-indicator-style-" + root.subTabIndex
            settingsSearchSubTabIndex: root.subTabIndex
            settingsSearchLabel: "Вид индикатора оставшегося времени OSD"
            settingsSearchKeywords: "osd таймер обратный отсчёт полоса рамка периметр border outline style"
            onItemChosen: index => root.indicatorStyleEdited(["bar", "border", "background"][index] || "bar")
        }
    }

    SettingsRow {
        visible: root.indicatorStyle === "border"
        width: parent.width
        height: 30
        spacing: 8
        label: "Направление рамки"
        labelWidth: 220
        labelElide: Text.ElideRight
        SettingsComboBox {
            id: timeoutIndicatorDirectionBox
            width: 180
            height: 30
            model: ["По часовой стрелке", "Против часовой стрелки"]
            currentIndex: root.indicatorDirection === "counterclockwise" ? 1 : 0
            settingsSearchId: "osd-timeout-indicator-direction-" + root.subTabIndex
            settingsSearchSubTabIndex: root.subTabIndex
            settingsSearchLabel: "Направление индикатора-рамки OSD"
            settingsSearchKeywords: "osd таймер рамка направление clockwise counterclockwise периметр"
            onItemChosen: index => root.indicatorDirectionEdited(index === 1 ? "counterclockwise" : "clockwise")
        }
    }

    SettingsRow {
        visible: root.indicatorStyle === "background"
        width: parent.width
        height: 30
        spacing: 8
        label: "Вид фона"
        labelWidth: 220
        labelElide: Text.ElideRight
        SettingsComboBox {
            id: timeoutIndicatorBackgroundModeBox
            width: 150
            height: 30
            model: ["Уменьшение", "Затухание"]
            currentIndex: root.backgroundMode === "shrink" ? 0 : 1
            settingsSearchId: "osd-timeout-indicator-background-mode-" + root.subTabIndex
            settingsSearchSubTabIndex: root.subTabIndex
            settingsSearchLabel: "Режим фонового индикатора OSD"
            settingsSearchKeywords: "osd фон уменьшение заливка затухание прозрачность background shrink fade"
            onItemChosen: index => root.backgroundModeEdited(index === 0 ? "shrink" : "fade")
        }
    }

    SettingsRow {
        visible: root.indicatorStyle === "background" && root.backgroundMode === "shrink"
        width: parent.width
        height: 30
        spacing: 8
        label: "Направление фона"
        labelWidth: 220
        labelElide: Text.ElideRight
        SettingsComboBox {
            id: timeoutIndicatorBackgroundDirectionBox
            width: 190
            height: 30
            model: ["Слева направо", "Справа налево", "Сверху вниз", "Снизу вверх"]
            currentIndex: ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(root.backgroundDirection)
            settingsSearchId: "osd-timeout-indicator-background-direction-" + root.subTabIndex
            settingsSearchSubTabIndex: root.subTabIndex
            settingsSearchLabel: "Направление заливки фонового индикатора OSD"
            settingsSearchKeywords: "osd фон направление заливка слева справа сверху снизу"
            onItemChosen: index => root.backgroundDirectionEdited(["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"][index] || "left-to-right")
        }
    }

    SettingsColorField {
        width: parent.width
        label: "Цвет индикатора"
        value: String(root.indicatorColor || Config.accent)
        allowAlpha: false
        allowTransparent: false
        labelWidth: 220
        fieldWidth: 120
        settingsSearchId: "osd-timeout-indicator-color-" + root.subTabIndex
        settingsSearchSubTabIndex: root.subTabIndex
        settingsSearchLabel: "Цвет индикатора оставшегося времени OSD"
        settingsSearchKeywords: "osd countdown таймер цвет полоска рамка progress accent"
        onValueEdited: value => root.indicatorColorEdited(value)
    }

    Connections {
        target: root
        function onIndicatorEnabledChanged() {
            if (timeoutIndicatorEnabledCheck.checked !== root.indicatorEnabled)
                timeoutIndicatorEnabledCheck.checked = root.indicatorEnabled
        }
        function onIndicatorStyleChanged() {
            var index = ["bar", "border", "background"].indexOf(root.indicatorStyle)
            if (timeoutIndicatorStyleBox.currentIndex !== index)
                timeoutIndicatorStyleBox.currentIndex = index
        }
        function onIndicatorDirectionChanged() {
            var index = root.indicatorDirection === "counterclockwise" ? 1 : 0
            if (timeoutIndicatorDirectionBox.currentIndex !== index)
                timeoutIndicatorDirectionBox.currentIndex = index
        }
        function onBackgroundModeChanged() {
            var index = root.backgroundMode === "shrink" ? 0 : 1
            if (timeoutIndicatorBackgroundModeBox.currentIndex !== index)
                timeoutIndicatorBackgroundModeBox.currentIndex = index
        }
        function onBackgroundDirectionChanged() {
            var index = ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(root.backgroundDirection)
            if (timeoutIndicatorBackgroundDirectionBox.currentIndex !== index)
                timeoutIndicatorBackgroundDirectionBox.currentIndex = index
        }
    }

    SettingsDescription {
        width: parent.width
        text: "Пустое значение использует акцентный цвет темы. Направление настраивается отдельно для рамки и уменьшающейся фоновой заливки."
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(9)
        wrapMode: Text.WordWrap
    }
}
