import QtQuick
import QtQuick.Controls
import "../../primitives"
import "../../groups"
import "../../../.."

Column {
    id: root
    property var host
    property var settings: Settings
    spacing: 10
    width: parent ? parent.width : 0

    visible: host && host.currentPageId === "mopidy" && host.currentPageSubTabIndex === 3

    SettingsTextGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        settings: root.settings
        heading: "Пустая очередь / недоступен"
        settingsSearchSubTabIndex: 3
        changeKeys: ({ keys: ["mopidyEmptyQueueText", "mopidyStatusFont", "mopidyStatusFontSize", "mopidyStatusColor", "mopidyStatusX", "mopidyStatusY", "mopidyStatusLongFontSize", "mopidyStatusWidth", "mopidyUnavailableText"] })
        padding: 8
        contentSpacing: 6

            SettingsRow {
                label: "Текст «Очередь пуста»"
                controlSpacing: 8
                width: parent.width
                height: 34
                spacing: 8

                SettingsTextField {
                    id: mopidyEmptyQueueTextField
                    width: 180; height: 30; text: Config.mopidyEmptyQueueText; color: Config.text; activeFocusOnTab: true
                    font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11)
                    background: Rectangle { color: "transparent"; border.color: (mopidyEmptyQueueTextField.activeFocus || mopidyEmptyQueueTextField.pointerHovered) ? Config.accent : Config.baseColor; border.width: (Config.inputBordersEnabled || mopidyEmptyQueueTextField.activeFocus) ? 1 : 0; radius: Config.scaledCornerRadius(Config.settingsUiSize(4)) }
                    onEditingFinished: { Config.mopidyEmptyQueueText = text; settings.save() }
                    Connections { target: Config; function onMopidyEmptyQueueTextChanged() { mopidyEmptyQueueTextField.text = Config.mopidyEmptyQueueText } }
                }
            }

            SettingsRow {
                label: "Текст «Недоступен»"
                controlSpacing: 8
                width: parent.width
                height: 34
                spacing: 8

                SettingsTextField {
                    id: mopidyUnavailableTextField
                    width: 180; height: 30; text: Config.mopidyUnavailableText; color: Config.text; activeFocusOnTab: true
                    font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11)
                    background: Rectangle { color: "transparent"; border.color: (mopidyUnavailableTextField.activeFocus || mopidyUnavailableTextField.pointerHovered) ? Config.accent : Config.baseColor; border.width: (Config.inputBordersEnabled || mopidyUnavailableTextField.activeFocus) ? 1 : 0; radius: Config.scaledCornerRadius(Config.settingsUiSize(4)) }
                    onEditingFinished: { Config.mopidyUnavailableText = text; settings.save() }
                    Connections { target: Config; function onMopidyUnavailableTextChanged() { mopidyUnavailableTextField.text = Config.mopidyUnavailableText } }
                }
            }

            SettingsTextStyleEditor {
                width: parent.width
                sectionLabel: "Текст состояния"
                showColumnHeaders: true
                targetObject: Config
                settingsObject: root.settings
                fontFamilyProperty: "mopidyStatusFont"
                fontSizeProperty: "mopidyStatusFontSize"
                colorProperty: "mopidyStatusColor"
                offsetXProperty: "mopidyStatusX"
                offsetYProperty: "mopidyStatusY"
                colorFallback: Config.textMuted
                fontPlaceholderText: "Системный шрифт"
                fontSizeMinimum: 8
                fontSizeMaximum: 100
                searchPrefix: "mopidy-status-text"
                searchKeywords: "mopidy пустая очередь недоступен состояние status empty queue unavailable положение x y шрифт размер цвет"
            }

            SettingsRow {

                label: "Размер длинного текста"
                controlSpacing: 8
                width: parent.width; height: 30; spacing: 8

                SettingsNumberField { width: 72; height: 30; value: Config.mopidyStatusLongFontSize; minimum: 6; maximum: 100; step: 1; wheelStep: 1; decimals: 0; compact: true; fieldWidth: 72; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "mopidyStatusLongFontSize"; settingsObject: root.settings; saveOnEdit: true }
            }

            SettingsRow {

                label: "Ширина текста"
                controlSpacing: 8
                width: parent.width; height: 30; spacing: 8

                SettingsNumberField { width: 72; height: 30; value: Config.mopidyStatusWidth; minimum: 80; maximum: 600; step: 1; wheelStep: 1; decimals: 0; compact: true; fieldWidth: 72; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "mopidyStatusWidth"; settingsObject: root.settings; saveOnEdit: true }
            }
    }
}
