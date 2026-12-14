import QtQuick
import "../../.."
import "../primitives"
import "../groups"

Column {
    id: root

    property var host
    property var settings: Settings

    visible: host && host.currentPageId === "network"
    width: parent ? parent.width : 0
    spacing: 10

    SettingsGroup {
        visible: host && host.currentPageId === "network" && host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["systemMonitorInterval", "networkPersistTotalsAcrossReboots"] })
        padding: 8
        contentSpacing: 6

        Text {
            text: "Обновление данных"
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            width: parent.width
        }

        SettingsRow {
            id: systemMonitorIntervalRow
            label: "Интервал обновления данных (мс)"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8

            SettingsNumberField {
                width: 100
                height: 30
                value: Config.systemMonitorInterval
                minimum: 200
                maximum: 10000
                step: 100
                wheelStep: 100
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config
                targetProperty: "systemMonitorInterval"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }

        SettingsCheckBox {
            id: networkPersistTotalsCheck
            width: parent.width
            height: 30
            text: "Сохранять общий трафик между перезагрузками ПК"
            settingsSearchId: "network-persist-totals"
            settingsSearchLabel: "Сохранять общий трафик между перезагрузками ПК"
            settingsSearchKeywords: "сеть трафик объём объем накопленный статистика сеанс перезагрузка компьютер сохранить хранить между запусками persist persistent totals reboot"
            settingsSearchSubTabIndex: 0
            accessibleLabel: settingsSearchLabel
            checked: Config.networkPersistTotalsAcrossReboots
            onToggled: {
                Config.networkPersistTotalsAcrossReboots = checked
                root.settings.save()
            }
            Connections {
                target: Config
                function onNetworkPersistTotalsAcrossRebootsChanged() {
                    networkPersistTotalsCheck.checked = Config.networkPersistTotalsAcrossReboots
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "По умолчанию общий объём считается только за текущую загрузку системы: он переживает перезапуск Quickshell, но сбрасывается после перезагрузки ПК. Включите эту опцию, чтобы сохранять накопленный объём между загрузками."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            targetItem: systemMonitorIntervalRow
            width: parent.width
            text: "Увеличение интервала снижает фоновую нагрузку. 2000 мс — рекомендуемое значение для обычного использования."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            width: parent.width
            text: "Скорость — изменение счётчиков интерфейсов за фактический интервал. Общий объём сохраняется между перезапусками оболочки; сохранение между перезагрузками ПК включается отдельной опцией выше. При первом запуске он инициализируется доступными текущими счётчиками; более раннюю историю восстановить нельзя. Счётчик интерфейса отражает системный трафик выбранных интерфейсов всех приложений и не обязан совпадать со статистикой сеанса отдельной программы. При сравнении с Transmission учитывайте, что здесь суммируются системные счётчики интерфейсов, а там — данные самого приложения; также должны совпадать периоды измерения. Размеры и скорости показаны в десятичных единицах KB/MB/GB/TB (1000 байт на KB; B означает байты). Команда scripts/diagnostics/network-interface-accounting показывает включённые и исключённые интерфейсы и отмечает, если маршрут по умолчанию идёт через исключённый интерфейс."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "network" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Показ"
        changeKeys: ({ keys: ["networksAlwaysVisible"] })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            id: networksAlwaysVisibleCheck
            width: parent.width
            height: 30
            text: "Показывать Networks всегда"
            checked: Config.networksAlwaysVisible
            onToggled: {
                Config.networksAlwaysVisible = checked
                settings.save()
            }
            Connections {
                target: Config
                function onNetworksAlwaysVisibleChanged() {
                    networksAlwaysVisibleCheck.checked = Config.networksAlwaysVisible
                }
            }
        }
    }

    SettingsGroup {
        id: networkRowOrderSettingsGroup
        visible: host && host.currentPageId === "network" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Порядок строк"
        changeKeys: ({ keys: ["networkUploadFirst"] })
        padding: 8
        contentSpacing: 6

        SettingsSortOrder {
            width: parent.width
            dropIndicatorHost: networkRowOrderSettingsGroup
            items: [
                { id: "upload", label: "Upload" },
                { id: "download", label: "Download" }
            ]
            orderIds: Config.networkUploadFirst ? ["upload", "download"] : ["download", "upload"]
            settingsSearchId: "network-row-order"
            settingsSearchLabel: "Порядок строк Upload и Download"
            settingsSearchKeywords: "сеть загрузка скачивание upload download порядок строки сортировка первая вторая"
            moveHandler: function(fromIndex, toIndex, nextOrderIds) {
                var currentOrder = Config.networkUploadFirst
                    ? ["upload", "download"] : ["download", "upload"]
                if (fromIndex < 0 || fromIndex >= currentOrder.length
                        || toIndex < 0 || toIndex >= currentOrder.length
                        || fromIndex === toIndex)
                    return
                var movedId = currentOrder.splice(fromIndex, 1)[0]
                currentOrder.splice(toIndex, 0, movedId)
                var uploadFirst = currentOrder[0] === "upload"
                if (Config.networkUploadFirst === uploadFirst)
                    return
                Config.networkUploadFirst = uploadFirst
                root.settings.save()
            }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "network" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Upload"
        changeKeys: ({ keys: [
            "networkShowUpload", "networkUploadIcon", "networkUploadIconSize", "networkUploadIconColor",
            "networkUploadIconX", "networkUploadIconY", "networkUploadIconEnabled",
            "networkUploadTextFont", "networkUploadTextFontSize", "networkUploadTextColor", "networkUploadTextX", "networkUploadTextY"
        ], nested: { colors: ["networkUpload"] } })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            width: parent.width
            height: 30
            text: "Показывать Upload"
            checked: Config.networkShowUpload
            onToggled: {
                Config.networkShowUpload = checked
                root.settings.save()
            }
        }

        Row {
            width: parent.width
            height: 18
            spacing: 4
            Text { width: 88; text: ""; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10) }
            Text { width: 58; text: "Иконка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 54; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 104; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 42; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 42; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 30; text: "Вкл."; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
        }

        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Иконка"
            iconProperty: "networkUploadIcon"
            sizeProperty: "networkUploadIconSize"
            colorProperty: "networkUploadIconColor"
            offsetXProperty: "networkUploadIconX"
            offsetYProperty: "networkUploadIconY"
            enabledProperty: "networkUploadIconEnabled"
            targetObject: Config
            settingsObject: root.settings
            labelWidth: 88
            iconWidth: 58
            sizeWidth: 54
            offsetWidth: 42
            enabledWidth: 30
            columnSpacing: 4
            sizeMinimum: 8
            sizeMaximum: 40
            offsetMinimum: -24
            offsetMaximum: 24
            colorFallback: Config.networkUpload
            colorLabel: "Цвет"
            colorSearchLabel: "Цвет иконки Upload"
            iconFallback: ""
            iconSearchId: "network-upload-icon"
            sizeSearchId: "network-upload-icon-size"
            colorSearchId: "network-upload-color"
            offsetXSearchId: "network-upload-icon-x"
            offsetYSearchId: "network-upload-icon-y"
            enabledSearchId: "network-upload-icon-enabled"
            searchPrefix: "network-upload"
            searchKeywords: "сеть network upload отправка иконка значок цвет размер положение смещение"
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "network" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Download"
        changeKeys: ({ keys: [
            "networkShowDownload", "networkDownloadIcon", "networkDownloadIconSize", "networkDownloadIconColor",
            "networkDownloadIconX", "networkDownloadIconY", "networkDownloadIconEnabled",
            "networkDownloadTextFont", "networkDownloadTextFontSize", "networkDownloadTextColor", "networkDownloadTextX", "networkDownloadTextY"
        ], nested: { colors: ["networkDownload"] } })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            width: parent.width
            height: 30
            text: "Показывать Download"
            checked: Config.networkShowDownload
            onToggled: {
                Config.networkShowDownload = checked
                root.settings.save()
            }
        }

        Row {
            width: parent.width
            height: 18
            spacing: 4
            Text { width: 88; text: ""; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10) }
            Text { width: 58; text: "Иконка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 54; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 104; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 42; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 42; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 30; text: "Вкл."; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
        }

        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Иконка"
            iconProperty: "networkDownloadIcon"
            sizeProperty: "networkDownloadIconSize"
            colorProperty: "networkDownloadIconColor"
            offsetXProperty: "networkDownloadIconX"
            offsetYProperty: "networkDownloadIconY"
            enabledProperty: "networkDownloadIconEnabled"
            targetObject: Config
            settingsObject: root.settings
            labelWidth: 88
            iconWidth: 58
            sizeWidth: 54
            offsetWidth: 42
            enabledWidth: 30
            columnSpacing: 4
            sizeMinimum: 8
            sizeMaximum: 40
            offsetMinimum: -24
            offsetMaximum: 24
            colorFallback: Config.networkDownload
            colorLabel: "Цвет"
            colorSearchLabel: "Цвет иконки Download"
            iconFallback: ""
            iconSearchId: "network-download-icon"
            sizeSearchId: "network-download-icon-size"
            colorSearchId: "network-download-color"
            offsetXSearchId: "network-download-icon-x"
            offsetYSearchId: "network-download-icon-y"
            enabledSearchId: "network-download-icon-enabled"
            searchPrefix: "network-download"
            searchKeywords: "сеть network download получение иконка значок цвет размер положение смещение"
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "network" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Расположение"
        changeKeys: ({ keys: ["networkSpacing", "networkTopPadding", "networkRightPadding"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            label: "Интервал строк"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField {
                width: 100
                height: 30
                value: Config.networkSpacing
                minimum: 0
                maximum: 20
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config
                targetProperty: "networkSpacing"
                settingsObject: root.settings
                saveOnEdit: true
                settingsSearchId: "network-spacing"
                settingsSearchLabel: "Интервал строк Network"
                settingsSearchKeywords: "сеть расстояние upload download строки spacing"
            }
        }

        SettingsRow {
            label: "Отступ сверху"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField {
                width: 100
                height: 30
                value: Config.networkTopPadding
                minimum: 0
                maximum: 40
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config
                targetProperty: "networkTopPadding"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }

        SettingsRow {
            label: "Отступ значений справа"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField {
                width: 100
                height: 30
                value: Config.networkRightPadding
                minimum: 0
                maximum: 40
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config
                targetProperty: "networkRightPadding"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "network" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Компоновка иконок"
        changeKeys: ({ keys: ["networkIconLeftPadding"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            label: "Отступ колонки слева"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField {
                width: 100
                height: 30
                value: Config.networkIconLeftPadding
                minimum: 0
                maximum: 40
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                targetObject: Config
                targetProperty: "networkIconLeftPadding"
                settingsObject: root.settings
                saveOnEdit: true
                settingsSearchId: "network-icon-column-padding"
                settingsSearchLabel: "Отступ колонки иконок слева"
                settingsSearchKeywords: "network сеть иконки колонка отступ слева положение"
            }
        }
    }

    SettingsTextGroup {
                visible: host && host.currentPageId === "network" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Текст"
        changeKeys: ({ keys: ["networkUploadTextFont", "networkUploadTextFontSize", "networkUploadTextColor", "networkUploadTextX", "networkUploadTextY", "networkDownloadTextFont", "networkDownloadTextFontSize", "networkDownloadTextColor", "networkDownloadTextX", "networkDownloadTextY"] })
        padding: 8
        contentSpacing: 6

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Иконка"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "networkUploadTextFont"
            fontSizeProperty: "networkUploadTextFontSize"
            colorProperty: "networkUploadTextColor"
            offsetXProperty: "networkUploadTextX"
            offsetYProperty: "networkUploadTextY"
            colorFallback: Config.networkUpload
            searchPrefix: "network-upload-text"
            searchKeywords: "network upload отправка отправлено скорость объём строка font size color x y"
            fontSizeMinimum: 8
            fontSizeMaximum: 32
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Иконка"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "networkDownloadTextFont"
            fontSizeProperty: "networkDownloadTextFontSize"
            colorProperty: "networkDownloadTextColor"
            offsetXProperty: "networkDownloadTextX"
            offsetYProperty: "networkDownloadTextY"
            colorFallback: Config.networkDownload
            searchPrefix: "network-download-text"
            searchKeywords: "network download получение скачивание получено скорость объём строка font size color x y"
            fontSizeMinimum: 8
            fontSizeMaximum: 32
        }
    }

    SettingsAnimationGroup {
        visible: root.host && root.host.currentPageId === "network" && root.host.currentPageSubTabIndex === 2
        width: root.width
        settings: root.settings
        heading: "Внутренние переходы Networks"
        changeKeys: ({ keys: ["animationNetworkMorphDuration", "animationNetworkMorphProfile"] })
        duration: Config.animationNetworkMorphDuration
        profile: Config.animationNetworkMorphProfile

        onDurationEdited: function(value) {
            Config.animationNetworkMorphDuration = value
            root.settings.save()
        }
        onProfileEdited: function(value) {
            Config.animationNetworkMorphProfile = value
            root.settings.save()
        }

        SettingsGroup {
            hideWhenDescriptionsHidden: true
            width: parent.width
            showFrame: true
            heading: "Что управляется"
            padding: 8
            contentSpacing: 4
            SettingsDescription {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Настройки влияют на появление и удаление строк подключений, перестройку списка и изменение высоты панели Networks. Анимация появления самого модуля остаётся независимой."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
            }
        }
    }

    SettingsGroup {
        visible: root.host && root.host.currentPageId === "network"
            && root.host.currentPageSubTabIndex === 2 && !Config.networksAlwaysVisible
        width: root.width
        showFrame: true
        heading: "Появление модуля"
        changeKeys: ({ keys: ["animationNetworkVisibilityStyle", "animationNetworkVisibilityProfile", "animationNetworkVisibilityDuration"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            label: "Стиль"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8

            SettingsComboBox {
                id: networkVisibilityStyleBox
                width: 180
                height: 30
                property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
                model: ["Нет", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]
                currentIndex: Math.max(0, values.indexOf(Config.animationNetworkVisibilityStyle))
                onItemChosen: function(index) {
                    if (index < 0 || index >= values.length) return
                    Config.animationNetworkVisibilityStyle = values[index]
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onAnimationNetworkVisibilityStyleChanged() {
                        networkVisibilityStyleBox.currentIndex = Math.max(0, networkVisibilityStyleBox.values.indexOf(Config.animationNetworkVisibilityStyle))
                    }
                }
                background: Rectangle {
                    color: "transparent"
                    border.color: (networkVisibilityStyleBox.activeFocus || networkVisibilityStyleBox.pointerHovered) ? Config.accent : Config.baseColor
                    border.width: (Config.inputBordersEnabled || networkVisibilityStyleBox.activeFocus) ? 1 : 0
                    radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
                }
                contentItem: Text {
                    text: networkVisibilityStyleBox.currentText
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(11)
                    verticalAlignment: Text.AlignVCenter
                    leftPadding: 8
                }
            }
        }

        SettingsAnimationCurveControl {
            profile: Config.animationNetworkVisibilityProfile
            searchId: "network-visibility-animation-curve"
            searchLabel: "CSS-кривая появления Networks"
            searchKeywords: "сеть networks модуль появление закрытие bezier"
            onProfileEdited: function(value) {
                Config.animationNetworkVisibilityProfile = value
                root.settings.save()
            }
        }

        SettingsRow {
            label: "Длительность (мс)"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8

            SettingsNumberField {
                width: 100
                height: 30
                value: Config.animationNetworkVisibilityDuration
                minimum: 0
                maximum: 5000
                step: 50
                wheelStep: 50
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config
                targetProperty: "animationNetworkVisibilityDuration"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }
    }
}
