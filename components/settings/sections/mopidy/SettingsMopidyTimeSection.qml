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

    visible: host && host.currentPageId === "mopidy" && host.currentPageSubTabIndex === 1

    SettingsTextGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        settings: root.settings
        heading: "Оформление времени очереди"
        settingsSearchSubTabIndex: 1
        changeKeys: ({ keys: ["mopidyQueueDurationAlignment", "mopidyQueueDurationColor", "mopidyQueueDurationFont", "mopidyQueueDurationFontSize", "mopidyQueueDurationMode", "mopidyQueueDurationX", "mopidyQueueDurationY", "mopidyShowQueueTotalDuration"] })

        SettingsCheckBox {
            id: showQueueTimeCheckBox
            width: parent.width
            height: 30
            text: "Показывать время очереди"
            checked: Config.mopidyShowQueueTotalDuration
            onClicked: { Config.mopidyShowQueueTotalDuration = checked; settings.save() }
            Connections { target: Config; function onMopidyShowQueueTotalDurationChanged() { showQueueTimeCheckBox.checked = Config.mopidyShowQueueTotalDuration } }
        }

        SettingsRow {
            label: "Отображать"
            controlSpacing: 8
            width: parent.width; height: 30; spacing: 8
            SettingsComboBox {
                id: queueDurationModeCombo
                width: 160; height: 30
                model: ["Общее", "Оставшееся"]
                currentIndex: Config.mopidyQueueDurationMode === "remaining" ? 1 : 0
                onItemChosen: function(index) { Config.mopidyQueueDurationMode = index === 1 ? "remaining" : "total"; settings.save() }
                Connections { target: Config; function onMopidyQueueDurationModeChanged() { queueDurationModeCombo.currentIndex = Config.mopidyQueueDurationMode === "remaining" ? 1 : 0 } }
            }
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Время очереди"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "mopidyQueueDurationFont"
            fontSizeProperty: "mopidyQueueDurationFontSize"
            colorProperty: "mopidyQueueDurationColor"
            offsetXProperty: "mopidyQueueDurationX"
            offsetYProperty: "mopidyQueueDurationY"
            colorFallback: "#aaaaaa"
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6
            fontSizeMaximum: 40
            offsetXMinimum: -2000
            offsetXMaximum: 2000
            offsetYMinimum: -20
            offsetYMaximum: 20
            searchPrefix: "mopidy-queue-duration-text"
            searchKeywords: "mopidy время очереди total remaining duration длительность положение x y шрифт размер цвет"
        }

        SettingsRow {
            label: "Выравнивание"
            controlSpacing: 8
            width: parent.width; height: 30; spacing: 8
            SettingsComboBox {
                id: queueDurationAlignmentCombo
                width: 140; height: 30
                model: ["Справа", "Слева"]
                currentIndex: Config.mopidyQueueDurationAlignment === "left" ? 1 : 0
                onItemChosen: function(index) {
                    Config.mopidyQueueDurationAlignment = index === 1 ? "left" : "right"
                    if (Config.mopidyQueueDurationAlignment === "left" && Config.mopidyQueueDurationX < 0)
                        Config.mopidyQueueDurationX = 0
                    settings.save()
                }
                Connections {
                    target: Config
                    function onMopidyQueueDurationAlignmentChanged() {
                        queueDurationAlignmentCombo.currentIndex = Config.mopidyQueueDurationAlignment === "left" ? 1 : 0
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: Config.mopidyQueueDurationAlignment === "left"
                ? "X — отступ от левого края панели (0 — у самого края)."
                : "X — горизонтальное смещение относительно блока кнопок."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["mopidyShowAlbumRemaining", "mopidyShowTrackRemaining"] })
        heading: "Время треков и альбомов"
        padding: 8
        contentSpacing: 6



            SettingsCheckBox {
                id: showTrackRemainingCheckBox
                width: parent.width; height: 30
                text: "Показывать оставшееся время трека"
                checked: Config.mopidyShowTrackRemaining
                onClicked: { Config.mopidyShowTrackRemaining = checked; settings.save() }
                Connections { target: Config; function onMopidyShowTrackRemainingChanged() { showTrackRemainingCheckBox.checked = Config.mopidyShowTrackRemaining } }
            }

            SettingsCheckBox {
                id: showAlbumRemainingCheckBox
                width: parent.width; height: 30
                text: "Показывать оставшееся время альбома"
                checked: Config.mopidyShowAlbumRemaining
                onClicked: { Config.mopidyShowAlbumRemaining = checked; settings.save() }
                Connections { target: Config; function onMopidyShowAlbumRemainingChanged() { showAlbumRemainingCheckBox.checked = Config.mopidyShowAlbumRemaining } }
            }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["mopidyArtistBold", "mopidyArtistItalic", "mopidyTrackArtistDisplayMode", "mopidyTrackArtistGap", "mopidyTrackArtistSeparator", "mopidyTrackRowHeight"] })
        heading: "Название и исполнитель"
        padding: 8
        contentSpacing: 6



            SettingsRow {
                label: "Режим отображения"
                controlSpacing: 8
                width: parent.width
                height: 30
                spacing: 8

                SettingsComboBox {
                    id: trackArtistDisplayModeCombo
                    width: 250
                    height: 30
                    model: ["В две строки", "В одну строку (исполнитель + разделитель + название)"]
                    currentIndex: Config.mopidyTrackArtistDisplayMode === "one-line" ? 1 : 0
                    onItemChosen: function(index) {
                        Config.mopidyTrackArtistDisplayMode = index === 1 ? "one-line" : "two-lines"
                        settings.save()
                    }
                    Connections {
                        target: Config
                        function onMopidyTrackArtistDisplayModeChanged() {
                            trackArtistDisplayModeCombo.currentIndex = Config.mopidyTrackArtistDisplayMode === "one-line" ? 1 : 0
                        }
                    }
                }
            }

            SettingsRow {
                visible: Config.mopidyTrackArtistDisplayMode === "two-lines"
                label: "Отступ между названием и исполнителем"
                controlSpacing: 8
                width: parent.width; height: 30; spacing: 8

                SettingsNumberField {
                    width: 72; height: 30
                    value: Config.mopidyTrackArtistGap
                    minimum: 0; maximum: 8; step: 1; wheelStep: 1; decimals: 0
                    compact: true; fieldWidth: 72; fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    targetObject: Config; targetProperty: "mopidyTrackArtistGap"
                    settingsObject: root.settings; saveOnEdit: true
                }
                Text {
                    text: "px"
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                }
            }

            SettingsRow {
                label: "Высота строки списка"
                controlSpacing: 8
                width: parent.width; height: 30; spacing: 8

                SettingsNumberField {
                    width: 72; height: 30
                    value: Config.mopidyTrackRowHeight
                    minimum: 30; maximum: 80; step: 1; wheelStep: 1; decimals: 0
                    compact: true; fieldWidth: 72; fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    targetObject: Config; targetProperty: "mopidyTrackRowHeight"
                    settingsObject: root.settings; saveOnEdit: true
                }
                Text {
                    text: "px"
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                }
            }

            SettingsRow {
                label: "Разделитель в одну строку"
                controlSpacing: 8
                width: parent.width; height: 30; spacing: 8

                SettingsTextField {
                    id: trackArtistSeparatorField
                    width: 160; height: 30
                    text: Config.mopidyTrackArtistSeparator
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(11)
                    activeFocusOnTab: true
                    onEditingFinished: function() {
                        Config.mopidyTrackArtistSeparator = trackArtistSeparatorField.text
                        settings.save()
                    }
                    Connections {
                        target: Config
                        function onMopidyTrackArtistSeparatorChanged() {
                            trackArtistSeparatorField.text = Config.mopidyTrackArtistSeparator
                        }
                    }
                }
            }

            SettingsCheckBox {
                id: artistBoldCheckBox
                width: parent.width; height: 28
                text: "Исполнитель жирным"
                checked: Config.mopidyArtistBold
                onClicked: { Config.mopidyArtistBold = checked; settings.save() }
                Connections { target: Config; function onMopidyArtistBoldChanged() { artistBoldCheckBox.checked = Config.mopidyArtistBold } }
            }

            SettingsCheckBox {
                id: artistItalicCheckBox
                width: parent.width; height: 28
                text: "Исполнитель курсивом"
                checked: Config.mopidyArtistItalic
                onClicked: { Config.mopidyArtistItalic = checked; settings.save() }
                Connections { target: Config; function onMopidyArtistItalicChanged() { artistItalicCheckBox.checked = Config.mopidyArtistItalic } }
            }
    }

    SettingsTextGroup {
        visible: host && host.currentPageId === "mopidy"
        width: parent.width
        settings: root.settings
        heading: "Оформление текста очереди и библиотеки"
        settingsSearchSubTabIndex: 1
        changeKeys: ({ keys: [
            "mopidyAlbumFont", "mopidyAlbumFontSize", "mopidyAlbumColor", "mopidyAlbumX", "mopidyAlbumY",
            "mopidyTrackFont", "mopidyTrackFontSize", "mopidyTrackColor", "mopidyTrackX", "mopidyTrackY",
            "mopidyArtistFont", "mopidyArtistFontSize", "mopidyArtistColor", "mopidyArtistX", "mopidyArtistY",
            "mopidyDurationFont", "mopidyDurationFontSize", "mopidyDurationColor", "mopidyDurationX", "mopidyDurationY"
        ] })

        SettingsDescription {
            width: parent.width
            text: "Эти стили используются в очереди, библиотеке, поиске и списке плейлистов. Пустой цвет сохраняет исходное тематическое выделение; X/Y перемещают сам текст, не меняя высоту строки."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Альбом / папка"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "mopidyAlbumFont"
            fontSizeProperty: "mopidyAlbumFontSize"
            colorProperty: "mopidyAlbumColor"
            offsetXProperty: "mopidyAlbumX"
            offsetYProperty: "mopidyAlbumY"
            colorFallback: Config.accent
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 40
            searchPrefix: "mopidy-album-text"
            searchKeywords: "mopidy альбом папка playlist album folder положение x y шрифт размер цвет"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Название трека"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "mopidyTrackFont"
            fontSizeProperty: "mopidyTrackFontSize"
            colorProperty: "mopidyTrackColor"
            offsetXProperty: "mopidyTrackX"
            offsetYProperty: "mopidyTrackY"
            colorFallback: Config.text
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 40
            searchPrefix: "mopidy-track-text"
            searchKeywords: "mopidy название трека track title положение x y шрифт размер цвет"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Исполнитель"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "mopidyArtistFont"
            fontSizeProperty: "mopidyArtistFontSize"
            colorProperty: "mopidyArtistColor"
            offsetXProperty: "mopidyArtistX"
            offsetYProperty: "mopidyArtistY"
            colorFallback: Config.textMuted
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 40
            searchPrefix: "mopidy-artist-text"
            searchKeywords: "mopidy исполнитель artist metadata положение x y шрифт размер цвет"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Длительность"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "mopidyDurationFont"
            fontSizeProperty: "mopidyDurationFontSize"
            colorProperty: "mopidyDurationColor"
            offsetXProperty: "mopidyDurationX"
            offsetYProperty: "mopidyDurationY"
            colorFallback: Config.textMuted
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 40
            searchPrefix: "mopidy-duration-text"
            searchKeywords: "mopidy длительность duration time положение x y шрифт размер цвет"
        }
    }

}
