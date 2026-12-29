import QtQuick
import QtQuick.Controls
import Quickshell
import "../../.."
import "../primitives"
import "../groups"
import "../../primitives"
import "../../../js/bar/BarSettings.js" as BarSettings

// Shared renderer for the Bar folder pages. Each provider's options are
// shown only while its indicator is enabled.
Column {
    id: root

    property var host: null
    property var settings
    readonly property var barOptions: BarSettings.normalize(settings ? settings.barSettings : null)
    readonly property string desktopEnvironment: String(
        Quickshell.env("XDG_CURRENT_DESKTOP") || Quickshell.env("XDG_SESSION_DESKTOP") || "")
    readonly property bool plasmaSession: desktopEnvironment.toUpperCase().indexOf("KDE") >= 0
        || desktopEnvironment.toUpperCase().indexOf("PLASMA") >= 0
        || String(Quickshell.env("KDE_FULL_SESSION") || "").toLowerCase() === "true"
    readonly property var availableKeyboardLayouts: BarStatus.keyboardLayouts || []
    readonly property var keyboardIconVariants: root.availableKeyboardLayouts.map(function(layout) {
        var code = String(layout.code || "")
        var label = String(layout.label || code).toUpperCase()
        return ({
            key: String(layout.key || code),
            label: String(layout.name || code) + " · " + label
        })
    })

    readonly property int activeSectionIndex: {
        var pageId = String(host ? host.currentPageId : "")
        var pageIndexes = { bar: 0, barApplications: 1, barKeyboard: 2, barUpdates: 3,
            barGmail: 4, barTray: 5, barWidgets: 6 }
        return pageIndexes[pageId] === undefined ? -1 : pageIndexes[pageId]
    }
    visible: host && root.activeSectionIndex >= 0
    width: parent ? parent.width : 0
    spacing: 10


    property string customWidgetsDraft: "[]"
    property string customWidgetsError: ""

    function syncCustomWidgetsDraft() {
        root.customWidgetsDraft = JSON.stringify(root.barOptions.customWidgets || [], null, 2)
        root.customWidgetsError = ""
    }

    Connections {
        target: root.settings
        function onBarSettingsChanged() { root.syncCustomWidgetsDraft() }
        function onProfilesRevisionChanged() { root.syncCustomWidgetsDraft() }
    }

    Component.onCompleted: root.syncCustomWidgetsDraft()

    function setKeyboardGlyph(layoutKey, glyph) {
        if (!root.settings) return
        var next = BarSettings.withKeyboardIcon(root.settings.barSettings, layoutKey, glyph)
        root.settings.setBarSetting("keyboardIcons", next.keyboardIcons, true)
    }

    function setKeyboardGlyphFont(layoutKey, fontFamily) {
        if (!root.settings) return
        var next = BarSettings.withKeyboardIconFont(root.settings.barSettings, layoutKey, fontFamily)
        root.settings.setBarSetting("keyboardIconFonts", next.keyboardIconFonts, true)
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

        property int applicationIconSize: 21

        property string systemTrayMenuFont: ""
        property int systemTrayMenuFontSize: 12
        property int systemTrayMenuHorizontalPadding: 5
        property int systemTrayMenuVerticalPadding: 8
        property int systemTrayMenuOffset: 0

        property string gmailCountFont: ""
        property int gmailCountFontSize: 11
        property string gmailCountTextColor: ""
        property int gmailCountTextX: 0
        property int gmailCountTextY: 0

        function write(name, value) {
            if (syncing || !root.settings || typeof root.settings.setBarSetting !== "function") return
            root.settings.setBarSetting(name, value, true)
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
            applicationIconSize = options.applicationIconSize
            systemTrayMenuFont = options.systemTrayMenuFont
            systemTrayMenuFontSize = options.systemTrayMenuFontSize
            systemTrayMenuHorizontalPadding = options.systemTrayMenuHorizontalPadding
            systemTrayMenuVerticalPadding = options.systemTrayMenuVerticalPadding
            systemTrayMenuOffset = options.systemTrayMenuOffset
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
        onApplicationIconSizeChanged: write("applicationIconSize", applicationIconSize)
        onSystemTrayMenuFontChanged: write("systemTrayMenuFont", systemTrayMenuFont)
        onSystemTrayMenuFontSizeChanged: write("systemTrayMenuFontSize", systemTrayMenuFontSize)
        onSystemTrayMenuHorizontalPaddingChanged: write("systemTrayMenuHorizontalPadding", systemTrayMenuHorizontalPadding)
        onSystemTrayMenuVerticalPaddingChanged: write("systemTrayMenuVerticalPadding", systemTrayMenuVerticalPadding)
        onSystemTrayMenuOffsetChanged: write("systemTrayMenuOffset", systemTrayMenuOffset)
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
        visible: root.host && root.activeSectionIndex === 0
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Расположение"
        padding: 10
        contentSpacing: 5
        changeKeys: ({ nested: { barSettings: ["orientation"] } })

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
                    if (index === 0) root.settings.setBarSetting("orientation", "horizontal", true)
                    else if (index === 1) root.settings.setBarSetting("orientation", "vertical", true)
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: root.barOptions.orientation === "vertical"
                ? "Виджеты располагаются сверху вниз, список приложений становится вертикальным. В разделе Модули Length задаёт максимальную длину панели, Width — её точную толщину; 0 включает автоматическую толщину по самому широкому виджету."
                : "Виджеты располагаются слева направо, список приложений отображается в одну строку. Width задаёт максимальную длину панели, Height — её толщину."
        }
    }

    SettingsGroup {
        id: barWidgetOrderGroup
        visible: root.host && root.activeSectionIndex === 0
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Порядок виджетов"
        padding: 8
        contentSpacing: 6
        changeKeys: ({ nested: { barSettings: ["widgetOrder"] } })

        SettingsDescription {
            width: parent.width
            text: root.barOptions.orientation === "vertical"
                ? "Порядок сверху вниз. Перетащи элементы за маркер, чтобы изменить их положение в Bar. Скрытые элементы сохраняют выбранное место."
                : "Порядок слева направо. Перетащи элементы за маркер, чтобы изменить их положение в Bar. Скрытые элементы сохраняют выбранное место."
        }

        SettingsSortOrder {
            id: barWidgetOrderList
            width: parent.width
            dropIndicatorHost: barWidgetOrderGroup
            items: [
                { id: "applications", label: "Запущенные приложения" },
                { id: "systemTray", label: "Системный лоток" },
                { id: "keyboard", label: "Раскладка клавиатуры" },
                { id: "updates", label: "Доступные обновления" },
                { id: "gmail", label: "Gmail" },
                { id: "custom", label: "Пользовательские виджеты" }
            ].concat((root.barOptions.widgetOrder || []).filter(function(id) { return String(id).indexOf("separator-") === 0 }).map(function(id, index) {
                return { id: id, label: "Разделитель " + (index + 1) }
            }))
            orderIds: root.barOptions.widgetOrder
            removeHandler: function(separatorId) {
                var next = (root.barOptions.widgetOrder || []).filter(function(id) { return String(id) !== separatorId })
                root.settings.setBarSetting("widgetOrder", next, true)
            }
            settingsSearchId: "bar-widget-order"
            settingsSearchLabel: "Порядок виджетов Bar"
            settingsSearchKeywords: "bar панель порядок слева направо перетаскивание приложения клавиатура обновления gmail"
            onReordered: function(nextOrderIds) {
                if (root.settings && typeof root.settings.setBarSetting === "function")
                    root.settings.setBarSetting("widgetOrder", nextOrderIds.slice(0), true)
            }
        }

        SettingsButton {
            width: 190
            height: 28
            text: "Добавить разделитель"
            onClicked: {
                var next = (root.barOptions.widgetOrder || []).slice(0)
                var used = {}
                next.forEach(function(id) { used[String(id)] = true })
                var number = 1
                while (used["separator-" + number]) number++
                next.push("separator-" + number)
                root.settings.setBarSetting("widgetOrder", next, true)
            }
        }
    }


    SettingsGroup {
        visible: root.host && root.activeSectionIndex === 1
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Отображение приложений"
        padding: 10
        contentSpacing: 5
        changeKeys: ({ nested: { barSettings: ["showApplications"] } })

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Показывать запущенные приложения"
            checked: settings.barSettings.showApplications !== false
            settingsSearchId: "bar-show-applications"
            settingsSearchLabel: "Запущенные приложения"
            settingsSearchKeywords: "bar приложения иконки окна tasks applications"
            onToggled: settings.setBarSetting("showApplications", checked)
        }
    }

    SettingsGroup {
        visible: root.host && root.activeSectionIndex === 2
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Отображение раскладки"
        padding: 10
        contentSpacing: 5
        changeKeys: ({ nested: { barSettings: ["showKeyboardLayout"] } })

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Показывать раскладку клавиатуры"
            checked: settings.barSettings.showKeyboardLayout !== false
            settingsSearchId: "bar-keyboard-layout"
            settingsSearchLabel: "Раскладка клавиатуры"
            settingsSearchKeywords: "bar язык ввода ru en keyboard layout kde"
            onToggled: settings.setBarSetting("showKeyboardLayout", checked)
        }
    }

    SettingsGroup {
        visible: root.host && root.activeSectionIndex === 3
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Отображение обновлений"
        padding: 10
        contentSpacing: 5
        changeKeys: ({ nested: { barSettings: ["showUpdates"] } })

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Показывать доступные обновления"
            checked: settings.barSettings.showUpdates !== false
            settingsSearchId: "bar-updates"
            settingsSearchLabel: "Доступные обновления"
            settingsSearchKeywords: "bar packagekit arch checkupdates packages"
            onToggled: settings.setBarSetting("showUpdates", checked)
        }
    }

    SettingsGroup {
        visible: root.host && root.activeSectionIndex === 4
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Отображение Gmail"
        padding: 10
        contentSpacing: 5
        changeKeys: ({ nested: { barSettings: ["showGmail"] } })

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Показывать непрочитанные сообщения Gmail"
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
        visible: root.host && root.activeSectionIndex === 1
            && (root.barOptions.showApplications !== false || normalizedProgress > 0.001)
        fromGeometry: Qt.rect(0, 0, parent.width, 0)
        toGeometry: Qt.rect(0, 0, parent.width, barApplicationsSettingsGroup.implicitHeight)
        progress: root.barOptions.showApplications !== false ? 1 : 0
        animationDuration: Config.animationDuration(180, "appearance")
        animationEasing: Config.animationEasingType("ease-out", root.barOptions.showApplications !== false ? "enter" : "exit")

        SettingsGroup {
            id: barApplicationsSettingsGroup
            settingsSearchSubTabIndex: 0
            width: parent.width
            showFrame: true
            heading: "Список приложений"
            padding: 10
            contentSpacing: 5
            changeKeys: ({ nested: { barSettings: ["showMinimized", "currentDesktopOnly", "applicationIconSize", "groupApplications", "showWindowCount", "showActiveIndicator"] } })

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
                text: "Показывать приложения с текущего рабочего стола"
                checked: settings.barSettings.currentDesktopOnly === true
                enabled: root.plasmaSession
                settingsSearchId: "bar-current-desktop-only"
                settingsSearchLabel: "Показывать приложения с текущего рабочего стола"
                settingsSearchKeywords: "bar current virtual desktop workspace рабочий стол виртуальный стол kde kwin"
                onToggled: settings.setBarSetting("currentDesktopOnly", checked)
            }
            SettingsDescription {
                width: parent.width
                text: root.plasmaSession
                    ? "Фильтр использует список окон KWin и автоматически обновляется при переключении виртуального рабочего стола."
                    : "Фильтрация по текущему рабочему столу доступна только в KDE Plasma."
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
            SettingsRow {
                width: parent.width
                height: 30
                settingsSearchSubTabIndex: 0
                label: "Размер иконок"
                labelWidth: 180
                spacing: 8
                SettingsNumberField {
                    width: 92
                    height: 30
                    value: barStyleTarget.applicationIconSize
                    minimum: 12
                    maximum: 26
                    step: 1
                    wheelStep: 1
                    decimals: 0
                    compact: true
                    fieldWidth: 72
                    fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    targetObject: barStyleTarget
                    targetProperty: "applicationIconSize"
                    settingsObject: root.settings
                    saveOnEdit: false
                    settingsSearchId: "bar-application-icon-size"
                    settingsSearchLabel: "Размер иконок приложений Bar"
                    settingsSearchKeywords: "bar applications app icon size размер значки иконки"
                }
            }
            SettingsDescription {
                width: parent.width
                text: "Размер значков в логических пикселях. Слоты и доступное количество приложений подстраиваются под выбранный размер."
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
        visible: root.host && root.activeSectionIndex === 2
            && (root.barOptions.showKeyboardLayout !== false || normalizedProgress > 0.001)
        fromGeometry: Qt.rect(0, 0, parent.width, 0)
        toGeometry: Qt.rect(0, 0, parent.width, barKeyboardSettingsGroup.implicitHeight)
        progress: root.barOptions.showKeyboardLayout !== false ? 1 : 0
        animationDuration: Config.animationDuration(180, "appearance")
        animationEasing: Config.animationEasingType("ease-out", root.barOptions.showKeyboardLayout !== false ? "enter" : "exit")

        SettingsGroup {
            id: barKeyboardSettingsGroup
            settingsSearchSubTabIndex: 0
            width: parent.width
            showFrame: true
            heading: "Раскладка клавиатуры"
            padding: 10
            contentSpacing: 6
            changeKeys: ({ nested: { barSettings: ["keyboardIcons", "keyboardIconFonts", "keyboardIconSize", "keyboardIconColor", "keyboardIconX", "keyboardIconY"] } })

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
        visible: root.host && root.activeSectionIndex === 3
            && (root.barOptions.showUpdates !== false || normalizedProgress > 0.001)
        fromGeometry: Qt.rect(0, 0, parent.width, 0)
        toGeometry: Qt.rect(0, 0, parent.width, barUpdatesSettingsGroup.implicitHeight)
        progress: root.barOptions.showUpdates !== false ? 1 : 0
        animationDuration: Config.animationDuration(180, "appearance")
        animationEasing: Config.animationEasingType("ease-out", root.barOptions.showUpdates !== false ? "enter" : "exit")

        SettingsGroup {
            id: barUpdatesSettingsGroup
            settingsSearchSubTabIndex: 0
            width: parent.width
            showFrame: true
            heading: "Доступные обновления"
            padding: 10
            contentSpacing: 6
            changeKeys: ({ nested: { barSettings: ["updatesIcon", "updatesIconEnabled", "updatesIconSize", "updatesIconColor", "updatesIconX", "updatesIconY"] } })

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
        visible: root.host && root.activeSectionIndex === 4
            && (root.barOptions.showGmail !== false || normalizedProgress > 0.001)
        fromGeometry: Qt.rect(0, 0, parent.width, 0)
        toGeometry: Qt.rect(0, 0, parent.width, barGmailSettingsGroup.implicitHeight)
        progress: root.barOptions.showGmail !== false ? 1 : 0
        animationDuration: Config.animationDuration(180, "appearance")
        animationEasing: Config.animationEasingType("ease-out", root.barOptions.showGmail !== false ? "enter" : "exit")

        SettingsGroup {
            id: barGmailSettingsGroup
            settingsSearchSubTabIndex: 0
            width: parent.width
            showFrame: true
            heading: "Gmail"
            padding: 10
            contentSpacing: 6
            changeKeys: ({ keys: ["gmailCountFont"], nested: {
                barSettings: ["gmailIcon", "gmailIconEnabled", "gmailIconSize", "gmailIconColor", "gmailIconX", "gmailIconY", "gmailCountFont", "gmailCountFontSize", "gmailCountTextColor", "gmailCountTextX", "gmailCountTextY"],
                textStyleOutlineSettings: ["gmailCountFont"]
            } })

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
                changeKeys: ({ keys: ["gmailCountFont"], nested: {
                    barSettings: ["gmailCountFont", "gmailCountFontSize", "gmailCountTextColor", "gmailCountTextX", "gmailCountTextY"],
                    textStyleOutlineSettings: ["gmailCountFont"]
                } })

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
                    showOutlineSettings: true
                }
            }
        }
    }

    SettingsGroup {
        visible: root.host && root.activeSectionIndex === 5
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Системный лоток"
        padding: 10
        contentSpacing: 6
        changeKeys: ({ nested: { barSettings: ["showSystemTray", "systemTrayMenuFont", "systemTrayMenuFontSize", "systemTrayMenuHorizontalPadding", "systemTrayMenuVerticalPadding", "systemTrayMenuOffset"] } })

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Показывать значки системного лотка"
            checked: settings.barSettings.showSystemTray !== false
            settingsSearchId: "bar-system-tray"
            settingsSearchLabel: "Системный лоток"
            settingsSearchKeywords: "bar system tray status notifier appindicator значки фоновые приложения трей"
            onToggled: settings.setBarSetting("showSystemTray", checked)
        }

        SettingsDescription {
            width: parent.width
            text: "Отображает зарегистрированные StatusNotifierItem/AppIndicator значки. ЛКМ выполняет основное действие, СКМ — дополнительное, ПКМ открывает меню приложения; прокрутка передаётся элементу лотка. Старый XEmbed-протокол не поддерживается API Quickshell."
        }

        MorphGeometry {
            id: barSystemTraySettingsMorph
            width: parent.width
            clip: true
            opacity: normalizedProgress
            visible: root.host && root.activeSectionIndex === 5
                && (root.barOptions.showSystemTray !== false || normalizedProgress > 0.001)
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, barSystemTraySettingsColumn.implicitHeight)
            progress: root.barOptions.showSystemTray !== false ? 1 : 0
            animationDuration: Config.animationDuration(180, "appearance")
            animationEasing: Config.animationEasingType("ease-out", root.barOptions.showSystemTray !== false ? "enter" : "exit")

            Column {
                id: barSystemTraySettingsColumn
                width: parent.width
                spacing: 6

                SettingsTextGroup {
                    width: parent.width
                    settings: root.settings
                    heading: "Текст пунктов меню"
                    changeKeys: ({ nested: { barSettings: ["systemTrayMenuFont", "systemTrayMenuFontSize"] } })

                    SettingsTextStyleEditor {
                        width: parent.width
                        targetObject: barStyleTarget
                        settingsObject: root.settings
                        saveOnEdit: false
                        sectionLabel: "Пункты меню"
                        fontFamilyProperty: "systemTrayMenuFont"
                        fontSizeProperty: "systemTrayMenuFontSize"
                        showColorColumn: false
                        showOffsetXColumn: false
                        showOffsetYColumn: false
                        showOutlineSettings: false
                        showColumnHeaders: true
                        fontSizeMinimum: 8
                        fontSizeMaximum: 24
                        searchPrefix: "bar-system-tray-menu-text"
                        searchKeywords: "bar system tray menu text font size пункты меню текст шрифт размер"
                    }
                }

                SettingsGroup {
                    width: parent.width
                    showFrame: true
                    heading: "Отступы пунктов меню"
                    padding: 8
                    contentSpacing: 5
                    changeKeys: ({ nested: { barSettings: ["systemTrayMenuHorizontalPadding", "systemTrayMenuVerticalPadding"] } })

                    SettingsRow {
                        width: parent.width
                        height: 30
                        label: "По бокам (px)"
                        labelWidth: 150
                        SettingsNumberField {
                            width: 92
                            height: 30
                            value: barStyleTarget.systemTrayMenuHorizontalPadding
                            minimum: 0
                            maximum: 24
                            step: 1
                            wheelStep: 1
                            decimals: 0
                            compact: true
                            fieldWidth: 72
                            fieldFontSize: 11
                            inputMethodHints: Qt.ImhDigitsOnly
                            targetObject: barStyleTarget
                            targetProperty: "systemTrayMenuHorizontalPadding"
                            settingsObject: root.settings
                            saveOnEdit: false
                            settingsSearchId: "bar-system-tray-menu-horizontal-padding"
                            settingsSearchLabel: "Боковые отступы пунктов меню системного лотка"
                            settingsSearchKeywords: "bar system tray menu horizontal side padding боковые отступы ширина пунктов меню"
                        }
                    }

                    SettingsRow {
                        width: parent.width
                        height: 30
                        label: "По вертикали (px)"
                        labelWidth: 150
                        SettingsNumberField {
                            width: 92
                            height: 30
                            value: barStyleTarget.systemTrayMenuVerticalPadding
                            minimum: 0
                            maximum: 20
                            step: 1
                            wheelStep: 1
                            decimals: 0
                            compact: true
                            fieldWidth: 72
                            fieldFontSize: 11
                            inputMethodHints: Qt.ImhDigitsOnly
                            targetObject: barStyleTarget
                            targetProperty: "systemTrayMenuVerticalPadding"
                            settingsObject: root.settings
                            saveOnEdit: false
                            settingsSearchId: "bar-system-tray-menu-vertical-padding"
                            settingsSearchLabel: "Вертикальные отступы пунктов меню системного лотка"
                            settingsSearchKeywords: "bar system tray menu vertical padding высота интервал пунктов меню"
                        }
                    }

                    SettingsDescription {
                        width: parent.width
                        text: "Значения указаны в пикселях. Боковой отступ задаётся отдельно для левой и правой стороны; вертикальный — для верхнего и нижнего края каждой строки."
                    }
                }

                SettingsGroup {
                    width: parent.width
                    showFrame: true
                    heading: "Положение меню"
                    padding: 8
                    contentSpacing: 5
                    changeKeys: ({ nested: { barSettings: ["systemTrayMenuOffset"] } })

                    SettingsRow {
                        width: parent.width
                        height: 30
                        label: "Отступ от Bar"
                        labelWidth: 150
                        SettingsNumberField {
                            width: 92
                            height: 30
                            value: barStyleTarget.systemTrayMenuOffset
                            minimum: 0
                            maximum: 60
                            step: 1
                            wheelStep: 1
                            decimals: 0
                            compact: true
                            fieldWidth: 72
                            fieldFontSize: 11
                            inputMethodHints: Qt.ImhDigitsOnly
                            targetObject: barStyleTarget
                            targetProperty: "systemTrayMenuOffset"
                            settingsObject: root.settings
                            saveOnEdit: false
                            settingsSearchId: "bar-system-tray-menu-offset"
                            settingsSearchLabel: "Отступ меню системного лотка от Bar"
                            settingsSearchKeywords: "bar system tray menu offset отступ расстояние попап окно popup"
                        }
                    }

                    SettingsDescription {
                        width: parent.width
                        text: root.barOptions.orientation === "vertical"
                            ? "Смещение по X от вертикальной панели. Положительное значение отодвигает меню от Bar."
                            : "Смещение по Y от горизонтальной панели. Положительное значение отодвигает меню от Bar."
                    }
                }
            }
        }
    }


    SettingsGroup {
        visible: root.host && root.activeSectionIndex === 6
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Пользовательские виджеты"
        padding: 12
        contentSpacing: 7
        changeKeys: ({ nested: { barSettings: ["showCustomWidgets", "customWidgets"] } })

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Показывать пользовательские виджеты"
            checked: settings.barSettings.showCustomWidgets !== false
            settingsSearchId: "bar-custom-widgets-enabled"
            settingsSearchLabel: "Пользовательские виджеты Bar"
            settingsSearchKeywords: "custom widgets пользовательские скрипты bar"
            onToggled: settings.setBarSetting("showCustomWidgets", checked)
        }

        SettingsDescription {
            width: parent.width
            text: "Скрипт — источник динамических данных: он запускается напрямую, без shell expansion, и выводит один JSON-объект с text (или value). Иконка, подпись, цвет, подсказка и действия задаются здесь, в настройках. Команда должна существовать и быть исполняемой; обычные текстовые файлы не запускаются. В leftAction/middleAction/rightAction указываются массивы [команда, аргументы…]. Сборщик общий для всех мониторов и выполняет скрипты последовательно; при ошибке сохраняется последнее корректное значение. Интервал — 5–3600 секунд, timeout — 0.5–15 секунд, вывод ограничен 8 КБ. Разрешено до 8 виджетов."
        }

        ScrollView {
            id: customWidgetsScroll
            width: parent.width
            height: Math.max(240, root.Window.window
                ? root.Window.window.height - mapToItem(root.Window.window.contentItem, 0, 0).y - 125
                : 420)
            clip: true
            ScrollBar.vertical: SettingsScrollBar { }
            background: Rectangle {
                color: "transparent"
                border.width: 1
                border.color: Config.settingsBorder
                radius: 4
            }

            TextArea {
                id: customWidgetsEditor
                width: customWidgetsScroll.availableWidth
                height: Math.max(customWidgetsScroll.availableHeight,
                    contentHeight + topPadding + bottomPadding + 8)
                text: root.customWidgetsDraft
                color: Config.text
                selectionColor: Config.baseColor
                selectedTextColor: Config.text
                font.family: "monospace"
                font.pixelSize: Config.settingsUiSize(9)
                wrapMode: TextArea.NoWrap
                selectByMouse: true
                background: Rectangle { color: "transparent" }
                onTextChanged: if (activeFocus) root.customWidgetsDraft = text
            }
        }

        Text {
            width: parent.width
            visible: root.customWidgetsError.length > 0
            text: root.customWidgetsError
            color: Config.tempWarm
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Text {
            width: parent.width
            visible: String(CustomBarWidgets.lastError || "").length > 0
            text: "Ошибка запуска: " + String(CustomBarWidgets.lastError || "")
            color: Config.tempWarm
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Row {
            width: parent.width
            height: 30
            spacing: 6
            SettingsButton {
                width: 130
                height: 28
                text: "Применить JSON"
                onClicked: {
                    try {
                        var parsed = JSON.parse(customWidgetsEditor.text)
                        if (!Array.isArray(parsed)) throw new Error("Ожидается JSON-массив")
                        if (parsed.length > 8) throw new Error("Допускается не более 8 виджетов")
                        var normalized = BarSettings.normalize({ customWidgets: parsed }).customWidgets
                        if (normalized.length !== parsed.length) throw new Error("Проверь id и command каждого виджета")
                        root.settings.setBarSetting("customWidgets", normalized, true)
                        root.customWidgetsError = ""
                        root.syncCustomWidgetsDraft()
                    } catch (error) {
                        root.customWidgetsError = "JSON не применён: " + String(error.message || error)
                    }
                }
            }
            SettingsButton {
                width: 92
                height: 28
                text: "Сбросить"
                onClicked: root.syncCustomWidgetsDraft()
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Пример: [{\"id\":\"cpu\",\"name\":\"CPU\",\"command\":\"/home/user/.local/bin/bar-cpu\",\"arguments\":[],\"icon\":\"󰍛\",\"label\":\"CPU\",\"color\":\"#ffffff\",\"tooltip\":\"Загрузка процессора\",\"refreshInterval\":5,\"timeoutMs\":3000}]. Скрипт выводит только динамические данные, например {\"text\":\"17%\"}; аргументы передаются отдельными элементами массива."
        }
    }

}
