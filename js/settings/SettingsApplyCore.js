.pragma library

.import "SettingsSchema.js" as Schema
.import "SettingsDefaults.js" as SettingsDefaults
.import "../power/PowerWindowActions.js" as PowerWindowActions
var SETTINGS_TAB_IDS = ["modules", "time", "dashboard", "themes", "interface", "general", "hotkeys", "powerWindow", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "osd", "calendar", "launcher", "bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications", "notifications", "notificationsDnd", "settingsWindow"]
var DEFAULT_SETTINGS_TAB_LABELS = ({modules:"Модули", time:"Часы", dashboard:"Dashboard", themes:"Темы", interface:"Интерфейс", general:"Общие", hotkeys:"Горячие клавиши", powerWindow:"Окно питания", timers:"Таймеры", player:"Плеер", mopidy:"Mopidy", weather:"Погода", cava:"CAVA", cpuRam:"CPU/RAM", network:"Сеть", volume:"Громкость", osd:"OSD", calendar:"Календарь", launcher:"Общее", bar:"Общие", barApplications:"Приложения", barKeyboard:"Раскладка", barUpdates:"Обновления", barGmail:"Gmail", barTray:"Системный лоток", barWidgets:"Пользовательские виджеты", launcherSearch:"Поиск", launcherTabs:"Вкладки", launcherProjects:"Проекты", launcherActions:"Действия", launcherAnimation:"Анимация", launcherApplications:"Приложения", notifications:"Уведомления", notificationsDnd:"Не беспокоить", settingsWindow:"Окно настроек"})

function normalizeSettingsLastActivePageId(value) {
    var pageId = typeof value === "string" ? value.trim() : ""
    return SETTINGS_TAB_IDS.indexOf(pageId) >= 0 ? pageId : "interface"
}

function fallbackNavigationOrder(source) {
    var groupOrder = ["appearance", "modules", "dashboard", "launcher", "bar", "notifications", "general"]
    var defaults = {
        appearance: ["themes", "interface", "settingsWindow"],
        modules: ["modules", "time", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "osd", "calendar"],
        dashboard: ["dashboard"],
        launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"],
        bar: ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"],
        notifications: ["notifications", "notificationsDnd"],
        general: ["general", "hotkeys", "powerWindow"]
    }
    var input = source && typeof source === "object" && !Array.isArray(source) ? source : {}
    var result = { groupOrder: [], pagesByGroup: {}, standalonePages: [] }
    var seenGroups = {}
    var savedStandaloneCandidates = Array.isArray(input.standalonePages) ? input.standalonePages : []
    var standaloneCandidateSet = {}
    for (var standaloneCandidateIndex = 0; standaloneCandidateIndex < savedStandaloneCandidates.length; ++standaloneCandidateIndex) {
        var standaloneCandidateId = savedStandaloneCandidates[standaloneCandidateIndex]
        if (typeof standaloneCandidateId === "string" && SETTINGS_TAB_IDS.indexOf(standaloneCandidateId) >= 0)
            standaloneCandidateSet[standaloneCandidateId] = true
    }
    var savedGroups = Array.isArray(input.groupOrder) ? input.groupOrder : []
    for (var g = 0; g < savedGroups.length; ++g) {
        var groupId = savedGroups[g]
        var standalonePageId = typeof groupId === "string" && groupId.indexOf("standalone:") === 0
            ? groupId.slice("standalone:".length) : ""
        var validFolder = typeof groupId === "string" && !!defaults[groupId]
        var validStandalone = standalonePageId !== "" && standaloneCandidateSet[standalonePageId] === true
        if ((validFolder || validStandalone) && !seenGroups[groupId]) {
            seenGroups[groupId] = true
            result.groupOrder.push(groupId)
        }
    }
    for (var dg = 0; dg < groupOrder.length; ++dg)
        if (!seenGroups[groupOrder[dg]]) result.groupOrder.push(groupOrder[dg])
    var savedPages = input.pagesByGroup && typeof input.pagesByGroup === "object" && !Array.isArray(input.pagesByGroup) ? input.pagesByGroup : {}
    var barPageIds = defaults.bar
    var savedBarItems = Array.isArray(savedPages.bar) ? savedPages.bar : []
    var barHasDefaultMembers = false
    for (var barPageIndex = 0; barPageIndex < barPageIds.length; ++barPageIndex) {
        var barPageId = barPageIds[barPageIndex]
        if (savedBarItems.indexOf(barPageId) >= 0) { barHasDefaultMembers = true; break }
        var assignedElsewhere = standaloneCandidateSet[barPageId] === true
        for (var savedPageGroupId in savedPages) {
            if (savedPageGroupId === "bar" || !Object.prototype.hasOwnProperty.call(savedPages, savedPageGroupId)) continue
            var savedPageGroupItems = Array.isArray(savedPages[savedPageGroupId]) ? savedPages[savedPageGroupId] : []
            if (savedPageGroupItems.indexOf(barPageId) >= 0) { assignedElsewhere = true; break }
        }
        if (!assignedElsewhere) { barHasDefaultMembers = true; break }
    }
    if (savedGroups.indexOf("bar") < 0) {
        var missingBarIndex = result.groupOrder.indexOf("bar")
        if (missingBarIndex >= 0) {
            result.groupOrder.splice(missingBarIndex, 1)
            if (barHasDefaultMembers) {
                var launcherGroupIndex = result.groupOrder.indexOf("launcher")
                result.groupOrder.splice(launcherGroupIndex >= 0 ? launcherGroupIndex + 1 : result.groupOrder.length, 0, "bar")
            }
        }
    } else if (!barHasDefaultMembers) {
        var emptyBarGroupIndex = result.groupOrder.indexOf("bar")
        if (emptyBarGroupIndex >= 0) result.groupOrder.splice(emptyBarGroupIndex, 1)
    }
    var validPages = {}
    for (var validIndex = 0; validIndex < SETTINGS_TAB_IDS.length; ++validIndex)
        validPages[SETTINGS_TAB_IDS[validIndex]] = true
    var seenPages = {}
    for (var p = 0; p < groupOrder.length; ++p) {
        var id = groupOrder[p]
        var pages = []
        var candidates = Array.isArray(savedPages[id]) ? savedPages[id] : []
        for (var c = 0; c < candidates.length; ++c) {
            var pageId = candidates[c]
            if (typeof pageId === "string" && validPages[pageId] && !seenPages[pageId]) {
                seenPages[pageId] = true
                pages.push(pageId)
            }
        }
        result.pagesByGroup[id] = pages
    }
    var savedStandalone = savedStandaloneCandidates
    for (var standaloneIndex = 0; standaloneIndex < savedStandalone.length; ++standaloneIndex) {
        var standalonePageId = savedStandalone[standaloneIndex]
        if (typeof standalonePageId === "string" && validPages[standalonePageId] && !seenPages[standalonePageId]) {
            seenPages[standalonePageId] = true
            result.standalonePages.push(standalonePageId)
        }
    }
    for (var defaultGroupIndex = 0; defaultGroupIndex < groupOrder.length; ++defaultGroupIndex) {
        var defaultGroupId = groupOrder[defaultGroupIndex]
        for (var defaultPageIndex = 0; defaultPageIndex < defaults[defaultGroupId].length; ++defaultPageIndex) {
            var defaultPageId = defaults[defaultGroupId][defaultPageIndex]
            if (!seenPages[defaultPageId]) {
                seenPages[defaultPageId] = true
                result.pagesByGroup[defaultGroupId].push(defaultPageId)
            }
        }
    }
    // Preserve sortable top-level slots for standalone tabs. Profiles saved
    // before mixed folder/tab ordering are upgraded by appending missing slots.
    var normalizedTopLevelOrder = []
    var seenStandaloneTokens = {}
    for (var topLevelIndex = 0; topLevelIndex < result.groupOrder.length; ++topLevelIndex) {
        var topLevelId = result.groupOrder[topLevelIndex]
        if (topLevelId.indexOf("standalone:") === 0) {
            var tokenPageId = topLevelId.slice("standalone:".length)
            if (result.standalonePages.indexOf(tokenPageId) < 0 || seenStandaloneTokens[tokenPageId])
                continue
            seenStandaloneTokens[tokenPageId] = true
        }
        normalizedTopLevelOrder.push(topLevelId)
    }
    for (var tokenIndex = 0; tokenIndex < result.standalonePages.length; ++tokenIndex) {
        var missingTokenPageId = result.standalonePages[tokenIndex]
        if (!seenStandaloneTokens[missingTokenPageId]) {
            normalizedTopLevelOrder.push("standalone:" + missingTokenPageId)
            seenStandaloneTokens[missingTokenPageId] = true
        }
    }
    result.groupOrder = normalizedTopLevelOrder
    return result
}

