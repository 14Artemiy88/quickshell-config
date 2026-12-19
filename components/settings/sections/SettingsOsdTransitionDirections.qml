import QtQuick
import "../groups"
import "../primitives"
import "../../.."

SettingsGroup {
    id: root
    property string prefix: "volume-osd"
    property string configPrefix: "volumeOsd"
    property string showStyle: "fade"
    property string hideStyle: "fade"
    property int searchSubTabIndex: 0
    signal showStyleEdited(string value)
    signal hideStyleEdited(string value)

    readonly property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
    readonly property var labels: ["Нет", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]

    width: parent ? parent.width : 0
    showFrame: true
    heading: "Направление появления и скрытия"
    changeKeys: ({ keys: [root.configPrefix + "ShowAnimationStyle", root.configPrefix + "HideAnimationStyle"] })
    padding: 8
    contentSpacing: 6

    SettingsRow {
        width: parent.width
        height: 30
        spacing: 8
        label: "Появление"
        labelWidth: 210
        SettingsComboBox {
            id: showBox
            width: 180
            height: 30
            model: root.labels
            currentIndex: Math.max(0, root.values.indexOf(root.showStyle))
            settingsSearchId: root.prefix + "-show-direction"
            settingsSearchLabel: "Направление появления OSD"
            settingsSearchKeywords: "osd появление вход направление слева справа сверху снизу fade slide"
            settingsSearchSubTabIndex: root.searchSubTabIndex
            onItemChosen: function(index) {
                if (index >= 0 && index < root.values.length) root.showStyleEdited(root.values[index])
            }
        }
    }
    SettingsRow {
        width: parent.width
        height: 30
        spacing: 8
        label: "Скрытие"
        labelWidth: 210
        SettingsComboBox {
            id: hideBox
            width: 180
            height: 30
            model: root.labels
            currentIndex: Math.max(0, root.values.indexOf(root.hideStyle))
            settingsSearchId: root.prefix + "-hide-direction"
            settingsSearchLabel: "Направление скрытия OSD"
            settingsSearchKeywords: "osd скрытие выход направление слева справа сверху снизу fade slide"
            settingsSearchSubTabIndex: root.searchSubTabIndex
            onItemChosen: function(index) {
                if (index >= 0 && index < root.values.length) root.hideStyleEdited(root.values[index])
            }
        }
    }
}
