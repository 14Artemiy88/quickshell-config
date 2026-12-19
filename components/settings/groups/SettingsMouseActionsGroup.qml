import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"

SettingsGroup {
    id: root

    property var host
    property var settings
    property string pageId: ""
    property int subTabIndex: 0
    property string configPrefix: ""
    property var actionIds: []
    property var actionLabels: []
    property var defaultActions: ["none", "none", "none"]
    property var buttonNames: ["ЛКМ", "СКМ", "ПКМ"]
    property var buttonIds: ["Left", "Middle", "Right"]

    visible: host && host.currentPageId === pageId && host.currentPageSubTabIndex === subTabIndex
    width: parent ? parent.width : 0
    showFrame: true
    padding: 8
    contentSpacing: 6
    changeKeys: ({ keys: root.configKeys() })
    settingsSearchSubTabIndex: root.subTabIndex

    function configKeys() {
        return buttonIds.map(function(buttonId) { return configPrefix + "Mouse" + buttonId + "Action" })
    }

    function selectedIndex(buttonIndex) {
        var key = configKeys()[buttonIndex]
        var index = actionIds.indexOf(String(Config[key] || defaultActions[buttonIndex] || "none"))
        return index >= 0 ? index : 0
    }

    function choose(buttonIndex, index) {
        var key = configKeys()[buttonIndex]
        if (!key || index < 0 || index >= actionIds.length) return
        Config[key] = String(actionIds[index])
        var delegate = actionRepeater.itemAt(buttonIndex)
        if (delegate) delegate.syncSelection()
        settings.save()
    }

    function syncSelections() {
        for (var i = 0; i < buttonIds.length; ++i) {
            var delegate = actionRepeater.itemAt(i)
            if (delegate) delegate.syncSelection()
        }
    }

    Component.onCompleted: Qt.callLater(root.syncSelections)

    // The config property name is assembled dynamically, so explicitly listen
    // for profile loading as well as direct edits. This keeps the visible
    // selection synchronized when settings are applied after the page exists.
    Connections {
        target: Config
        function onCavaMouseLeftActionChanged() { root.syncSelections() }
        function onCavaMouseMiddleActionChanged() { root.syncSelections() }
        function onCavaMouseRightActionChanged() { root.syncSelections() }
        function onVolumeMouseLeftActionChanged() { root.syncSelections() }
        function onVolumeMouseMiddleActionChanged() { root.syncSelections() }
        function onVolumeMouseRightActionChanged() { root.syncSelections() }
        function onWeatherMouseLeftActionChanged() { root.syncSelections() }
        function onWeatherMouseMiddleActionChanged() { root.syncSelections() }
        function onWeatherMouseRightActionChanged() { root.syncSelections() }
        function onClockMouseLeftActionChanged() { root.syncSelections() }
        function onClockMouseMiddleActionChanged() { root.syncSelections() }
        function onClockMouseRightActionChanged() { root.syncSelections() }
        function onPlayerMouseLeftActionChanged() { root.syncSelections() }
        function onPlayerMouseMiddleActionChanged() { root.syncSelections() }
        function onPlayerMouseRightActionChanged() { root.syncSelections() }
        function onMopidyQueueMouseLeftActionChanged() { root.syncSelections() }
        function onMopidyQueueMouseMiddleActionChanged() { root.syncSelections() }
        function onMopidyQueueMouseRightActionChanged() { root.syncSelections() }
        function onMopidyAlbumMouseLeftActionChanged() { root.syncSelections() }
        function onMopidyAlbumMouseMiddleActionChanged() { root.syncSelections() }
        function onMopidyAlbumMouseRightActionChanged() { root.syncSelections() }
        function onMopidyPlaylistItemMouseLeftActionChanged() { root.syncSelections() }
        function onMopidyPlaylistItemMouseMiddleActionChanged() { root.syncSelections() }
        function onMopidyPlaylistItemMouseRightActionChanged() { root.syncSelections() }
        function onMopidyBrowseItemMouseLeftActionChanged() { root.syncSelections() }
        function onMopidyBrowseItemMouseMiddleActionChanged() { root.syncSelections() }
        function onMopidyBrowseItemMouseRightActionChanged() { root.syncSelections() }
        function onMopidyPlaylistMouseLeftActionChanged() { root.syncSelections() }
        function onMopidyPlaylistMouseMiddleActionChanged() { root.syncSelections() }
        function onMopidyPlaylistMouseRightActionChanged() { root.syncSelections() }
        function onMopidySearchResultMouseLeftActionChanged() { root.syncSelections() }
        function onMopidySearchResultMouseMiddleActionChanged() { root.syncSelections() }
        function onMopidySearchResultMouseRightActionChanged() { root.syncSelections() }
        function onMopidyVolumeMouseLeftActionChanged() { root.syncSelections() }
        function onMopidyVolumeMouseMiddleActionChanged() { root.syncSelections() }
        function onMopidyVolumeMouseRightActionChanged() { root.syncSelections() }
        function onMopidyUnavailableMouseLeftActionChanged() { root.syncSelections() }
        function onMopidyUnavailableMouseMiddleActionChanged() { root.syncSelections() }
        function onMopidyUnavailableMouseRightActionChanged() { root.syncSelections() }
    }

    SettingsDescription {
        width: parent.width
        text: "Назначь отдельное действие каждой кнопке мыши. «Ничего» отключает действие."
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: root.buttonIds.length
        id: actionRepeater
        delegate: SettingsRow {
            required property int index
            function syncSelection() { actionCombo.currentIndex = root.selectedIndex(index) }
            width: parent.width
            height: 30
            label: root.buttonNames[index]
            labelWidth: 110
            SettingsComboBox {
                id: actionCombo
                width: 190
                height: 30
                model: root.actionLabels
                currentIndex: root.selectedIndex(index)
                settingsSearchId: root.pageId + ".mouse." + root.buttonIds[index].toLowerCase()
                settingsSearchLabel: "Действие " + root.buttonNames[index] + " — " + root.pageId
                settingsSearchKeywords: "мышь кнопка лкм скм пкм действие click left middle right " + root.pageId
                settingsSearchSubTabIndex: root.subTabIndex
                onItemChosen: function(chosenIndex) { root.choose(index, chosenIndex) }
            }
        }
    }
}