function fallbackNavigationOrderFromLegacy(source) {
    var order = fallbackNavigationOrder(null)
    var pagesByGroup = {}
    for (var i = 0; i < order.groupOrder.length; ++i) pagesByGroup[order.groupOrder[i]] = []
    var seen = {}
    var saved = Array.isArray(source) ? source : []
    for (var j = 0; j < saved.length; ++j) {
        var pageId = saved[j]
        if (typeof pageId !== "string" || seen[pageId]) continue
        var groupId = "general"
        for (var k = 0; k < order.groupOrder.length; ++k) {
            var candidateGroup = order.groupOrder[k]
            if (order.pagesByGroup[candidateGroup].indexOf(pageId) >= 0) { groupId = candidateGroup; break }
        }
        if (!pagesByGroup[groupId]) continue
        seen[pageId] = true
        pagesByGroup[groupId].push(pageId)
    }
    return fallbackNavigationOrder({ groupOrder: order.groupOrder, pagesByGroup: pagesByGroup })
}

function normalizeNavigationOrderForOwner(owner, source) {
    return owner && typeof owner.normalizeSettingsNavigationOrder === "function"
        ? owner.normalizeSettingsNavigationOrder(source) : fallbackNavigationOrder(source)
}

function legacyNavigationOrderForOwner(owner, source) {
    return owner && typeof owner.settingsNavigationOrderFromLegacyTabOrder === "function"
        ? owner.settingsNavigationOrderFromLegacyTabOrder(source) : fallbackNavigationOrderFromLegacy(source)
}

function normalizeSettingsTabLabel(value, fallback) {
    // Labels must remain simple strings. Ignore malformed objects/arrays instead
    // of turning them into UI text such as "[object Object]".
    if (typeof value !== "string") return fallback
    var label = value.trim().slice(0, 32)
    return label || fallback
}

function normalizeSettingsTabLabels(source, current) {
    // Rebuild the map from the supported IDs only. This drops stale/unknown
    // keys from edited files and prevents bad values from leaking across
    // profile switches while still allowing partial updates to preserve labels.
    var result = ({})
    var currentIsObject = current && typeof current === "object" && !(current instanceof Array)
    var sourceIsObject = source && typeof source === "object" && !(source instanceof Array)
    for (var i = 0; i < SETTINGS_TAB_IDS.length; ++i) {
        var id = SETTINGS_TAB_IDS[i]
        var fallback = DEFAULT_SETTINGS_TAB_LABELS[id]
        var currentLabel = currentIsObject && Object.prototype.hasOwnProperty.call(current, id)
            ? normalizeSettingsTabLabel(current[id], fallback) : fallback
        result[id] = sourceIsObject && Object.prototype.hasOwnProperty.call(source, id)
            ? normalizeSettingsTabLabel(source[id], fallback) : currentLabel
    }
    return result
}

