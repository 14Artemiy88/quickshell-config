import QtQuick
import QtQuick.Controls
import Quickshell
import "../../.."
import "../primitives"
import "../groups"
import "../../primitives"
import "../../../js/settings/SettingsLauncherActions.js" as LauncherActions
import "../../../js/launcher/LauncherAppPreferences.js" as LauncherAppPreferences
import "../../../js/launcher/LauncherBuiltinActions.js" as LauncherBuiltinActions
import "../../../js/launcher/LauncherWallpaperPicker.js" as LauncherWallpaperPicker

Column {
    id: root

    property var host
    property var settings: Settings
    property string applicationPreferenceSearch: ""

    function isLauncherSettingsPage(pageId) {
        return ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"].indexOf(String(pageId || "")) >= 0
    }

    // The settings section is long-lived while displays may be hot-plugged.
    // Bump this revision on Quickshell.screens changes so the pure inventory
    // helper is recomputed even on runtimes where the list wrapper is stable.
    property int wallpaperScreenInventoryRevision: 0
    readonly property real wallpaperOverrideLabelWidth: Math.min(160, Math.max(108, root.width * 0.30))
    readonly property var wallpaperDirectoryOverrideInventory: {
        var revision = root.wallpaperScreenInventoryRevision
        return LauncherWallpaperPicker.directoryOverrideInventory(
            Quickshell.screens, Config.launcherWallpaperDirectoryOverrides
        )
    }

    function wallpaperDirectoryOverrideValue(connectorName) {
        return LauncherWallpaperPicker.exactDirectoryOverride(
            Config.launcherWallpaperDirectoryOverrides, connectorName
        )
    }

    function setWallpaperDirectoryOverride(connectorName, pathValue) {
        var key = String(connectorName === undefined || connectorName === null ? "" : connectorName)
        if (!key || key !== key.trim())
            return
        var path = String(pathValue === undefined || pathValue === null ? "" : pathValue)
            .replace(/[\r\n\t]/g, " ").trim()
        Config.launcherWallpaperDirectoryOverrides = LauncherWallpaperPicker.setDirectoryOverride(
            Config.launcherWallpaperDirectoryOverrides, key, path
        )
        if (root.settings && typeof root.settings.save === "function")
            root.settings.save()
    }

    visible: host && root.isLauncherSettingsPage(host.currentPageId)
    width: parent ? parent.width : 0
    spacing: 10

    readonly property var tabDefinitions: [
        { id: 0, label: "Apps", icon: "󰀻" },
        { id: 1, label: "Run", icon: "" },
        { id: 2, label: "Windows", icon: "󰖯" },
        { id: 3, label: "Clipboard", icon: "󰅇" },
        { id: 4, label: "Power", icon: "" },
        { id: 5, label: "Network", icon: "󰖩" },
        { id: 6, label: "Packages", icon: "󱄅" },
        { id: 7, label: "Pass", icon: "󰌋" },
        { id: 8, label: "Projects", icon: "" },
        { id: 9, label: "Calculator", icon: "󰃬" }
    ]

    function normalizedTabOrder() {
        var result = []
        var saved = Config.launcherTabOrder
        if (saved instanceof Array) {
            for (var i = 0; i < saved.length; ++i) {
                var id = Number(saved[i])
                if (isFinite(id) && Math.floor(id) === id && id >= 0 && id < root.tabDefinitions.length && result.indexOf(id) < 0)
                    result.push(id)
            }
        }
        for (var j = 0; j < root.tabDefinitions.length; ++j) {
            if (result.indexOf(j) < 0) result.push(j)
        }
        return result
    }

    function tabLabel(tabId) {
        var definition = root.tabDefinitions[tabId]
        if (!definition) return ""
        var saved = Config.launcherTabLabels
        if (saved instanceof Array && tabId >= 0 && tabId < saved.length) {
            var value = String(saved[tabId] === undefined ? "" : saved[tabId]).replace(/[\r\n\t]/g, " ").trim().slice(0, 32)
            return value || definition.label
        }
        return definition.label
    }

    function tabIcon(tabId) {
        var definition = root.tabDefinitions[tabId]
        if (!definition) return ""
        var saved = Config.launcherTabIcons
        if (saved instanceof Array && tabId >= 0 && tabId < saved.length)
            return String(saved[tabId] === undefined ? "" : saved[tabId]).replace(/[\r\n\t]/g, " ").slice(0, 16)
        return definition.icon
    }

    function setTabLabel(tabId, value) {
        if (tabId < 0 || tabId >= root.tabDefinitions.length) return
        var next = Config.launcherTabLabels instanceof Array ? Config.launcherTabLabels.slice(0) : []
        while (next.length < root.tabDefinitions.length) next.push(root.tabDefinitions[next.length].label)
        var clean = String(value === undefined ? "" : value).replace(/[\r\n\t]/g, " ").trim().slice(0, 32)
        next[tabId] = clean || root.tabDefinitions[tabId].label
        Config.launcherTabLabels = next
        root.settings.save()
    }

    function setTabIcon(tabId, value) {
        if (tabId < 0 || tabId >= root.tabDefinitions.length) return
        var next = Config.launcherTabIcons instanceof Array ? Config.launcherTabIcons.slice(0) : []
        while (next.length < root.tabDefinitions.length) next.push(root.tabDefinitions[next.length].icon)
        next[tabId] = String(value === undefined ? "" : value).replace(/[\r\n\t]/g, " ").slice(0, 16)
        Config.launcherTabIcons = next
        root.settings.save()
    }

    readonly property var orderedTabRows: {
        var order = root.normalizedTabOrder()
        var visibility = Config.launcherTabVisible instanceof Array ? Config.launcherTabVisible : []
        var labels = Config.launcherTabLabels instanceof Array ? Config.launcherTabLabels : []
        var icons = Config.launcherTabIcons instanceof Array ? Config.launcherTabIcons : []
        var result = []
        for (var i = 0; i < order.length; ++i) {
            var id = order[i]
            var definition = root.tabDefinitions[id]
            var label = labels[id] === undefined ? definition.label : String(labels[id]).replace(/[\r\n\t]/g, " ").trim().slice(0, 32)
            var icon = icons[id] === undefined ? definition.icon : String(icons[id]).replace(/[\r\n\t]/g, " ").slice(0, 16)
            result.push({ id: id, label: label || definition.label, icon: icon, visible: visibility[id] === undefined ? true : !!visibility[id] })
        }
        return result
    }

    function visibleTabCount() {
        var visibility = Config.launcherTabVisible instanceof Array ? Config.launcherTabVisible : []
        var count = 0
        for (var i = 0; i < root.tabDefinitions.length; ++i) {
            if (visibility[i] !== false) count++
        }
        return count
    }

    function setTabVisible(tabId, value) {
        var next = Config.launcherTabVisible instanceof Array ? Config.launcherTabVisible.slice(0) : [true, true, true, true, true, true, true, true, true, true]
        while (next.length < root.tabDefinitions.length) next.push(true)
        if (!value && next[tabId] !== false && root.visibleTabCount() <= 1) {
            // Keep at least one visible entry so the tab selector cannot become unusable.
            Config.launcherTabVisible = next
            return
        }
        next[tabId] = !!value
        Config.launcherTabVisible = next
        root.settings.save()
    }

    function moveTab(tabId, delta) {
        var order = root.normalizedTabOrder()
        var index = order.indexOf(tabId)
        root.moveTabToIndex(tabId, index + Number(delta))
    }

    function moveTabToIndex(tabId, destination) {
        var order = root.normalizedTabOrder()
        var index = order.indexOf(tabId)
        var target = Number(destination)
        if (index < 0 || !isFinite(target) || Math.floor(target) !== target || target < 0 || target >= order.length || target === index)
            return
        order.splice(index, 1)
        order.splice(target, 0, tabId)
        Config.launcherTabOrder = order
        root.settings.save()
    }

    function projectValue(index, field) {
        var list = Config.launcherProjects instanceof Array ? Config.launcherProjects : []
        if (index < 0 || index >= list.length || !list[index]) return ""
        return String(list[index][field] === undefined ? "" : list[index][field])
    }

    function updateProject(index, field, value) {
        root.settings.updateLauncherProject(index, field, value)
    }

    function customActionValue(index, field) {
        var list = Array.isArray(Config.launcherCustomActions) ? Config.launcherCustomActions : []
        if (index < 0 || index >= list.length || !list[index]) return ""
        return field === "enabled" ? !!list[index][field] : String(list[index][field] === undefined ? "" : list[index][field])
    }

    function builtinActionEnabled(actionId) {
        return LauncherBuiltinActions.isEnabled(Config.launcherDisabledBuiltinActions, actionId)
    }

    function setBuiltinActionEnabled(actionId, enabled) {
        Config.launcherDisabledBuiltinActions = LauncherBuiltinActions.setEnabled(
            Config.launcherDisabledBuiltinActions, actionId, enabled
        )
        root.settings.save()
    }

    function setLauncherAppPreference(kind, appId, enabled) {
        var favorites = LauncherAppPreferences.normalizeIds(Config.launcherFavoriteApps)
        var hidden = LauncherAppPreferences.normalizeIds(Config.launcherHiddenApps)
        if (kind === "favorite") {
            favorites = LauncherAppPreferences.setId(favorites, appId, enabled)
            if (enabled) hidden = LauncherAppPreferences.setId(hidden, appId, false)
        } else if (kind === "hidden") {
            hidden = LauncherAppPreferences.setId(hidden, appId, enabled)
            if (enabled) favorites = LauncherAppPreferences.setId(favorites, appId, false)
        } else {
            return
        }
        Config.launcherFavoriteApps = favorites
        Config.launcherHiddenApps = hidden
        root.settings.save()
    }

    readonly property var applicationPreferenceRows: {
        var entries = DesktopEntries.applications.values || []
        var favorites = LauncherAppPreferences.normalizeIds(Config.launcherFavoriteApps)
        var hidden = LauncherAppPreferences.normalizeIds(Config.launcherHiddenApps)
        var needle = String(root.applicationPreferenceSearch || "").trim().toLowerCase()
        var rows = []
        for (var i = 0; i < entries.length; ++i) {
            var entry = entries[i]
            if (!entry || !entry.id) continue
            var id = String(entry.id).trim()
            var isFavorite = favorites.indexOf(id) >= 0
            var isHidden = hidden.indexOf(id) >= 0
            if (!needle && !isFavorite && !isHidden) continue
            if (needle) {
                var haystack = [entry.name, entry.genericName, entry.comment, id]
                if (entry.keywords && typeof entry.keywords.length === "number") {
                    for (var k = 0; k < entry.keywords.length; ++k) haystack.push(entry.keywords[k])
                }
                if (haystack.join(" ").toLowerCase().indexOf(needle) < 0) continue
            }
            rows.push({
                id: id,
                name: String(entry.name || id),
                comment: String(entry.comment || entry.genericName || ""),
                favorite: isFavorite,
                hidden: isHidden
            })
        }
        rows.sort(function(a, b) {
            return a.name.localeCompare(b.name, undefined, { sensitivity: "base" })
        })
        if (needle && rows.length > 40) rows = rows.slice(0, 40)
        return rows
    }

    SettingsGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherDefaultMode", "launcherShowResultCount"] })
        heading: "Поведение при открытии"
        padding: 8
        contentSpacing: 7

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Вкладка по умолчанию"
            SettingsComboBox {
                id: launcherDefaultModeCombo
                width: 235
                height: 30
                model: ["Apps — Приложения", "Run — Команды", "Windows — Окна", "Clipboard — Буфер обмена", "Power — Питание", "Network — Сети", "Packages — Nix", "Pass — Пароли", "Projects — Проекты", "Calculator — Калькулятор"]
                currentIndex: Math.max(0, Math.min(9, Number(Config.launcherDefaultMode) || 0))
                onItemChosen: index => {
                    Config.launcherDefaultMode = Math.max(0, Math.min(9, index))
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherDefaultModeChanged() {
                        launcherDefaultModeCombo.currentIndex = Math.max(0, Math.min(9, Number(Config.launcherDefaultMode) || 0))
                    }
                }
            }
        }

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Показывать счётчик RESULTS"
            SettingsCheckBox {
                id: launcherResultCountCheckBox
                width: 58
                height: 30
                indicatorOnly: true
                checked: Config.launcherShowResultCount
                onToggled: {
                    Config.launcherShowResultCount = checked
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherShowResultCountChanged() {
                        launcherResultCountCheckBox.checked = Config.launcherShowResultCount
                    }
                }
            }
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherVimKeybinds"] })
        heading: "Клавиатурная навигация"
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Vim-сочетания клавиш"
            SettingsCheckBox {
                id: launcherVimKeybindsCheckBox
                width: 58
                height: 30
                indicatorOnly: true
                checked: Config.launcherVimKeybinds
                onToggled: {
                    Config.launcherVimKeybinds = checked
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherVimKeybindsChanged() {
                        launcherVimKeybindsCheckBox.checked = Config.launcherVimKeybinds
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Ctrl+J или Ctrl+N — следующий результат; Ctrl+K или Ctrl+P — предыдущий. Стрелки и переключение вкладок через Tab остаются без изменений. Vim-сочетания по умолчанию выключены."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherShowNavigationHints", "launcherNavigationHintsHeight"] })
        heading: "Панель подсказок"
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Отображать панель подсказок"
            SettingsCheckBox {
                id: launcherShowNavigationHintsCheckBox
                width: 58
                height: 30
                indicatorOnly: true
                checked: Config.launcherShowNavigationHints
                onToggled: {
                    Config.launcherShowNavigationHints = checked
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherShowNavigationHintsChanged() {
                        launcherShowNavigationHintsCheckBox.checked = Config.launcherShowNavigationHints
                    }
                }
            }
        }

        Item {
            id: launcherNavigationHintsControlsClip
            width: parent.width
            height: Config.launcherShowNavigationHints ? launcherNavigationHintsControls.implicitHeight : 0
            opacity: Config.launcherShowNavigationHints ? 1 : 0
            clip: true
            enabled: Config.launcherShowNavigationHints

            Behavior on height {
                NumberAnimation {
                    duration: Config.animationDuration(180, "size")
                    easing.type: Config.easingType()
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Config.animationDuration(140, "appearance")
                    easing.type: Config.easingType()
                }
            }

            Column {
                id: launcherNavigationHintsControls
                width: parent.width
                spacing: 6

                SettingsRow {
                    width: parent.width
                    height: 34
                    spacing: 8
                    labelWidth: 190
                    label: "Высота панели"
                    SettingsNumberField {
                        width: 100
                        compact: true
                        fieldWidth: 100
                        value: Config.launcherNavigationHintsHeight
                        minimum: 0
                        maximum: 48
                        step: 1
                        wheelStep: 1
                        targetObject: Config
                        targetProperty: "launcherNavigationHintsHeight"
                        settingsObject: root.settings
                        saveOnEdit: true
                    }
                }

                
                
                SettingsDescription {
                    width: parent.width
                    text: "Высота задаёт размер нижней панели. Положение X/Y в таблице ниже перемещает текст подсказок, не меняя высоту панели."
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(9)
                    wrapMode: Text.WordWrap
                }
            }
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcherActions"
        visible: root.host && root.host.currentPageId === "launcherActions" && root.host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0

        width: parent.width
        showFrame: true
        changeKeys: ({ arrayContains: { launcherDisabledBuiltinActions: [
            "tab.apps", "tab.run", "tab.windows", "tab.clipboard", "tab.power",
            "tab.network", "tab.packages", "tab.pass", "tab.projects", "tab.calculator"
        ] } })
        heading: "Переходы между вкладками"
        padding: 8
        contentSpacing: 7

        SettingsDescription {
            width: parent.width
            text: "Отключённые пункты исчезают из командного поиска >. Сами вкладки остаются доступны через панель вкладок. Каталог пользовательских действий : не затрагивается."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: LauncherBuiltinActions.tabActions
            delegate: SettingsRow {
                required property var modelData
                width: parent.width
                height: 32
                spacing: 8
                labelWidth: 235
                label: modelData.label
                SettingsCheckBox {
                    id: builtinTabActionCheckBox
                    width: 58
                    height: 30
                    indicatorOnly: true
                    settingsSearchId: "launcher.builtin-tab." + String(modelData.id) + ".enabled"
                    settingsSearchLabel: "Команда перехода — " + String(modelData.label)
                    settingsSearchKeywords: "launcher вкладка команда переход переходы доступность"
                    checked: root.builtinActionEnabled(modelData.id)
                    onToggled: root.setBuiltinActionEnabled(modelData.id, checked)
                    Connections {
                        target: Config
                        function onLauncherDisabledBuiltinActionsChanged() {
                            builtinTabActionCheckBox.checked = root.builtinActionEnabled(modelData.id)
                        }
                    }
                }
            }
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcherActions"
        visible: root.host && root.host.currentPageId === "launcherActions" && root.host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1

        width: parent.width
        showFrame: true
        changeKeys: ({ arrayContains: { launcherDisabledBuiltinActions: [
            "tool.colorSchemes", "tool.schemeVariants", "tool.wallpapers", "tool.emoji", "tool.unicode", "tool.wallpaperDynamic", "tool.dashboard"
        ] } })
        heading: "Инструменты"
        padding: 8
        contentSpacing: 7

        SettingsDescription {
            width: parent.width
            text: "Отключённые инструменты и их подкоманды исчезают из командного поиска >. Сами инструменты и их данные не удаляются. Чтобы вернуть команду, снова включите её здесь. Каталог пользовательских действий : не затрагивается."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: LauncherBuiltinActions.toolActions
            delegate: SettingsRow {
                required property var modelData
                width: parent.width
                height: 32
                spacing: 8
                labelWidth: 235
                label: modelData.label
                SettingsCheckBox {
                    id: builtinToolActionCheckBox
                    width: 58
                    height: 30
                    indicatorOnly: true
                    settingsSearchId: "launcher.builtin-tool." + String(modelData.id) + ".enabled"
                    settingsSearchLabel: "Инструмент — " + String(modelData.label)
                    settingsSearchKeywords: "launcher инструмент команда доступность"
                    checked: root.builtinActionEnabled(modelData.id)
                    onToggled: root.setBuiltinActionEnabled(modelData.id, checked)
                    Connections {
                        target: Config
                        function onLauncherDisabledBuiltinActionsChanged() {
                            builtinToolActionCheckBox.checked = root.builtinActionEnabled(modelData.id)
                        }
                    }
                }
            }
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcherSearch"
        visible: root.host && root.host.currentPageId === "launcherSearch" && root.host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherFuzzySearchApps"] })
        heading: "Поиск приложений"
        padding: 8
        contentSpacing: 5

        SettingsRow {
            width: parent.width
            height: 32
            spacing: 8
            labelWidth: 190
            label: "Нечёткий поиск"
            SettingsCheckBox {
                id: launcherFuzzySearchAppsCheckBox
                width: 58
                height: 30
                indicatorOnly: true
                checked: Config.launcherFuzzySearchApps
                onToggled: {
                    Config.launcherFuzzySearchApps = checked
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherFuzzySearchAppsChanged() {
                        launcherFuzzySearchAppsCheckBox.checked = Config.launcherFuzzySearchApps
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Включено: ищет также по непоследовательным буквам (например, ff → Firefox). Выключено: только точное, начальное или непрерывное совпадение. Работает и для фильтров @."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcherSearch"
        visible: root.host && root.host.currentPageId === "launcherSearch" && root.host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherFuzzySearchActions"] })
        heading: "Поиск действий"
        padding: 8
        contentSpacing: 5

        SettingsRow {
            width: parent.width
            height: 32
            spacing: 8
            labelWidth: 190
            label: "Нечёткий поиск действий"
            SettingsCheckBox {
                id: launcherFuzzySearchActionsCheckBox
                width: 58
                height: 30
                indicatorOnly: true
                checked: Config.launcherFuzzySearchActions
                onToggled: {
                    Config.launcherFuzzySearchActions = checked
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherFuzzySearchActionsChanged() {
                        launcherFuzzySearchActionsCheckBox.checked = Config.launcherFuzzySearchActions
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Включено: пользовательские действия ищутся по непоследовательным буквам в названии, описании и команде. Выключено: остаются точные, начальные и непрерывные совпадения. Работает в обычном поиске Apps и отдельном каталоге пользовательских действий `:`."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }


    SettingsGroup {
        objectName: "settings-search-page:launcherSearch"
        visible: root.host && root.host.currentPageId === "launcherSearch" && root.host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherFuzzySearchSchemes"] })
        heading: "Поиск цветовых схем"
        padding: 8
        contentSpacing: 5

        SettingsRow {
            width: parent.width
            height: 32
            spacing: 8
            labelWidth: 190
            label: "Нечёткий поиск тем"
            SettingsCheckBox {
                id: launcherFuzzySearchSchemesCheckBox
                width: 58
                height: 30
                indicatorOnly: true
                checked: Config.launcherFuzzySearchSchemes
                onToggled: {
                    Config.launcherFuzzySearchSchemes = checked
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherFuzzySearchSchemesChanged() {
                        launcherFuzzySearchSchemesCheckBox.checked = Config.launcherFuzzySearchSchemes
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Включено: ищет темы по непоследовательным буквам в названии и описании. Выключено: остаются точные, начальные и непрерывные совпадения. Работает также для >scheme dynamic."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcherSearch"
        visible: root.host && root.host.currentPageId === "launcherSearch" && root.host.currentPageSubTabIndex === 3
        settingsSearchSubTabIndex: 3

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherFuzzySearchWallpapers"] })
        heading: "Поиск обоев"
        padding: 8
        contentSpacing: 5

        SettingsRow {
            width: parent.width
            height: 32
            spacing: 8
            labelWidth: 190
            label: "Нечёткий поиск обоев"
            SettingsCheckBox {
                id: launcherFuzzySearchWallpapersCheckBox
                width: 58
                height: 30
                indicatorOnly: true
                checked: Config.launcherFuzzySearchWallpapers
                onToggled: {
                    Config.launcherFuzzySearchWallpapers = checked
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherFuzzySearchWallpapersChanged() {
                        launcherFuzzySearchWallpapersCheckBox.checked = Config.launcherFuzzySearchWallpapers
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Включено: ищет файлы обоев по непоследовательным буквам в имени. Выключено: остаются точные, начальные и непрерывные совпадения. Работает в режимах Все, Избранное и Недавние."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcherSearch"
        visible: root.host && root.host.currentPageId === "launcherSearch" && root.host.currentPageSubTabIndex === 3
        settingsSearchSubTabIndex: 3

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherWallpaperDirectory", "launcherWallpaperDirectoryOverrides"] })
        heading: "Обои рабочего стола"
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Папка с изображениями"
            SettingsTextField {
                id: launcherWallpaperDirectoryField
                width: Math.max(120, parent.width)
                height: 30
                text: Config.launcherWallpaperDirectory
                placeholderText: "~/Pictures/Wallpapers"
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                onEditingFinished: {
                    Config.launcherWallpaperDirectory = text.replace(/[\r\n\t]/g, " ").trim()
                    text = Config.launcherWallpaperDirectory
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherWallpaperDirectoryChanged() {
                        launcherWallpaperDirectoryField.text = Config.launcherWallpaperDirectory
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Пустое значение использует ~/Pictures/Wallpapers. В Launcher откройте >wallpaper; установка поддерживает plasma-apply-wallpaperimage (KDE) и swww (Wayland)."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Config.baseColor
            opacity: 0.45
        }

        Text {
            width: parent.width
            text: "Индивидуальные папки мониторов"
            color: Config.settingsSubheading
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            font.bold: true
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            width: parent.width
            text: "Пустое поле использует общую папку выше. Изменения применяются к каталогу Launcher для соответствующего выхода. Идентификатором служит точное имя коннектора, а не модель монитора."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: root.wallpaperDirectoryOverrideInventory.connected
            delegate: Item {
                id: connectedOverrideRow
                property string connectorName: String(modelData.name || "")
                width: parent.width
                height: 34

                Text {
                    x: 0
                    width: root.wallpaperOverrideLabelWidth
                    height: parent.height
                    text: connectedOverrideRow.connectorName
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }

                SettingsTextField {
                    id: connectedOverridePath
                    x: root.wallpaperOverrideLabelWidth + 6
                    width: Math.max(80, parent.width - x - 34)
                    height: 30
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.wallpaperDirectoryOverrideValue(connectedOverrideRow.connectorName)
                    placeholderText: "Общая папка"
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    Accessible.name: "Папка обоев для " + connectedOverrideRow.connectorName
                    onEditingFinished: root.setWallpaperDirectoryOverride(connectedOverrideRow.connectorName, text)
                    Connections {
                        target: Config
                        function onLauncherWallpaperDirectoryOverridesChanged() {
                            connectedOverridePath.text = root.wallpaperDirectoryOverrideValue(connectedOverrideRow.connectorName)
                        }
                    }
                }

                SettingsButton {
                    x: parent.width - width
                    width: 28
                    height: 30
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    fontSize: 14
                    borderEnabled: false
                    enabled: root.wallpaperDirectoryOverrideValue(connectedOverrideRow.connectorName).length > 0
                    tooltip: "Очистить папку для " + connectedOverrideRow.connectorName
                    onClicked: root.setWallpaperDirectoryOverride(connectedOverrideRow.connectorName, "")
                }
            }
        }

        SettingsDescription {
            width: parent.width
            visible: root.wallpaperDirectoryOverrideInventory.connected.length === 0
            text: "Нет подключённых выходов с однозначным именем коннектора. Общая папка продолжает использоваться."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            width: parent.width
            visible: root.wallpaperDirectoryOverrideInventory.unnamedCount > 0
            text: "Некоторые подключённые экраны не предоставляют имя коннектора; индивидуальная папка для них недоступна."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            width: parent.width
            visible: root.wallpaperDirectoryOverrideInventory.ambiguous.length > 0
            text: "Неоднозначные имена выходов не редактируются: " + root.wallpaperDirectoryOverrideInventory.ambiguous.map(function(entry) { return entry.names.join(" / ") }).join(", ") + ". Переименуйте или устраните дублирование в системе; override не будет применён к случайному экрану."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Text {
            width: parent.width
            visible: root.wallpaperDirectoryOverrideInventory.disconnected.length > 0
            text: "Сохранённые папки отключённых или переименованных выходов"
            color: Config.settingsSubheading
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            font.bold: true
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: root.wallpaperDirectoryOverrideInventory.disconnected
            delegate: Item {
                id: disconnectedOverrideRow
                property string connectorName: String(modelData.name || "")
                width: parent.width
                height: 34

                Text {
                    x: 0
                    width: root.wallpaperOverrideLabelWidth
                    height: parent.height
                    text: disconnectedOverrideRow.connectorName
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(9)
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }

                SettingsTextField {
                    id: disconnectedOverridePath
                    x: root.wallpaperOverrideLabelWidth + 6
                    width: Math.max(80, parent.width - x - 34)
                    height: 30
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.wallpaperDirectoryOverrideValue(disconnectedOverrideRow.connectorName)
                    placeholderText: "Сохранённая папка"
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    Accessible.name: "Сохранённая папка обоев для " + disconnectedOverrideRow.connectorName
                    onEditingFinished: root.setWallpaperDirectoryOverride(disconnectedOverrideRow.connectorName, text)
                    Connections {
                        target: Config
                        function onLauncherWallpaperDirectoryOverridesChanged() {
                            disconnectedOverridePath.text = root.wallpaperDirectoryOverrideValue(disconnectedOverrideRow.connectorName)
                        }
                    }
                }

                SettingsButton {
                    x: parent.width - width
                    width: 28
                    height: 30
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    fontSize: 14
                    borderEnabled: false
                    enabled: root.wallpaperDirectoryOverrideValue(disconnectedOverrideRow.connectorName).length > 0
                    tooltip: "Удалить сохранённую папку для " + disconnectedOverrideRow.connectorName
                    onClicked: root.setWallpaperDirectoryOverride(disconnectedOverrideRow.connectorName, "")
                }
            }
        }

        SettingsDescription {
            width: parent.width
            visible: root.wallpaperDirectoryOverrideInventory.ambiguousOverrides.length > 0
            text: "Сохранённые значения для неоднозначных имён остаются в профиле, но не применяются: " + root.wallpaperDirectoryOverrideInventory.ambiguousOverrides.map(function(entry) { return entry.name + " — " + entry.path }).join("; ")
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Connections {
            target: Quickshell
            function onScreensChanged() {
                root.wallpaperScreenInventoryRevision += 1
            }
        }

        Connections {
            target: Config
            function onLauncherWallpaperDirectoryOverridesChanged() {
                root.wallpaperScreenInventoryRevision += 1
            }
        }
    }

    SettingsTextGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        heading: "Оформление текста подсказок"
        changeKeys: ({ keys: ["launcherNavigationHintsFont", "launcherNavigationHintsFontSize", "launcherNavigationHintsColor", "launcherNavigationHintsTextX", "launcherNavigationHintsTextY"] })

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Подсказки"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "launcherNavigationHintsFont"
            fontSizeProperty: "launcherNavigationHintsFontSize"
            colorProperty: "launcherNavigationHintsColor"
            colorFallback: Config.textMuted
            offsetXProperty: "launcherNavigationHintsTextX"
            offsetYProperty: "launcherNavigationHintsTextY"
            fontSizeMinimum: 8
            fontSizeMaximum: 18
            offsetMinimum: -48
            offsetMaximum: 48
            fieldFontSize: 11
            searchPrefix: "launcher-navigation-hints-text"
            searchKeywords: "launcher панель подсказок navigation hints положение x y"
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherBackdropOpacity", "launcherBackground", "launcherRadius"] })
        heading: "Окно лаунчера"
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Скругление окна"
            SettingsNumberField {
                width: 100
                compact: true
                fieldWidth: 100
                value: Config.launcherRadius
                minimum: 0
                maximum: 40
                step: 1
                wheelStep: 1
                targetObject: Config
                targetProperty: "launcherRadius"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Затемнение фона"
            SettingsNumberField {
                width: 100
                compact: true
                fieldWidth: 100
                value: Config.launcherBackdropOpacity
                minimum: 0
                maximum: 0.95
                step: 0.05
                wheelStep: 0.05
                decimals: 2
                inputMethodHints: Qt.ImhFormattedNumbersOnly
                targetObject: Config
                targetProperty: "launcherBackdropOpacity"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }

        SettingsColorField {
            width: parent.width
            label: "Фон окна лаунчера"
            value: String(Config.launcherBackground)
            targetObject: Config
            targetProperty: "launcherBackground"
            settingsObject: root.settings
            saveOnEdit: true
            allowAlpha: true
            allowTransparent: true
            labelWidth: 190
            fieldWidth: 120
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherItemHeight", "launcherItemRadius"] })
        heading: "Элемент списка"
        padding: 8
        contentSpacing: 7

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Высота элемента списка"
            SettingsNumberField {
                width: 100
                compact: true
                fieldWidth: 100
                value: Config.launcherItemHeight
                minimum: 36
                maximum: 110
                step: 2
                wheelStep: 2
                targetObject: Config
                targetProperty: "launcherItemHeight"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Скругление элементов"
            SettingsNumberField {
                width: 100
                compact: true
                fieldWidth: 100
                value: Config.launcherItemRadius
                minimum: 0
                maximum: 30
                step: 1
                wheelStep: 1
                targetObject: Config
                targetProperty: "launcherItemRadius"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }
    }

    SettingsTextGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2
        width: parent.width
        heading: "Оформление текста заголовка"
        changeKeys: ({ keys: ["launcherTitleFont", "launcherTitleFontSize", "launcherTitleColor", "launcherTitleX", "launcherTitleY"] })

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Заголовок"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "launcherTitleFont"
            fontSizeProperty: "launcherTitleFontSize"
            colorProperty: "launcherTitleColor"
            colorFallback: Config.text
            offsetXProperty: "launcherTitleX"
            offsetYProperty: "launcherTitleY"
            fontSizeMinimum: 6
            fontSizeMaximum: 40
            offsetMinimum: -40
            offsetMaximum: 40
            fieldFontSize: 11
            searchPrefix: "launcher-title-text"
            searchKeywords: "launcher заголовок title положение x y"
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherTitleLetterSpacing", "launcherTitleText", "launcherTitleBold"] })
        heading: "Заголовок лаунчера"
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Текст заголовка"
            SettingsTextField {
                id: launcherTitleTextField
                width: Math.min(260, parent.width)
                height: 30
                text: Config.launcherTitleText
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                onEditingFinished: {
                    Config.launcherTitleText = text.replace(/[\r\n\t]/g, " ").trim().slice(0, 64) || "LAUNCHER"
                    text = Config.launcherTitleText
                    root.settings.save()
                }
                Connections { target: Config; function onLauncherTitleTextChanged() { launcherTitleTextField.text = Config.launcherTitleText } }
            }
        }

        
        
        
        
        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Межбуквенный интервал"
            SettingsNumberField { width: 100; compact: true; fieldWidth: 100; value: Config.launcherTitleLetterSpacing; minimum: 0; maximum: 12; step: 1; wheelStep: 1; targetObject: Config; targetProperty: "launcherTitleLetterSpacing"; settingsObject: root.settings; saveOnEdit: true }
        }

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Жирный заголовок"
            SettingsCheckBox {
                id: launcherTitleBoldCheckBox
                width: 58; height: 30; indicatorOnly: true
                checked: Config.launcherTitleBold
                onToggled: { Config.launcherTitleBold = checked; root.settings.save() }
                Connections { target: Config; function onLauncherTitleBoldChanged() { launcherTitleBoldCheckBox.checked = Config.launcherTitleBold } }
            }
        }
    }

    SettingsTextGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2
        width: parent.width
        heading: "Оформление текста поиска"
        changeKeys: ({ keys: ["launcherSearchFont", "launcherSearchFontSize", "launcherSearchTextColor", "launcherSearchTextX", "launcherSearchTextY"] })

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Поиск"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "launcherSearchFont"
            fontSizeProperty: "launcherSearchFontSize"
            colorProperty: "launcherSearchTextColor"
            colorFallback: Config.text
            offsetXProperty: "launcherSearchTextX"
            offsetYProperty: "launcherSearchTextY"
            fontSizeMinimum: 8
            fontSizeMaximum: 40
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "launcher-search-text"
            searchKeywords: "launcher поиск search поле ввода положение x y"
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherSearchBackground", "launcherSearchHeight", "launcherSearchPlaceholder", "launcherSearchRadius"] })
        heading: "Строка поиска"
        padding: 8
        contentSpacing: 6

        
        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Плейсхолдер поиска"
            SettingsTextField {
                id: launcherSearchPlaceholderField
                width: Math.min(260, parent.width)
                height: 30
                text: Config.launcherSearchPlaceholder
                placeholderText: "Текст-подсказка"
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                onEditingFinished: { Config.launcherSearchPlaceholder = text.replace(/[\r\n\t]/g, " ").trim().slice(0, 128); text = Config.launcherSearchPlaceholder; root.settings.save() }
                Connections { target: Config; function onLauncherSearchPlaceholderChanged() { launcherSearchPlaceholderField.text = Config.launcherSearchPlaceholder } }
            }
        }

        
        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Высота строки"
            SettingsNumberField { width: 100; compact: true; fieldWidth: 100; value: Config.launcherSearchHeight; minimum: 36; maximum: 100; step: 2; wheelStep: 2; targetObject: Config; targetProperty: "launcherSearchHeight"; settingsObject: root.settings; saveOnEdit: true }
        }

        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            labelWidth: 190
            label: "Скругление строки"
            SettingsNumberField { width: 100; compact: true; fieldWidth: 100; value: Config.launcherSearchRadius; minimum: 0; maximum: 36; step: 1; wheelStep: 1; targetObject: Config; targetProperty: "launcherSearchRadius"; settingsObject: root.settings; saveOnEdit: true }
        }

        SettingsColorField {
            width: parent.width
            label: "Фон строки поиска"
            value: String(Config.launcherSearchBackground)
            targetObject: Config
            targetProperty: "launcherSearchBackground"
            settingsObject: root.settings
            saveOnEdit: true
            allowAlpha: true
            allowTransparent: true
            labelWidth: 190
            fieldWidth: 120
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcher"
        visible: root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 3
        settingsSearchSubTabIndex: 3

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherCrossSearchCalculator", "launcherCrossSearchProjects", "launcherCrossSearchRunHistory"] })
        heading: "Сквозной поиск"
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            text: "Искать проекты из Apps"
            checked: Config.launcherCrossSearchProjects
            onToggled: {
                Config.launcherCrossSearchProjects = checked
                root.settings.save()
            }
        }

        SettingsCheckBox {
            text: "Искать сохранённые команды из Apps"
            checked: Config.launcherCrossSearchRunHistory
            onToggled: {
                Config.launcherCrossSearchRunHistory = checked
                root.settings.save()
            }
        }

        SettingsCheckBox {
            text: "Искать вычисления из Apps"
            checked: Config.launcherCrossSearchCalculator
            onToggled: {
                Config.launcherCrossSearchCalculator = checked
                root.settings.save()
            }
        }
    }

    SettingsGroup {
        id: launcherTabsSettingsGroup
        objectName: "settings-search-page:launcherTabs"
        visible: root.host && root.host.currentPageId === "launcherTabs"

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherTabOrder", "launcherTabVisible", "launcherTabLabels", "launcherTabIcons"] })
        heading: "Настройка вкладок"
        padding: 8
        contentSpacing: 5

        Row {
            width: parent.width
            height: 28
            spacing: 6

            Text {
                width: 40
                text: "Вкл."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                width: 78
                text: "Иконка"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                width: 165
                text: "Название вкладки"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                verticalAlignment: Text.AlignVCenter
            }
            Item { width: Math.max(0, parent.width - 40 - 78 - 165 - 72 - 4 * parent.spacing); height: 1 }
            Text {
                width: 72
                text: "Порядок"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
        }

        Repeater {
            id: launcherTabsRepeater
            model: root.orderedTabRows

            delegate: Row {
                id: launcherTabRow
                Behavior on y { NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic } }
                property Item reorderTargetItem: launcherTabRow
                required property var modelData
                required property int index
                width: parent.width
                height: 32
                spacing: 6

                SettingsCheckBox {
                    width: 40
                    height: 30
                    indicatorOnly: true
                    settingsSearchId: "launcher.tab." + String(launcherTabRow.modelData.id) + ".visible"
                    settingsSearchLabel: "Показывать вкладку " + String(launcherTabRow.modelData.label)
                    settingsSearchKeywords: "launcher вкладка видимость показать скрыть"
                    // Keep every checkbox interactive so a hidden final tab can
                    // always be restored. setTabVisible() still prevents hiding
                    // the last remaining visible tab.
                    checked: launcherTabRow.modelData.visible
                    onToggled: root.setTabVisible(launcherTabRow.modelData.id, checked)
                }

                SettingsTextField {
                    id: launcherTabIconField
                    width: 78
                    height: 28
                    settingsSearchId: "launcher.tab." + String(launcherTabRow.modelData.id) + ".icon"
                    settingsSearchLabel: "Иконка вкладки " + String(launcherTabRow.modelData.label)
                    settingsSearchKeywords: "launcher вкладка значок символ glyph"
                    text: launcherTabRow.modelData.icon
                    placeholderText: "Иконка"
                    color: Config.text
                    selectionColor: Config.accent
                    selectedTextColor: Config.black
                    font.family: "Symbols Nerd Font Mono"
                    font.pixelSize: Config.settingsUiSize(13)
                    horizontalAlignment: TextInput.AlignHCenter
                    activeFocusOnTab: true
                    onEditingFinished: {
                        root.setTabIcon(launcherTabRow.modelData.id, text)
                        text = root.tabIcon(launcherTabRow.modelData.id)
                    }
                }

                SettingsTextField {
                    id: launcherTabLabelField
                    width: 165
                    height: 28
                    text: launcherTabRow.modelData.label
                    placeholderText: "Название"
                    color: Config.text
                    selectionColor: Config.accent
                    selectedTextColor: Config.black
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(11)
                    activeFocusOnTab: true
                    onEditingFinished: {
                        root.setTabLabel(launcherTabRow.modelData.id, text)
                        text = root.tabLabel(launcherTabRow.modelData.id)
                    }
                }

                Item { width: Math.max(0, launcherTabRow.width - 40 - 78 - 165 - 26 - 4 * launcherTabRow.spacing); height: 1 }

                DragReorderHandle {
                    width: 26
                    height: 26
                    listRepeater: launcherTabsRepeater
                    dropIndicatorHost: launcherTabsSettingsGroup
                    itemIndex: launcherTabRow.index
                    accessibleLabel: launcherTabRow.modelData.label
                    onReorderRequested: function(fromIndex, toIndex) {
                        root.moveTabToIndex(launcherTabRow.modelData.id, toIndex)
                    }
                }
            }
        }
    }


    SettingsGroup {
        id: launcherProjectsSettingsGroup
        objectName: "settings-search-page:launcherProjects"
        visible: root.host && root.host.currentPageId === "launcherProjects"

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherProjects"] })
        heading: "Проекты"
        padding: 8
        contentSpacing: 6

        Repeater {
            id: launcherProjectsRepeater
            model: Config.launcherProjects instanceof Array ? Config.launcherProjects : []

            delegate: SettingsGroup {
                id: projectSettingsCard
                required property var modelData
                Behavior on y { NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic } }
                property Item reorderTargetItem: projectSettingsCard
                required property int index
                width: projectSettingsCard.parent ? projectSettingsCard.parent.width : root.width
                showFrame: true
                padding: 6
                contentSpacing: 4

                Row {
                    width: parent.width
                    height: 29
                    spacing: 5

                    SettingsTextField {
                        id: projectIconField
                        width: 48
                        height: 28
                        settingsSearchId: "launcher.project." + String(projectSettingsCard.modelData.id) + ".icon"
                        settingsSearchLabel: "Иконка проекта " + String(projectSettingsCard.modelData.name || (projectSettingsCard.index + 1))
                        settingsSearchKeywords: "launcher проект значок символ"
                        text: root.projectValue(projectSettingsCard.index, "icon")
                        placeholderText: "Иконка"
                        color: Config.text
                        font.family: "Symbols Nerd Font Mono"
                        font.pixelSize: Config.settingsUiSize(13)
                        horizontalAlignment: TextInput.AlignHCenter
                        onEditingFinished: root.updateProject(projectSettingsCard.index, "icon", text)
                    }

                    SettingsTextField {
                        id: projectNameField
                        width: Math.max(100, parent.width - 48 - 26 - 50 - 3 * parent.spacing)
                        height: 28
                        settingsSearchId: "launcher.project." + String(projectSettingsCard.modelData.id) + ".name"
                        settingsSearchLabel: "Название проекта " + String(projectSettingsCard.modelData.name || (projectSettingsCard.index + 1))
                        settingsSearchKeywords: "launcher проект имя название"
                        text: root.projectValue(projectSettingsCard.index, "name")
                        placeholderText: "Название"
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        onEditingFinished: root.updateProject(projectSettingsCard.index, "name", text)
                    }

                    DragReorderHandle {
                        width: 26
                        height: 26
                        listRepeater: launcherProjectsRepeater
                        dropIndicatorHost: launcherProjectsSettingsGroup
                        itemIndex: projectSettingsCard.index
                        accessibleLabel: root.projectValue(projectSettingsCard.index, "name") || "проект"
                        onReorderRequested: function(fromIndex, toIndex) {
                            root.settings.moveLauncherProjectTo(fromIndex, toIndex)
                        }
                    }

                    SettingsButton {
                        width: 50
                        height: 28
                        text: "Удалить"
                        fontSize: 9
                        radius: 4
                        fillOnHover: false
                        borderOnHover: true
                        backgroundColor: "transparent"
                        textColor: Config.text
                        onClicked: root.settings.removeLauncherProject(projectSettingsCard.index)
                    }
                }

                SettingsTextField {
                    width: parent.width
                    height: 28
                    settingsSearchId: "launcher.project." + String(projectSettingsCard.modelData.id) + ".path"
                    settingsSearchLabel: "Путь проекта " + String(projectSettingsCard.modelData.name || (projectSettingsCard.index + 1))
                    settingsSearchKeywords: "launcher проект путь каталог директория"
                    text: root.projectValue(projectSettingsCard.index, "path")
                    placeholderText: "Путь к проекту (например ~/WORK/project)"
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    onEditingFinished: root.updateProject(projectSettingsCard.index, "path", text)
                }

                SettingsTextField {
                    width: parent.width
                    height: 28
                    settingsSearchId: "launcher.project." + String(projectSettingsCard.modelData.id) + ".ide"
                    settingsSearchLabel: "IDE проекта " + String(projectSettingsCard.modelData.name || (projectSettingsCard.index + 1))
                    settingsSearchKeywords: "launcher проект ide редактор интегрированная среда разработки"
                    text: root.projectValue(projectSettingsCard.index, "ide")
                    placeholderText: "IDE: полный путь к исполняемому файлу или команда"
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    onEditingFinished: root.updateProject(projectSettingsCard.index, "ide", text)
                }
            }
        }

        SettingsButton {
            width: 165
            height: 30
            text: "+ Добавить проект"
            fontSize: 10
            radius: 4
            fillOnHover: false
            borderOnHover: true
            backgroundColor: "transparent"
            textColor: Config.text
            onClicked: root.settings.addLauncherProject()
        }
    }

    SettingsGroup {
        id: launcherActionsSettingsGroup
        objectName: "settings-search-page:launcherActions"
        visible: root.host && root.host.currentPageId === "launcherActions" && root.host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherCustomActions"] })
        heading: "Пользовательские действия"
        padding: 8
        contentSpacing: 7

        SettingsDescription {
            width: parent.width
            text: "Действия доступны в обычном поиске Apps и через префикс : с любой вкладки Launcher. Для включённого действия обязательны название и команда; краткое описание можно оставить пустым. Новая запись создаётся с пустыми полями: подсказки внутри полей показывают, что нужно ввести. При сохранении любого поля проверяются название и команда. Незаполненное обязательное поле подсвечивается мягкой красной рамкой, а сохранение блокируется до исправления. Команда запускается через Zsh от имени текущего пользователя. Добавляйте только команды, которым доверяете."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Repeater {
            id: launcherCustomActionsRepeater
            model: Array.isArray(Config.launcherCustomActions) ? Config.launcherCustomActions : []

            delegate: SettingsGroup {
                id: customActionCard
                Behavior on y { NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic } }
                property Item reorderTargetItem: customActionCard
                required property var modelData
                required property int index
                property bool validationAttempted: false
                property bool validationTargetEnabled: modelData.enabled !== false
                property var pendingEnabledOverride: null
                width: customActionCard.parent ? customActionCard.parent.width : root.width
                showFrame: true

                function saveAction(enabledOverride) {
                    var nextEnabled = enabledOverride === undefined
                        ? (pendingEnabledOverride === null ? modelData.enabled !== false : !!pendingEnabledOverride)
                        : !!enabledOverride
                    var actionName = String(customActionNameField.text || "").trim()
                    var actionCommand = String(customActionCommandField.text || "").trim()
                    var validation = LauncherActions.validateRequiredFields({
                        enabled: nextEnabled,
                        name: actionName,
                        command: actionCommand
                    })
                    validationAttempted = true
                    validationTargetEnabled = nextEnabled
                    if (!validation.valid) {
                        pendingEnabledOverride = nextEnabled
                        if (validation.missingName) customActionNameField.forceActiveFocus()
                        else if (validation.missingCommand) customActionCommandField.forceActiveFocus()
                        return false
                    }
                    root.settings.updateLauncherCustomActionFields(customActionCard.index, {
                        enabled: nextEnabled,
                        icon: customActionIconField.text,
                        name: actionName,
                        description: customActionDescriptionField.text,
                        command: actionCommand
                    })
                    validationAttempted = false
                    pendingEnabledOverride = null
                    return true
                }
                changeKeys: ({ keys: ["launcherCustomActions"] })
                padding: 6
                contentSpacing: 5

                Row {
                    width: parent.width
                    height: 30
                    spacing: 5

                    SettingsCheckBox {
                        width: 34
                        height: 28
                        indicatorOnly: true
                        settingsSearchId: "launcher.custom-action." + String(customActionCard.modelData.id) + ".enabled"
                        settingsSearchLabel: "Включено — " + String(customActionCard.modelData.name || "пользовательское действие")
                        settingsSearchKeywords: "launcher пользовательское действие включить выключить"
                        checked: customActionCard.modelData.enabled !== false
                        onToggled: customActionCard.saveAction(checked)
                    }

                    SettingsTextField {
                        id: customActionIconField
                        width: 48
                        height: 28
                        settingsSearchId: "launcher.custom-action." + String(customActionCard.modelData.id) + ".icon"
                        settingsSearchLabel: "Иконка действия " + String(customActionCard.modelData.name || "без названия")
                        settingsSearchKeywords: "launcher пользовательское действие значок символ"
                        text: String(customActionCard.modelData.icon || "󰌌")
                        placeholderText: "Иконка"
                        color: Config.text
                        font.family: "Symbols Nerd Font Mono"
                        font.pixelSize: Config.settingsUiSize(13)
                        horizontalAlignment: TextInput.AlignHCenter
                        onEditingFinished: customActionCard.saveAction()
                    }

                    SettingsTextField {
                        id: customActionNameField
                        width: Math.max(90, parent.width - 34 - 48 - 26 - 54 - 4 * parent.spacing)
                        height: 28
                        settingsSearchId: "launcher.custom-action." + String(customActionCard.modelData.id) + ".name"
                        settingsSearchLabel: "Название пользовательского действия " + String(customActionCard.modelData.name || "без названия")
                        settingsSearchKeywords: "launcher пользовательское действие имя название"
                        validationFailed: customActionCard.validationAttempted
                            && customActionCard.validationTargetEnabled && text.trim().length === 0
                        text: String(customActionCard.modelData.name || "")
                        placeholderText: "Название действия (обязательно)"
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        onEditingFinished: customActionCard.saveAction()
                    }

                    DragReorderHandle {
                        width: 26
                        height: 26
                        listRepeater: launcherCustomActionsRepeater
                        dropIndicatorHost: launcherActionsSettingsGroup
                        itemIndex: customActionCard.index
                        accessibleLabel: String(customActionCard.modelData.name || "действие")
                        onReorderRequested: function(fromIndex, toIndex) {
                            root.settings.moveLauncherCustomActionTo(fromIndex, toIndex)
                        }
                    }

                    SettingsButton {
                        width: 54
                        height: 28
                        text: "Удалить"
                        fontSize: 9
                        radius: 4
                        fillOnHover: false
                        borderOnHover: true
                        backgroundColor: "transparent"
                        textColor: Config.text
                        onClicked: root.settings.removeLauncherCustomAction(customActionCard.index)
                    }
                }

                SettingsTextField {
                    id: customActionDescriptionField
                    width: parent.width
                    height: 28
                    settingsSearchId: "launcher.custom-action." + String(customActionCard.modelData.id) + ".description"
                    settingsSearchLabel: "Описание пользовательского действия " + String(customActionCard.modelData.name || "без названия")
                    settingsSearchKeywords: "launcher пользовательское действие описание подсказка"
                    text: String(customActionCard.modelData.description || "")
                    placeholderText: "Краткое описание действия (необязательно)"
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    onEditingFinished: customActionCard.saveAction()
                }

                Row {
                    width: parent.width
                    height: 28
                    spacing: 6

                    SettingsTextField {
                        id: customActionCommandField
                        width: Math.max(100, parent.width - 130)
                        height: 28
                        settingsSearchId: "launcher.custom-action." + String(customActionCard.modelData.id) + ".command"
                        settingsSearchLabel: "Команда пользовательского действия " + String(customActionCard.modelData.name || "без названия")
                        settingsSearchKeywords: "launcher пользовательское действие команда shell запуск"
                        validationFailed: customActionCard.validationAttempted
                            && customActionCard.validationTargetEnabled && text.trim().length === 0
                        text: String(customActionCard.modelData.command || "")
                        placeholderText: "Команда для запуска (обязательно), например: foot -- nvim ~/WORK"
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        // Every commit path validates and saves the whole action, including when this
                        // field was never visited and a different field is edited or submitted.
                        onAccepted: customActionCard.saveAction()
                        onEditingFinished: customActionCard.saveAction()
                    }

                    SettingsButton {
                        width: 124
                        height: 28
                        text: "Сохранить действие"
                        fontSize: 8
                        radius: 4
                        fillOnHover: false
                        borderOnHover: true
                        backgroundColor: "transparent"
                        textColor: Config.text
                        tooltip: "Проверить обязательные поля и сохранить действие"
                        onClicked: customActionCard.saveAction()
                    }
                }
            }
        }

        SettingsButton {
            width: 175
            height: 30
            enabled: !(Array.isArray(Config.launcherCustomActions)) || Config.launcherCustomActions.length < 100
            text: "+ Добавить действие"
            fontSize: 10
            radius: 4
            fillOnHover: false
            borderOnHover: true
            backgroundColor: "transparent"
            textColor: Config.text
            onClicked: root.settings.addLauncherCustomAction()
        }
    }

    SettingsAnimationGroup {
        objectName: "settings-search-page:launcherAnimation"
        visible: root.host && root.host.currentPageId === "launcherAnimation"

        width: parent.width
        settings: root.settings
        heading: "Внутренние переходы лаунчера"
        detailsHeading: "Параметры анимации"
        profile: Config.animationLauncherMorphProfile
        duration: Config.animationLauncherMorphDuration
        changeKeys: ({ keys: ["animationLauncherMorphDuration", "animationLauncherMorphProfile"] })
        onDurationEdited: function(value) {
            Config.animationLauncherMorphDuration = Math.max(0, Math.min(5000, Math.round(Number(value) || 0)))
            root.settings.save()
        }
        onProfileEdited: function(value) {
            Config.animationLauncherMorphProfile = value
            root.settings.save()
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcherAnimationEntrance"
        visible: root.host && root.host.currentPageId === "launcherAnimation"

        width: parent.width
        showFrame: true
        settings: root.settings
        heading: "Появление Launcher"
        changeKeys: ({ keys: ["launcherEntranceStyle", "animationLauncherEntranceProfile", "animationLauncherEntranceDuration"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Направление"
            labelWidth: 190

            SettingsComboBox {
                id: launcherAnimationStyleCombo
                width: 190
                height: 30
                property var values: ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
                model: ["Автоматически от края", "Без анимации", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]
                currentIndex: Math.max(0, values.indexOf(Config.launcherEntranceStyle))
                settingsSearchable: true
                settingsSearchId: "launcher-visibility-animation-direction"
                settingsSearchLabel: "Направление появления и исчезновения Launcher"
                settingsSearchKeywords: "launcher анимация появления закрытия выезд сторона слева справа сверху снизу автоматически ближайший край animation direction slide fade none"
                onItemChosen: function(index) {
                    if (index < 0 || index >= values.length) return
                    Config.launcherEntranceStyle = values[index]
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onLauncherEntranceStyleChanged() {
                        launcherAnimationStyleCombo.currentIndex = Math.max(0, launcherAnimationStyleCombo.values.indexOf(Config.launcherEntranceStyle))
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: Config.launcherEntranceStyle === "auto"
                ? "Автоматически выбирается ближайший край монитора к положению Launcher. При закрытии окно уходит в ту же сторону."
                : (Config.launcherEntranceStyle === "none"
                    ? "Появление и закрытие Launcher происходят без анимации."
                    : "Выбранное направление используется и при появлении, и при исчезновении Launcher.")
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }

        SettingsAnimationCurveControl {
            profile: Config.animationLauncherEntranceProfile
            searchId: "launcher-visibility-animation-curve"
            searchLabel: "Кривая анимации появления Launcher"
            searchKeywords: "launcher окно появление закрытие сглаживание easing кривая"
            onProfileEdited: function(value) {
                Config.animationLauncherEntranceProfile = value
                root.settings.save()
            }
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Длительность (мс)"
            labelWidth: 190

            SettingsNumberField {
                width: 100
                height: 30
                value: Config.animationLauncherEntranceDuration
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
                targetProperty: "animationLauncherEntranceDuration"
                settingsObject: root.settings
                saveOnEdit: true
                settingsSearchable: true
                settingsSearchId: "launcher-visibility-animation-duration"
                settingsSearchLabel: "Длительность анимации Launcher"
                settingsSearchKeywords: "время скорость продолжительность миллисекунды ms duration animation launcher"
            }
        }
    }

    SettingsGroup {
        objectName: "settings-search-page:launcherApplications"
        visible: root.host && root.host.currentPageId === "launcherApplications"

        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["launcherFavoriteApps", "launcherHiddenApps"] })
        heading: "Избранные и скрытые приложения"
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Избранные приложения поднимаются в начало списка Apps. Скрытые приложения не показываются в поиске, включая фильтры @. Один и тот же пункт нельзя одновременно добавить в избранное и скрыть."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsInputField {
            id: launcherApplicationPreferenceSearch
            width: parent.width
            height: 30
            placeholderText: "Найти установленное приложение…"
            color: Config.text
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            onTextChanged: root.applicationPreferenceSearch = text
        }

        Row {
            width: parent.width
            height: 22
            spacing: 6
            Text {
                width: Math.max(80, parent.width - 150)
                text: "Приложение"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                width: 66
                text: "Избр."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                width: 66
                text: "Скрыть"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        Repeater {
            model: root.applicationPreferenceRows
            delegate: Row {
                required property var modelData
                width: parent.width
                height: 34
                spacing: 6

                Column {
                    width: Math.max(80, parent.width - 150)
                    height: parent.height
                    spacing: 1
                    Text {
                        width: parent.width
                        height: 17
                        text: modelData.name
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    Text {
                        width: parent.width
                        height: 14
                        text: modelData.comment || modelData.id
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(8)
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                SettingsCheckBox {
                    id: launcherFavoriteCheckBox
                    width: 66
                    height: 30
                    indicatorOnly: true
                    settingsSearchId: "launcher.application." + String(modelData.id) + ".favorite"
                    settingsSearchLabel: "Избранное — " + String(modelData.name || modelData.id)
                    settingsSearchKeywords: "launcher приложение избранное favorite"
                    checked: modelData.favorite
                    SettingsToolTip {
                        parent: launcherFavoriteCheckBox
                        visible: launcherFavoriteCheckBox.pointerHovered
                        text: modelData.favorite ? "Убрать из избранного" : "Добавить в избранное"
                    }
                    onToggled: root.setLauncherAppPreference("favorite", modelData.id, checked)
                }

                SettingsCheckBox {
                    id: launcherHiddenCheckBox
                    width: 66
                    height: 30
                    indicatorOnly: true
                    settingsSearchId: "launcher.application." + String(modelData.id) + ".hidden"
                    settingsSearchLabel: "Скрыто — " + String(modelData.name || modelData.id)
                    settingsSearchKeywords: "launcher приложение скрыть показать hidden"
                    checked: modelData.hidden
                    SettingsToolTip {
                        parent: launcherHiddenCheckBox
                        visible: launcherHiddenCheckBox.pointerHovered
                        text: modelData.hidden ? "Показать в Launcher Apps" : "Скрыть из Launcher Apps"
                    }
                    onToggled: root.setLauncherAppPreference("hidden", modelData.id, checked)
                }
            }
        }

        Text {
            visible: root.applicationPreferenceRows.length === 0
            width: parent.width
            text: root.applicationPreferenceSearch.trim().length > 0
                ? "Ничего не найдено."
                : "Пока нет выбранных приложений. Введите часть названия, чтобы найти приложение и добавить его в избранное или скрыть."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            descriptionConditionVisible: root.applicationPreferenceSearch.trim().length > 0 && root.applicationPreferenceRows.length === 40
            width: parent.width
            text: "Выдача ограничена 40 совпадениями. Уточните запрос, чтобы найти нужное приложение."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(8)
            wrapMode: Text.WordWrap
        }
    }

}
