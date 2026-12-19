import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../../../js/launcher/LauncherAppPreferences.js" as LauncherAppPreferences
import "../../../js/notifications/NotificationAppSearch.js" as NotificationAppSearch
import "../../../js/notifications/NotificationAppCatalog.js" as NotificationAppCatalog

Column {
    id: root

    property var host
    property var settings: Settings
    property string pageId: "notificationsDnd"
    property string dndApplicationSearch: ""
    property bool dndShowAllApplications: false

    function normalizedDndRuleIds(value) {
        return NotificationAppCatalog.normalizeDndRuleIds(value)
    }

    function migrateLegacyDndCharacterRules() {
        var allowed = root.normalizedDndRuleIds(Config.notificationsDndAllowedApps)
        var blocked = root.normalizedDndRuleIds(Config.notificationsDndBlockedApps)
        var historyIgnored = root.normalizedDndRuleIds(Config.notificationsHistoryIgnoredApps)
        var nextAllowed = allowed.join(";")
        var nextBlocked = blocked.join(";")
        var nextHistoryIgnored = historyIgnored.join(";")
        var changed = false
        if (nextAllowed !== String(Config.notificationsDndAllowedApps || "")) {
            Config.notificationsDndAllowedApps = nextAllowed
            changed = true
        }
        if (nextBlocked !== String(Config.notificationsDndBlockedApps || "")) {
            Config.notificationsDndBlockedApps = nextBlocked
            changed = true
        }
        if (nextHistoryIgnored !== String(Config.notificationsHistoryIgnoredApps || "")) {
            Config.notificationsHistoryIgnoredApps = nextHistoryIgnored
            changed = true
        }
        if (changed) root.settings.save()
    }

    function setDndApplicationRule(kind, appIds, enabled, legacyAliases) {
        var identities = root.normalizedDndRuleIds(appIds)
        var aliases = root.normalizedDndRuleIds(legacyAliases)
        if (identities.length === 0) return

        // Each column owns an independent persisted list. Do not rewrite the
        // other property when one rule is toggled.
        if (kind === "allowed") {
            var allowed = root.normalizedDndRuleIds(Config.notificationsDndAllowedApps)
            for (var a = 0; a < aliases.length; ++a)
                allowed = LauncherAppPreferences.setId(allowed, aliases[a], false)
            for (var i = 0; i < identities.length; ++i)
                allowed = LauncherAppPreferences.setId(allowed, identities[i], enabled)
            var nextAllowed = allowed.join(";")
            if (nextAllowed === String(Config.notificationsDndAllowedApps || "")) return
            Config.notificationsDndAllowedApps = nextAllowed
        } else if (kind === "blocked") {
            var blocked = root.normalizedDndRuleIds(Config.notificationsDndBlockedApps)
            for (var b = 0; b < aliases.length; ++b)
                blocked = LauncherAppPreferences.setId(blocked, aliases[b], false)
            for (var j = 0; j < identities.length; ++j)
                blocked = LauncherAppPreferences.setId(blocked, identities[j], enabled)
            var nextBlocked = blocked.join(";")
            if (nextBlocked === String(Config.notificationsDndBlockedApps || "")) return
            Config.notificationsDndBlockedApps = nextBlocked
        } else if (kind === "history") {
            var historyIgnored = root.normalizedDndRuleIds(Config.notificationsHistoryIgnoredApps)
            for (var h = 0; h < aliases.length; ++h)
                historyIgnored = LauncherAppPreferences.setId(historyIgnored, aliases[h], false)
            for (var k = 0; k < identities.length; ++k)
                historyIgnored = LauncherAppPreferences.setId(historyIgnored, identities[k], enabled)
            var nextHistoryIgnored = historyIgnored.join(";")
            if (nextHistoryIgnored === String(Config.notificationsHistoryIgnoredApps || "")) return
            Config.notificationsHistoryIgnoredApps = nextHistoryIgnored
        } else {
            return
        }
        root.settings.save()
    }

    function removeDndApplication(entry) {
        if (!entry || entry.kind === "category") return

        var senders = NotificationAppCatalog.valuesOf(Config.notificationsSeenSenders)
        var remainingSenders = NotificationAppCatalog.removeSenderById(senders, entry.id)
        var removableIds = NotificationAppCatalog.removableRuleIds(entry, remainingSenders)
        var allowed = root.normalizedDndRuleIds(Config.notificationsDndAllowedApps)
        var blocked = root.normalizedDndRuleIds(Config.notificationsDndBlockedApps)
        var historyIgnored = root.normalizedDndRuleIds(Config.notificationsHistoryIgnoredApps)

        for (var i = 0; i < removableIds.length; ++i) {
            allowed = LauncherAppPreferences.setId(allowed, removableIds[i], false)
            blocked = LauncherAppPreferences.setId(blocked, removableIds[i], false)
            historyIgnored = LauncherAppPreferences.setId(historyIgnored, removableIds[i], false)
        }

        var nextAllowed = allowed.join(";")
        var nextBlocked = blocked.join(";")
        var nextHistoryIgnored = historyIgnored.join(";")
        var settingsChanged = nextAllowed !== String(Config.notificationsDndAllowedApps || "")
            || nextBlocked !== String(Config.notificationsDndBlockedApps || "")
            || nextHistoryIgnored !== String(Config.notificationsHistoryIgnoredApps || "")

        Config.notificationsSeenSenders = remainingSenders
        if (nextAllowed !== String(Config.notificationsDndAllowedApps || ""))
            Config.notificationsDndAllowedApps = nextAllowed
        if (nextBlocked !== String(Config.notificationsDndBlockedApps || ""))
            Config.notificationsDndBlockedApps = nextBlocked
        if (nextHistoryIgnored !== String(Config.notificationsHistoryIgnoredApps || ""))
            Config.notificationsHistoryIgnoredApps = nextHistoryIgnored
        if (settingsChanged) root.settings.save()
    }

    // DND's catalog is learned from actual notification senders, not every
    // installed desktop entry. Previously configured rules are merged by the
    // search helper so they remain removable after a restart.
    readonly property var dndApplicationRows: NotificationAppSearch.buildRows(
        Config.notificationsSeenSenders || [],
        root.normalizedDndRuleIds(Config.notificationsDndAllowedApps),
        root.normalizedDndRuleIds(Config.notificationsDndBlockedApps),
        root.dndApplicationSearch, 40,
        Config.launcherFuzzySearchApps !== false,
        LauncherAppPreferences.normalizeIds(Config.launcherFavoriteApps || []),
        root.dndShowAllApplications,
        root.normalizedDndRuleIds(Config.notificationsHistoryIgnoredApps))
    readonly property int dndApplicationRowCount: Array.isArray(root.dndApplicationRows)
        ? root.dndApplicationRows.length : 0
    // Catalog-wide counters do not depend on the current query, Show All state,
    // or the 40-row search cap, so the overview always describes the whole list.
    readonly property var dndCatalogSummary: NotificationAppCatalog.summarizeSenders(
        Config.notificationsSeenSenders || [],
        root.normalizedDndRuleIds(Config.notificationsDndAllowedApps),
        root.normalizedDndRuleIds(Config.notificationsDndBlockedApps),
        root.normalizedDndRuleIds(Config.notificationsHistoryIgnoredApps))

    readonly property bool dndPage: root.pageId === "notificationsDnd" && host && host.currentPageId === root.pageId
    readonly property int dndSubTab: host ? host.currentPageSubTabIndex : 0

    Component.onCompleted: Qt.callLater(root.migrateLegacyDndCharacterRules)

    visible: host && host.currentPageId === root.pageId
    width: parent ? parent.width : 0
    spacing: 10

    SettingsGroup {
        visible: root.dndPage
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsDndAllowedApps", "notificationsDndBlockedApps", "notificationsHistoryIgnoredApps", "notificationsHistoryLimit", "notificationsHistoryRetentionDays"] })
        heading: root.dndSubTab === 0 ? "Правила приложений" : "История уведомлений"
        padding: 8
        contentSpacing: 6

        SettingsRow {
            visible: root.dndSubTab === 1
            settingsSearchSubTabIndex: 1
            width: parent.width
            height: 30
            spacing: 8
            label: "Размер истории"
            labelWidth: 120
            labelElide: Text.ElideRight
            SettingsNumberField {
                id: notificationsHistoryLimitField
                width: 100
                height: 30
                value: Config.notificationsHistoryLimit
                settingsSearchId: "notifications-history-limit"
                settingsSearchLabel: "Размер истории уведомлений"
                settingsSearchKeywords: "история уведомлений память количество записей лимит очистка хранение"
                minimum: 1
                maximum: 200
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                onValueEdited: value => {
                    Config.notificationsHistoryLimit = Math.max(1, Math.min(200, Math.round(value)))
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onNotificationsHistoryLimitChanged() {
                        notificationsHistoryLimitField.value = Config.notificationsHistoryLimit
                    }
                }
            }
        }
        SettingsDescription {
            descriptionConditionVisible: root.dndSubTab === 1
            width: parent.width
            text: "Количество последних уведомлений, сохраняемых в оперативной памяти. Допустимо от 1 до 200; содержимое не записывается на диск."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
        SettingsRow {
            visible: root.dndSubTab === 1
            settingsSearchSubTabIndex: 1
            width: parent.width
            height: 30
            spacing: 8
            label: "Срок хранения, дни"
            labelWidth: 120
            labelElide: Text.ElideRight
            SettingsNumberField {
                id: notificationsHistoryRetentionField
                width: 100
                height: 30
                value: Config.notificationsHistoryRetentionDays
                settingsSearchId: "notifications-history-retention"
                settingsSearchLabel: "Срок хранения истории уведомлений"
                settingsSearchKeywords: "история уведомлений срок возраст дней автоматическое удаление очистка памяти"
                minimum: 0
                maximum: 365
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                onValueEdited: value => {
                    Config.notificationsHistoryRetentionDays = Math.max(0, Math.min(365, Math.round(value)))
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onNotificationsHistoryRetentionDaysChanged() {
                        notificationsHistoryRetentionField.value = Config.notificationsHistoryRetentionDays
                    }
                }
            }
        }
        SettingsDescription {
            descriptionConditionVisible: root.dndSubTab === 1
            width: parent.width
            text: "0 — без ограничения по возрасту. От 1 до 365 дней — автоматически удалять более старые записи. Лимит по количеству действует всегда."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            descriptionConditionVisible: root.dndSubTab === 0
            width: parent.width
            text: "В списке появляются приложения, от которых Quickshell уже получил уведомления. «Игнор DND» оставляет их уведомления видимыми при включённом режиме. «Отключить» подавляет их уведомления при выключенном режиме. Ранее настроенные правила остаются доступны после перезапуска; кнопка с корзиной удаляет запись и оба правила."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Text {
            visible: root.dndSubTab === 0
            width: parent.width
            text: {
                var stats = root.dndCatalogSummary || ({})
                var firstLine = "Отправителей: " + (stats.senderCount || 0)
                    + " · С правилами: " + (stats.senderWithRulesCount || 0)
                    + " · Без правил: " + (stats.senderWithoutRulesCount || 0)
                var secondLine = "Игнор DND: " + (stats.ignoreDndCount || 0)
                    + " · Отключить: " + (stats.disabledOutsideDndCount || 0)
                    + " · Игнор истории: " + (stats.historyIgnoredCount || 0)
                    + " · Ранее настроено: " + (stats.savedOnlyCount || 0)
                if ((stats.unresolvedCount || 0) > 0)
                    secondLine += " · Неоднозначные: " + stats.unresolvedCount
                return firstLine + "\n" + secondLine
            }
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(8)
            wrapMode: Text.WordWrap
        }

        Row {
            visible: root.dndSubTab === 0
            width: parent.width
            height: 30
            spacing: 8
            SettingsTextField {
                id: notificationsDndApplicationSearch
                width: Math.max(100, parent.width - 126)
                height: 30
                text: root.dndApplicationSearch
                placeholderText: "Найти отправителя уведомлений…"
                settingsSearchId: "notifications-dnd-sender-search"
                settingsSearchLabel: "Поиск отправителя для правил DND"
                settingsSearchKeywords: "не беспокоить исключения разрешить подавить приложение отправитель уведомлений поиск dnd"
                settingsSearchSubTabIndex: 0
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                selectByMouse: true
                onTextEdited: root.dndApplicationSearch = text
            }
            SettingsCheckBox {
                id: notificationsDndShowAllCheck
                width: 118
                height: 30
                text: "Показать все"
                settingsSearchId: "notifications-dnd-show-all"
                settingsSearchLabel: "Показать все известные отправители уведомлений"
                settingsSearchKeywords: "не беспокоить список отправители полный каталог все приложения show all"
                settingsSearchSubTabIndex: 0
                labelFontSize: 9
                checked: root.dndShowAllApplications
                SettingsToolTip {
                    parent: notificationsDndShowAllCheck
                    visible: notificationsDndShowAllCheck.pointerHovered
                    text: "Показать всех отправителей, от которых Quickshell уже получал уведомления, а не только приложения с настроенными правилами."
                }
                onToggled: root.dndShowAllApplications = checked
            }
        }

        Row {
            visible: root.dndSubTab === 0
            width: parent.width
            height: 28
            spacing: 6
            Text {
                width: Math.max(70, parent.width - 294)
                text: "Приложение"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                width: 82
                text: "Игнор DND"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(8)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                width: 82
                text: "Отключить"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(8)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                width: 82
                text: "Игнор истории"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(8)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Item { width: 24; height: 1 }
        }

        Repeater {
            visible: root.dndSubTab === 0
            model: root.dndSubTab === 0 ? root.dndApplicationRows : []
            delegate: Item {
                required property var modelData
                width: parent.width
                height: 34
                Row {
                    anchors.fill: parent
                    spacing: 6
                    Column {
                        width: modelData.kind === "category"
                            ? parent.width : Math.max(70, parent.width - 294)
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
                        id: notificationsDndIgnoreCheckBox
                        visible: modelData.kind !== "category"
                        width: 82
                        height: 30
                        indicatorOnly: true
                        settingsSearchSubTabIndex: 0
                        settingsSearchId: "notifications-dnd-ignore-" + String(modelData.id || modelData.name || "sender")
                        settingsSearchLabel: "Игнор DND — " + String(modelData.name || modelData.id || "приложение")
                        settingsSearchKeywords: String(modelData.comment || "") + " разрешить уведомления при включённом DND исключение"
                        checked: modelData.allowed
                        enabled: modelData.unusableRule !== true
                        SettingsToolTip {
                            parent: notificationsDndIgnoreCheckBox
                            visible: notificationsDndIgnoreCheckBox.pointerHovered
                            text: modelData.unusableRule
                                ? "Нельзя однозначно определить отправителя: уведомление не содержит desktopEntry, а appName совпадает с другим приложением."
                                : (modelData.allowed
                                    ? "Игнор DND включён: уведомления приложения показываются при активном DND."
                                    : "Игнор DND выключен: при активном DND уведомления приложения подавляются.")
                        }
                        onToggled: root.setDndApplicationRule("allowed", modelData.ruleIds || [modelData.id], checked, modelData.legacyRuleIds || [])
                    }
                    SettingsCheckBox {
                        id: notificationsDndDisableCheckBox
                        visible: modelData.kind !== "category"
                        width: 82
                        height: 30
                        indicatorOnly: true
                        settingsSearchSubTabIndex: 0
                        settingsSearchId: "notifications-dnd-disable-" + String(modelData.id || modelData.name || "sender")
                        settingsSearchLabel: "Отключить — " + String(modelData.name || modelData.id || "приложение")
                        settingsSearchKeywords: String(modelData.comment || "") + " подавлять уведомления при выключенном DND блокировка"
                        checked: modelData.blocked
                        enabled: modelData.unusableRule !== true
                        SettingsToolTip {
                            parent: notificationsDndDisableCheckBox
                            visible: notificationsDndDisableCheckBox.pointerHovered
                            text: modelData.unusableRule
                                ? "Нельзя однозначно определить отправителя: уведомление не содержит desktopEntry, а appName совпадает с другим приложением."
                                : (modelData.blocked
                                    ? "Отключено: всплывающие уведомления приложения подавляются при выключенном DND."
                                    : "Включите, чтобы подавлять всплывающие уведомления приложения при выключенном DND.")
                        }
                        onToggled: root.setDndApplicationRule("blocked", modelData.ruleIds || [modelData.id], checked, modelData.legacyRuleIds || [])
                    }
                    SettingsCheckBox {
                        id: notificationsDndHistoryCheckBox
                        visible: modelData.kind !== "category"
                        width: 82
                        height: 30
                        indicatorOnly: true
                        settingsSearchSubTabIndex: 0
                        settingsSearchId: "notifications-dnd-history-ignore-" + String(modelData.id || modelData.name || "sender")
                        settingsSearchLabel: "Игнорировать в истории — " + String(modelData.name || modelData.id || "приложение")
                        settingsSearchKeywords: String(modelData.comment || "") + " история уведомлений не сохранять исключить из истории скрыть запись"
                        checked: modelData.historyIgnored === true
                        enabled: modelData.unusableRule !== true
                        SettingsToolTip {
                            parent: notificationsDndHistoryCheckBox
                            visible: notificationsDndHistoryCheckBox.pointerHovered
                            text: modelData.unusableRule
                                ? "Нельзя однозначно определить отправителя: уведомление не содержит desktopEntry, а appName совпадает с другим приложением."
                                : (modelData.historyIgnored
                                    ? "Игнорирование истории включено: новые уведомления приложения не добавляются в историю. Уже сохранённые записи остаются."
                                    : "Игнорирование истории выключено: уведомления приложения добавляются в историю.")
                        }
                        onToggled: root.setDndApplicationRule("history", modelData.ruleIds || [modelData.id], checked, modelData.legacyRuleIds || [])
                    }
                    SettingsResetButton {
                        visible: modelData.kind !== "category"
                        width: 24
                        height: 26
                        label: ""
                        iconText: "\uf1f8"
                        fontSize: 9
                        tooltip: "Удалить приложение из списка и снять все его правила"
                        emphasized: true
                        emphasizedHoverOnly: true
                        emphasizedColor: "#663333"
                        emphasizedHoverColor: "#aa3333"
                        onClicked: root.removeDndApplication(modelData)
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    z: 2
                    enabled: modelData.kind === "category"
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        root.dndApplicationSearch = "@c " + modelData.category
                        notificationsDndApplicationSearch.forceActiveFocus()
                        notificationsDndApplicationSearch.cursorPosition = root.dndApplicationSearch.length
                    }
                }
            }
        }

        SettingsDescription {
            descriptionConditionVisible: root.dndSubTab === 0 && root.dndApplicationRowCount === 0
            width: parent.width
            text: root.dndApplicationSearch.trim().startsWith("@")
                ? "@i ID\n@c category\n@d description\n@e command\n@w WM_CLASS\n@g generic name\n@k keywords\n@t apps inside terminal"
                : (root.dndApplicationSearch.trim().length > 0
                    ? "Ничего не найдено."
                    : (root.dndShowAllApplications
                        ? "Пока нет отправителей уведомлений. Приложения появятся здесь после того, как Quickshell получит от них первое уведомление."
                        : "Нет приложений с настроенными правилами. Включите «Показать все», чтобы увидеть остальных отправителей уведомлений."))
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
        SettingsDescription {
            descriptionConditionVisible: root.dndSubTab === 0 && root.dndApplicationSearch.trim().length > 0 && root.dndApplicationRowCount === 40
            width: parent.width
            text: "Показаны первые 40 совпадений. Уточните запрос, чтобы найти нужное приложение."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(8)
            wrapMode: Text.WordWrap
        }

    }


}
