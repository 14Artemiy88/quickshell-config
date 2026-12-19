import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../groups"
import "../../primitives"

Column {
    id: root
    property var host
    property var settings: Settings
    property var playerBackendDefinitions: [
        { id: "deadbeef", label: "DeaDBeeF" },
        { id: "mopidy", label: "Mopidy" },
        { id: "mpv", label: "mpv" },
        { id: "spotify", label: "Spotify" },
        { id: "plasma-browser-integration", label: "Браузер" },
        { id: "org.telegram.desktop", label: "Telegram" }
    ]
    spacing: 10

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "player"
        subTabIndex: 0
        configPrefix: "player"
        heading: "Действия мыши"
        actionIds: ["none", "playback_toggle", "mopidy_toggle"]
        actionLabels: ["Ничего", "Воспроизведение / пауза", "Открыть / закрыть Mopidy"]
        defaultActions: ["playback_toggle", "none", "mopidy_toggle"]
    }
    width: parent ? parent.width : 0

    ListModel {
        id: playerPriorityModel
    }

    function backendLabel(backendId) {
        for (var i = 0; i < root.playerBackendDefinitions.length; ++i) {
            if (root.playerBackendDefinitions[i].id === backendId)
                return root.playerBackendDefinitions[i].label
        }
        return backendId
    }

    function syncPlayerPriorityModel() {
        playerPriorityModel.clear()

        var source = Config.playerPriority || []
        var used = ({})

        for (var i = 0; i < source.length; ++i) {
            var item = source[i] || {}
            var backendId = typeof item === "string" ? item : String(item.id || "")
            if (!backendId || used[backendId])
                continue

            used[backendId] = true
            playerPriorityModel.append({
                backendId: backendId,
                label: root.backendLabel(backendId),
                enabled: typeof item === "string" ? true : item.enabled !== false,
                showCover: typeof item === "string" ? true : item.showCover !== false
            })
        }

        for (var j = 0; j < root.playerBackendDefinitions.length; ++j) {
            var def = root.playerBackendDefinitions[j]
            if (used[def.id])
                continue
            playerPriorityModel.append({
                backendId: def.id,
                label: def.label,
                enabled: true,
                showCover: true
            })
        }
    }

    function savePlayerPriority() {
        var value = []
        for (var i = 0; i < playerPriorityModel.count; ++i) {
            var item = playerPriorityModel.get(i)
            value.push({
                id: String(item.backendId),
                enabled: !!item.enabled,
                showCover: item.showCover !== false
            })
        }
        Config.playerPriority = value
        settings.save()
    }

    function togglePlayerPriority(index, enabled) {
        if (index < 0 || index >= playerPriorityModel.count)
            return
        playerPriorityModel.setProperty(index, "enabled", !!enabled)
        root.savePlayerPriority()
    }

    function togglePlayerCover(index, enabled) {
        if (index < 0 || index >= playerPriorityModel.count)
            return
        playerPriorityModel.setProperty(index, "showCover", !!enabled)
        root.savePlayerPriority()
    }

    function movePlayerPriority(index, delta) {
        root.movePlayerPriorityTo(index, index + Number(delta))
    }

    function movePlayerPriorityTo(fromIndex, toIndex) {
        if (fromIndex < 0 || fromIndex >= playerPriorityModel.count
                || toIndex < 0 || toIndex >= playerPriorityModel.count || fromIndex === toIndex)
            return
        playerPriorityModel.move(fromIndex, toIndex, 1)
        root.savePlayerPriority()
    }

    Connections {
        target: Config
        function onPlayerPriorityChanged() { root.syncPlayerPriorityModel() }
    }

    Component.onCompleted: root.syncPlayerPriorityModel()

    SettingsTextGroup {
                visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Текст без воспроизведения"
        changeKeys: ({ keys: ["playerFont", "playerSilenceFontSize", "playerSilenceColor", "playerSilenceX", "playerSilenceY", "playerSilenceLongFontSize", "playerSilenceLineSpacing", "playerSilenceText", "playerSilenceWidth", "playerSilenceOutlineColor", "playerSilenceOutlineWidth"] })
        padding: 8
        contentSpacing: 6

            SettingsRow {
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 1
                width: parent.width
                height: 34
                spacing: 8
                label: "Текст при отсутствии воспроизведения"
                labelWidth: 210
                labelElide: Text.ElideRight

                SettingsTextField {
                    id: playerSilenceField
                    width: 140
                    height: 30
                    text: Config.playerSilenceText
                    color: Config.text
                    selectionColor: Config.accent
                    selectedTextColor: Config.black
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(11)
                    activeFocusOnTab: true
                    background: Rectangle {
                        color: "transparent"
                        border.color: (playerSilenceField.activeFocus || playerSilenceField.pointerHovered) ? Config.accent : Config.baseColor
                        border.width: (Config.inputBordersEnabled || playerSilenceField.activeFocus) ? 1 : 0
                        radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
                    }
                    onEditingFinished: {
                        Config.playerSilenceText = text
                        settings.save()
                    }
                    Connections {
                        target: Config
                        function onPlayerSilenceTextChanged() {
                            playerSilenceField.text = Config.playerSilenceText
                        }
                    }
                }
            }
            SettingsTextStyleEditor {
                width: parent.width
                sectionLabel: "Надпись"
                showColumnHeaders: true
                targetObject: Config
                settingsObject: root.settings
                fontFamilyProperty: "playerFont"
                useExplicitFontFamilyValue: true
                explicitFontFamilyValue: Config.playerFont
                fontSizeProperty: "playerSilenceFontSize"
                colorProperty: "playerSilenceColor"
                offsetXProperty: "playerSilenceX"
                offsetYProperty: "playerSilenceY"
                searchPrefix: "player-silence-text"
                searchKeywords: "player silence fallback status текст без воспроизведения положение x y шрифт размер цвет"
                fontSizeMinimum: 8
                fontSizeMaximum: 100
            }
            SettingsRow {
                label: "Размер длинного текста"
                labelWidth: 210
                width: parent.width
                height: 30
                spacing: 8
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 1
                SettingsNumberField {
            id: silenceLongSizeField
            width: 72
            height: 30
            value: Config.playerSilenceLongFontSize
            minimum: 8
            maximum: 100
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 72
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "playerSilenceLongFontSize"
            settingsObject: root.settings
            saveOnEdit: true
        }
            }
            SettingsRow {
                label: "Доп. интервал между строками"
                labelWidth: 210
                width: parent.width
                height: 30
                spacing: 8
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 1
                SettingsNumberField {
                    id: silenceLineSpacingField
                    width: 72
                    height: 30
                    value: Config.playerSilenceLineSpacing
                    minimum: 0
                    maximum: 30
                    step: 1
                    wheelStep: 1
                    decimals: 0
                    compact: true
                    fieldWidth: 72
                    fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    targetObject: Config
                    targetProperty: "playerSilenceLineSpacing"
                    settingsObject: root.settings
                    saveOnEdit: true
                }
            }
            SettingsRow {
                label: "Ширина области"
                labelWidth: 210
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 1
                width: parent.width
                height: 30
                spacing: 8
                SettingsNumberField {
            id: playerSilenceWidthField
            width: 72
            height: 30
            value: Config.playerSilenceWidth
            minimum: 100
            maximum: 600
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 72
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "playerSilenceWidth"
            settingsObject: root.settings
            saveOnEdit: true
        }
            }
            SettingsRow {
                label: "Цвет обводки"
                labelWidth: 210
                width: parent.width
                height: 30
                spacing: 8
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 1
                SettingsColorField {
                    width: 120
                    height: 30
                    value: Config.playerSilenceOutlineColor
                    targetObject: Config
                    targetProperty: "playerSilenceOutlineColor"
                    settingsObject: root.settings
                    saveOnEdit: true
                    allowAlpha: false
                    allowTransparent: false
                    compact: true
                    fieldWidth: 88
                    swatchSize: 24
                }
            }
            SettingsRow {
                label: "Толщина обводки"
                labelWidth: 210
                width: parent.width
                height: 30
                spacing: 8
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 1
                SettingsNumberField {
                    id: playerSilenceOutlineWidthField
                    width: 100
                    height: 30
                    value: Config.playerSilenceOutlineWidth
                    minimum: 0
                    maximum: 4
                    step: 1
                    wheelStep: 1
                    decimals: 0
                    compact: true
                    fieldWidth: 72
                    fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    targetObject: Config
                    targetProperty: "playerSilenceOutlineWidth"
                    settingsObject: root.settings
                    saveOnEdit: true
                }
            }
    }
    SettingsGroup {
        id: playerPrioritySettingsGroup
                visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 0
settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["playerPriority"] })
        padding: 8
        contentSpacing: 6

            Text {
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 0
                text: "Приоритет проигрывателей"
                color: Config.settingsSubheading
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(12)
            }
            SettingsDescription {
                descriptionConditionVisible: host.currentPageId === "player" && host.currentPageSubTabIndex === 0
                text: "Первый включённый backend в списке, который сейчас доступен, используется плеером. Отключённые backend пропускаются. В каждой строке: первая галочка включает источник, вторая показывает или скрывает его обложку в Player, Dashboard и OSD."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                wrapMode: Text.WordWrap
                width: parent.width
            }
            Column {
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 0
                width: parent.width
                spacing: 5

                Repeater {
                    id: playerPriorityRepeater
                    model: playerPriorityModel

                    delegate: Row {
                        id: playerPriorityRow
                        Behavior on y { NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic } }
                        property Item reorderTargetItem: playerPriorityRow
                        width: parent ? parent.width : 0
                        height: 30
                        spacing: 6

                        Text {
                            width: 24
                            height: 30
                            text: "#" + (index + 1)
                            color: Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(10)
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                        }

                        SettingsCheckBox {
                            width: 28
                            height: 30
                            indicatorOnly: true
                            settingsSearchId: "player.backend." + String(model.backendId) + ".enabled"
                            settingsSearchLabel: "Плеер — " + String(model.label)
                            settingsSearchKeywords: "backend источник музыки воспроизведение порядок"
                            checked: model.enabled
                            onToggled: root.togglePlayerPriority(index, checked)
                        }

                        Text {
                            width: 150
                            height: 30
                            text: model.label
                            color: model.enabled ? Config.text : Config.textDisabled
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(11)
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }

                        SettingsCheckBox {
                            id: playerCoverCheckBox
                            width: 28
                            height: 30
                            indicatorOnly: true
                            accessibleLabel: "Показывать обложку — " + String(model.label)
                            settingsSearchId: "player.backend." + String(model.backendId) + ".show-cover"
                            settingsSearchLabel: "Плеер — " + String(model.label) + " — показывать обложку"
                            settingsSearchKeywords: "обложка artwork cover album art изображение"
                            checked: model.showCover
                            SettingsToolTip {
                                parent: playerCoverCheckBox
                                visible: playerCoverCheckBox.pointerHovered
                                text: "Показывать обложку этого плеера"
                            }
                            onToggled: root.togglePlayerCover(index, checked)
                        }

                        Item { width: Math.max(0, parent.width - 24 - 28 - 150 - 28 - 24 - 26); height: 30 }

                        DragReorderHandle {
                            width: 26
                            height: 26
                            listRepeater: playerPriorityRepeater
                            dropIndicatorHost: playerPrioritySettingsGroup
                            itemIndex: index
                            accessibleLabel: model.label
                            onReorderRequested: function(fromIndex, toIndex) {
                                root.movePlayerPriorityTo(fromIndex, toIndex)
                            }
                        }
                    }
                }
            }
    }
    SettingsTextGroup {
                visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 2
settingsSearchSubTabIndex: 2
        width: parent.width
        showFrame: true
        heading: "Оставшееся время"
        changeKeys: ({ keys: ["playerTimeFont", "playerTimeFontSize", "playerTimeColor", "playerTimeX", "playerTimeY"] })
        padding: 8
        contentSpacing: 6

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Таймкод"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "playerTimeFont"
            fontSizeProperty: "playerTimeFontSize"
            colorProperty: "playerTimeColor"
            offsetXProperty: "playerTimeX"
            offsetYProperty: "playerTimeY"
            searchPrefix: "player-time-text"
            searchKeywords: "player оставшееся время остаток таймкод положение x y шрифт размер цвет"
            fontSizeMinimum: 8
            fontSizeMaximum: 48
        }

    }
    SettingsTextGroup {
                visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 3
settingsSearchSubTabIndex: 3
        width: parent.width
        showFrame: true
        heading: "Текст метаданных"
        changeKeys: ({ keys: ["playerBoldArtist", "playerMetaFont", "playerMetaFontSize", "playerMetaColor", "playerMetaX", "playerMetaY", "playerMetaLineSpacing", "playerMetaSecondaryFontSize", "playerMetadataXPadding", "playerMetadataY", "playerTextOutlineColor", "playerTextOutlineWidth", "playerTextOutlineEnabled"] })
        padding: 8
        contentSpacing: 6

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Метаданные"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "playerMetaFont"
            fontSizeProperty: "playerMetaFontSize"
            colorProperty: "playerMetaColor"
            offsetXProperty: "playerMetaX"
            offsetYProperty: "playerMetaY"
            searchPrefix: "player-metadata-text"
            searchKeywords: "player метаданные исполнитель название трека альбом положение x y шрифт размер цвет"
            fontSizeMinimum: 8
            fontSizeMaximum: 48
        }
            SettingsRow {
                label: "Размер остальных строк"
                labelWidth: 210
                width: parent.width; height: 30; spacing: 8
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 3
                SettingsNumberField {
            id: metaSecondarySizeField
            width: 72
            height: 30
            value: Config.playerMetaSecondaryFontSize
            minimum: 8
            maximum: 48
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 72
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "playerMetaSecondaryFontSize"
            settingsObject: root.settings
            saveOnEdit: true
        }
            }
            SettingsRow {
                label: "Расстояние между строками"
                labelWidth: 210
                width: parent.width; height: 30; spacing: 8
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 3
                SettingsNumberField {
            id: metaSpacingField
            width: 72
            height: 30
            value: Config.playerMetaLineSpacing
            minimum: 0
            maximum: 100
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 72
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "playerMetaLineSpacing"
            settingsObject: root.settings
            saveOnEdit: true
        }
            }
            SettingsRow {
                label: "Внутренний отступ контейнера по X"
                labelWidth: 210
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 3
                width: parent.width
                height: 30
                spacing: 8
                SettingsNumberField {
            id: playerMetaXPadField
            width: 72
            height: 30
            value: Config.playerMetadataXPadding
            minimum: 0
            maximum: 100
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 72
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "playerMetadataXPadding"
            settingsObject: root.settings
            saveOnEdit: true
        }
            }
            SettingsRow {
                label: "Положение контейнера по Y"
                labelWidth: 210
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 3
                width: parent.width
                height: 30
                spacing: 8
                SettingsNumberField {
            id: playerMetaYField
            width: 72
            height: 30
            value: Config.playerMetadataY
            minimum: 0
            maximum: 100
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 72
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "playerMetadataY"
            settingsObject: root.settings
            saveOnEdit: true
        }
            }
            Row { width: parent.width; height: 30; spacing: 8
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 3
                SettingsCheckBox { id: boldArtistBox; width: 210; height: 30; text: "Жирный исполнитель"; checked: Config.playerBoldArtist; onToggled: { Config.playerBoldArtist=checked; settings.save() } }
            }
    }
    SettingsGroup {
        visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 4
        settingsSearchSubTabIndex: 4
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: [
            "playerPlayingIcon", "playerPlayingIconSize", "playerPlayingIconColor", "playerPlayingIconX", "playerPlayingIconY", "playerPlayingIconEnabled",
            "playerPausedIcon", "playerPausedIconSize", "playerPausedIconColor", "playerPausedIconX", "playerPausedIconY", "playerPausedIconEnabled",
            "playerNextIcon", "playerNextIconSize", "playerNextIconColor", "playerNextIconX", "playerNextIconY", "playerNextIconEnabled"
        ] })
        padding: 8
        contentSpacing: 6

        Text {
            visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 4
            text: "Иконки и управление"
            color: Config.settingsSubheading
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
        }
        Row {
            visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 4
            width: parent.width
            height: 24
            spacing: 4
            Text { width: 150; height: parent.height; text: ""; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10) }
            Text { width: 56; height: parent.height; text: "Иконка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter }
            Text { width: 48; height: parent.height; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter }
            Text { width: 104; height: parent.height; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter }
            Text { width: 42; height: parent.height; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter }
            Text { width: 42; height: parent.height; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter }
            Text { width: 30; height: parent.height; text: "Вкл."; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter }
        }
        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Воспроизведение"
            iconProperty: "playerPlayingIcon"
            sizeProperty: "playerPlayingIconSize"
            colorProperty: "playerPlayingIconColor"
            offsetXProperty: "playerPlayingIconX"
            offsetYProperty: "playerPlayingIconY"
            enabledProperty: "playerPlayingIconEnabled"
            targetObject: Config
            settingsObject: root.settings
            labelWidth: 150
            iconWidth: 56
            sizeWidth: 48
            colorWidth: 104
            offsetWidth: 42
            enabledWidth: 30
            columnSpacing: 4
            sizeMinimum: 8
            sizeMaximum: 64
            offsetMinimum: -100
            offsetMaximum: 100
            colorSearchLabel: "Цвет иконки воспроизведения"
            iconFallback: ""
            searchPrefix: "player-playing-icon"
            searchKeywords: "player плеер воспроизведение playing play control иконка"
        }
        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Пауза"
            iconProperty: "playerPausedIcon"
            sizeProperty: "playerPausedIconSize"
            colorProperty: "playerPausedIconColor"
            offsetXProperty: "playerPausedIconX"
            offsetYProperty: "playerPausedIconY"
            enabledProperty: "playerPausedIconEnabled"
            targetObject: Config
            settingsObject: root.settings
            labelWidth: 150
            iconWidth: 56
            sizeWidth: 48
            colorWidth: 104
            offsetWidth: 42
            enabledWidth: 30
            columnSpacing: 4
            sizeMinimum: 8
            sizeMaximum: 64
            offsetMinimum: -100
            offsetMaximum: 100
            colorSearchLabel: "Цвет иконки паузы"
            iconFallback: ""
            searchPrefix: "player-paused-icon"
            searchKeywords: "player плеер пауза paused pause control иконка"
        }
        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Следующий трек"
            iconProperty: "playerNextIcon"
            sizeProperty: "playerNextIconSize"
            colorProperty: "playerNextIconColor"
            offsetXProperty: "playerNextIconX"
            offsetYProperty: "playerNextIconY"
            enabledProperty: "playerNextIconEnabled"
            targetObject: Config
            settingsObject: root.settings
            labelWidth: 150
            iconWidth: 56
            sizeWidth: 48
            colorWidth: 104
            offsetWidth: 42
            enabledWidth: 30
            columnSpacing: 4
            sizeMinimum: 8
            sizeMaximum: 64
            offsetMinimum: -100
            offsetMaximum: 100
            colorSearchLabel: "Цвет иконки следующего трека"
            iconFallback: "󰒭"
            searchPrefix: "player-next-icon"
            searchKeywords: "player плеер следующий трек next control иконка"
        }
    }
    SettingsGroup {
                visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 5
settingsSearchSubTabIndex: 5
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["playerShowProgress", "playerProgressTrackHeight", "playerProgressTrackOffsetY", "playerProgressY"], nested: { colors: ["playerProgressFill", "playerProgressTrack"] } })
        padding: 8
        contentSpacing: 6

        Row { width: parent.width; height: 30; spacing: 8
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 5
                SettingsCheckBox { id: showProgressBox; width: 210; height: 30; text: "Показывать прогресс"; checked: Config.playerShowProgress; onToggled: { Config.playerShowProgress=checked; settings.save() } }
            }
        MorphGeometry {
            id: playerProgressOptionsMorph
            width: parent.width
            enabled: Config.playerShowProgress
            clip: true
            visible: Config.playerShowProgress || normalizedProgress > 0.001
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, playerProgressOptionsContent.implicitHeight)
            progress: Config.playerShowProgress ? 1 : 0
            animationDuration: Config.animationDuration(180, "appearance")
            animationEasing: Config.animationEasingType("ease-out", Config.playerShowProgress ? "enter" : "exit")

            Column {
                id: playerProgressOptionsContent
                width: parent.width
                spacing: 6

                Row {
                    visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 5
                    width: parent.width
                    height: 24
                    spacing: 8
                    Item { width: 210; height: 24 }
                    Text { width: 58; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    Text { width: 58; text: "Высота"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    Text { width: 58; text: "Смещение"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
                Row {
                    visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 5
                    width: parent.width
                    height: 30
                    spacing: 8
                    Item { width: 210; height: 30 }
                    SettingsNumberField {
                        compact: true
                        value: Config.playerProgressY
                        minimum: 0
                        maximum: 100
                        step: 1
                        fieldWidth: 72
                        onValueEdited: function(value) {
                            Config.playerProgressY = value
                            settings.save()
                        }
                    }
                    SettingsNumberField {
                        compact: true
                        value: Config.playerProgressTrackHeight
                        minimum: 1
                        maximum: 20
                        step: 1
                        fieldWidth: 72
                        onValueEdited: function(value) {
                            Config.playerProgressTrackHeight = value
                            settings.save()
                        }
                    }
                    SettingsNumberField {
                        compact: true
                        value: Config.playerProgressTrackOffsetY
                        minimum: -10
                        maximum: 20
                        step: 1
                        fieldWidth: 72
                        onValueEdited: function(value) {
                            Config.playerProgressTrackOffsetY = value
                            settings.save()
                        }
                    }
                }
                SettingsColorField {
                    width: parent.width
                    label: "Цвет дорожки"
                    value: String(Config.playerProgressTrack)
                    targetObject: Config
                    targetProperty: "playerProgressTrack"
                    settingsObject: root.settings
                    saveOnEdit: true
                    allowAlpha: true
                    allowTransparent: true
                    labelWidth: 210
                    fieldWidth: 120
                }
                SettingsColorField {
                    width: parent.width
                    label: "Цвет заполнения"
                    value: String(Config.playerProgressFill)
                    targetObject: Config
                    targetProperty: "playerProgressFill"
                    settingsObject: root.settings
                    saveOnEdit: true
                    allowAlpha: true
                    allowTransparent: true
                    labelWidth: 210
                    fieldWidth: 120
                }
            }
        }
    }
    SettingsGroup {
                visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 6
settingsSearchSubTabIndex: 6
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["playerCoverOpacity"], nested: { colors: ["playerOverlay"] } })
        padding: 8
        contentSpacing: 6

            SettingsRow {
                label: "Прозрачность обложки (0–1)"
                labelWidth: 210
                visible: host.currentPageId === "player" && host.currentPageSubTabIndex === 6
                width: parent.width
                height: 30
                spacing: 8
                SettingsNumberField {
                    id: playerCoverOpacityField
                    width: 72
                    height: 30
                    value: Config.playerCoverOpacity
                    minimum: 0
                    maximum: 1
                    step: 0.05
                    wheelStep: 0.05
                    decimals: 2
                    compact: true
                    fieldWidth: 72
                    fieldFontSize: 11
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    targetObject: Config
                    targetProperty: "playerCoverOpacity"
                    settingsObject: root.settings
                    saveOnEdit: true
                }
            }
    }
}
