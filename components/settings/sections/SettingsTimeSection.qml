import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../groups"
import "../../primitives"

Item {
    id: root

    property var host
    property var settings: Settings

    visible: host && host.currentPageId === "time"
    width: parent ? parent.width : 0
    height: visible ? clockColumn.implicitHeight : 0
    implicitHeight: clockColumn.implicitHeight

    Column {
        id: clockColumn
        width: parent.width
        spacing: 10

        SettingsMouseActionsGroup {
            host: root.host
            settings: root.settings
            pageId: "time"
            subTabIndex: 0
            configPrefix: "clock"
            heading: "Действия мыши"
            actionIds: ["none", "calendar", "settings"]
            actionLabels: ["Ничего", "Открыть / закрыть календарь", "Открыть / закрыть настройки"]
            defaultActions: ["calendar", "none", "settings"]
        }

        SettingsTextGroup {
            visible: host && host.currentPageId === "time"
            width: parent.width
            heading: "Оформление текста часов"
            changeKeys: ({ keys: [
                "clockFont", "clockDateFont", "clockFontSize", "clockDateFontSize",
                "clockWeekdayFont", "clockWeekdayFontSize", "clockTimeColor", "clockDateColor",
                "clockWeekdayColor", "clockTimeOffsetX", "clockTimeOffsetY", "clockDateOffsetX",
                "clockDateOffsetY", "clockWeekdayOffsetX", "clockWeekdayOffsetY"
            ] })

            SettingsDescription {
                width: parent.width
                text: "Пустой шрифт времени использует общий LED-шрифт; пустой шрифт даты наследует шрифт времени. Цвета по умолчанию следуют активной теме. X и Y задают независимое положение каждой строки текста."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                wrapMode: Text.WordWrap
            }

            SettingsTextStyleEditor {
                width: parent.width
                sectionLabel: "Время"
                showColumnHeaders: true
                targetObject: Config
                settingsObject: root.settings
                fontFamilyProperty: "clockFont"
                fontSizeProperty: "clockFontSize"
                colorProperty: "clockTimeColor"
                offsetXProperty: "clockTimeOffsetX"
                offsetYProperty: "clockTimeOffsetY"
                fontPlaceholderText: "Общий LED-шрифт"
                colorFallback: Config.text
                fontSizeMinimum: 24
                fontSizeMaximum: 72
                offsetMinimum: -100
                offsetMaximum: 100
                fieldFontSize: 11
                searchPrefix: "clock-time-text"
                searchKeywords: "часы время цифры clock time положение x y"
            }

            SettingsTextStyleEditor {
                width: parent.width
                sectionLabel: "Дата"
                targetObject: Config
                settingsObject: root.settings
                fontFamilyProperty: "clockDateFont"
                fontSizeProperty: "clockDateFontSize"
                colorProperty: "clockDateColor"
                offsetXProperty: "clockDateOffsetX"
                offsetYProperty: "clockDateOffsetY"
                fontPlaceholderText: "Как у времени"
                colorFallback: Config.text
                fontSizeMinimum: 12
                fontSizeMaximum: 36
                offsetMinimum: -100
                offsetMaximum: 100
                fieldFontSize: 11
                searchPrefix: "clock-date-text"
                searchKeywords: "часы дата clock date положение x y"
            }

            SettingsTextStyleEditor {
                width: parent.width
                sectionLabel: "День недели"
                targetObject: Config
                settingsObject: root.settings
                fontFamilyProperty: "clockWeekdayFont"
                fontSizeProperty: "clockWeekdayFontSize"
                colorProperty: "clockWeekdayColor"
                offsetXProperty: "clockWeekdayOffsetX"
                offsetYProperty: "clockWeekdayOffsetY"
                fontPlaceholderText: "Ubuntu"
                colorFallback: Config.text
                fontSizeMinimum: 8
                fontSizeMaximum: 24
                offsetMinimum: -100
                offsetMaximum: 100
                fieldFontSize: 11
                searchPrefix: "clock-weekday-text"
                searchKeywords: "часы день недели weekday положение x y"
            }
        }
    }
}
