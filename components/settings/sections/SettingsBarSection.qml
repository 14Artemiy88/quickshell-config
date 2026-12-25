import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../groups"
import "../../primitives"
import "../../../js/bar/BarSettings.js" as BarSettings

// Dedicated top-level settings page for the informational Bar.
// Each provider's options are shown only while its indicator is enabled.
Column {
    id: root

    property var host: null
    property var settings
    readonly property var barOptions: BarSettings.normalize(settings ? settings.barSettings : null)
    readonly property var availableKeyboardLayouts: BarStatus.keyboardLayouts || []
    readonly property var keyboardIconVariants: root.availableKeyboardLayouts.map(function(layout) {
        var code = String(layout.code || "")
        var label = String(layout.label || code).toUpperCase()
        return ({
            key: String(layout.key || code),
            label: String(layout.name || code) + " · " + label
        })
    })

    visible: host && host.currentPageId === "bar"
    width: parent ? parent.width : 0
    spacing: 10

    function setKeyboardGlyph(layoutKey, glyph) {
        if (!root.settings) return
        var next = BarSettings.withKeyboardIcon(root.settings.barSettings, layoutKey, glyph)
        root.settings.setBarSetting("keyboardIcons", next.keyboardIcons, false)
    }

    function setKeyboardGlyphFont(layoutKey, fontFamily) {
        if (!root.settings) return
        var next = BarSettings.withKeyboardIconFont(root.settings.barSettings, layoutKey, fontFamily)
        root.settings.setBarSetting("keyboardIconFonts", next.keyboardIconFonts, false)
    }

    // Reusable primitive editors work with ordinary named properties. This
    // target mirrors the nested Bar profile map and writes every edit back to
    // that map, so icon/text styles stay inside the page's independent Save/Reset scope.
    QtObject {
        id: barStyleTarget
        property bool syncing: false

        property var keyboardIcons: ({})
        property var keyboardIconFonts: ({})
        property int keyboardIconSize: 12
        property string keyboardIconColor: ""
        property int keyboardIconX: 0
        property int keyboardIconY: 0

        property string updatesIcon: "↑"
        property bool updatesIconEnabled: true
        property int updatesIconSize: 15
        property string updatesIconColor: ""
        property int updatesIconX: 0
        property int updatesIconY: 0

        property string gmailIcon: "✉"
        property bool gmailIconEnabled: true
        property int gmailIconSize: 13
        property string gmailIconColor: ""
        property int gmailIconX: 0
        property int gmailIconY: 0

        property string gmailCountFont: ""
        property int gmailCountFontSize: 11
        property string gmailCountTextColor: ""
        property int gmailCountTextX: 0
        property int gmailCountTextY: 0

        function write(name, value) {
            if (syncing || !root.settings || typeof root.settings.setBarSetting !== "function") return
            root.settings.setBarSetting(name, value, false)
        }

        function syncFromSettings() {
            if (!root.settings) return
            var options = BarSettings.normalize(root.settings.barSettings)
            syncing = true
            keyboardIcons = Object.assign({}, options.keyboardIcons || {})
            keyboardIconFonts = Object.assign({}, options.keyboardIconFonts || {})
            keyboardIconSize = options.keyboardIconSize
            keyboardIconColor = options.keyboardIconColor
            keyboardIconX = options.keyboardIconX
            keyboardIconY = options.keyboardIconY
            updatesIcon = options.updatesIcon
            updatesIconEnabled = options.updatesIconEnabled
            updatesIconSize = options.updatesIconSize
            updatesIconColor = options.updatesIconColor
            updatesIconX = options.updatesIconX
            updatesIconY = options.updatesIconY
            gmailIcon = options.gmailIcon
            gmailIconEnabled = options.gmailIconEnabled
            gmailIconSize = options.gmailIconSize
            gmailIconColor = options.gmailIconColor
            gmailIconX = options.gmailIconX
            gmailIconY = options.gmailIconY
            gmailCountFont = options.gmailCountFont
            gmailCountFontSize = options.gmailCountFontSize
            gmailCountTextColor = options.gmailCountTextColor
            gmailCountTextX = options.gmailCountTextX
            gmailCountTextY = options.gmailCountTextY
            syncing = false
        }

        onKeyboardIconsChanged: write("keyboardIcons", keyboardIcons)
        onKeyboardIconFontsChanged: write("keyboardIconFonts", keyboardIconFonts)
        onKeyboardIconSizeChanged: write("keyboardIconSize", keyboardIconSize)
        onKeyboardIconColorChanged: write("keyboardIconColor", keyboardIconColor)
        onKeyboardIconXChanged: write("keyboardIconX", keyboardIconX)
        onKeyboardIconYChanged: write("keyboardIconY", keyboardIconY)
        onUpdatesIconChanged: write("updatesIcon", updatesIcon)
        onUpdatesIconEnabledChanged: write("updatesIconEnabled", updatesIconEnabled)
        onUpdatesIconSizeChanged: write("updatesIconSize", updatesIconSize)
        onUpdatesIconColorChanged: write("updatesIconColor", updatesIconColor)
        onUpdatesIconXChanged: write("updatesIconX", updatesIconX)
        onUpdatesIconYChanged: write("updatesIconY", updatesIconY)
        onGmailIconChanged: write("gmailIcon", gmailIcon)
        onGmailIconEnabledChanged: write("gmailIconEnabled", gmailIconEnabled)
        onGmailIconSizeChanged: write("gmailIconSize", gmailIconSize)
        onGmailIconColorChanged: write("gmailIconColor", gmailIconColor)
        onGmailIconXChanged: write("gmailIconX", gmailIconX)
        onGmailIconYChanged: write("gmailIconY", gmailIconY)
        onGmailCountFontChanged: write("gmailCountFont", gmailCountFont)
        onGmailCountFontSizeChanged: write("gmailCountFontSize", gmailCountFontSize)
        onGmailCountTextColorChanged: write("gmailCountTextColor", gmailCountTextColor)
        onGmailCountTextXChanged: write("gmailCountTextX", gmailCountTextX)
        onGmailCountTextYChanged: write("gmailCountTextY", gmailCountTextY)

        Component.onCompleted: syncFromSettings()
    }

    Connections {
        target: root.settings
        ignoreUnknownSignals: true
        function onBarSettingsChanged() { barStyleTarget.syncFromSettings() }
        function onProfilesRevisionChanged() { barStyleTarget.syncFromSettings() }
    }

    SettingsGroup {
        width: parent.width
        showFrame: true
        heading: "Расположение"
        padding: 10
        contentSpacing: 5
        changeKeys: ({ keys: ["barSettings"] })

        SettingsRow {
            width: parent.width
            height: 30
            label: "Ориентация"
            labelWidth: 150
            SettingsComboBox {
                width: 180
                height: 30
                model: ["Горизонтальная", "Вертикальная"]
                currentIndex: root.barOptions.orientation === "vertical" ? 1 : 0
                settingsSearchId: "bar-orientation"
                settingsSearchLabel: "Ориентация Bar"
                settingsSearchKeywords: "bar горизонтальная вертикальная расположение direction orientation"
                onItemChosen: function(index) {
                    if (index === 0) root.settings.setBarSetting("orientation", "horizontal", false)
                    else if (index === 1) root.settings.setBarSetting("orientation", "vertical", false)
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: root.barOptions.orientation === "vertical"
                ? "Виджеты располагаются сверху вниз, список приложений становится вертикальным. В разделе Модули Width задаёт максимальную длину панели, Height — минимальную толщину: панель может расшириться под самый широкий виджет."
                : "Виджеты располагаются слева направо, список приложений отображается в одну строку. Width задаёт максимальную длину панели, Height — её толщину."
        }
    }

    SettingsGroup {
        id: barWidgetOrderGroup
        width: parent.width
        showFrame: true
        heading: "Порядок виджетов"
        padding: 8
        contentSpacing: 6
        changeKeys: ({ keys: ["barSettings"] })

        SettingsDescription {
            width: parent.width
            text: root.barOptions.orientation === "vertical"
                ? "Порядок сверху вниз. Перетащи элементы за маркер, чтобы изменить их положение в Bar. Скрытые элементы сохраняют выбранное место."
                : "Порядок слева направо. Перетащи элементы за маркер, чтобы изменить их положение в Bar. Скрытые элементы сохраняют выбранное место."
        }

        SettingsSortOrder {
            width: parent.width
            dropIndicatorHost: barWidgetOrderGroup
            items: [
                { id: "applications", label: "Запущенные приложения" },
                { id: "keyboard", label: "Раскладка клавиатуры" },
                { id: "updates", label: "Доступные обновления" },
                { id: "gmail", label: "Gmail" }
            ]
            orderIds: root.barOptions.widgetOrder
            settingsSearchId: "bar-widget-order"
            settingsSearchLabel: "Порядок виджетов Bar"
            settingsSearchKeywords: "bar панель порядок слева направо перетаскивание приложения клавиатура обновления gmail"
            onReordered: function(nextOrderIds) {
                if (root.settings && typeof root.settings.setBarSetting === "function")
                    root.settings.setBarSetting("widgetOrder", nextOrderIds.slice(0), false)
            }
        }
    }

    SettingsGroup {
        width: parent.width
        showFrame: true
        heading: "Индикаторы"
        padding: 10
        contentSpacing: 5
        changeKeys: ({ keys: ["barSettings"] })

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Запущенные приложения"
            checked: settings.barSettings.showApplications !== false
            settingsSearchId: "bar-show-applications"
            settingsSearchLabel: "Запущенные приложения"
            settingsSearchKeywords: "bar приложения иконки окна tasks applications"
            onToggled: settings.setBarSetting("showApplications", checked)
        }
        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Раскладка клавиатуры"
            checked: settings.barSettings.showKeyboardLayout !== false
            settingsSearchId: "bar-keyboard-layout"
            settingsSearchLabel: "Раскладка клавиатуры"
            settingsSearchKeywords: "bar язык ввода ru en keyboard layout kde"
            onToggled: settings.setBarSetting("showKeyboardLayout", checked)
        }
        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Доступные обновления"
            checked: settings.barSettings.showUpdates !== false
            settingsSearchId: "bar-updates"
            settingsSearchLabel: "Доступные обновления"
            settingsSearchKeywords: "bar packagekit arch checkupdates packages"
            onToggled: settings.setBarSetting("showUpdates", checked)
        }
        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Непрочитанные сообщения Gmail"
            checked: settings.barSettings.showGmail !== false
            settingsSearchId: "bar-gmail"
            settingsSearchLabel: "Непрочитанные сообщения Gmail"
            settingsSearchKeywords: "bar gmail mail unread почта письма"
            onToggled: settings.setBarSetting("showGmail", checked)
        }
    }

    MorphGeometry {
        id: barApplicationsSettingsMorph
        width: parent.width
        clip: true
        opacity: normalizedProgress
        visible: root.barOptions.showApplications !== false || normalizedProgress > 0.001
        fromGeometry: Qt.rect(0, 0, parent.width, 0)
        toGeometry: Qt.rect(0, 0, parent.width, barApplicationsSettingsGroup.implicitHeight)
        progress: root.barOptions.showApplications !== false ? 1 : 0
        animationDuration: Config.animationDuration(180, "appearance")
        animationEasing: Config.animationEasingType("ease-out", root.barOptions.showApplications !== false ? "enter" : "exit")

        SettingsGroup {
            id: barApplicationsSettingsGroup
            width: parent.width
            showFrame: true
            heading: "Список приложений"
            padding: 10
            contentSpacing: 5
            changeKeys: ({ keys: ["barSettings"] })

            SettingsCheckBox {
                width: parent.width
                height: 28
                text: "Показывать свёрнутые окна"
                checked: settings.barSettings.showMinimized !== false
                settingsSearchId: "bar-show-minimized"
                settingsSearchLabel: "Показывать свёрнутые окна"
                settingsSearchKeywords: "bar filterMinimized filterHidden свернутые скрытые окна minimized hidden"
                onToggled: settings.setBarSetting("showMinimized", checked)
            }
            SettingsDescription {
                width: parent.width
                text: "В KDE Wayland KWin использует одно состояние для свёрнутых и скрытых окон. Поэтому этот параметр управляет обоими фильтрами списка приложений."
            }
            SettingsCheckBox {
                width: parent.width
                height: 28
                text: "Группировать окна одного приложения"
                checked: settings.barSettings.groupApplications !== false
                settingsSearchId: "bar-group-applications"
                settingsSearchLabel: "Группировать окна одного приложения"
                settingsSearchKeywords: "bar group applications окна группировка app"
                onToggled: settings.setBarSetting("groupApplications", checked)
            }
            SettingsCheckBox {
                width: parent.width
                height: 28
                text: "Показывать количество окон"
                checked: settings.barSettings.showWindowCount !== false
                enabled: settings.barSettings.groupApplications !== false
                settingsSearchId: "bar-window-count"
                settingsSearchLabel: "Показывать количество окон"
                settingsSearchKeywords: "bar windows count счетчик количество"
                onToggled: settings.setBarSetting("showWindowCount", checked)
            }
            SettingsCheckBox {
                width: parent.width
                height: 28
                text: "Выделять активное приложение"
                checked: settings.barSettings.showActiveIndicator !== false
                settingsSearchId: "bar-active-indicator"
                settingsSearchLabel: "Выделять активное приложение"
                settingsSearchKeywords: "bar active focus активное приложение фокус подчёркивание"
                onToggled: settings.setBarSetting("showActiveIndicator", checked)
            }
        }
    }

    MorphGeometry {
        id: barKeyboardSettingsMorph
        width: parent.width
        clip: true
        opacity: normalizedProgress
        visible: root.barOptions.showKeyboardLayout !== false || normalizedProgress > 0.001
        fromGeometry: Qt.rect(0, 0, parent.width, 0)
        toGeometry: Qt.rect(0, 0, parent.width, barKeyboardSettingsGroup.implicitHeight)
        progress: root.barOptions.showKeyboardLayout !== false ? 1 : 0
        animationDuration: Config.animationDuration(180, "appearance")
        animationEasing: Config.animationEasingType("ease-out", root.barOptions.showKeyboardLayout !== false ? "enter" : "exit")

        SettingsGroup {
            id: barKeyboardSettingsGroup
            width: parent.width
            showFrame: true
            heading: "Раскладка клавиатуры"
            padding: 10
            contentSpacing: 6
            changeKeys: ({ keys: ["barSettings"] })

            SettingsDescription {
                width: parent.width
                text: "Список раскладок берётся из KDE. Для каждой можно настроить Glyph и его шрифт; пустое значение использует стандартное обозначение и системный шрифт."
            }

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Обозначения раскладок"
                iconVariants: root.keyboardIconVariants
                iconVariantLabelWidth: 220
                iconVariantFontWidth: 176
                iconVariantColumnSpacing: 6
                iconVariantValueReader: function(variant) {
                    return BarSettings.keyboardGlyph(root.barOptions, variant.key, String(variant.label || "").split(" · ").pop())
                }
                iconVariantValueWriter: function(variant, glyph) {
                    root.setKeyboardGlyph(variant.key, glyph)
                }
                fontVariantValueReader: function(variant) {
                    return BarSettings.keyboardGlyphFont(root.barOptions, variant.key)
                }
                fontVariantValueWriter: function(variant, fontFamily) {
                    root.setKeyboardGlyphFont(variant.key, fontFamily)
                }
                sizeProperty: "keyboardIconSize"
                colorProperty: "keyboardIconColor"
                offsetXProperty: "keyboardIconX"
                offsetYProperty: "keyboardIconY"
                targetObject: barStyleTarget
                settingsObject: root.settings
                saveOnEdit: false
                labelWidth: 142
                sizeWidth: 48
                colorWidth: 104
                offsetWidth: 40
                columnSpacing: 4
                sizeMinimum: 6
                sizeMaximum: 32
                offsetMinimum: -10
                offsetMaximum: 10
                colorFallback: Config.text
                searchPrefix: "bar-keyboard-icon-style"
                searchKeywords: "bar keyboard раскладка значок glyph icon size color offset"
            }

            SettingsDescription {
                width: parent.width
                visible: root.availableKeyboardLayouts.length === 0
                text: "Пока не удалось получить список раскладок KDE. Он появится после следующего успешного опроса."
            }

        }
    }

    MorphGeometry {
        id: barUpdatesSettingsMorph
        width: parent.width
        clip: true
        opacity: normalizedProgress
        visible: root.barOptions.showUpdates !== false || normalizedProgress > 0.001
        fromGeometry: Qt.rect(0, 0, parent.width, 0)
        toGeometry: Qt.rect(0, 0, parent.width, barUpdatesSettingsGroup.implicitHeight)
        progress: root.barOptions.showUpdates !== false ? 1 : 0
        animationDuration: Config.animationDuration(180, "appearance")
        animationEasing: Config.animationEasingType("ease-out", root.barOptions.showUpdates !== false ? "enter" : "exit")

        SettingsGroup {
            id: barUpdatesSettingsGroup
            width: parent.width
            showFrame: true
            heading: "Доступные обновления"
            padding: 10
            contentSpacing: 6
            changeKeys: ({ keys: ["barSettings"] })

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Иконка индикатора"
                iconProperty: "updatesIcon"
                sizeProperty: "updatesIconSize"
                colorProperty: "updatesIconColor"
                offsetXProperty: "updatesIconX"
                offsetYProperty: "updatesIconY"
                enabledProperty: "updatesIconEnabled"
                targetObject: barStyleTarget
                settingsObject: root.settings
                saveOnEdit: false
                labelWidth: 142
                iconWidth: 58
                sizeWidth: 48
                colorWidth: 104
                offsetWidth: 40
                enabledWidth: 30
                columnSpacing: 4
                sizeMinimum: 6
                sizeMaximum: 32
                offsetMinimum: -10
                offsetMaximum: 10
                colorFallback: Config.accent
                iconFallback: "↑"
                searchPrefix: "bar-updates-icon"
                searchKeywords: "bar updates обновления пакеты доступные значок иконка glyph"
            }
        }
    }

    MorphGeometry {
        id: barGmailSettingsMorph
        width: parent.width
        clip: true
        opacity: normalizedProgress
        visible: root.barOptions.showGmail !== false || normalizedProgress > 0.001
        fromGeometry: Qt.rect(0, 0, parent.width, 0)
        toGeometry: Qt.rect(0, 0, parent.width, barGmailSettingsGroup.implicitHeight)
        progress: root.barOptions.showGmail !== false ? 1 : 0
        animationDuration: Config.animationDuration(180, "appearance")
        animationEasing: Config.animationEasingType("ease-out", root.barOptions.showGmail !== false ? "enter" : "exit")

        SettingsGroup {
            id: barGmailSettingsGroup
            width: parent.width
            showFrame: true
            heading: "Gmail"
            padding: 10
            contentSpacing: 6
            changeKeys: ({ keys: ["barSettings"] })

            SettingsIconStyleEditor {
                width: parent.width
                sectionLabel: "Иконка Gmail"
                iconProperty: "gmailIcon"
                sizeProperty: "gmailIconSize"
                colorProperty: "gmailIconColor"
                offsetXProperty: "gmailIconX"
                offsetYProperty: "gmailIconY"
                enabledProperty: "gmailIconEnabled"
                targetObject: barStyleTarget
                settingsObject: root.settings
                saveOnEdit: false
                labelWidth: 142
                iconWidth: 58
                sizeWidth: 48
                colorWidth: 104
                offsetWidth: 40
                enabledWidth: 30
                columnSpacing: 4
                sizeMinimum: 6
                sizeMaximum: 32
                offsetMinimum: -10
                offsetMaximum: 10
                colorFallback: Config.text
                iconFallback: "✉"
                searchPrefix: "bar-gmail-icon"
                searchKeywords: "bar gmail mail почта значок иконка glyph"
            }

            SettingsTextGroup {
                width: parent.width
                settings: root.settings
                heading: "Оформление числа непрочитанных"
                changeKeys: ({ keys: ["barSettings"] })

                SettingsTextStyleEditor {
                    width: parent.width
                    targetObject: barStyleTarget
                    settingsObject: root.settings
                    saveOnEdit: false
                    sectionLabel: "Число"
                    fontFamilyProperty: "gmailCountFont"
                    fontSizeProperty: "gmailCountFontSize"
                    colorProperty: "gmailCountTextColor"
                    offsetXProperty: "gmailCountTextX"
                    offsetYProperty: "gmailCountTextY"
                    colorFallback: Config.text
                    fontSizeMinimum: 6
                    fontSizeMaximum: 48
                    offsetMinimum: -20
                    offsetMaximum: 20
                    colorAllowAlpha: true
                    searchPrefix: "bar-gmail-count-text"
                    searchKeywords: "bar gmail unread count число непрочитанных text font typography"
                    showColumnHeaders: true
                    showOutlineSettings: false
                }
            }
        }
    }
}
