import QtQuick
import QtQuick.Controls
import "../primitives"
import "../groups"
import "../../.."

// Shared home for system OSD controls and the optional notifications-style presentation.
Column {
    id: root
    property var host: null
    property var settings: Settings
    spacing: 8
    width: parent ? parent.width : 0
    visible: host && host.currentPageId === "osd"
    readonly property int selectedMode: host ? host.currentPageSubTabIndex : 0

    SettingsGroup {
        visible: root.visible && root.selectedMode === 0
        width: parent.width
        showFrame: true
        heading: "Компактное отображение громкости"
        changeKeys: ({ keys: ["volumeOsdCompactMode"] })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            id: volumeOsdCompactModeCheck
            width: parent.width
            height: 30
            text: "Компактный режим OSD громкости"
            checked: Config.volumeOsdCompactMode
            settingsSearchId: "volume-osd-compact-mode"
            settingsSearchLabel: "Компактный режим OSD громкости"
            settingsSearchKeywords: "osd компактный плотный размер отступы volume громкость"
            settingsSearchSubTabIndex: 0
            onToggled: { Config.volumeOsdCompactMode = checked; root.settings.save() }
            Connections { target: Config; function onVolumeOsdCompactModeChanged() { volumeOsdCompactModeCheck.checked = Config.volumeOsdCompactMode } }
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Уменьшает только OSD громкости."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }
    }

    SettingsGroup {
        visible: root.visible && root.selectedMode === 1
        width: parent.width
        showFrame: true
        heading: "Компактное отображение плеера"
        changeKeys: ({ keys: ["playerOsdCompactMode"] })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            id: playerOsdCompactModeCheck
            width: parent.width
            height: 30
            text: "Компактный режим OSD плеера"
            checked: Config.playerOsdCompactMode
            settingsSearchId: "player-osd-compact-mode"
            settingsSearchLabel: "Компактный режим OSD плеера"
            settingsSearchKeywords: "osd компактный плотный размер отступы player плеер media"
            settingsSearchSubTabIndex: 1
            onToggled: { Config.playerOsdCompactMode = checked; root.settings.save() }
            Connections { target: Config; function onPlayerOsdCompactModeChanged() { playerOsdCompactModeCheck.checked = Config.playerOsdCompactMode } }
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Уменьшает только OSD плеера."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }
    }

    SettingsGroup {
        visible: root.visible && root.selectedMode === 2
        width: parent.width
        showFrame: true
        heading: "Компактное отображение режима Не беспокоить"
        changeKeys: ({ keys: ["notificationsDndOsdCompactMode"] })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            id: notificationsDndOsdCompactModeCheck
            width: parent.width
            height: 30
            text: "Компактный режим OSD Не беспокоить"
            checked: Config.notificationsDndOsdCompactMode
            settingsSearchId: "notifications-dnd-osd-compact-mode"
            settingsSearchLabel: "Компактный режим OSD Не беспокоить"
            settingsSearchKeywords: "osd компактный плотный размер отступы dnd режим не беспокоить"
            settingsSearchSubTabIndex: 2
            onToggled: { Config.notificationsDndOsdCompactMode = checked; root.settings.save() }
            Connections { target: Config; function onNotificationsDndOsdCompactModeChanged() { notificationsDndOsdCompactModeCheck.checked = Config.notificationsDndOsdCompactMode } }
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Уменьшает только OSD режима Не беспокоить."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }
    }

    SettingsOsdTimeoutIndicatorGroup {
        host: root.host
        settings: root.settings
        configPrefix: "volumeOsd"
        subTabIndex: 0
        presentationDescription: "Эти настройки применяются только к OSD громкости."
        indicatorEnabled: Config.volumeOsdShowTimeoutIndicator
        indicatorColor: Config.volumeOsdTimeoutIndicatorColor
        indicatorStyle: Config.volumeOsdTimeoutIndicatorStyle
        indicatorDirection: Config.volumeOsdTimeoutIndicatorDirection
        backgroundMode: Config.volumeOsdTimeoutBackgroundMode
        backgroundDirection: Config.volumeOsdTimeoutBackgroundDirection
        onIndicatorEnabledEdited: value => { Config.volumeOsdShowTimeoutIndicator = value; root.settings.save() }
        onIndicatorColorEdited: value => { Config.volumeOsdTimeoutIndicatorColor = value; root.settings.save() }
        onIndicatorStyleEdited: value => { Config.volumeOsdTimeoutIndicatorStyle = value; root.settings.save() }
        onIndicatorDirectionEdited: value => { Config.volumeOsdTimeoutIndicatorDirection = value; root.settings.save() }
        onBackgroundModeEdited: value => { Config.volumeOsdTimeoutBackgroundMode = value; root.settings.save() }
        onBackgroundDirectionEdited: value => { Config.volumeOsdTimeoutBackgroundDirection = value; root.settings.save() }
    }

    SettingsOsdTimeoutIndicatorGroup {
        host: root.host
        settings: root.settings
        configPrefix: "playerOsd"
        subTabIndex: 1
        presentationDescription: "Эти настройки применяются только к OSD плеера."
        indicatorEnabled: Config.playerOsdShowTimeoutIndicator
        indicatorColor: Config.playerOsdTimeoutIndicatorColor
        indicatorStyle: Config.playerOsdTimeoutIndicatorStyle
        indicatorDirection: Config.playerOsdTimeoutIndicatorDirection
        backgroundMode: Config.playerOsdTimeoutBackgroundMode
        backgroundDirection: Config.playerOsdTimeoutBackgroundDirection
        onIndicatorEnabledEdited: value => { Config.playerOsdShowTimeoutIndicator = value; root.settings.save() }
        onIndicatorColorEdited: value => { Config.playerOsdTimeoutIndicatorColor = value; root.settings.save() }
        onIndicatorStyleEdited: value => { Config.playerOsdTimeoutIndicatorStyle = value; root.settings.save() }
        onIndicatorDirectionEdited: value => { Config.playerOsdTimeoutIndicatorDirection = value; root.settings.save() }
        onBackgroundModeEdited: value => { Config.playerOsdTimeoutBackgroundMode = value; root.settings.save() }
        onBackgroundDirectionEdited: value => { Config.playerOsdTimeoutBackgroundDirection = value; root.settings.save() }
    }

    SettingsOsdTimeoutIndicatorGroup {
        host: root.host
        settings: root.settings
        configPrefix: "notificationsDndOsd"
        subTabIndex: 2
        presentationDescription: "Эти настройки применяются только к OSD режима Не беспокоить."
        indicatorEnabled: Config.notificationsDndOsdShowTimeoutIndicator
        indicatorColor: Config.notificationsDndOsdTimeoutIndicatorColor
        indicatorStyle: Config.notificationsDndOsdTimeoutIndicatorStyle
        indicatorDirection: Config.notificationsDndOsdTimeoutIndicatorDirection
        backgroundMode: Config.notificationsDndOsdTimeoutBackgroundMode
        backgroundDirection: Config.notificationsDndOsdTimeoutBackgroundDirection
        onIndicatorEnabledEdited: value => { Config.notificationsDndOsdShowTimeoutIndicator = value; root.settings.save() }
        onIndicatorColorEdited: value => { Config.notificationsDndOsdTimeoutIndicatorColor = value; root.settings.save() }
        onIndicatorStyleEdited: value => { Config.notificationsDndOsdTimeoutIndicatorStyle = value; root.settings.save() }
        onIndicatorDirectionEdited: value => { Config.notificationsDndOsdTimeoutIndicatorDirection = value; root.settings.save() }
        onBackgroundModeEdited: value => { Config.notificationsDndOsdTimeoutBackgroundMode = value; root.settings.save() }
        onBackgroundDirectionEdited: value => { Config.notificationsDndOsdTimeoutBackgroundDirection = value; root.settings.save() }
    }

    SettingsGroup {
        visible: root.visible && root.selectedMode === 0
        width: parent.width
        showFrame: true
        heading: "Экранный индикатор громкости"
        changeKeys: ({ keys: ["volumeOsdIntegrateWithNotifications", "volumeOsdEnabled", "volumeOsdHideDelay", "volumeOsdAnimationDuration", "animationVolumeOsdMorphProfile"] })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            id: volumeOsdEnabledCheck
            width: parent.width
            height: 30
            text: "Показывать OSD при изменении громкости и Mute"
            checked: Config.volumeOsdEnabled
            settingsSearchId: "volume-osd-enabled"
            settingsSearchLabel: "Показывать экранный индикатор громкости"
            settingsSearchKeywords: "osd экранный индикатор всплывающий popup громкость mute без звука аппаратные клавиши"
            settingsSearchSubTabIndex: 0
            onToggled: { Config.volumeOsdEnabled = checked; root.settings.save() }
            Connections {
                target: Config
                function onVolumeOsdEnabledChanged() { volumeOsdEnabledCheck.checked = Config.volumeOsdEnabled }
            }
        }
        SettingsCheckBox {
            id: volumeOsdIntegrationCheck
            width: parent.width
            height: 30
            text: "Интегрировать OSD громкости с уведомлениями"
            checked: Config.volumeOsdIntegrateWithNotifications
            settingsSearchId: "volume-osd-notification-integration"
            settingsSearchLabel: "Интеграция OSD громкости с уведомлениями"
            settingsSearchKeywords: "volume громкость osd notifications карточка уведомления"
            settingsSearchSubTabIndex: 0
            onToggled: { Config.volumeOsdIntegrateWithNotifications = checked; root.settings.save() }
            Connections { target: Config; function onVolumeOsdIntegrateWithNotificationsChanged() { volumeOsdIntegrationCheck.checked = Config.volumeOsdIntegrateWithNotifications } }
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "При включении использует стиль карточек уведомлений и размещается рядом с их очередью. Отключение сохраняет отдельный экранный индикатор только для громкости."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Индикатор реагирует на изменения системного выхода PipeWire, в том числе на аппаратные клавиши и управление из виджета громкости. Он не зависит от видимости самого виджета."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "При смене USB-, Bluetooth- или HDMI-выхода OSD показывает название нового устройства. Если одновременно появляется второй индикатор Plasma, отключите системные OSD в «Системные настройки → Общее поведение → Разрешить Plasma показывать OSD-всплывающие окна»."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }
        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Время показа (мс)"
            labelWidth: 210
            SettingsNumberField {
                value: Config.volumeOsdHideDelay
                minimum: 250
                maximum: 10000
                step: 50
                wheelStep: 50
                labelWidth: 0
                fieldWidth: 100
                compact: true
                targetObject: Config
                targetProperty: "volumeOsdHideDelay"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }
    }
    SettingsOsdTransitionDirections {
        visible: root.visible && root.selectedMode === 0
        prefix: "volume-osd"
        configPrefix: "volumeOsd"
        searchSubTabIndex: 0
        showStyle: Config.volumeOsdShowAnimationStyle
        hideStyle: Config.volumeOsdHideAnimationStyle
        onShowStyleEdited: function(value) { Config.volumeOsdShowAnimationStyle = value; root.settings.save() }
        onHideStyleEdited: function(value) { Config.volumeOsdHideAnimationStyle = value; root.settings.save() }
    }

    SettingsAnimationGroup {
        visible: root.visible && root.selectedMode === 0
        width: root.width
        settings: root.settings
        heading: "Появление OSD громкости"
        detailsHeading: "Параметры анимации"
        changeKeys: ({ keys: ["animationVolumeOsdMorphProfile", "volumeOsdAnimationDuration", "volumeOsdShowAnimationStyle", "volumeOsdHideAnimationStyle"] })
        profile: Config.animationVolumeOsdMorphProfile
        duration: Config.volumeOsdAnimationDuration
        settingsSearchSubTabIndex: 0
        minimumDuration: 0
        maximumDuration: 1500
        durationStep: 10
        durationWheelStep: 10
        profileSearchId: "volume-osd-animation-profile"
        profileSearchLabel: "Профиль анимации OSD громкости"
        profileSearchKeywords: "osd popup громкость анимация кривая spatial expressive effects none"
        durationSearchId: "volume-osd-animation-duration"
        durationSearchLabel: "Длительность анимации OSD громкости"
        durationSearchKeywords: "osd popup громкость анимация длительность скорость"
        onDurationEdited: function(value) { Config.volumeOsdAnimationDuration = value; root.settings.save() }
        onProfileEdited: function(value) { Config.animationVolumeOsdMorphProfile = value; root.settings.save() }
    }

    SettingsGroup {
        visible: root.visible && root.selectedMode === 1
        width: parent.width
        showFrame: true
        heading: "Экранный индикатор плеера"
        changeKeys: ({ keys: ["playerOsdIntegrateWithNotifications", "playerOsdEnabled", "playerOsdHideDelay", "playerOsdAnimationDuration", "animationPlayerOsdMorphProfile", "playerOsdFallbackIcon", "playerOsdFallbackIconSize", "playerOsdFallbackIconColor", "playerOsdFallbackIconX", "playerOsdFallbackIconY", "playerOsdFallbackIconEnabled"] })
        padding: 8
        contentSpacing: 6
        SettingsCheckBox {
            id: playerOsdEnabledCheck
            width: parent.width
            height: 30
            text: "Показывать OSD при смене трека или плеера"
            checked: Config.playerOsdEnabled
            settingsSearchId: "player-osd-enabled"
            settingsSearchLabel: "Экранный индикатор плеера"
            settingsSearchKeywords: "osd media track title artist artwork album обложка исполнитель композиция музыка"
            settingsSearchSubTabIndex: 1
            onToggled: { Config.playerOsdEnabled = checked; root.settings.save() }
            Connections {
                target: Config
                function onPlayerOsdEnabledChanged() { playerOsdEnabledCheck.checked = Config.playerOsdEnabled }
            }
        }
        SettingsCheckBox {
            id: playerOsdIntegrationCheck
            width: parent.width
            height: 30
            text: "Интегрировать OSD плеера с уведомлениями"
            checked: Config.playerOsdIntegrateWithNotifications
            settingsSearchId: "player-osd-notification-integration"
            settingsSearchLabel: "Интеграция OSD плеера с уведомлениями"
            settingsSearchKeywords: "player плеер media osd notifications карточка уведомления"
            settingsSearchSubTabIndex: 1
            onToggled: { Config.playerOsdIntegrateWithNotifications = checked; root.settings.save() }
            Connections { target: Config; function onPlayerOsdIntegrateWithNotificationsChanged() { playerOsdIntegrationCheck.checked = Config.playerOsdIntegrateWithNotifications } }
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "При включении использует стиль карточек уведомлений и размещается рядом с их очередью. Отключение сохраняет отдельный экранный индикатор только для плеера."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Показывает обложку, название композиции, исполнителя и источник воспроизведения. Первый снимок при запуске не вызывает OSD; индикатор появляется при последующей смене трека или активного backend. Настройки Glyph применяются только когда обложка отсутствует."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
        }
        Row {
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
            sectionLabel: "Без обложки"
            iconProperty: "playerOsdFallbackIcon"
            sizeProperty: "playerOsdFallbackIconSize"
            colorProperty: "playerOsdFallbackIconColor"
            offsetXProperty: "playerOsdFallbackIconX"
            offsetYProperty: "playerOsdFallbackIconY"
            enabledProperty: "playerOsdFallbackIconEnabled"
            targetObject: Config
            settingsObject: root.settings
            labelWidth: 150
            iconWidth: 56
            sizeWidth: 48
            colorWidth: 104
            offsetWidth: 42
            enabledWidth: 30
            columnSpacing: 4
            sizeMinimum: 6
            sizeMaximum: 64
            offsetMinimum: -100
            offsetMaximum: 100
            colorFallback: Config.playerOsdIntegrateWithNotifications ? Config.text : Config.textMuted
            iconFallback: "\uF001"
            searchPrefix: "player-osd-fallback-icon"
            searchKeywords: "player плеер osd обложка artwork fallback иконка glyph значок музыка"
            iconSearchId: "player-osd-fallback-icon-glyph"
            colorSearchLabel: "Цвет запасной иконки OSD плеера"
        }
        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Время показа (мс)"
            labelWidth: 210
            SettingsNumberField {
                width: 100
                value: Config.playerOsdHideDelay
                minimum: 500
                maximum: 15000
                step: 100
                wheelStep: 100
                compact: true
                labelWidth: 0
                targetObject: Config
                targetProperty: "playerOsdHideDelay"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }
    }
    SettingsOsdTransitionDirections {
        visible: root.visible && root.selectedMode === 1
        prefix: "player-osd"
        configPrefix: "playerOsd"
        searchSubTabIndex: 1
        showStyle: Config.playerOsdShowAnimationStyle
        hideStyle: Config.playerOsdHideAnimationStyle
        onShowStyleEdited: function(value) { Config.playerOsdShowAnimationStyle = value; root.settings.save() }
        onHideStyleEdited: function(value) { Config.playerOsdHideAnimationStyle = value; root.settings.save() }
    }

    SettingsAnimationGroup {
        visible: root.visible && root.selectedMode === 1
        width: root.width
        settings: root.settings
        heading: "Появление OSD плеера"
        detailsHeading: "Параметры анимации"
        changeKeys: ({ keys: ["animationPlayerOsdMorphProfile", "playerOsdAnimationDuration", "playerOsdShowAnimationStyle", "playerOsdHideAnimationStyle"] })
        profile: Config.animationPlayerOsdMorphProfile
        duration: Config.playerOsdAnimationDuration
        settingsSearchSubTabIndex: 1
        minimumDuration: 0
        maximumDuration: 1500
        durationStep: 10
        durationWheelStep: 10
        profileSearchId: "player-osd-animation-profile"
        profileSearchLabel: "Профиль анимации OSD плеера"
        profileSearchKeywords: "osd media popup появление музыка анимация кривая none"
        durationSearchId: "player-osd-animation-duration"
        durationSearchLabel: "Длительность анимации OSD плеера"
        durationSearchKeywords: "osd media длительность скорость анимация"
        onDurationEdited: function(value) { Config.playerOsdAnimationDuration = value; root.settings.save() }
        onProfileEdited: function(value) { Config.animationPlayerOsdMorphProfile = value; root.settings.save() }
    }

    SettingsGroup {
        visible: root.visible && root.selectedMode === 2
        width: parent.width
        showFrame: true
        heading: "Экранный индикатор режима Не беспокоить"
        changeKeys: ({ keys: ["notificationsDndOsdIntegrateWithNotifications", "notificationsDndOsdEnabled", "notificationsDndOsdHideDelay", "notificationsDndOsdAnimationDuration", "animationNotificationsDndOsdMorphProfile"] })
        padding: 8
        contentSpacing: 6
        SettingsCheckBox {
            id: notificationsDndOsdEnabledCheck
            width: parent.width
            height: 30
            text: "Показывать OSD при включении и выключении DND"
            checked: Config.notificationsDndOsdEnabled
            settingsSearchId: "notifications-dnd-osd-enabled"
            settingsSearchLabel: "OSD режима Не беспокоить"
            settingsSearchKeywords: "экранный индикатор dnd do not disturb включение выключение уведомления popup всплывающий"
            settingsSearchSubTabIndex: 2
            onToggled: { Config.notificationsDndOsdEnabled = checked; root.settings.save() }
            Connections {
                target: Config
                function onNotificationsDndOsdEnabledChanged() { notificationsDndOsdEnabledCheck.checked = Config.notificationsDndOsdEnabled }
            }
        }
        SettingsCheckBox {
            id: notificationsDndOsdIntegrationCheck
            width: parent.width
            height: 30
            text: "Интегрировать OSD Не беспокоить с уведомлениями"
            checked: Config.notificationsDndOsdIntegrateWithNotifications
            settingsSearchId: "notifications-dnd-osd-notification-integration"
            settingsSearchLabel: "Интеграция OSD Не беспокоить с уведомлениями"
            settingsSearchKeywords: "dnd не беспокоить osd notifications карточка уведомления"
            settingsSearchSubTabIndex: 2
            onToggled: { Config.notificationsDndOsdIntegrateWithNotifications = checked; root.settings.save() }
            Connections { target: Config; function onNotificationsDndOsdIntegrateWithNotificationsChanged() { notificationsDndOsdIntegrationCheck.checked = Config.notificationsDndOsdIntegrateWithNotifications } }
        }
        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "При включении использует стиль карточек уведомлений и размещается рядом с их очередью. Отключение сохраняет отдельный экранный индикатор только для режима Не беспокоить."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }
        SettingsRow {
            visible: Config.notificationsDndOsdEnabled
            settingsSearchSubTabIndex: 2
            width: parent.width
            height: 30
            spacing: 8
            label: "Время показа OSD (мс)"
            labelWidth: 190
            SettingsNumberField {
                width: 100
                value: Config.notificationsDndOsdHideDelay
                settingsSearchId: "notifications-dnd-osd-hide-delay"
                settingsSearchLabel: "Время показа OSD режима Не беспокоить"
                settingsSearchKeywords: "dnd osd задержка время скрытие миллисекунды duration timeout"
                minimum: 500
                maximum: 10000
                step: 100
                wheelStep: 100
                compact: true
                labelWidth: 0
                targetObject: Config
                targetProperty: "notificationsDndOsdHideDelay"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }
    }
    SettingsOsdTransitionDirections {
        visible: root.visible && root.selectedMode === 2 && Config.notificationsDndOsdEnabled
        prefix: "notifications-dnd-osd"
        configPrefix: "notificationsDndOsd"
        searchSubTabIndex: 2
        showStyle: Config.notificationsDndOsdShowAnimationStyle
        hideStyle: Config.notificationsDndOsdHideAnimationStyle
        onShowStyleEdited: function(value) { Config.notificationsDndOsdShowAnimationStyle = value; root.settings.save() }
        onHideStyleEdited: function(value) { Config.notificationsDndOsdHideAnimationStyle = value; root.settings.save() }
    }

    SettingsAnimationGroup {
        visible: root.visible && root.selectedMode === 2 && Config.notificationsDndOsdEnabled
        width: root.width
        settings: root.settings
        heading: "Появление OSD режима Не беспокоить"
        detailsHeading: "Параметры анимации"
        settingsSearchSubTabIndex: 2
        profileSearchId: "notifications-dnd-osd-animation-profile"
        profileSearchLabel: "Профиль анимации OSD режима Не беспокоить"
        profileSearchKeywords: "dnd osd анимация кривая пространственная эффекты плавность"
        durationSearchId: "notifications-dnd-osd-animation-duration"
        durationSearchLabel: "Длительность анимации OSD режима Не беспокоить"
        durationSearchKeywords: "dnd osd анимация длительность миллисекунды скорость"
        changeKeys: ({ keys: ["animationNotificationsDndOsdMorphProfile", "notificationsDndOsdAnimationDuration", "notificationsDndOsdShowAnimationStyle", "notificationsDndOsdHideAnimationStyle"] })
        profile: Config.animationNotificationsDndOsdMorphProfile
        duration: Config.notificationsDndOsdAnimationDuration
        durationLabel: "Длительность (мс)"
        minimumDuration: 0
        maximumDuration: 1500
        durationStep: 10
        onDurationEdited: function(value) { Config.notificationsDndOsdAnimationDuration = Math.max(0, Math.min(1500, Math.round(Number(value) || 0))); root.settings.save() }
        onProfileEdited: function(value) { Config.animationNotificationsDndOsdMorphProfile = value; root.settings.save() }
    }
}
