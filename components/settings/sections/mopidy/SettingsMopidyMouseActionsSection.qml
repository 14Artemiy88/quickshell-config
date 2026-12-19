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

    visible: host && host.currentPageId === "mopidy" && host.currentPageSubTabIndex === 5

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "mopidy"
        subTabIndex: 5
        configPrefix: "mopidyQueue"
        heading: "Очередь — трек — действия мыши"
        actionIds: ["none", "play_track", "remove_track"]
        actionLabels: ["Ничего", "Воспроизвести трек", "Убрать из очереди"]
        defaultActions: ["play_track", "remove_track", "none"]
    }

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "mopidy"
        subTabIndex: 5
        configPrefix: "mopidyAlbum"
        heading: "Очередь — альбом — действия мыши"
        actionIds: ["none", "remove_album"]
        actionLabels: ["Ничего", "Убрать альбом из очереди"]
        defaultActions: ["none", "remove_album", "none"]
    }

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "mopidy"
        subTabIndex: 5
        configPrefix: "mopidyPlaylistItem"
        heading: "Содержимое плейлиста — действия мыши"
        actionIds: ["none", "add_track", "remove_track"]
        actionLabels: ["Ничего", "Добавить в очередь", "Удалить из плейлиста"]
        defaultActions: ["add_track", "remove_track", "add_track"]
    }

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "mopidy"
        subTabIndex: 5
        configPrefix: "mopidyBrowseItem"
        heading: "Обзор — папки и треки — действия мыши"
        actionIds: ["none", "navigate", "add_item"]
        actionLabels: ["Ничего", "Открыть папку / назад", "Добавить в очередь"]
        defaultActions: ["navigate", "none", "add_item"]
    }

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "mopidy"
        subTabIndex: 5
        configPrefix: "mopidyPlaylist"
        heading: "Список плейлистов — действия мыши"
        actionIds: ["none", "open_playlist", "add_playlist", "delete_playlist"]
        actionLabels: ["Ничего", "Открыть плейлист", "Добавить в очередь", "Удалить плейлист"]
        defaultActions: ["open_playlist", "delete_playlist", "add_playlist"]
    }

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "mopidy"
        subTabIndex: 5
        configPrefix: "mopidySearchResult"
        heading: "Результаты поиска — действия мыши"
        actionIds: ["none", "add_track"]
        actionLabels: ["Ничего", "Добавить в очередь"]
        defaultActions: ["add_track", "none", "add_track"]
    }

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "mopidy"
        subTabIndex: 5
        configPrefix: "mopidyVolume"
        heading: "Громкость Mopidy — действия мыши"
        actionIds: ["none", "toggle_mute"]
        actionLabels: ["Ничего", "Вкл. / выкл. звук"]
        defaultActions: ["toggle_mute", "none", "none"]
    }

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "mopidy"
        subTabIndex: 5
        configPrefix: "mopidyUnavailable"
        heading: "Mopidy недоступен — действия мыши"
        actionIds: ["none", "start_mopidy"]
        actionLabels: ["Ничего", "Запустить Mopidy"]
        defaultActions: ["start_mopidy", "start_mopidy", "start_mopidy"]
    }

    SettingsGroup {
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["mopidyToggleWithPlayerRightClick"] })
        heading: "Поведение Player"
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            id: toggleWithPlayerCheckBox
            width: parent.width
            height: 30
            text: "Переключать Mopidy по ПКМ на Player"
            checked: Config.mopidyToggleWithPlayerRightClick
            onClicked: {
                Config.mopidyToggleWithPlayerRightClick = checked
                settings.save()
            }
            Connections {
                target: Config
                function onMopidyToggleWithPlayerRightClickChanged() {
                    toggleWithPlayerCheckBox.checked = Config.mopidyToggleWithPlayerRightClick
                }
            }
        }
    }
}
