import QtQuick
import QtQuick.Controls
import "../../primitives"
import "../../groups"
import "../../../primitives" as Primitives
import "../../../.."

Column {
    id: root
    property var host
    property var settings: Settings
    property int settingsSearchSubTabIndex: 2
    spacing: 10
    width: parent ? parent.width : 0
    visible: host && host.currentPageId === "mopidy" && host.currentPageSubTabIndex === 2

    function normalizedTopIconOrder() {
        var allowed = ["stop", "shuffle", "repeat", "volume", "refresh", "openAdd", "clear"]
        var raw = String(Config.mopidyTopIconOrder || "").split(",")
        var out = []
        for (var i = 0; i < raw.length; ++i) {
            var id = String(raw[i] || "")
            if (allowed.indexOf(id) >= 0 && out.indexOf(id) < 0) out.push(id)
        }
        for (var j = 0; j < allowed.length; ++j)
            if (out.indexOf(allowed[j]) < 0) out.push(allowed[j])
        return out
    }

    function topIconLabel(id) {
        switch (id) {
        case "stop": return "Стоп"
        case "shuffle": return "Перемешать"
        case "repeat": return "Повтор"
        case "volume": return "Громкость"
        case "refresh": return "Обновить"
        case "openAdd": return "Открыть добавление"
        case "clear": return "Очистить"
        }
        return id
    }

    SettingsGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["mopidyHideTopPanel", "mopidyTopPanelHoverHeight", "mopidyTopPanelOffsetY"] })
        padding: 8
        contentSpacing: 6

            SettingsRow {
                label: "Скрывать верхнюю панель иконок"
                controlSpacing: 8
                width: parent.width
                height: 30
                spacing: 8

                SettingsCheckBox {
                    id: hideTopPanelCheckBox
                    width: 58
                    height: 30
                    indicatorOnly: true
                    checked: Config.mopidyHideTopPanel
                    onClicked: { Config.mopidyHideTopPanel = checked; settings.save() }
                    Connections { target: Config; function onMopidyHideTopPanelChanged() { hideTopPanelCheckBox.checked = Config.mopidyHideTopPanel } }
                }
            }

            SettingsRow {
                label: "Высота области наведения"
                controlSpacing: 8
                width: parent.width
                height: 30
                spacing: 8

                SettingsNumberField {
                    width: 88; height: 30
                    value: Config.mopidyTopPanelHoverHeight
                    minimum: 4; maximum: 24; step: 1; wheelStep: 1; decimals: 0
                    compact: true; fieldWidth: 88; fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    targetObject: Config; targetProperty: "mopidyTopPanelHoverHeight"
                    settingsObject: root.settings; saveOnEdit: true
                }
            }

            SettingsRow {
                label: "Отступ сверху (Y)"
                controlSpacing: 8
                width: parent.width
                height: 30
                spacing: 8

                SettingsNumberField {
                    width: 88; height: 30
                    value: Config.mopidyTopPanelOffsetY
                    minimum: -24; maximum: 24; step: 1; wheelStep: 1; decimals: 0
                    compact: true; fieldWidth: 88; fieldFontSize: 11
                    inputMethodHints: Qt.ImhNone
                    targetObject: Config; targetProperty: "mopidyTopPanelOffsetY"
                    settingsObject: root.settings; saveOnEdit: true
                }
            }
    }

    SettingsGroup {
        id: mopidyTopIconOrderSettingsGroup
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["mopidyTopIconOrder"] })
        padding: 8
        contentSpacing: 6

            Text {
                text: "Порядок верхней панели"
                color: Config.settingsSubheading
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                topPadding: 4
            }

            SettingsDescription {
                text: "Порядок применяется слева направо. Перетаскивай маркер, чтобы изменить положение иконок; их настройки и действия не меняются."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                wrapMode: Text.WordWrap
                width: parent.width
            }

            Column {
                id: orderColumn
                width: parent.width
                spacing: 4
                property var orderIds: root.normalizedTopIconOrder()

                function saveOrder(nextOrder) {
                    orderIds = nextOrder.slice(0)
                    Config.mopidyTopIconOrder = orderIds.join(",")
                    root.settings.save()
                }

                function moveItem(index, delta) {
                    moveItemTo(index, index + Number(delta))
                }

                function moveItemTo(fromIndex, toIndex) {
                    var next = orderIds.slice(0)
                    if (fromIndex < 0 || fromIndex >= next.length || toIndex < 0 || toIndex >= next.length || fromIndex === toIndex) return
                    var item = next.splice(fromIndex, 1)[0]
                    next.splice(toIndex, 0, item)
                    saveOrder(next)
                }

                Repeater {
                    id: mopidyTopIconOrderRepeater
                    model: orderColumn.orderIds
                    delegate: Row {
                        id: mopidyTopIconOrderRow
                        Behavior on y { NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic } }
                        property Item reorderTargetItem: mopidyTopIconOrderRow
                        width: parent.width
                        height: 28
                        spacing: 5

                        Text {
                            width: 150
                            height: 28
                            text: root.topIconLabel(modelData)
                            color: Config.text
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(11)
                            verticalAlignment: Text.AlignVCenter
                        }

                        Primitives.DragReorderHandle {
                            width: 26
                            height: 26
                            listRepeater: mopidyTopIconOrderRepeater
                            dropIndicatorHost: mopidyTopIconOrderSettingsGroup
                            itemIndex: index
                            accessibleLabel: root.topIconLabel(modelData)
                            onReorderRequested: function(fromIndex, toIndex) {
                                orderColumn.moveItemTo(fromIndex, toIndex)
                            }
                        }
                    }
                }

                SettingsButton {
                    width: 125
                    height: 28
                    text: "По умолчанию"
                    fontSize: 10
                    fillOnHover: false
                    backgroundColor: "transparent"
                    hoverBackgroundColor: Config.baseColor
                    textColor: Config.text
                    hoverTextColor: Config.text
                    onClicked: orderColumn.saveOrder(["stop", "shuffle", "repeat", "volume", "refresh", "openAdd", "clear"])
                }
            }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["mopidyAddIcon", "mopidyAddIconSize", "mopidyAddIconColor", "mopidyAddIconX", "mopidyAddIconY", "mopidyClearIcon", "mopidyClearIconSize", "mopidyClearIconColor", "mopidyClearIconX", "mopidyClearIconY", "mopidyControlIconColor", "mopidyMutedIcon", "mopidyMutedIconSize", "mopidyMutedIconColor", "mopidyMutedIconX", "mopidyMutedIconY", "mopidyOpenAddIcon", "mopidyOpenAddIconSize", "mopidyOpenAddIconColor", "mopidyOpenAddIconX", "mopidyOpenAddIconY", "mopidyPlaylistDeleteIcon", "mopidyPlaylistDeleteIconSize", "mopidyPlaylistDeleteIconColor", "mopidyPlaylistDeleteIconX", "mopidyPlaylistDeleteIconY", "mopidyRefreshIcon", "mopidyRefreshIconSize", "mopidyRefreshIconColor", "mopidyRefreshIconX", "mopidyRefreshIconY", "mopidyRepeatIcon", "mopidyRepeatIconSize", "mopidyRepeatIconColor", "mopidyRepeatIconX", "mopidyRepeatIconY", "mopidyShowAddIcon", "mopidyShowClearIcon", "mopidyShowOpenAddIcon", "mopidyShowPlaylistDeleteIcon", "mopidyShowRefreshIcon", "mopidyShowRepeatIcon", "mopidyShowShuffleIcon", "mopidyShowStopIcon", "mopidyShowSwitchPlaylistIcon", "mopidyShowVolumeIcon", "mopidyShowMutedIcon", "mopidyShuffleIcon", "mopidyShuffleIconSize", "mopidyShuffleIconColor", "mopidyShuffleIconX", "mopidyShuffleIconY", "mopidyStopIcon", "mopidyStopIconSize", "mopidyStopIconColor", "mopidyStopIconX", "mopidyStopIconY", "mopidySwitchPlaylistIcon", "mopidySwitchPlaylistIconSize", "mopidySwitchPlaylistIconColor", "mopidySwitchPlaylistIconX", "mopidySwitchPlaylistIconY", "mopidyVolumeIcon", "mopidyVolumeIconSize", "mopidyVolumeIconColor", "mopidyVolumeIconX", "mopidyVolumeIconY"] })
        padding: 8
        contentSpacing: 6

            Text {
                text: "Иконки"
                color: Config.settingsSubheading
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                topPadding: 4
            }

            SettingsColorField {
                width: parent.width
                height: 30
                label: "Общий цвет иконок"
                value: Config.mopidyControlIconColor
                targetObject: Config
                targetProperty: "mopidyControlIconColor"
                settingsObject: root.settings
                saveOnEdit: true
                allowAlpha: true
                allowTransparent: true
                fieldWidth: 120
                fieldHeight: 30
            }

            Row {
                width: parent.width
                height: 22
                spacing: 6
                Text { width: 82; text: ""; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                Text { width: 58; text: "Иконка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                Text { width: 58; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                Text { width: 104; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                Text { width: 58; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                Text { width: 58; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                Text { width: 58; text: "Показывать"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap }
            }
            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Стоп"
                iconProperty: "mopidyStopIcon"
                colorProperty: "mopidyStopIconColor"
                sizeProperty: "mopidyStopIconSize"
                offsetXProperty: "mopidyStopIconX"
                offsetYProperty: "mopidyStopIconY"
                enabledProperty: "mopidyShowStopIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidystop"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Обновить"
                iconProperty: "mopidyRefreshIcon"
                colorProperty: "mopidyRefreshIconColor"
                sizeProperty: "mopidyRefreshIconSize"
                offsetXProperty: "mopidyRefreshIconX"
                offsetYProperty: "mopidyRefreshIconY"
                enabledProperty: "mopidyShowRefreshIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyrefresh"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Открыть добавление"
                iconProperty: "mopidyOpenAddIcon"
                colorProperty: "mopidyOpenAddIconColor"
                sizeProperty: "mopidyOpenAddIconSize"
                offsetXProperty: "mopidyOpenAddIconX"
                offsetYProperty: "mopidyOpenAddIconY"
                enabledProperty: "mopidyShowOpenAddIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyopenadd"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Добавить элемент"
                iconProperty: "mopidyAddIcon"
                colorProperty: "mopidyAddIconColor"
                sizeProperty: "mopidyAddIconSize"
                offsetXProperty: "mopidyAddIconX"
                offsetYProperty: "mopidyAddIconY"
                enabledProperty: "mopidyShowAddIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyadd"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Shuffle"
                iconProperty: "mopidyShuffleIcon"
                colorProperty: "mopidyShuffleIconColor"
                sizeProperty: "mopidyShuffleIconSize"
                offsetXProperty: "mopidyShuffleIconX"
                offsetYProperty: "mopidyShuffleIconY"
                enabledProperty: "mopidyShowShuffleIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyshuffle"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Repeat"
                iconProperty: "mopidyRepeatIcon"
                colorProperty: "mopidyRepeatIconColor"
                sizeProperty: "mopidyRepeatIconSize"
                offsetXProperty: "mopidyRepeatIconX"
                offsetYProperty: "mopidyRepeatIconY"
                enabledProperty: "mopidyShowRepeatIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyrepeat"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Переключить плейлист"
                iconProperty: "mopidySwitchPlaylistIcon"
                colorProperty: "mopidySwitchPlaylistIconColor"
                sizeProperty: "mopidySwitchPlaylistIconSize"
                offsetXProperty: "mopidySwitchPlaylistIconX"
                offsetYProperty: "mopidySwitchPlaylistIconY"
                enabledProperty: "mopidyShowSwitchPlaylistIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyswitchplaylist"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Удаление плейлистов/треков"
                iconProperty: "mopidyPlaylistDeleteIcon"
                colorProperty: "mopidyPlaylistDeleteIconColor"
                sizeProperty: "mopidyPlaylistDeleteIconSize"
                offsetXProperty: "mopidyPlaylistDeleteIconX"
                offsetYProperty: "mopidyPlaylistDeleteIconY"
                enabledProperty: "mopidyShowPlaylistDeleteIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyplaylistdelete"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }
            SettingsDescription {
                width: parent.width
                text: "Порядок треков очереди и записей плейлистов меняется перетаскиванием за маркер ⠿."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                wrapMode: Text.WordWrap
            }
            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Громкость"
                iconProperty: "mopidyVolumeIcon"
                colorProperty: "mopidyVolumeIconColor"
                sizeProperty: "mopidyVolumeIconSize"
                offsetXProperty: "mopidyVolumeIconX"
                offsetYProperty: "mopidyVolumeIconY"
                enabledProperty: "mopidyShowVolumeIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyvolume"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Mute"
                sectionLabelColor: Config.textMuted
                iconProperty: "mopidyMutedIcon"
                colorProperty: "mopidyMutedIconColor"
                sizeProperty: "mopidyMutedIconSize"
                offsetXProperty: "mopidyMutedIconX"
                offsetYProperty: "mopidyMutedIconY"
                enabledProperty: "mopidyShowMutedIcon"
                reserveEnabledColumn: true
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidymuted"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Очистить"
                iconProperty: "mopidyClearIcon"
                colorProperty: "mopidyClearIconColor"
                sizeProperty: "mopidyClearIconSize"
                offsetXProperty: "mopidyClearIconX"
                offsetYProperty: "mopidyClearIconY"
                enabledProperty: "mopidyShowClearIcon"
                colorFallback: Config.mopidyControlIconColor
                targetObject: Config
                settingsObject: root.settings
                labelWidth: 82
                iconWidth: 58
                sizeWidth: 58
                offsetWidth: 58
                enabledWidth: 58
                sizeMinimum: 6
                sizeMaximum: 64
                offsetMinimum: -20
                offsetMaximum: 20
                searchPrefix: "mopidy-icon-mopidyclear"
                searchKeywords: "mopidy иконка значок symbol glyph"
            }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        showFrame: true
        padding: 8
        contentSpacing: 6
        changeKeys: ({ keys: [
            "mopidyBrowseParentIcon", "mopidyBrowseParentIconSize", "mopidyBrowseParentIconColor", "mopidyBrowseParentIconX", "mopidyBrowseParentIconY", "mopidyShowBrowseParentIcon",
            "mopidyBrowseFolderIcon", "mopidyBrowseFolderIconSize", "mopidyBrowseFolderIconColor", "mopidyBrowseFolderIconX", "mopidyBrowseFolderIconY", "mopidyShowBrowseFolderIcon",
            "mopidyBrowseTrackIcon", "mopidyBrowseTrackIconSize", "mopidyBrowseTrackIconColor", "mopidyBrowseTrackIconX", "mopidyBrowseTrackIconY", "mopidyShowBrowseTrackIcon",
            "mopidyPlaylistRenameIcon", "mopidyPlaylistRenameIconSize", "mopidyPlaylistRenameIconColor", "mopidyPlaylistRenameIconX", "mopidyPlaylistRenameIconY", "mopidyShowPlaylistRenameIcon",
            "mopidyPlaylistHeaderDeleteIcon", "mopidyPlaylistHeaderDeleteIconSize", "mopidyPlaylistHeaderDeleteIconColor", "mopidyPlaylistHeaderDeleteIconX", "mopidyPlaylistHeaderDeleteIconY", "mopidyShowPlaylistHeaderDeleteIcon"
        ] })

        Text {
            text: "Иконки файлового браузера"
            color: Config.settingsSubheading
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            topPadding: 4
        }
        Row {
            width: parent.width
            height: 22
            spacing: 6
            Text { width: 112; text: ""; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10) }
            Text { width: 58; text: "Иконка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 104; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "Показывать"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap }
        }
        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Назад / родительская папка"
            iconProperty: "mopidyBrowseParentIcon"
            sizeProperty: "mopidyBrowseParentIconSize"
            colorProperty: "mopidyBrowseParentIconColor"
            offsetXProperty: "mopidyBrowseParentIconX"
            offsetYProperty: "mopidyBrowseParentIconY"
            enabledProperty: "mopidyShowBrowseParentIcon"
            colorFallback: Config.accent
            targetObject: Config; settingsObject: root.settings
            labelWidth: 112; iconWidth: 58; sizeWidth: 58; colorWidth: 104; compactColor: true; offsetWidth: 58; enabledWidth: 58
            sizeMinimum: 6; sizeMaximum: 64; offsetMinimum: -20; offsetMaximum: 20
            searchPrefix: "mopidy-browser-parent-icon"
            searchKeywords: "mopidy браузер родительская папка назад parent folder glyph иконка"
        }
        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Папка"
            iconProperty: "mopidyBrowseFolderIcon"
            sizeProperty: "mopidyBrowseFolderIconSize"
            colorProperty: "mopidyBrowseFolderIconColor"
            offsetXProperty: "mopidyBrowseFolderIconX"
            offsetYProperty: "mopidyBrowseFolderIconY"
            enabledProperty: "mopidyShowBrowseFolderIcon"
            colorFallback: Config.accent
            targetObject: Config; settingsObject: root.settings
            labelWidth: 112; iconWidth: 58; sizeWidth: 58; colorWidth: 104; compactColor: true; offsetWidth: 58; enabledWidth: 58
            sizeMinimum: 6; sizeMaximum: 64; offsetMinimum: -20; offsetMaximum: 20
            searchPrefix: "mopidy-browser-folder-icon"
            searchKeywords: "mopidy браузер каталог папка folder directory glyph иконка"
        }
        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Аудиофайл"
            iconProperty: "mopidyBrowseTrackIcon"
            sizeProperty: "mopidyBrowseTrackIconSize"
            colorProperty: "mopidyBrowseTrackIconColor"
            offsetXProperty: "mopidyBrowseTrackIconX"
            offsetYProperty: "mopidyBrowseTrackIconY"
            enabledProperty: "mopidyShowBrowseTrackIcon"
            colorFallback: Config.textMuted
            targetObject: Config; settingsObject: root.settings
            labelWidth: 112; iconWidth: 58; sizeWidth: 58; colorWidth: 104; compactColor: true; offsetWidth: 58; enabledWidth: 58
            sizeMinimum: 6; sizeMaximum: 64; offsetMinimum: -20; offsetMaximum: 20
            searchPrefix: "mopidy-browser-track-icon"
            searchKeywords: "mopidy браузер аудиофайл трек музыка file track glyph иконка"
        }

        Text {
            text: "Иконки действий плейлиста"
            color: Config.settingsSubheading
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            topPadding: 6
        }
        Row {
            width: parent.width
            height: 22
            spacing: 6
            Text { width: 112; text: ""; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10) }
            Text { width: 58; text: "Иконка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 104; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "Показывать"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap }
        }
        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Переименовать плейлист"
            iconProperty: "mopidyPlaylistRenameIcon"
            sizeProperty: "mopidyPlaylistRenameIconSize"
            colorProperty: "mopidyPlaylistRenameIconColor"
            offsetXProperty: "mopidyPlaylistRenameIconX"
            offsetYProperty: "mopidyPlaylistRenameIconY"
            enabledProperty: "mopidyShowPlaylistRenameIcon"
            colorFallback: Config.mopidyAddIconColor || Config.mopidyControlIconColor
            targetObject: Config; settingsObject: root.settings
            labelWidth: 112; iconWidth: 58; sizeWidth: 58; colorWidth: 104; compactColor: true; offsetWidth: 58; enabledWidth: 58
            sizeMinimum: 6; sizeMaximum: 64; offsetMinimum: -20; offsetMaximum: 20
            searchPrefix: "mopidy-playlist-rename-icon"
            searchKeywords: "mopidy плейлист переименовать изменить rename edit glyph иконка"
        }
        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Удалить плейлист"
            iconProperty: "mopidyPlaylistHeaderDeleteIcon"
            sizeProperty: "mopidyPlaylistHeaderDeleteIconSize"
            colorProperty: "mopidyPlaylistHeaderDeleteIconColor"
            offsetXProperty: "mopidyPlaylistHeaderDeleteIconX"
            offsetYProperty: "mopidyPlaylistHeaderDeleteIconY"
            enabledProperty: "mopidyShowPlaylistHeaderDeleteIcon"
            colorFallback: Config.mopidyAddIconColor || Config.mopidyControlIconColor
            targetObject: Config; settingsObject: root.settings
            labelWidth: 112; iconWidth: 58; sizeWidth: 58; colorWidth: 104; compactColor: true; offsetWidth: 58; enabledWidth: 58
            sizeMinimum: 6; sizeMaximum: 64; offsetMinimum: -20; offsetMaximum: 20
            searchPrefix: "mopidy-playlist-header-delete-icon"
            searchKeywords: "mopidy плейлист удалить удалить плейлист delete trash glyph иконка"
        }
    }

    SettingsTextGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        settings: root.settings
        heading: "Оформление процента громкости"
        settingsSearchSubTabIndex: 2
        changeKeys: ({ keys: ["mopidyVolumePercentFont", "mopidyVolumePercentFontSize", "mopidyVolumePercentColor", "mopidyVolumePercentX", "mopidyVolumePercentY"] })

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Процент громкости"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "mopidyVolumePercentFont"
            fontSizeProperty: "mopidyVolumePercentFontSize"
            colorProperty: "mopidyVolumePercentColor"
            offsetXProperty: "mopidyVolumePercentX"
            offsetYProperty: "mopidyVolumePercentY"
            colorFallback: Config.mopidyControlIconColor
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6
            fontSizeMaximum: 40
            searchPrefix: "mopidy-volume-percent-text"
            searchKeywords: "mopidy громкость процент volume percent положение x y шрифт размер цвет"
        }
    }

}