function apply(owner, Config, o) {
        if (o.weatherToken !== undefined) owner.weatherToken = String(o.weatherToken).trim()
        var normalizedTextStyleOutlines = Schema.normalizeTextStyleOutlineSettings(
            o.textStyleOutlineSettings !== undefined ? o.textStyleOutlineSettings : ({}), false)
        var hadPlayerOutlineRole = normalizedTextStyleOutlines.playerMetaFont !== undefined
        normalizedTextStyleOutlines = Schema.migrateLegacyPlayerTextOutlineSettings(
            o, normalizedTextStyleOutlines, false)
        Config.textStyleOutlineSettings = normalizedTextStyleOutlines
        if (!hadPlayerOutlineRole && normalizedTextStyleOutlines.playerMetaFont !== undefined)
            owner.profileMigrationPending = true
        if (o.font !== undefined) Config.font = String(o.font)
        if (o.fontSize !== undefined) {
            var fs = Number(o.fontSize)
            if (isFinite(fs)) Config.fontSize = Math.max(6, Math.min(32, Math.round(fs)))
        }
        if (o.settingsFont !== undefined) Config.settingsFont = String(o.settingsFont)
        if (o.settingsShowDescriptions !== undefined) Config.settingsShowDescriptions = o.settingsShowDescriptions !== false
        if (o.settingsDescriptionIcon !== undefined) {
            var settingsDescriptionIcon = String(o.settingsDescriptionIcon).replace(/[\r\n\t]/g, " ").slice(0, 32)
            Config.settingsDescriptionIcon = settingsDescriptionIcon.trim() || ""
        }
        if (o.settingsDescriptionIconSize !== undefined) {
            var settingsDescriptionIconSize = Number(o.settingsDescriptionIconSize)
            if (isFinite(settingsDescriptionIconSize))
                Config.settingsDescriptionIconSize = Math.max(6, Math.min(16, Math.round(settingsDescriptionIconSize)))
        }
        if (o.settingsDescriptionIconColor !== undefined) {
            var settingsDescriptionIconColor = String(o.settingsDescriptionIconColor || "").trim()
            Config.settingsDescriptionIconColor = settingsDescriptionIconColor === ""
                || /^#[0-9a-fA-F]{6}$/.test(settingsDescriptionIconColor)
                || /^#[0-9a-fA-F]{8}$/.test(settingsDescriptionIconColor)
                ? settingsDescriptionIconColor : ""
        }
        ;["settingsDescriptionIconX", "settingsDescriptionIconY"].forEach(function(key) {
            if (o[key] !== undefined) {
                var offset = Number(o[key])
                if (isFinite(offset)) Config[key] = Math.max(-20, Math.min(20, Math.round(offset)))
            }
        })
        var activeTabStyles = ["border_text", "border", "background", "text", "underline"]
        if (o.settingsSidebarActiveTabStyle !== undefined) {
            var sidebarActiveTabStyle = String(o.settingsSidebarActiveTabStyle || "border_text")
            Config.settingsSidebarActiveTabStyle = activeTabStyles.indexOf(sidebarActiveTabStyle) >= 0
                ? sidebarActiveTabStyle : "border_text"
        }
        if (o.settingsSubTabActiveTabStyle !== undefined) {
            var subTabActiveTabStyle = String(o.settingsSubTabActiveTabStyle || "border_text")
            Config.settingsSubTabActiveTabStyle = activeTabStyles.indexOf(subTabActiveTabStyle) >= 0
                ? subTabActiveTabStyle : "border_text"
        }
        if (o.settingsActiveTabColor !== undefined) {
            var activeTabColor = String(o.settingsActiveTabColor || "")
            Config.settingsActiveTabColor = activeTabColor === "" || /^#[0-9a-fA-F]{6}$/.test(activeTabColor)
                || /^#[0-9a-fA-F]{8}$/.test(activeTabColor) ? activeTabColor : ""
        }
        if (o.settingsFontSize !== undefined) {
            var sfs = Number(o.settingsFontSize)
            if (isFinite(sfs)) Config.settingsFontSize = Math.max(6, Math.min(32, Math.round(sfs)))
        }
        // Global UI/font scales are percentage multipliers. Clamp persisted or
        // hand-edited profile values so malformed data cannot collapse a surface.
        if (o.uiScale !== undefined) {
            var moduleUiScale = Number(o.uiScale)
            if (isFinite(moduleUiScale)) Config.uiScale = Math.max(75, Math.min(150, Math.round(moduleUiScale)))
        }
        if (o.fontScale !== undefined) {
            var moduleFontScale = Number(o.fontScale)
            if (isFinite(moduleFontScale)) Config.fontScale = Math.max(75, Math.min(150, Math.round(moduleFontScale)))
        }
        if (o.settingsUiScale !== undefined) {
            var settingsUiScale = Number(o.settingsUiScale)
            if (isFinite(settingsUiScale)) Config.settingsUiScale = Math.max(75, Math.min(150, Math.round(settingsUiScale)))
        }
        if (o.settingsFontScale !== undefined) {
            var settingsFontScale = Number(o.settingsFontScale)
            if (isFinite(settingsFontScale)) Config.settingsFontScale = Math.max(75, Math.min(150, Math.round(settingsFontScale)))
        }
        if (o.cornerRadiusScale !== undefined) {
            var cornerRadiusScale = Number(o.cornerRadiusScale)
            if (isFinite(cornerRadiusScale)) Config.cornerRadiusScale = Math.max(50, Math.min(150, Math.round(cornerRadiusScale)))
        }
        if (o.buttonBordersEnabled !== undefined) Config.buttonBordersEnabled = o.buttonBordersEnabled !== false
        if (o.inputBordersEnabled !== undefined) Config.inputBordersEnabled = o.inputBordersEnabled !== false
        if (o.popupBordersEnabled !== undefined) Config.popupBordersEnabled = o.popupBordersEnabled !== false
        if (o.cardBordersEnabled !== undefined) Config.cardBordersEnabled = o.cardBordersEnabled !== false
        if (o.settingsPadding !== undefined) {
            var sp = Number(o.settingsPadding)
            if (isFinite(sp)) Config.settingsPadding = Math.max(0, Math.min(40, Math.round(sp)))
        }
        if (o.settingsSpacing !== undefined) {
            var ss = Number(o.settingsSpacing)
            if (isFinite(ss)) Config.settingsSpacing = Math.max(0, Math.min(40, Math.round(ss)))
        }
        if (o.settingsSearchHighlightColor !== undefined)
            Config.settingsSearchHighlightColor = Schema.normalizeSavedColor(o.settingsSearchHighlightColor, String(Config.settingsSearchHighlightColor))
        if (o.settingsSearchHighlightBorderWidth !== undefined) {
            var searchBorderWidth = Number(o.settingsSearchHighlightBorderWidth)
            if (isFinite(searchBorderWidth))
                Config.settingsSearchHighlightBorderWidth = Math.max(1, Math.min(5, Math.round(searchBorderWidth)))
        }
        if (o.settingsSearchMatchCountFontSize !== undefined) {
            var searchCountFontSize = Number(o.settingsSearchMatchCountFontSize)
            if (isFinite(searchCountFontSize))
                Config.settingsSearchMatchCountFontSize = Math.max(6, Math.min(12, Math.round(searchCountFontSize)))
        }
        if (o.settingsSearchVisible !== undefined)
            Config.settingsSearchVisible = o.settingsSearchVisible === true
        if (o.settingsLastActivePageId !== undefined)
            Config.settingsLastActivePageId = normalizeSettingsLastActivePageId(o.settingsLastActivePageId)
        if (o.settingsNavigationOrder !== undefined) {
            Config.settingsNavigationOrder = normalizeNavigationOrderForOwner(owner, o.settingsNavigationOrder)
        } else if (o.settingsTabOrder !== undefined) {
            // One-time migration from the old flat list. The former group order
            // was fixed, so only per-group page order can be recovered.
            Config.settingsNavigationOrder = legacyNavigationOrderForOwner(owner, o.settingsTabOrder)
        }
        if (o.settingsTabLabels !== undefined) {
            var normalizedSettingsLabels = normalizeSettingsTabLabels(o.settingsTabLabels, Config.settingsTabLabels)
            // The old single Launcher page is now the first child of its sidebar folder.
            if (normalizedSettingsLabels.launcher === "Лаунчер") normalizedSettingsLabels.launcher = "Общее"
            Config.settingsTabLabels = normalizedSettingsLabels
        }
        if (o.settingsNavigationCollapsedGroups !== undefined)
            Config.settingsNavigationCollapsedGroups = Schema.normalizeSettingsNavigationCollapsedGroups(
                o.settingsNavigationCollapsedGroups, Config.settingsNavigationCollapsedGroups)
        // Older profiles do not contain bindings; keep only an object container.
        // HotkeyRegistry performs action/sequence validation whenever bindings are read.
        Config.hotkeyBindings = o.hotkeyBindings && typeof o.hotkeyBindings === "object"
            && !Array.isArray(o.hotkeyBindings) ? o.hotkeyBindings : ({})
        Config.powerWindowBackdropEnabled = o.powerWindowBackdropEnabled !== false
        Config.powerWindowEnabledActions = PowerWindowActions.normalizeEnabledActions(o.powerWindowEnabledActions)
        Config.powerWindowActionOrder = PowerWindowActions.normalizeActionOrder(o.powerWindowActionOrder)
        var powerWindowIconRoles = ["Lock", "Suspend", "Hibernate", "Reboot", "Poweroff"]
        for (var powerIconIndex = 0; powerIconIndex < powerWindowIconRoles.length; ++powerIconIndex) {
            var powerIconPrefix = "powerWindow" + powerWindowIconRoles[powerIconIndex] + "Icon"
            if (o[powerIconPrefix] !== undefined) {
                var powerIconGlyph = typeof o[powerIconPrefix] === "string" ? o[powerIconPrefix].replace(/[\r\n\t]/g, " ").trim().slice(0, 32) : ""
                Config[powerIconPrefix] = powerIconGlyph || String(SettingsDefaults.value(powerIconPrefix) || "")
            }
            if (o[powerIconPrefix + "Size"] !== undefined) { var powerIconSize = Number(o[powerIconPrefix + "Size"]); if (isFinite(powerIconSize)) Config[powerIconPrefix + "Size"] = Math.max(8, Math.min(48, Math.round(powerIconSize))) }
            if (o[powerIconPrefix + "Color"] !== undefined) { var powerIconColor = typeof o[powerIconPrefix + "Color"] === "string" ? o[powerIconPrefix + "Color"].trim() : ""; Config[powerIconPrefix + "Color"] = powerIconColor === "" ? "" : Schema.normalizeSavedColor(powerIconColor, "") }
            if (o[powerIconPrefix + "X"] !== undefined) { var powerIconX = Number(o[powerIconPrefix + "X"]); if (isFinite(powerIconX)) Config[powerIconPrefix + "X"] = Math.round(powerIconX) }
            if (o[powerIconPrefix + "Y"] !== undefined) { var powerIconY = Number(o[powerIconPrefix + "Y"]); if (isFinite(powerIconY)) Config[powerIconPrefix + "Y"] = Math.round(powerIconY) }
            if (o[powerIconPrefix + "Enabled"] !== undefined) Config[powerIconPrefix + "Enabled"] = o[powerIconPrefix + "Enabled"] === true
        }
        var powerWindowStyle = String(o.animationPowerWindowVisibilityStyle || Config.animationPowerWindowVisibilityStyle)
        if (["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"].indexOf(powerWindowStyle) >= 0)
            Config.animationPowerWindowVisibilityStyle = powerWindowStyle
        Config.animationPowerWindowVisibilityProfile = Schema.normalizeAnimationProfileValue(o.animationPowerWindowVisibilityProfile) || Config.animationPowerWindowVisibilityProfile
        var powerWindowDuration = Number(o.animationPowerWindowVisibilityDuration)
        if (o.animationPowerWindowVisibilityDuration !== undefined && isFinite(powerWindowDuration))
            Config.animationPowerWindowVisibilityDuration = Math.max(0, Math.min(5000, Math.round(powerWindowDuration)))
        if (o.notificationsDoNotDisturb !== undefined) Config.notificationsDoNotDisturb = o.notificationsDoNotDisturb === true
        if (o.notificationsDndAllowedApps !== undefined) Config.notificationsDndAllowedApps = String(o.notificationsDndAllowedApps || "").slice(0, 4096)
        if (o.notificationsDndBlockedApps !== undefined) Config.notificationsDndBlockedApps = String(o.notificationsDndBlockedApps || "").slice(0, 4096)
        if (o.notificationsHistoryIgnoredApps !== undefined) Config.notificationsHistoryIgnoredApps = String(o.notificationsHistoryIgnoredApps || "").slice(0, 4096)
        if (o.notificationsHistoryLimit !== undefined) {
            var notificationHistoryLimit = Number(o.notificationsHistoryLimit)
            if (isFinite(notificationHistoryLimit)) Config.notificationsHistoryLimit = Math.max(1, Math.min(200, Math.round(notificationHistoryLimit)))
        }
        if (o.notificationsHistoryRetentionDays !== undefined) {
            var notificationHistoryRetentionDays = Number(o.notificationsHistoryRetentionDays)
            if (isFinite(notificationHistoryRetentionDays)) Config.notificationsHistoryRetentionDays = Math.max(0, Math.min(365, Math.round(notificationHistoryRetentionDays)))
        }
        if (o.notificationsDefaultTimeout !== undefined) {
            var notificationTimeout = Number(o.notificationsDefaultTimeout)
            if (isFinite(notificationTimeout)) Config.notificationsDefaultTimeout = Math.max(0, Math.min(120000, Math.round(notificationTimeout)))
        }
        if (o.notificationsCriticalTimeout !== undefined) {
            var criticalNotificationTimeout = Number(o.notificationsCriticalTimeout)
            if (isFinite(criticalNotificationTimeout)) Config.notificationsCriticalTimeout = Math.max(0, Math.min(120000, Math.round(criticalNotificationTimeout)))
        }
        if (o.notificationsShowTimeoutIndicator !== undefined) Config.notificationsShowTimeoutIndicator = !!o.notificationsShowTimeoutIndicator
        if (o.notificationsTimeoutIndicatorColor !== undefined) {
            var timeoutIndicatorColor = typeof o.notificationsTimeoutIndicatorColor === "string"
                ? o.notificationsTimeoutIndicatorColor.trim() : ""
            Config.notificationsTimeoutIndicatorColor = timeoutIndicatorColor === ""
                ? "" : Schema.normalizeSavedColor(timeoutIndicatorColor, "")
        }
        if (o.notificationsTimeoutIndicatorStyle !== undefined) {
            var notificationIndicatorStyle = String(o.notificationsTimeoutIndicatorStyle)
            Config.notificationsTimeoutIndicatorStyle = ["bar", "border", "background"].indexOf(notificationIndicatorStyle) >= 0 ? notificationIndicatorStyle : "bar"
        }
        if (o.notificationsTimeoutIndicatorDirection !== undefined) {
            Config.notificationsTimeoutIndicatorDirection = String(o.notificationsTimeoutIndicatorDirection) === "counterclockwise"
                ? "counterclockwise" : "clockwise"
        }
        if (o.notificationsTimeoutBackgroundMode !== undefined) {
            var notificationBackgroundMode = String(o.notificationsTimeoutBackgroundMode)
            Config.notificationsTimeoutBackgroundMode = ["shrink", "fade"].indexOf(notificationBackgroundMode) >= 0
                ? notificationBackgroundMode : "shrink"
        }
        if (o.notificationsTimeoutBackgroundDirection !== undefined) {
            var notificationBackgroundDirection = String(o.notificationsTimeoutBackgroundDirection)
            Config.notificationsTimeoutBackgroundDirection = ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(notificationBackgroundDirection) >= 0
                ? notificationBackgroundDirection : "left-to-right"
        }
        // One-time compatibility inputs for older corner/offset placement.
        // Notifications.qml converts them to absolute module geometry once a target screen is known.
        if (o.notificationsPosition !== undefined) {
            var legacyPosition = String(o.notificationsPosition)
            Config.notificationsLegacyPosition = ["top-right", "top-left", "bottom-right", "bottom-left"].indexOf(legacyPosition) >= 0
                ? legacyPosition : "top-right"
            if (o.notificationsVerticalAnchor === undefined)
                Config.notificationsVerticalAnchor = legacyPosition.indexOf("bottom-") === 0 ? "bottom" : "top"
        }
        if (o.notificationsVerticalAnchor !== undefined) {
            var verticalAnchor = String(o.notificationsVerticalAnchor).toLowerCase()
            Config.notificationsVerticalAnchor = verticalAnchor === "bottom" ? "bottom" : "top"
        }
        var legacyNotificationMargin = o.notificationsMargin !== undefined ? Number(o.notificationsMargin) : NaN
        if (o.notificationsPosition === undefined
                && (o.notificationsOffsetX !== undefined || o.notificationsOffsetY !== undefined || isFinite(legacyNotificationMargin)))
            Config.notificationsLegacyPosition = "top-right"
        if (o.notificationsOffsetX !== undefined) {
            var legacyOffsetX = Number(o.notificationsOffsetX)
            if (isFinite(legacyOffsetX)) Config.notificationsLegacyOffsetX = Math.max(0, Math.min(500, Math.round(legacyOffsetX)))
        } else if (isFinite(legacyNotificationMargin)) {
            Config.notificationsLegacyOffsetX = Math.max(0, Math.min(500, Math.round(legacyNotificationMargin)))
        }
        if (o.notificationsOffsetY !== undefined) {
            var legacyOffsetY = Number(o.notificationsOffsetY)
            if (isFinite(legacyOffsetY)) Config.notificationsLegacyOffsetY = Math.max(0, Math.min(500, Math.round(legacyOffsetY)))
        } else if (isFinite(legacyNotificationMargin)) {
            Config.notificationsLegacyOffsetY = Math.max(0, Math.min(500, Math.round(legacyNotificationMargin)))
        }
        if (o.notificationsCardWidth !== undefined) { var notificationWidth = Number(o.notificationsCardWidth); if (isFinite(notificationWidth)) Config.notificationsCardWidth = Math.max(280, Math.min(600, Math.round(notificationWidth))) }
        if (o.notificationsCardSpacing !== undefined) { var notificationSpacing = Number(o.notificationsCardSpacing); if (isFinite(notificationSpacing)) Config.notificationsCardSpacing = Math.max(0, Math.min(32, Math.round(notificationSpacing))) }
        if (o.notificationsImageHeight !== undefined) { var notificationImageHeight = Number(o.notificationsImageHeight); if (isFinite(notificationImageHeight)) Config.notificationsImageHeight = Math.max(0, Math.min(320, Math.round(notificationImageHeight))) }
        if (o.notificationsBackgroundColor !== undefined) Config.notificationsBackgroundColor = Schema.normalizeSavedColor(o.notificationsBackgroundColor, "#4d000000")
        if (o.notificationsCloseIcon !== undefined) {
            var closeIcon = typeof o.notificationsCloseIcon === "string"
                ? o.notificationsCloseIcon.replace(/[\r\n\t]/g, " ").trim().slice(0, 32) : ""
            Config.notificationsCloseIcon = closeIcon || "×"
        }
        if (o.notificationsCloseIconSize !== undefined) {
            var closeIconSize = Number(o.notificationsCloseIconSize)
            if (isFinite(closeIconSize)) Config.notificationsCloseIconSize = Math.max(8, Math.min(48, Math.round(closeIconSize)))
        }
        if (o.notificationsCloseIconColor !== undefined) {
            var closeIconColor = typeof o.notificationsCloseIconColor === "string" ? o.notificationsCloseIconColor.trim() : ""
            Config.notificationsCloseIconColor = closeIconColor === "" ? "" : Schema.normalizeSavedColor(closeIconColor, "")
        }
        if (o.notificationsCloseIconX !== undefined) {
            var closeIconX = Number(o.notificationsCloseIconX)
            if (isFinite(closeIconX)) Config.notificationsCloseIconX = Math.max(-20, Math.min(20, Math.round(closeIconX)))
        }
        if (o.notificationsCloseIconY !== undefined) {
            var closeIconY = Number(o.notificationsCloseIconY)
            if (isFinite(closeIconY)) Config.notificationsCloseIconY = Math.max(-20, Math.min(20, Math.round(closeIconY)))
        }
        if (o.notificationsCloseIconEnabled !== undefined) Config.notificationsCloseIconEnabled = !!o.notificationsCloseIconEnabled
        if (o.notificationsSummaryFont !== undefined) {
            Config.notificationsSummaryFont = typeof o.notificationsSummaryFont === "string"
                ? o.notificationsSummaryFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
        }
        if (o.notificationsSummaryFontSize !== undefined) {
            var summaryFontSize = Number(o.notificationsSummaryFontSize)
            if (isFinite(summaryFontSize)) Config.notificationsSummaryFontSize = Math.max(8, Math.min(32, Math.round(summaryFontSize)))
        }
        if (o.notificationsSummaryColor !== undefined) {
            var summaryColor = typeof o.notificationsSummaryColor === "string" ? o.notificationsSummaryColor.trim() : ""
            Config.notificationsSummaryColor = summaryColor === "" ? "" : Schema.normalizeSavedColor(summaryColor, "")
        }
        if (o.notificationsSummaryX !== undefined) { var notificationSummaryX = Number(o.notificationsSummaryX); if (isFinite(notificationSummaryX)) Config.notificationsSummaryX = Math.max(-100, Math.min(100, Math.round(notificationSummaryX))) }
        if (o.notificationsSummaryY !== undefined) { var notificationSummaryY = Number(o.notificationsSummaryY); if (isFinite(notificationSummaryY)) Config.notificationsSummaryY = Math.max(-100, Math.min(100, Math.round(notificationSummaryY))) }
        if (o.notificationsAppNameFont !== undefined) {
            Config.notificationsAppNameFont = typeof o.notificationsAppNameFont === "string"
                ? o.notificationsAppNameFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
        }
        if (o.notificationsAppNameFontSize !== undefined) {
            var appNameFontSize = Number(o.notificationsAppNameFontSize)
            if (isFinite(appNameFontSize)) Config.notificationsAppNameFontSize = Math.max(8, Math.min(24, Math.round(appNameFontSize)))
        }
        if (o.notificationsAppNameColor !== undefined) {
            var appNameColor = typeof o.notificationsAppNameColor === "string" ? o.notificationsAppNameColor.trim() : ""
            Config.notificationsAppNameColor = appNameColor === "" ? "" : Schema.normalizeSavedColor(appNameColor, "")
        }
        if (o.notificationsAppNameX !== undefined) { var notificationAppNameX = Number(o.notificationsAppNameX); if (isFinite(notificationAppNameX)) Config.notificationsAppNameX = Math.max(-100, Math.min(100, Math.round(notificationAppNameX))) }
        if (o.notificationsAppNameY !== undefined) { var notificationAppNameY = Number(o.notificationsAppNameY); if (isFinite(notificationAppNameY)) Config.notificationsAppNameY = Math.max(-100, Math.min(100, Math.round(notificationAppNameY))) }
        if (o.notificationsAppNameBold !== undefined) Config.notificationsAppNameBold = !!o.notificationsAppNameBold
        if (o.notificationsLeadingVisualSize !== undefined) {
            var leadingVisualSize = Number(o.notificationsLeadingVisualSize)
            if (isFinite(leadingVisualSize)) Config.notificationsLeadingVisualSize = Math.max(24, Math.min(72, Math.round(leadingVisualSize)))
        }
        if (o.notificationsLeadingVisualRadius !== undefined) {
            var leadingVisualRadius = Number(o.notificationsLeadingVisualRadius)
            if (isFinite(leadingVisualRadius)) Config.notificationsLeadingVisualRadius = Math.max(0, Math.min(36, Math.round(leadingVisualRadius)))
        }
        if (o.notificationsCardPadding !== undefined) {
            var notificationCardPadding = Number(o.notificationsCardPadding)
            if (isFinite(notificationCardPadding)) Config.notificationsCardPadding = Math.max(0, Math.min(32, Math.round(notificationCardPadding)))
        }
        if (o.notificationsBodyFont !== undefined) {
            Config.notificationsBodyFont = typeof o.notificationsBodyFont === "string"
                ? o.notificationsBodyFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
        }
        if (o.notificationsBodyFontSize !== undefined) {
            var notificationBodyFontSize = Number(o.notificationsBodyFontSize)
            if (isFinite(notificationBodyFontSize)) Config.notificationsBodyFontSize = Math.max(8, Math.min(32, Math.round(notificationBodyFontSize)))
        }
        if (o.notificationsBodyColor !== undefined) {
            var bodyColor = typeof o.notificationsBodyColor === "string" ? o.notificationsBodyColor.trim() : ""
            Config.notificationsBodyColor = bodyColor === "" ? "" : Schema.normalizeSavedColor(bodyColor, "")
        }
        if (o.notificationsBodyX !== undefined) { var notificationBodyX = Number(o.notificationsBodyX); if (isFinite(notificationBodyX)) Config.notificationsBodyX = Math.max(-100, Math.min(100, Math.round(notificationBodyX))) }
        if (o.notificationsBodyY !== undefined) { var notificationBodyY = Number(o.notificationsBodyY); if (isFinite(notificationBodyY)) Config.notificationsBodyY = Math.max(-100, Math.min(100, Math.round(notificationBodyY))) }
        if (o.notificationsShowAppName !== undefined) Config.notificationsShowAppName = !!o.notificationsShowAppName
        if (o.notificationsShowAppIcon !== undefined) Config.notificationsShowAppIcon = !!o.notificationsShowAppIcon
        if (o.notificationsShowAppIconBackground !== undefined) Config.notificationsShowAppIconBackground = !!o.notificationsShowAppIconBackground
        if (o.notificationsShowBodyImages !== undefined) Config.notificationsShowBodyImages = !!o.notificationsShowBodyImages
        if (o.notificationsShowProgress !== undefined) Config.notificationsShowProgress = !!o.notificationsShowProgress
        if (o.ledFont !== undefined) Config.ledFont = String(o.ledFont)
        if (o.clockFont !== undefined) {
            Config.clockFont = typeof o.clockFont === "string"
                ? o.clockFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
        }
        if (o.clockDateFont !== undefined) {
            Config.clockDateFont = typeof o.clockDateFont === "string"
                ? o.clockDateFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
        }
        if (o.clockFontSize !== undefined) { var clockFontSize = Number(o.clockFontSize); if (isFinite(clockFontSize)) Config.clockFontSize = Math.max(24, Math.min(72, Math.round(clockFontSize))) }
        if (o.clockDateFontSize !== undefined) { var clockDateFontSize = Number(o.clockDateFontSize); if (isFinite(clockDateFontSize)) Config.clockDateFontSize = Math.max(12, Math.min(36, Math.round(clockDateFontSize))) }
        if (o.clockWeekdayFont !== undefined) {
            Config.clockWeekdayFont = typeof o.clockWeekdayFont === "string"
                ? o.clockWeekdayFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : "Ubuntu"
        }
        if (o.clockWeekdayFontSize !== undefined) { var clockWeekdayFontSize = Number(o.clockWeekdayFontSize); if (isFinite(clockWeekdayFontSize)) Config.clockWeekdayFontSize = Math.max(8, Math.min(24, Math.round(clockWeekdayFontSize))) }
        if (o.clockTimeColor !== undefined) {
            var clockTimeColor = typeof o.clockTimeColor === "string" ? o.clockTimeColor.trim() : ""
            Config.clockTimeColor = clockTimeColor === "" ? "" : Schema.normalizeSavedColor(clockTimeColor, "")
        }
        if (o.clockDateColor !== undefined) {
            var clockDateColor = typeof o.clockDateColor === "string" ? o.clockDateColor.trim() : ""
            Config.clockDateColor = clockDateColor === "" ? "" : Schema.normalizeSavedColor(clockDateColor, "")
        }
        if (o.clockWeekdayColor !== undefined) {
            var clockWeekdayColor = typeof o.clockWeekdayColor === "string" ? o.clockWeekdayColor.trim() : ""
            Config.clockWeekdayColor = clockWeekdayColor === "" ? "" : Schema.normalizeSavedColor(clockWeekdayColor, "")
        }
        if (o.clockTimeOffsetX !== undefined) { var clockTimeOffsetX = Number(o.clockTimeOffsetX); if (isFinite(clockTimeOffsetX)) Config.clockTimeOffsetX = Math.max(-100, Math.min(100, Math.round(clockTimeOffsetX))) }
        if (o.clockTimeOffsetY !== undefined) { var clockTimeOffsetY = Number(o.clockTimeOffsetY); if (isFinite(clockTimeOffsetY)) Config.clockTimeOffsetY = Math.max(-100, Math.min(100, Math.round(clockTimeOffsetY))) }
        if (o.clockDateOffsetX !== undefined) { var clockDateOffsetX = Number(o.clockDateOffsetX); if (isFinite(clockDateOffsetX)) Config.clockDateOffsetX = Math.max(-100, Math.min(100, Math.round(clockDateOffsetX))) }
        if (o.clockDateOffsetY !== undefined) { var clockDateOffsetY = Number(o.clockDateOffsetY); if (isFinite(clockDateOffsetY)) Config.clockDateOffsetY = Math.max(-100, Math.min(100, Math.round(clockDateOffsetY))) }
        if (o.clockWeekdayOffsetX !== undefined) { var clockWeekdayOffsetX = Number(o.clockWeekdayOffsetX); if (isFinite(clockWeekdayOffsetX)) Config.clockWeekdayOffsetX = Math.max(-100, Math.min(100, Math.round(clockWeekdayOffsetX))) }
        if (o.clockWeekdayOffsetY !== undefined) { var clockWeekdayOffsetY = Number(o.clockWeekdayOffsetY); if (isFinite(clockWeekdayOffsetY)) Config.clockWeekdayOffsetY = Math.max(-100, Math.min(100, Math.round(clockWeekdayOffsetY))) }
        if (o.playerFont !== undefined) Config.playerFont = String(o.playerFont)
        if (o.playerMetaFont !== undefined) Config.playerMetaFont = String(o.playerMetaFont)
        if (o.playerSilenceText !== undefined) Config.playerSilenceText = String(o.playerSilenceText)
        if (o.playerSilenceOutlineColor !== undefined) Config.playerSilenceOutlineColor = String(o.playerSilenceOutlineColor)
        if (o.playerTextOutlineEnabled !== undefined) Config.playerTextOutlineEnabled = !!o.playerTextOutlineEnabled
        if (o.playerTextOutlineColor !== undefined) Config.playerTextOutlineColor = String(o.playerTextOutlineColor)
        if (o.playerTextOutlineWidth !== undefined) { var playerTextOutlineWidth = Number(o.playerTextOutlineWidth); if (isFinite(playerTextOutlineWidth)) Config.playerTextOutlineWidth = Math.max(0, Math.min(4, Math.round(playerTextOutlineWidth))) }
        if (o.playerPlayingIcon !== undefined) Config.playerPlayingIcon = String(o.playerPlayingIcon)
        if (o.playerPausedIcon !== undefined) Config.playerPausedIcon = String(o.playerPausedIcon)
        if (o.playerNextIcon !== undefined) Config.playerNextIcon = String(o.playerNextIcon)

        // Timer icon order. Older settings had no order field and used timer-left.
        // Migrate those settings once to alarm-left by swapping the saved X positions.
        var legacyTimerIconOrder = o.timerIconOrder === undefined
        if (o.timerIconOrder !== undefined) {
            var timerIconOrderValue = String(o.timerIconOrder)
            Config.timerIconOrder = timerIconOrderValue === "timer-left" ? "timer-left" : "alarm-left"
        } else {
            Config.timerIconOrder = "alarm-left"
        }
        if (o.timerIcon !== undefined) Config.timerIcon = String(o.timerIcon)
        if (o.timerIconEnabled !== undefined) Config.timerIconEnabled = !!o.timerIconEnabled
        if (o.timerAlarmIcon !== undefined) Config.timerAlarmIcon = String(o.timerAlarmIcon)
        if (o.timerAlarmIconEnabled !== undefined) Config.timerAlarmIconEnabled = !!o.timerAlarmIconEnabled
        var timerIconColorKeys = ["timerIconColor", "timerAlarmIconColor"]
        for (var tic = 0; tic < timerIconColorKeys.length; ++tic) {
            var timerIconColorKey = timerIconColorKeys[tic]
            if (o[timerIconColorKey] !== undefined) {
                var timerIconColorValue = String(o[timerIconColorKey] || "").trim()
                if (timerIconColorValue === "" || /^#[0-9a-fA-F]{6,8}$/.test(timerIconColorValue) || timerIconColorValue.toLowerCase() === "transparent")
                    Config[timerIconColorKey] = timerIconColorValue
            }
        }

        var timerOptionsActionIds = ["comment", "duration", "refresh", "toggle_pause", "color"]
        if (o.timerOptionsCommentIcon !== undefined) Config.timerOptionsCommentIcon = String(o.timerOptionsCommentIcon)
        if (o.timerOptionsCommentIconEnabled !== undefined) Config.timerOptionsCommentIconEnabled = !!o.timerOptionsCommentIconEnabled
        if (o.timerOptionsCommentIconSize !== undefined) { var tcis = Number(o.timerOptionsCommentIconSize); if (isFinite(tcis)) Config.timerOptionsCommentIconSize = Math.max(8, Math.min(40, Math.round(tcis))) }
        if (o.timerOptionsCommentIconColor !== undefined) Config.timerOptionsCommentIconColor = Schema.normalizeSavedColor(o.timerOptionsCommentIconColor, "")
        if (o.timerOptionsCommentIconX !== undefined) { var timerOptionsCommentIconX = Number(o.timerOptionsCommentIconX); if (isFinite(timerOptionsCommentIconX)) Config.timerOptionsCommentIconX = Math.max(-20, Math.min(20, Math.round(timerOptionsCommentIconX))) }
        if (o.timerOptionsCommentIconY !== undefined) { var timerOptionsCommentIconY = Number(o.timerOptionsCommentIconY); if (isFinite(timerOptionsCommentIconY)) Config.timerOptionsCommentIconY = Math.max(-20, Math.min(20, Math.round(timerOptionsCommentIconY))) }
        if (o.timerOptionsDurationIcon !== undefined) Config.timerOptionsDurationIcon = String(o.timerOptionsDurationIcon)
        if (o.timerOptionsDurationIconEnabled !== undefined) Config.timerOptionsDurationIconEnabled = !!o.timerOptionsDurationIconEnabled
        if (o.timerOptionsDurationIconSize !== undefined) { var tdis = Number(o.timerOptionsDurationIconSize); if (isFinite(tdis)) Config.timerOptionsDurationIconSize = Math.max(8, Math.min(40, Math.round(tdis))) }
        if (o.timerOptionsDurationIconColor !== undefined) Config.timerOptionsDurationIconColor = Schema.normalizeSavedColor(o.timerOptionsDurationIconColor, "")
        if (o.timerOptionsDurationIconX !== undefined) { var timerOptionsDurationIconX = Number(o.timerOptionsDurationIconX); if (isFinite(timerOptionsDurationIconX)) Config.timerOptionsDurationIconX = Math.max(-20, Math.min(20, Math.round(timerOptionsDurationIconX))) }
        if (o.timerOptionsDurationIconY !== undefined) { var timerOptionsDurationIconY = Number(o.timerOptionsDurationIconY); if (isFinite(timerOptionsDurationIconY)) Config.timerOptionsDurationIconY = Math.max(-20, Math.min(20, Math.round(timerOptionsDurationIconY))) }
        if (o.timerOptionsRefreshIcon !== undefined) Config.timerOptionsRefreshIcon = String(o.timerOptionsRefreshIcon)
        if (o.timerOptionsRefreshIconEnabled !== undefined) Config.timerOptionsRefreshIconEnabled = !!o.timerOptionsRefreshIconEnabled
        if (o.timerOptionsRefreshIconSize !== undefined) { var tris = Number(o.timerOptionsRefreshIconSize); if (isFinite(tris)) Config.timerOptionsRefreshIconSize = Math.max(8, Math.min(40, Math.round(tris))) }
        if (o.timerOptionsRefreshIconColor !== undefined) Config.timerOptionsRefreshIconColor = Schema.normalizeSavedColor(o.timerOptionsRefreshIconColor, "")
        if (o.timerOptionsRefreshIconX !== undefined) { var timerOptionsRefreshIconX = Number(o.timerOptionsRefreshIconX); if (isFinite(timerOptionsRefreshIconX)) Config.timerOptionsRefreshIconX = Math.max(-20, Math.min(20, Math.round(timerOptionsRefreshIconX))) }
        if (o.timerOptionsRefreshIconY !== undefined) { var timerOptionsRefreshIconY = Number(o.timerOptionsRefreshIconY); if (isFinite(timerOptionsRefreshIconY)) Config.timerOptionsRefreshIconY = Math.max(-20, Math.min(20, Math.round(timerOptionsRefreshIconY))) }
        if (o.timerOptionsPauseIcon !== undefined) Config.timerOptionsPauseIcon = String(o.timerOptionsPauseIcon)
        if (o.timerOptionsPauseIconEnabled !== undefined) Config.timerOptionsPauseIconEnabled = !!o.timerOptionsPauseIconEnabled
        if (o.timerOptionsPauseIconSize !== undefined) { var tpis = Number(o.timerOptionsPauseIconSize); if (isFinite(tpis)) Config.timerOptionsPauseIconSize = Math.max(8, Math.min(40, Math.round(tpis))) }
        if (o.timerOptionsPauseIconColor !== undefined) Config.timerOptionsPauseIconColor = Schema.normalizeSavedColor(o.timerOptionsPauseIconColor, "")
        if (o.timerOptionsPauseIconX !== undefined) { var timerOptionsPauseIconX = Number(o.timerOptionsPauseIconX); if (isFinite(timerOptionsPauseIconX)) Config.timerOptionsPauseIconX = Math.max(-20, Math.min(20, Math.round(timerOptionsPauseIconX))) }
        if (o.timerOptionsPauseIconY !== undefined) { var timerOptionsPauseIconY = Number(o.timerOptionsPauseIconY); if (isFinite(timerOptionsPauseIconY)) Config.timerOptionsPauseIconY = Math.max(-20, Math.min(20, Math.round(timerOptionsPauseIconY))) }
        if (o.timerOptionsColorIcon !== undefined) Config.timerOptionsColorIcon = String(o.timerOptionsColorIcon)
        if (o.timerOptionsColorIconEnabled !== undefined) Config.timerOptionsColorIconEnabled = !!o.timerOptionsColorIconEnabled
        if (o.timerOptionsColorIconSize !== undefined) { var tcis2 = Number(o.timerOptionsColorIconSize); if (isFinite(tcis2)) Config.timerOptionsColorIconSize = Math.max(8, Math.min(40, Math.round(tcis2))) }
        if (o.timerOptionsColorIconColor !== undefined) Config.timerOptionsColorIconColor = Schema.normalizeSavedColor(o.timerOptionsColorIconColor, "")
        if (o.timerOptionsColorIconX !== undefined) { var timerOptionsColorIconX = Number(o.timerOptionsColorIconX); if (isFinite(timerOptionsColorIconX)) Config.timerOptionsColorIconX = Math.max(-20, Math.min(20, Math.round(timerOptionsColorIconX))) }
        if (o.timerOptionsColorIconY !== undefined) { var timerOptionsColorIconY = Number(o.timerOptionsColorIconY); if (isFinite(timerOptionsColorIconY)) Config.timerOptionsColorIconY = Math.max(-20, Math.min(20, Math.round(timerOptionsColorIconY))) }
        if (o.timerRandomColorMode !== undefined) {
            var timerColorMode = String(o.timerRandomColorMode)
            Config.timerRandomColorMode = ["full", "light", "dark", "custom"].indexOf(timerColorMode) >= 0 ? timerColorMode : "full"
        }
        if (o.timerRandomColorMin !== undefined) Config.timerRandomColorMin = Schema.normalizeSavedColor(o.timerRandomColorMin, "#000000")
        if (o.timerRandomColorMax !== undefined) Config.timerRandomColorMax = Schema.normalizeSavedColor(o.timerRandomColorMax, "#ffffff")
        if (o.timerOptionsActionIconOrder instanceof Array) {
            var timerOptionsOrder = []
            for (var to = 0; to < o.timerOptionsActionIconOrder.length; ++to) {
                var timerOptionsId = String(o.timerOptionsActionIconOrder[to] || "")
                if (timerOptionsActionIds.indexOf(timerOptionsId) >= 0 && timerOptionsOrder.indexOf(timerOptionsId) < 0)
                    timerOptionsOrder.push(timerOptionsId)
            }
            for (var tf = 0; tf < timerOptionsActionIds.length; ++tf) {
                if (timerOptionsOrder.indexOf(timerOptionsActionIds[tf]) < 0)
                    timerOptionsOrder.push(timerOptionsActionIds[tf])
            }
            Config.timerOptionsActionIconOrder = timerOptionsOrder
        }

        if (o.timerFinishedImageEnabled !== undefined) Config.timerFinishedImageEnabled = !!o.timerFinishedImageEnabled
        if (o.timerFinishedImagePath !== undefined) Config.timerFinishedImagePath = String(o.timerFinishedImagePath)
        if (o.timerFinishedBorderUsesTimerColor !== undefined) Config.timerFinishedBorderUsesTimerColor = !!o.timerFinishedBorderUsesTimerColor
        if (o.timerFinishedBackgroundUsesTimerColor !== undefined) Config.timerFinishedBackgroundUsesTimerColor = !!o.timerFinishedBackgroundUsesTimerColor
        if (o.timerFinishedBackgroundColor !== undefined) Config.timerFinishedBackgroundColor = Schema.normalizeSavedColor(o.timerFinishedBackgroundColor, "#4d000000")
        if (o.timerFinishedImageWidth !== undefined) { var tiw = Number(o.timerFinishedImageWidth); if (isFinite(tiw)) Config.timerFinishedImageWidth = Math.max(50, Math.min(1200, Math.round(tiw))) }
        if (o.timerFinishedImageMargin !== undefined) { var tim = Number(o.timerFinishedImageMargin); if (isFinite(tim)) { tim = Math.max(0, Math.min(100, Math.round(tim))); Config.timerFinishedImageMargin = tim } }
        else {
            var legacyTim = o.timerFinishedImageTopMargin !== undefined ? Number(o.timerFinishedImageTopMargin) : (o.timerFinishedImageBottomMargin !== undefined ? Number(o.timerFinishedImageBottomMargin) : NaN)
            if (isFinite(legacyTim)) { legacyTim = Math.max(0, Math.min(100, Math.round(legacyTim))); Config.timerFinishedImageMargin = legacyTim }
        }
        if (o.timerFinishedTitleUsesTimerColor !== undefined) Config.timerFinishedTitleUsesTimerColor = !!o.timerFinishedTitleUsesTimerColor
        if (o.timerFinishedTitleColor !== undefined) Config.timerFinishedTitleColor = Schema.normalizeSavedColor(o.timerFinishedTitleColor, "#ffffff")
        if (o.timerFinishedTitleTextColor !== undefined) {
            Config.timerFinishedTitleTextColor = Schema.normalizeSavedColor(o.timerFinishedTitleTextColor, "")
            if (String(Config.timerFinishedTitleTextColor || "").trim().length === 0
                    && o.timerFinishedTitleUsesTimerColor === false)
                Config.timerFinishedTitleTextColor = Schema.normalizeSavedColor(o.timerFinishedTitleColor, "#ffffff")
            Config.timerFinishedTitleUsesTimerColor = String(Config.timerFinishedTitleTextColor || "").trim().length === 0
            if (!Config.timerFinishedTitleUsesTimerColor)
                Config.timerFinishedTitleColor = String(Config.timerFinishedTitleTextColor)
        } else if (o.timerFinishedTitleUsesTimerColor !== undefined || o.timerFinishedTitleColor !== undefined) {
            Config.timerFinishedTitleTextColor = Config.timerFinishedTitleUsesTimerColor ? "" : String(Config.timerFinishedTitleColor)
        }
        var timerTitleOffsetX = Number(o.timerFinishedTitleTextX)
        if (o.timerFinishedTitleTextX !== undefined && isFinite(timerTitleOffsetX)) Config.timerFinishedTitleTextX = Math.max(-100, Math.min(100, Math.round(timerTitleOffsetX)))
        var timerTitleOffsetY = Number(o.timerFinishedTitleTextY)
        if (o.timerFinishedTitleTextY !== undefined && isFinite(timerTitleOffsetY)) Config.timerFinishedTitleTextY = Math.max(-100, Math.min(100, Math.round(timerTitleOffsetY)))
        if (o.timerFinishedTitleFontSize !== undefined) { var ttfs = Number(o.timerFinishedTitleFontSize); if (isFinite(ttfs)) Config.timerFinishedTitleFontSize = Math.max(8, Math.min(72, Math.round(ttfs))) }
        if (o.timerFinishedTitleFont !== undefined) Config.timerFinishedTitleFont = String(o.timerFinishedTitleFont)
        if (o.timerFinishedTitleAlignment !== undefined) { var tta = Number(o.timerFinishedTitleAlignment); if (isFinite(tta)) Config.timerFinishedTitleAlignment = Math.max(0, Math.min(2, Math.round(tta))) }
        if (o.playerPlayingIconY !== undefined) Config.playerPlayingIconY = Number(o.playerPlayingIconY)
        if (o.playerPausedIconY !== undefined) Config.playerPausedIconY = Number(o.playerPausedIconY)
        if (o.playerNextIconY !== undefined) Config.playerNextIconY = Number(o.playerNextIconY)


        return legacyTimerIconOrder
}
