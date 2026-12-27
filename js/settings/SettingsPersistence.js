.pragma library
.import "../power/PowerWindowActions.js" as PowerWindowActions
.import "../bar/BarSettings.js" as BarSettings

var STORAGE_FORMAT = "profile-overrides-v1"
var PROFILE_STORAGE_FORMAT = "sparse-v1"
var SETTINGS_SCHEMA_VERSION = 9

function normalizeDashboardColumnsMode(value) {
    var mode = String(value === undefined || value === null ? "" : value)
    return mode === "auto" || mode === "one" || mode === "two" ? mode : "auto"
}

function normalizeDashboardCardOrder(values) {
    var validIds = ["today", "system", "network", "weather", "media"]
    if (!Array.isArray(values)) return validIds.slice()
    var result = []
    for (var i = 0; i < values.length; ++i) {
        var id = String(values[i] || "")
        if (validIds.indexOf(id) >= 0 && result.indexOf(id) < 0) result.push(id)
    }
    for (var j = 0; j < validIds.length; ++j)
        if (result.indexOf(validIds[j]) < 0) result.push(validIds[j])
    return result
}

function normalizeDashboardCards(values, orderValues) {
    var validIds = ["today", "system", "network", "weather", "media"]
    if (!Array.isArray(values)) return validIds.slice()

    // Migrate the exact previous default only when the stored order also
    // proves this is a pre-Today profile. A current profile can intentionally
    // disable Today while retaining all four module cards; in that case the
    // five-card order still contains "today" and must remain untouched.
    var legacyIds = ["system", "network", "weather", "media"]
    var hasLegacySelection = values.length === legacyIds.length
    if (hasLegacySelection) {
        for (var legacyIndex = 0; legacyIndex < legacyIds.length; ++legacyIndex) {
            var legacyId = String(values[legacyIndex] || "")
            if (legacyIds.indexOf(legacyId) < 0 || values.indexOf(legacyId) !== legacyIndex) {
                hasLegacySelection = false
                break
            }
        }
    }
    var orderContainsToday = Array.isArray(orderValues) && orderValues.indexOf("today") >= 0
    if (hasLegacySelection && !orderContainsToday) return validIds.slice()

    var result = []
    for (var i = 0; i < values.length; ++i) {
        var id = String(values[i] || "")
        if (validIds.indexOf(id) >= 0 && result.indexOf(id) < 0) result.push(id)
    }
    return result
}

function normalizeDashboardCardSizes(values) {
    var validIds = ["today", "system", "network", "weather", "media"]
    var source = values && typeof values === "object" && !Array.isArray(values) ? values : ({})
    var result = {}
    for (var i = 0; i < validIds.length; ++i) {
        var id = validIds[i]
        var mode = String(source[id] === undefined || source[id] === null ? "" : source[id])
        result[id] = mode === "compact" || mode === "expanded" ? mode : "compact"
    }
    return result
}

function cloneValue(value) {
    if (value === undefined) return undefined
    return JSON.parse(JSON.stringify(value))
}

function isPlainObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function clonePlainObjectOrEmpty(value) {
    if (!isPlainObject(value)) return ({})
    try {
        var cloned = JSON.parse(JSON.stringify(value))
        return isPlainObject(cloned) ? cloned : ({})
    } catch (error) {
        return ({})
    }
}

function sameValue(a, b) {
    if (a === b) return true
    if (a === null || b === null || a === undefined || b === undefined) return a === b
    if (Array.isArray(a) || Array.isArray(b)) {
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length) return false
        for (var i = 0; i < a.length; ++i) if (!sameValue(a[i], b[i])) return false
        return true
    }
    if (isPlainObject(a) && isPlainObject(b)) {
        var ak = Object.keys(a).sort()
        var bk = Object.keys(b).sort()
        if (ak.length !== bk.length) return false
        for (var j = 0; j < ak.length; ++j) {
            if (ak[j] !== bk[j] || !sameValue(a[ak[j]], b[bk[j]])) return false
        }
        return true
    }
    return false
}

function diffValue(base, current) {
    if (sameValue(base, current)) return undefined
    if (isPlainObject(base) && isPlainObject(current)) {
        var baseKeys = Object.keys(base)
        var currentKeys = Object.keys(current)
        for (var m = 0; m < baseKeys.length; ++m) {
            if (!Object.prototype.hasOwnProperty.call(current, baseKeys[m])) {
                var replacement = {}
                replacement.__profile_replace__ = cloneValue(current)
                return replacement
            }
        }
        var out = {}
        for (var i = 0; i < currentKeys.length; ++i) {
            var key = currentKeys[i]
            var delta = diffValue(base[key], current[key])
            if (delta !== undefined) out[key] = delta
        }
        return out
    }
    return cloneValue(current)
}

// Keep an in-memory dirty-state cache with path-level deletions. The on-disk
// profileOverrides format intentionally uses whole-map replacement markers;
// UI scopes need to know which child was removed so unrelated row buttons stay
// inactive.
function diffResetVisibilityValue(base, current) {
    if (sameValue(base, current)) return undefined
    if (isPlainObject(base) && isPlainObject(current)) {
        var out = {}
        var baseKeys = Object.keys(base)
        var currentKeys = Object.keys(current)
        for (var i = 0; i < baseKeys.length; ++i) {
            var key = baseKeys[i]
            if (!Object.prototype.hasOwnProperty.call(current, key)) {
                out[key] = { __reset_deleted__: true }
                continue
            }
            var delta = diffResetVisibilityValue(base[key], current[key])
            if (delta !== undefined) out[key] = delta
        }
        for (var j = 0; j < currentKeys.length; ++j) {
            var currentKey = currentKeys[j]
            if (!Object.prototype.hasOwnProperty.call(base, currentKey))
                out[currentKey] = cloneValue(current[currentKey])
        }
        return out
    }
    return cloneValue(current)
}

function resetVisibilityOverrides(owner, config, currentSnapshot) {
    var full = currentSnapshot || (typeof owner.snapshotObject === "function"
        ? owner.snapshotObject() : snapshotObject(owner, config))
    var current = cloneValue(full || {}) || {}
    delete current.weatherToken
    delete current.settingsLastActivePageId
    var base = activeProfileBase(owner)
    delete base.weatherToken
    delete base.settingsLastActivePageId
    return diffResetVisibilityValue(base, current) || {}
}

function activeProfileBase(owner) {
    var base = cloneValue(owner.profileDefaults || {}) || {}
    delete base.weatherToken
    delete base.settingsLastActivePageId
    var name = String(owner.activeProfile || "")
    if (!name || !owner.profiles || !Object.prototype.hasOwnProperty.call(owner.profiles, name))
        return base
    if (typeof owner.expandedProfileData === "function") {
        var expanded = owner.expandedProfileData(name)
        if (expanded && typeof expanded === "object") {
            delete expanded.weatherToken
            delete expanded.settingsLastActivePageId
            return cloneValue(expanded)
        }
    }
    var profile = owner.profiles[name]
    if (String(owner.profileStorageFormat || "") === PROFILE_STORAGE_FORMAT && isPlainObject(profile)) {
        // Profiles.js uses this same recursive delta format. Arrays and scalar
        // values replace their base; nested objects merge recursively.
        return mergeProfileDelta(base, profile)
    }
    return cloneValue(profile || base)
}

function mergeProfileDelta(base, delta) {
    if (isPlainObject(delta) && Object.keys(delta).length === 1 && Object.prototype.hasOwnProperty.call(delta, "__profile_replace__"))
        return cloneValue(delta.__profile_replace__)
    if (isPlainObject(base) && isPlainObject(delta)) {
        var merged = cloneValue(base)
        for (var key in delta) {
            if (!Object.prototype.hasOwnProperty.call(delta, key)) continue
            merged[key] = mergeProfileDelta(base[key], delta[key])
        }
        return merged
    }
    return cloneValue(delta)
}

function snapshotObject(owner, config) {

        var modules = {}
        for (var i=0; i<owner.moduleNames.length; ++i) modules[owner.moduleNames[i]] = owner[owner.moduleNames[i]]
        modules.bar = !!owner.bar
        var colors = {}
        for (var j=0; j<owner.colorNames.length; ++j) colors[owner.colorNames[j]] = String(config[owner.colorNames[j]])
        return {
            weatherToken: String(owner.weatherToken || "").trim(),
            barSettings: BarSettings.normalize(owner.barSettings),
            font: config.font, fontSize: config.fontSize, fontScale: config.fontScale, uiScale: config.uiScale,
            settingsFont: config.settingsFont, settingsFontSize: config.settingsFontSize,
            settingsFontScale: config.settingsFontScale, settingsUiScale: config.settingsUiScale,
            settingsShowDescriptions: config.settingsShowDescriptions !== false,
            settingsDescriptionIcon: String(config.settingsDescriptionIcon || ""),
            settingsDescriptionIconSize: config.settingsDescriptionIconSize,
            settingsDescriptionIconColor: String(config.settingsDescriptionIconColor || ""),
            settingsDescriptionIconX: config.settingsDescriptionIconX,
            settingsDescriptionIconY: config.settingsDescriptionIconY,
            settingsSidebarActiveTabStyle: String(config.settingsSidebarActiveTabStyle || "border_text"),
            settingsSubTabActiveTabStyle: String(config.settingsSubTabActiveTabStyle || "border_text"),
            settingsActiveTabColor: String(config.settingsActiveTabColor || ""),
            settingsPadding: config.settingsPadding, settingsSpacing: config.settingsSpacing,
            settingsSearchHighlightColor: String(config.settingsSearchHighlightColor),
            settingsSearchHighlightBorderWidth: config.settingsSearchHighlightBorderWidth,
            settingsSearchMatchCountFontSize: config.settingsSearchMatchCountFontSize,
            textStyleOutlineSettings: cloneValue(config.textStyleOutlineSettings || ({})),
            settingsSearchVisible: config.settingsSearchVisible,
            settingsNavigationOrder: cloneValue(owner && typeof owner.normalizeSettingsNavigationOrder === "function"
                ? owner.normalizeSettingsNavigationOrder(config.settingsNavigationOrder)
                : (config.settingsNavigationOrder || {})),
            settingsTabLabels: cloneValue(config.settingsTabLabels || {}),
            hotkeyBindings: cloneValue(config.hotkeyBindings || {}),
            powerWindowBackdropEnabled: config.powerWindowBackdropEnabled !== false,
            powerWindowEnabledActions: PowerWindowActions.normalizeEnabledActions(config.powerWindowEnabledActions),
            powerWindowActionOrder: PowerWindowActions.normalizeActionOrder(config.powerWindowActionOrder),
            powerWindowLockIcon: config.powerWindowLockIcon,
            powerWindowLockIconSize: config.powerWindowLockIconSize,
            powerWindowLockIconColor: String(config.powerWindowLockIconColor || ""),
            powerWindowLockIconX: config.powerWindowLockIconX,
            powerWindowLockIconY: config.powerWindowLockIconY,
            powerWindowLockIconEnabled: config.powerWindowLockIconEnabled,
            powerWindowSuspendIcon: config.powerWindowSuspendIcon,
            powerWindowSuspendIconSize: config.powerWindowSuspendIconSize,
            powerWindowSuspendIconColor: String(config.powerWindowSuspendIconColor || ""),
            powerWindowSuspendIconX: config.powerWindowSuspendIconX,
            powerWindowSuspendIconY: config.powerWindowSuspendIconY,
            powerWindowSuspendIconEnabled: config.powerWindowSuspendIconEnabled,
            powerWindowHibernateIcon: config.powerWindowHibernateIcon,
            powerWindowHibernateIconSize: config.powerWindowHibernateIconSize,
            powerWindowHibernateIconColor: String(config.powerWindowHibernateIconColor || ""),
            powerWindowHibernateIconX: config.powerWindowHibernateIconX,
            powerWindowHibernateIconY: config.powerWindowHibernateIconY,
            powerWindowHibernateIconEnabled: config.powerWindowHibernateIconEnabled,
            powerWindowRebootIcon: config.powerWindowRebootIcon,
            powerWindowRebootIconSize: config.powerWindowRebootIconSize,
            powerWindowRebootIconColor: String(config.powerWindowRebootIconColor || ""),
            powerWindowRebootIconX: config.powerWindowRebootIconX,
            powerWindowRebootIconY: config.powerWindowRebootIconY,
            powerWindowRebootIconEnabled: config.powerWindowRebootIconEnabled,
            powerWindowPoweroffIcon: config.powerWindowPoweroffIcon,
            powerWindowPoweroffIconSize: config.powerWindowPoweroffIconSize,
            powerWindowPoweroffIconColor: String(config.powerWindowPoweroffIconColor || ""),
            powerWindowPoweroffIconX: config.powerWindowPoweroffIconX,
            powerWindowPoweroffIconY: config.powerWindowPoweroffIconY,
            powerWindowPoweroffIconEnabled: config.powerWindowPoweroffIconEnabled,
            dashboardVisibleCards: normalizeDashboardCards(config.dashboardVisibleCards, config.dashboardCardOrder),
            dashboardCardOrder: normalizeDashboardCardOrder(config.dashboardCardOrder),
            dashboardColumnsMode: normalizeDashboardColumnsMode(config.dashboardColumnsMode),
            dashboardCardSizes: normalizeDashboardCardSizes(config.dashboardCardSizes),
            dashboardHeaderFont: String(config.dashboardHeaderFont || ""),
            dashboardHeaderFontSize: config.dashboardHeaderFontSize,
            dashboardHeaderColor: String(config.dashboardHeaderColor || ""),
            dashboardHeaderX: config.dashboardHeaderX,
            dashboardHeaderY: config.dashboardHeaderY,
            dashboardCardTitleFont: String(config.dashboardCardTitleFont || ""),
            dashboardCardTitleFontSize: config.dashboardCardTitleFontSize,
            dashboardCardTitleColor: String(config.dashboardCardTitleColor || ""),
            dashboardCardTitleX: config.dashboardCardTitleX,
            dashboardCardTitleY: config.dashboardCardTitleY,
            dashboardTodayTimeFont: String(config.dashboardTodayTimeFont || ""),
            dashboardTodayTimeFontSize: config.dashboardTodayTimeFontSize,
            dashboardTodayTimeColor: String(config.dashboardTodayTimeColor || ""),
            dashboardTodayTimeX: config.dashboardTodayTimeX,
            dashboardTodayTimeY: config.dashboardTodayTimeY,
            dashboardTodayDateFont: String(config.dashboardTodayDateFont || ""),
            dashboardTodayDateFontSize: config.dashboardTodayDateFontSize,
            dashboardTodayDateColor: String(config.dashboardTodayDateColor || ""),
            dashboardTodayDateX: config.dashboardTodayDateX,
            dashboardTodayDateY: config.dashboardTodayDateY,
            dashboardCardPrimaryFont: String(config.dashboardCardPrimaryFont || ""),
            dashboardCardPrimaryFontSize: config.dashboardCardPrimaryFontSize,
            dashboardCardPrimaryColor: String(config.dashboardCardPrimaryColor || ""),
            dashboardCardPrimaryX: config.dashboardCardPrimaryX,
            dashboardCardPrimaryY: config.dashboardCardPrimaryY,
            dashboardCardSecondaryFont: String(config.dashboardCardSecondaryFont || ""),
            dashboardCardSecondaryFontSize: config.dashboardCardSecondaryFontSize,
            dashboardCardSecondaryColor: String(config.dashboardCardSecondaryColor || ""),
            dashboardCardSecondaryX: config.dashboardCardSecondaryX,
            dashboardCardSecondaryY: config.dashboardCardSecondaryY,
            dashboardCardMicroFont: String(config.dashboardCardMicroFont || ""),
            dashboardCardMicroFontSize: config.dashboardCardMicroFontSize,
            dashboardCardMicroColor: String(config.dashboardCardMicroColor || ""),
            dashboardCardMicroX: config.dashboardCardMicroX,
            dashboardCardMicroY: config.dashboardCardMicroY,
            dashboardCardDetailFont: String(config.dashboardCardDetailFont || ""),
            dashboardCardDetailFontSize: config.dashboardCardDetailFontSize,
            dashboardCardDetailColor: String(config.dashboardCardDetailColor || ""),
            dashboardCardDetailX: config.dashboardCardDetailX,
            dashboardCardDetailY: config.dashboardCardDetailY,
            dashboardCardMetricFont: String(config.dashboardCardMetricFont || ""),
            dashboardCardMetricFontSize: config.dashboardCardMetricFontSize,
            dashboardCardMetricColor: String(config.dashboardCardMetricColor || ""),
            dashboardCardMetricX: config.dashboardCardMetricX,
            dashboardCardMetricY: config.dashboardCardMetricY,
            notificationsDefaultTimeout: config.notificationsDefaultTimeout,
            notificationsDoNotDisturb: config.notificationsDoNotDisturb,
            notificationsDndOsdEnabled: config.notificationsDndOsdEnabled,
            volumeOsdIntegrateWithNotifications: config.volumeOsdIntegrateWithNotifications === true,
            playerOsdIntegrateWithNotifications: config.playerOsdIntegrateWithNotifications === true,
            notificationsDndOsdIntegrateWithNotifications: config.notificationsDndOsdIntegrateWithNotifications === true,
            volumeOsdCompactMode: config.volumeOsdCompactMode === true,
            playerOsdCompactMode: config.playerOsdCompactMode === true,
            notificationsDndOsdCompactMode: config.notificationsDndOsdCompactMode === true,
            volumeOsdShowTimeoutIndicator: config.volumeOsdShowTimeoutIndicator === true,
            volumeOsdTimeoutIndicatorColor: String(config.volumeOsdTimeoutIndicatorColor || ""),
            volumeOsdTimeoutIndicatorStyle: config.volumeOsdTimeoutIndicatorStyle,
            volumeOsdTimeoutIndicatorDirection: config.volumeOsdTimeoutIndicatorDirection,
            volumeOsdTimeoutBackgroundMode: config.volumeOsdTimeoutBackgroundMode,
            volumeOsdTimeoutBackgroundDirection: config.volumeOsdTimeoutBackgroundDirection,
            playerOsdShowTimeoutIndicator: config.playerOsdShowTimeoutIndicator === true,
            playerOsdTimeoutIndicatorColor: String(config.playerOsdTimeoutIndicatorColor || ""),
            playerOsdTimeoutIndicatorStyle: config.playerOsdTimeoutIndicatorStyle,
            playerOsdTimeoutIndicatorDirection: config.playerOsdTimeoutIndicatorDirection,
            playerOsdTimeoutBackgroundMode: config.playerOsdTimeoutBackgroundMode,
            playerOsdTimeoutBackgroundDirection: config.playerOsdTimeoutBackgroundDirection,
            notificationsDndOsdShowTimeoutIndicator: config.notificationsDndOsdShowTimeoutIndicator === true,
            notificationsDndOsdTimeoutIndicatorColor: String(config.notificationsDndOsdTimeoutIndicatorColor || ""),
            notificationsDndOsdTimeoutIndicatorStyle: config.notificationsDndOsdTimeoutIndicatorStyle,
            notificationsDndOsdTimeoutIndicatorDirection: config.notificationsDndOsdTimeoutIndicatorDirection,
            notificationsDndOsdTimeoutBackgroundMode: config.notificationsDndOsdTimeoutBackgroundMode,
            notificationsDndOsdTimeoutBackgroundDirection: config.notificationsDndOsdTimeoutBackgroundDirection,
            notificationsDndOsdHideDelay: config.notificationsDndOsdHideDelay,
            notificationsDndOsdAnimationDuration: config.notificationsDndOsdAnimationDuration,
            notificationsDndOsdShowAnimationStyle: config.notificationsDndOsdShowAnimationStyle,
            notificationsDndOsdHideAnimationStyle: config.notificationsDndOsdHideAnimationStyle,
            animationNotificationsDndOsdMorphProfile: config.animationNotificationsDndOsdMorphProfile,
            notificationsDndAllowedApps: String(config.notificationsDndAllowedApps || ""),
            notificationsDndBlockedApps: String(config.notificationsDndBlockedApps || ""),
            notificationsHistoryIgnoredApps: String(config.notificationsHistoryIgnoredApps || ""),
            notificationsHistoryLimit: config.notificationsHistoryLimit,
            notificationsHistoryRetentionDays: config.notificationsHistoryRetentionDays,
            notificationsCriticalTimeout: config.notificationsCriticalTimeout,
            notificationsShowTimeoutIndicator: config.notificationsShowTimeoutIndicator,
            notificationsTimeoutIndicatorColor: config.notificationsTimeoutIndicatorColor,
            notificationsTimeoutIndicatorStyle: config.notificationsTimeoutIndicatorStyle,
            notificationsTimeoutIndicatorDirection: config.notificationsTimeoutIndicatorDirection,
            notificationsTimeoutBackgroundMode: config.notificationsTimeoutBackgroundMode,
            notificationsTimeoutBackgroundDirection: config.notificationsTimeoutBackgroundDirection,
            notificationsVerticalAnchor: config.notificationsVerticalAnchor,
            notificationsCardWidth: config.notificationsCardWidth,
            notificationsCardSpacing: config.notificationsCardSpacing,
            notificationsImageHeight: config.notificationsImageHeight,
            notificationsBackgroundColor: String(config.notificationsBackgroundColor),
            notificationsSummaryFont: config.notificationsSummaryFont,
            notificationsSummaryFontSize: config.notificationsSummaryFontSize,
            notificationsSummaryColor: String(config.notificationsSummaryColor),
            notificationsSummaryX: config.notificationsSummaryX,
            notificationsSummaryY: config.notificationsSummaryY,
            notificationsAppNameFont: config.notificationsAppNameFont,
            notificationsAppNameFontSize: config.notificationsAppNameFontSize,
            notificationsAppNameColor: String(config.notificationsAppNameColor),
            notificationsAppNameX: config.notificationsAppNameX,
            notificationsAppNameY: config.notificationsAppNameY,
            notificationsAppNameBold: config.notificationsAppNameBold,
            notificationsShowAppName: config.notificationsShowAppName,
            notificationsLeadingVisualSize: config.notificationsLeadingVisualSize,
            notificationsLeadingVisualRadius: config.notificationsLeadingVisualRadius,
            notificationsCardPadding: config.notificationsCardPadding,
            notificationsCloseIcon: config.notificationsCloseIcon,
            notificationsCloseIconSize: config.notificationsCloseIconSize,
            notificationsCloseIconColor: String(config.notificationsCloseIconColor || ""),
            notificationsCloseIconX: config.notificationsCloseIconX,
            notificationsCloseIconY: config.notificationsCloseIconY,
            notificationsCloseIconEnabled: config.notificationsCloseIconEnabled,
            notificationsBodyFont: config.notificationsBodyFont,
            notificationsBodyFontSize: config.notificationsBodyFontSize,
            notificationsBodyColor: String(config.notificationsBodyColor),
            notificationsBodyX: config.notificationsBodyX,
            notificationsBodyY: config.notificationsBodyY,
            notificationsShowAppIcon: config.notificationsShowAppIcon,
            notificationsShowAppIconBackground: config.notificationsShowAppIconBackground,
            notificationsShowBodyImages: config.notificationsShowBodyImages,
            notificationsShowProgress: config.notificationsShowProgress,
            animationNotificationsMorphDuration: config.animationNotificationsMorphDuration,
            animationNotificationsMorphProfile: config.animationNotificationsMorphProfile,
            animationNotificationsVisibilityStyle: config.animationNotificationsVisibilityStyle,
            animationNotificationsVisibilityProfile: config.animationNotificationsVisibilityProfile,
            launcherEnabled: config.launcherEnabled,
            launcherWidth: config.launcherWidth, launcherHeight: config.launcherHeight,
            launcherItemHeight: config.launcherItemHeight, launcherItemRadius: config.launcherItemRadius, launcherRadius: config.launcherRadius,
            launcherBackdropOpacity: config.launcherBackdropOpacity,
            launcherEntranceStyle: config.launcherEntranceStyle,
            launcherBackground: String(config.launcherBackground),
            launcherTitleText: config.launcherTitleText,
            launcherTitleFont: config.launcherTitleFont,
            launcherTitleFontSize: config.launcherTitleFontSize,
            launcherTitleX: config.launcherTitleX,
            launcherTitleY: config.launcherTitleY,
            launcherTitleColor: String(config.launcherTitleColor),
            launcherTitleLetterSpacing: config.launcherTitleLetterSpacing,
            launcherTitleBold: config.launcherTitleBold,
            launcherSearchFont: config.launcherSearchFont,
            launcherSearchPlaceholder: config.launcherSearchPlaceholder,
            launcherSearchFontSize: config.launcherSearchFontSize,
            launcherSearchTextColor: String(config.launcherSearchTextColor),
            launcherSearchTextX: config.launcherSearchTextX,
            launcherSearchTextY: config.launcherSearchTextY,
            launcherSearchHeight: config.launcherSearchHeight,
            launcherSearchRadius: config.launcherSearchRadius,
            launcherSearchBackground: String(config.launcherSearchBackground),
            launcherDefaultMode: config.launcherDefaultMode,
            launcherShowResultCount: config.launcherShowResultCount,
            launcherVimKeybinds: config.launcherVimKeybinds,
            launcherShowNavigationHints: config.launcherShowNavigationHints,
            launcherNavigationHintsHeight: config.launcherNavigationHintsHeight,
            launcherNavigationHintsFont: config.launcherNavigationHintsFont,
            launcherNavigationHintsFontSize: config.launcherNavigationHintsFontSize,
            launcherNavigationHintsColor: String(config.launcherNavigationHintsColor),
            launcherNavigationHintsTextX: config.launcherNavigationHintsTextX,
            launcherNavigationHintsTextY: config.launcherNavigationHintsTextY,
            launcherFuzzySearchApps: config.launcherFuzzySearchApps,
            launcherFuzzySearchActions: config.launcherFuzzySearchActions,
            launcherFuzzySearchSchemes: config.launcherFuzzySearchSchemes,
            launcherFuzzySearchWallpapers: config.launcherFuzzySearchWallpapers,
            launcherDynamicSchemeVariant: String(config.launcherDynamicSchemeVariant || "scheme-tonal-spot"),
            launcherWallpaperDirectory: String(config.launcherWallpaperDirectory || ""),
            launcherWallpaperDirectoryOverrides: clonePlainObjectOrEmpty(config.launcherWallpaperDirectoryOverrides),
            launcherCrossSearchProjects: config.launcherCrossSearchProjects,
            launcherCrossSearchRunHistory: config.launcherCrossSearchRunHistory,
            launcherCrossSearchCalculator: config.launcherCrossSearchCalculator,
            launcherTabOrder: JSON.parse(JSON.stringify(config.launcherTabOrder || [0, 1, 2, 3, 4, 5, 6, 7, 8, 9])),
            launcherTabVisible: JSON.parse(JSON.stringify(config.launcherTabVisible || [true, true, true, true, true, true, true, true, true, true])),
            launcherTabLabels: JSON.parse(JSON.stringify(config.launcherTabLabels || ["Apps", "Run", "Windows", "Clipboard", "Power", "Network", "Packages", "Pass", "Projects", "Calculator"])),
            launcherTabIcons: JSON.parse(JSON.stringify(config.launcherTabIcons || ["󰀻", "", "󰖯", "󰅇", "", "󰖩", "󱄅", "󰌋", "", "󰃬"])),
            launcherDisabledBuiltinActions: JSON.parse(JSON.stringify(config.launcherDisabledBuiltinActions || [])),
            launcherProjects: JSON.parse(JSON.stringify(config.launcherProjects || [])),
            launcherCustomActions: JSON.parse(JSON.stringify(config.launcherCustomActions || [])),
            launcherFavoriteApps: JSON.parse(JSON.stringify(config.launcherFavoriteApps || [])),
            launcherHiddenApps: JSON.parse(JSON.stringify(config.launcherHiddenApps || [])),
            ledFont: config.ledFont,
            clockFont: config.clockFont, clockDateFont: config.clockDateFont, clockFontSize: config.clockFontSize,
            clockDateFontSize: config.clockDateFontSize, clockWeekdayFont: config.clockWeekdayFont,
            clockWeekdayFontSize: config.clockWeekdayFontSize,
            clockTimeColor: config.clockTimeColor, clockDateColor: config.clockDateColor,
            clockWeekdayColor: config.clockWeekdayColor,
            clockTimeOffsetX: config.clockTimeOffsetX, clockTimeOffsetY: config.clockTimeOffsetY,
            clockDateOffsetX: config.clockDateOffsetX, clockDateOffsetY: config.clockDateOffsetY,
            clockWeekdayOffsetX: config.clockWeekdayOffsetX, clockWeekdayOffsetY: config.clockWeekdayOffsetY,
            playerFont: config.playerFont, playerMetaFont: config.playerMetaFont, playerSilenceText: config.playerSilenceText,
            playerOsdEnabled: config.playerOsdEnabled, playerOsdHideDelay: config.playerOsdHideDelay, playerOsdAnimationDuration: config.playerOsdAnimationDuration,
            playerOsdShowAnimationStyle: config.playerOsdShowAnimationStyle, playerOsdHideAnimationStyle: config.playerOsdHideAnimationStyle,
            playerOsdFallbackIcon: config.playerOsdFallbackIcon, playerOsdFallbackIconSize: config.playerOsdFallbackIconSize,
            playerOsdFallbackIconColor: String(config.playerOsdFallbackIconColor || ""), playerOsdFallbackIconX: config.playerOsdFallbackIconX,
            playerOsdFallbackIconY: config.playerOsdFallbackIconY, playerOsdFallbackIconEnabled: config.playerOsdFallbackIconEnabled,
            animationDashboardVisibilityStyle: config.animationDashboardVisibilityStyle,
            animationDashboardVisibilityProfile: config.animationDashboardVisibilityProfile,
            animationDashboardVisibilityDuration: config.animationDashboardVisibilityDuration,
            animationPowerWindowVisibilityStyle: config.animationPowerWindowVisibilityStyle,
            animationPowerWindowVisibilityProfile: config.animationPowerWindowVisibilityProfile,
            animationPowerWindowVisibilityDuration: config.animationPowerWindowVisibilityDuration,
            animationCalendarVisibilityStyle: config.animationCalendarVisibilityStyle,
            animationCalendarVisibilityProfile: config.animationCalendarVisibilityProfile,
            animationMopidyVisibilityStyle: config.animationMopidyVisibilityStyle,
            animationMopidyVisibilityProfile: config.animationMopidyVisibilityProfile,
            animationMopidyMorphDuration: config.animationMopidyMorphDuration,
            animationMopidyMorphProfile: config.animationMopidyMorphProfile,
            animationPlayerMorphDuration: config.animationPlayerMorphDuration,
            animationPlayerMorphProfile: config.animationPlayerMorphProfile,
            animationPlayerOsdMorphProfile: config.animationPlayerOsdMorphProfile,
            animationWeatherMorphDuration: config.animationWeatherMorphDuration,
            animationWeatherHourlyDuration: config.animationWeatherHourlyDuration,
            animationWeatherMorphProfile: config.animationWeatherMorphProfile,
            animationTimerMorphDuration: config.animationTimerMorphDuration,
            animationTimerMorphProfile: config.animationTimerMorphProfile,
            animationNetworkVisibilityStyle: config.animationNetworkVisibilityStyle,
            animationNetworkVisibilityProfile: config.animationNetworkVisibilityProfile,
            animationNetworkVisibilityDuration: config.animationNetworkVisibilityDuration,
            animationNetworkMorphDuration: config.animationNetworkMorphDuration,
            animationNetworkMorphProfile: config.animationNetworkMorphProfile,
            animationCavaMorphDuration: config.animationCavaMorphDuration,
            animationCavaMorphProfile: config.animationCavaMorphProfile,
            animationCalendarMorphDuration: config.animationCalendarMorphDuration,
            animationCalendarMorphProfile: config.animationCalendarMorphProfile,
            animationCpuMorphDuration: config.animationCpuMorphDuration,
            animationCpuMorphProfile: config.animationCpuMorphProfile,
            animationLauncherMorphDuration: config.animationLauncherMorphDuration,
            animationLauncherMorphProfile: config.animationLauncherMorphProfile,
            animationLauncherEntranceDuration: config.animationLauncherEntranceDuration,
            animationLauncherEntranceProfile: config.animationLauncherEntranceProfile,
            animationTimerVisibilityStyle: config.animationTimerVisibilityStyle,
            animationTimerVisibilityProfile: config.animationTimerVisibilityProfile,
            animationTimerOptionsVisibilityStyle: config.animationTimerOptionsVisibilityStyle,
            animationTimerOptionsVisibilityProfile: config.animationTimerOptionsVisibilityProfile,
            animationSettingsVisibilityStyle: config.animationSettingsVisibilityStyle,
            animationSettingsVisibilityProfile: config.animationSettingsVisibilityProfile,
            animationVolumeStreamsVisibilityStyle: config.animationVolumeStreamsVisibilityStyle,
            animationVolumeStreamsVisibilityProfile: config.animationVolumeStreamsVisibilityProfile,
            animationVolumeMorphProfile: config.animationVolumeMorphProfile,
            animationVolumeOsdMorphProfile: config.animationVolumeOsdMorphProfile,
            animationTimerOptionsDuration: config.animationTimerOptionsDuration, animationCalendarSlideDuration: config.animationCalendarSlideDuration, animationCalendarFadeDuration: config.animationCalendarFadeDuration,
            volumeStreamsAnimationDuration: config.volumeStreamsAnimationDuration,
            systemMonitorInterval: config.systemMonitorInterval, networkPersistTotalsAcrossReboots: config.networkPersistTotalsAcrossReboots === true, cpuUpdateInterval: config.cpuUpdateInterval, playerUpdateInterval: config.playerUpdateInterval,
            volumeOsdHideDelay: config.volumeOsdHideDelay, volumeOsdAnimationDuration: config.volumeOsdAnimationDuration,
            volumeOsdShowAnimationStyle: config.volumeOsdShowAnimationStyle, volumeOsdHideAnimationStyle: config.volumeOsdHideAnimationStyle,
            weatherNowIntervalMinutes: config.weatherNowIntervalMinutes, weatherHourlyIntervalMinutes: config.weatherHourlyIntervalMinutes, weatherDailyIntervalMinutes: config.weatherDailyIntervalMinutes, weatherRetryDelayMinutes: config.weatherRetryDelayMinutes, weatherManualRefreshCooldownSeconds: config.weatherManualRefreshCooldownSeconds,
            weatherProvider: String(config.weatherProvider || "gismeteo"), weatherFallbackLatitude: config.weatherFallbackLatitude, weatherFallbackLongitude: config.weatherFallbackLongitude,
            timerMinHeight: config.timerMinHeight, volumeMinHeight: config.volumeMinHeight, volumeMaxHeight: config.volumeMaxHeight, volumeOsdEnabled: config.volumeOsdEnabled,
            timerElapsedFont: config.timerElapsedFont, timerElapsedFontSize: config.timerElapsedFontSize,
            timerElapsedColor: config.timerElapsedColor, timerElapsedX: config.timerElapsedX, timerElapsedY: config.timerElapsedY,
            timerCommentFont: config.timerCommentFont, timerCommentFontSize: config.timerCommentFontSize, timerCommentColor: config.timerCommentColor, timerCommentX: config.timerCommentX, timerCommentY: config.timerCommentY,
            timerWheelStep: config.timerWheelStep, timerMouseLeftAction: config.timerMouseLeftAction, timerMouseMiddleAction: config.timerMouseMiddleAction, timerMouseRightAction: config.timerMouseRightAction, timerMouseAdjustStep: config.timerMouseAdjustStep, cavaMouseLeftAction: config.cavaMouseLeftAction, cavaMouseMiddleAction: config.cavaMouseMiddleAction, cavaMouseRightAction: config.cavaMouseRightAction, volumeMouseLeftAction: config.volumeMouseLeftAction, volumeMouseMiddleAction: config.volumeMouseMiddleAction, volumeMouseRightAction: config.volumeMouseRightAction, weatherMouseLeftAction: config.weatherMouseLeftAction, weatherMouseMiddleAction: config.weatherMouseMiddleAction, weatherMouseRightAction: config.weatherMouseRightAction, clockMouseLeftAction: config.clockMouseLeftAction, clockMouseMiddleAction: config.clockMouseMiddleAction, clockMouseRightAction: config.clockMouseRightAction, playerMouseLeftAction: config.playerMouseLeftAction, playerMouseMiddleAction: config.playerMouseMiddleAction, playerMouseRightAction: config.playerMouseRightAction, timerCommentWidth: config.timerCommentWidth, timerCommentMaxLength: config.timerCommentMaxLength, timerCommentGap: config.timerCommentGap, timerCommentAlignFurthest: config.timerCommentAlignFurthest,
            timerRowSpacing: config.timerRowSpacing,
            timerRowTopMargin: config.timerRowTopMargin, timerRowRightMargin: config.timerRowRightMargin,
            timerButtonFadeDuration: config.timerButtonFadeDuration, timerButtonSlideDuration: config.timerButtonSlideDuration, timerButtonIconFadeDuration: config.timerButtonIconFadeDuration,
            timerIcon: config.timerIcon, timerIconEnabled: config.timerIconEnabled, timerIconOrder: config.timerIconOrder, timerIconSize: config.timerIconSize, timerIconX: config.timerIconX, timerIconY: config.timerIconY, timerIconColor: config.timerIconColor,
            timerAlarmIcon: config.timerAlarmIcon, timerAlarmIconEnabled: config.timerAlarmIconEnabled, timerAlarmIconSize: config.timerAlarmIconSize, timerAlarmIconX: config.timerAlarmIconX, timerAlarmIconY: config.timerAlarmIconY, timerAlarmIconColor: config.timerAlarmIconColor,
            timerOptionsCommentIcon: config.timerOptionsCommentIcon, timerOptionsCommentIconEnabled: config.timerOptionsCommentIconEnabled, timerOptionsCommentIconSize: config.timerOptionsCommentIconSize, timerOptionsCommentIconColor: config.timerOptionsCommentIconColor, timerOptionsCommentIconX: config.timerOptionsCommentIconX, timerOptionsCommentIconY: config.timerOptionsCommentIconY,
            timerOptionsDurationIcon: config.timerOptionsDurationIcon, timerOptionsDurationIconEnabled: config.timerOptionsDurationIconEnabled, timerOptionsDurationIconSize: config.timerOptionsDurationIconSize, timerOptionsDurationIconColor: config.timerOptionsDurationIconColor, timerOptionsDurationIconX: config.timerOptionsDurationIconX, timerOptionsDurationIconY: config.timerOptionsDurationIconY,
            timerOptionsRefreshIcon: config.timerOptionsRefreshIcon, timerOptionsRefreshIconEnabled: config.timerOptionsRefreshIconEnabled, timerOptionsRefreshIconSize: config.timerOptionsRefreshIconSize, timerOptionsRefreshIconColor: config.timerOptionsRefreshIconColor, timerOptionsRefreshIconX: config.timerOptionsRefreshIconX, timerOptionsRefreshIconY: config.timerOptionsRefreshIconY,
            timerOptionsPauseIcon: config.timerOptionsPauseIcon, timerOptionsPauseIconEnabled: config.timerOptionsPauseIconEnabled, timerOptionsPauseIconSize: config.timerOptionsPauseIconSize, timerOptionsPauseIconColor: config.timerOptionsPauseIconColor, timerOptionsPauseIconX: config.timerOptionsPauseIconX, timerOptionsPauseIconY: config.timerOptionsPauseIconY,
            timerOptionsColorIcon: config.timerOptionsColorIcon, timerOptionsColorIconEnabled: config.timerOptionsColorIconEnabled, timerOptionsColorIconSize: config.timerOptionsColorIconSize, timerOptionsColorIconColor: config.timerOptionsColorIconColor, timerOptionsColorIconX: config.timerOptionsColorIconX, timerOptionsColorIconY: config.timerOptionsColorIconY,
            timerOptionsActionIconOrder: JSON.parse(JSON.stringify(config.timerOptionsActionIconOrder || ["comment", "duration", "refresh", "toggle_pause", "color"])),
            timerRandomColorMode: config.timerRandomColorMode, timerRandomColorMin: String(config.timerRandomColorMin), timerRandomColorMax: String(config.timerRandomColorMax),
            timerFinishedNotificationMode: config.timerFinishedNotificationMode,
            timerRemainingNotificationEnabled: config.timerRemainingNotificationEnabled === true,
            timerRemainingIndicatorStyle: config.timerRemainingIndicatorStyle,
            timerRemainingIndicatorColor: String(config.timerRemainingIndicatorColor || ""),
            timerRemainingIndicatorDirection: config.timerRemainingIndicatorDirection,
            timerRemainingBackgroundMode: config.timerRemainingBackgroundMode,
            timerRemainingBackgroundDirection: config.timerRemainingBackgroundDirection,
            timerRemainingNotificationCompact: config.timerRemainingNotificationCompact === true,
            timerFinishedImageEnabled: config.timerFinishedImageEnabled, timerFinishedImagePath: config.timerFinishedImagePath,
            timerFinishedBorderUsesTimerColor: config.timerFinishedBorderUsesTimerColor, timerFinishedBackgroundUsesTimerColor: config.timerFinishedBackgroundUsesTimerColor, timerFinishedBackgroundColor: String(config.timerFinishedBackgroundColor),
            timerFinishedImageWidth: config.timerFinishedImageWidth, timerFinishedImageMargin: config.timerFinishedImageMargin,
            timerFinishedTitleUsesTimerColor: config.timerFinishedTitleUsesTimerColor, timerFinishedTitleColor: String(config.timerFinishedTitleColor), timerFinishedTitleTextColor: config.timerFinishedTitleTextColor, timerFinishedTitleTextX: config.timerFinishedTitleTextX, timerFinishedTitleTextY: config.timerFinishedTitleTextY, timerFinishedTitleFontSize: config.timerFinishedTitleFontSize, timerFinishedTitleFont: config.timerFinishedTitleFont, timerFinishedTitleAlignment: config.timerFinishedTitleAlignment,
            playerSilenceFontSize: config.playerSilenceFontSize, playerSilenceLongFontSize: config.playerSilenceLongFontSize, playerSilenceLineSpacing: config.playerSilenceLineSpacing,
            playerSilenceColor: config.playerSilenceColor, playerSilenceX: config.playerSilenceX, playerSilenceY: config.playerSilenceY,
            playerSilenceOutlineColor: String(config.playerSilenceOutlineColor), playerSilenceOutlineWidth: config.playerSilenceOutlineWidth,
            playerMetaFontSize: config.playerMetaFontSize, playerMetaColor: config.playerMetaColor, playerMetaX: config.playerMetaX, playerMetaY: config.playerMetaY,
            playerTextOutlineEnabled: config.playerTextOutlineEnabled, playerTextOutlineColor: config.playerTextOutlineColor, playerTextOutlineWidth: config.playerTextOutlineWidth,
            playerMetaSecondaryFontSize: config.playerMetaSecondaryFontSize, playerMetaLineSpacing: config.playerMetaLineSpacing, playerBoldArtist: config.playerBoldArtist,
            playerShowProgress: config.playerShowProgress, playerPlayingIconSize: config.playerPlayingIconSize, playerPausedIconSize: config.playerPausedIconSize, playerNextIconSize: config.playerNextIconSize, playerPlayingIconColor: config.playerPlayingIconColor, playerPausedIconColor: config.playerPausedIconColor, playerNextIconColor: config.playerNextIconColor, playerPlayingIconX: config.playerPlayingIconX, playerPausedIconX: config.playerPausedIconX, playerNextIconX: config.playerNextIconX, playerPlayingIconY: config.playerPlayingIconY, playerPausedIconY: config.playerPausedIconY, playerNextIconY: config.playerNextIconY, playerPlayingIconEnabled: config.playerPlayingIconEnabled, playerPausedIconEnabled: config.playerPausedIconEnabled, playerNextIconEnabled: config.playerNextIconEnabled, playerPlayingIcon: config.playerPlayingIcon, playerPausedIcon: config.playerPausedIcon, playerNextIcon: config.playerNextIcon,
            backgroundBlurRadius: config.backgroundBlurRadius,
            playerMetadataXPadding: config.playerMetadataXPadding,
            playerMetadataY: config.playerMetadataY, playerProgressY: config.playerProgressY,
            playerProgressTrackHeight: config.playerProgressTrackHeight,
            playerControlTopMargin: config.playerControlTopMargin, playerControlGap: config.playerControlGap,
            playerTimeFontSize: config.playerTimeFontSize, playerTimeFont: config.playerTimeFont, playerTimeColor: config.playerTimeColor, playerTimeX: config.playerTimeX, playerTimeY: config.playerTimeY, playerCoverOpacity: config.playerCoverOpacity,
            playerSilenceWidth: config.playerSilenceWidth, playerProgressTrackOffsetY: config.playerProgressTrackOffsetY, playerPriority: JSON.parse(JSON.stringify(config.playerPriority || [])),
            mopidyShowTrackNumbers: config.mopidyShowTrackNumbers, mopidyTopIconOrder: config.mopidyTopIconOrder, mopidyMoveUpIcon: config.mopidyMoveUpIcon, mopidyMoveUpIconSize: config.mopidyMoveUpIconSize, mopidyMoveUpIconX: config.mopidyMoveUpIconX, mopidyMoveUpIconY: config.mopidyMoveUpIconY, mopidyShowMoveUpIcon: config.mopidyShowMoveUpIcon, mopidyMoveDownIcon: config.mopidyMoveDownIcon, mopidyMoveDownIconSize: config.mopidyMoveDownIconSize, mopidyMoveDownIconX: config.mopidyMoveDownIconX, mopidyMoveDownIconY: config.mopidyMoveDownIconY, mopidyShowMoveDownIcon: config.mopidyShowMoveDownIcon, mopidyGroupAlbums: config.mopidyGroupAlbums, mopidyBrowseCoverMode: config.mopidyBrowseCoverMode, mopidyBrowseCoverKeepSelectedVisible: config.mopidyBrowseCoverKeepSelectedVisible,
            mopidyBrowseParentIcon: config.mopidyBrowseParentIcon, mopidyBrowseParentIconSize: config.mopidyBrowseParentIconSize, mopidyBrowseParentIconColor: config.mopidyBrowseParentIconColor, mopidyBrowseParentIconX: config.mopidyBrowseParentIconX, mopidyBrowseParentIconY: config.mopidyBrowseParentIconY, mopidyShowBrowseParentIcon: config.mopidyShowBrowseParentIcon,
            mopidyBrowseFolderIcon: config.mopidyBrowseFolderIcon, mopidyBrowseFolderIconSize: config.mopidyBrowseFolderIconSize, mopidyBrowseFolderIconColor: config.mopidyBrowseFolderIconColor, mopidyBrowseFolderIconX: config.mopidyBrowseFolderIconX, mopidyBrowseFolderIconY: config.mopidyBrowseFolderIconY, mopidyShowBrowseFolderIcon: config.mopidyShowBrowseFolderIcon,
            mopidyBrowseTrackIcon: config.mopidyBrowseTrackIcon, mopidyBrowseTrackIconSize: config.mopidyBrowseTrackIconSize, mopidyBrowseTrackIconColor: config.mopidyBrowseTrackIconColor, mopidyBrowseTrackIconX: config.mopidyBrowseTrackIconX, mopidyBrowseTrackIconY: config.mopidyBrowseTrackIconY, mopidyShowBrowseTrackIcon: config.mopidyShowBrowseTrackIcon,
            mopidyPlaylistRenameIcon: config.mopidyPlaylistRenameIcon, mopidyPlaylistRenameIconSize: config.mopidyPlaylistRenameIconSize, mopidyPlaylistRenameIconColor: config.mopidyPlaylistRenameIconColor, mopidyPlaylistRenameIconX: config.mopidyPlaylistRenameIconX, mopidyPlaylistRenameIconY: config.mopidyPlaylistRenameIconY, mopidyShowPlaylistRenameIcon: config.mopidyShowPlaylistRenameIcon,
            mopidyPlaylistHeaderDeleteIcon: config.mopidyPlaylistHeaderDeleteIcon, mopidyPlaylistHeaderDeleteIconSize: config.mopidyPlaylistHeaderDeleteIconSize, mopidyPlaylistHeaderDeleteIconColor: config.mopidyPlaylistHeaderDeleteIconColor, mopidyPlaylistHeaderDeleteIconX: config.mopidyPlaylistHeaderDeleteIconX, mopidyPlaylistHeaderDeleteIconY: config.mopidyPlaylistHeaderDeleteIconY, mopidyShowPlaylistHeaderDeleteIcon: config.mopidyShowPlaylistHeaderDeleteIcon,
            mopidyAlbumFont: config.mopidyAlbumFont, mopidyAlbumFontSize: config.mopidyAlbumFontSize, mopidyAlbumColor: config.mopidyAlbumColor, mopidyAlbumX: config.mopidyAlbumX, mopidyAlbumY: config.mopidyAlbumY, mopidyAlbumBold: config.mopidyAlbumBold, mopidyTrackFont: config.mopidyTrackFont, mopidyTrackFontSize: config.mopidyTrackFontSize, mopidyTrackColor: config.mopidyTrackColor, mopidyTrackX: config.mopidyTrackX, mopidyTrackY: config.mopidyTrackY, mopidyTrackRowHeight: config.mopidyTrackRowHeight, mopidyArtistFont: config.mopidyArtistFont, mopidyArtistFontSize: config.mopidyArtistFontSize, mopidyArtistColor: config.mopidyArtistColor, mopidyArtistX: config.mopidyArtistX, mopidyArtistY: config.mopidyArtistY, mopidyArtistBold: config.mopidyArtistBold, mopidyArtistItalic: config.mopidyArtistItalic, mopidyTrackArtistDisplayMode: config.mopidyTrackArtistDisplayMode, mopidyTrackArtistGap: config.mopidyTrackArtistGap, mopidyTrackArtistSeparator: config.mopidyTrackArtistSeparator, mopidyDurationFont: config.mopidyDurationFont, mopidyDurationFontSize: config.mopidyDurationFontSize, mopidyDurationColor: config.mopidyDurationColor, mopidyDurationX: config.mopidyDurationX, mopidyDurationY: config.mopidyDurationY, mopidyAlbumSeparator: config.mopidyAlbumSeparator,
            mopidyBackground: String(config.mopidyBackground), mopidyUnavailableMouseLeftAction: config.mopidyUnavailableMouseLeftAction, mopidyUnavailableMouseMiddleAction: config.mopidyUnavailableMouseMiddleAction, mopidyUnavailableMouseRightAction: config.mopidyUnavailableMouseRightAction, mopidyQueueMouseLeftAction: config.mopidyQueueMouseLeftAction, mopidyQueueMouseMiddleAction: config.mopidyQueueMouseMiddleAction, mopidyQueueMouseRightAction: config.mopidyQueueMouseRightAction, mopidyAlbumMouseLeftAction: config.mopidyAlbumMouseLeftAction, mopidyAlbumMouseMiddleAction: config.mopidyAlbumMouseMiddleAction, mopidyAlbumMouseRightAction: config.mopidyAlbumMouseRightAction, mopidyPlaylistItemMouseLeftAction: config.mopidyPlaylistItemMouseLeftAction, mopidyPlaylistItemMouseMiddleAction: config.mopidyPlaylistItemMouseMiddleAction, mopidyPlaylistItemMouseRightAction: config.mopidyPlaylistItemMouseRightAction, mopidyBrowseItemMouseLeftAction: config.mopidyBrowseItemMouseLeftAction, mopidyBrowseItemMouseMiddleAction: config.mopidyBrowseItemMouseMiddleAction, mopidyBrowseItemMouseRightAction: config.mopidyBrowseItemMouseRightAction, mopidyPlaylistMouseLeftAction: config.mopidyPlaylistMouseLeftAction, mopidyPlaylistMouseMiddleAction: config.mopidyPlaylistMouseMiddleAction, mopidyPlaylistMouseRightAction: config.mopidyPlaylistMouseRightAction, mopidySearchResultMouseLeftAction: config.mopidySearchResultMouseLeftAction, mopidySearchResultMouseMiddleAction: config.mopidySearchResultMouseMiddleAction, mopidySearchResultMouseRightAction: config.mopidySearchResultMouseRightAction, mopidyVolumeMouseLeftAction: config.mopidyVolumeMouseLeftAction, mopidyVolumeMouseMiddleAction: config.mopidyVolumeMouseMiddleAction, mopidyVolumeMouseRightAction: config.mopidyVolumeMouseRightAction, mopidyToggleWithPlayerRightClick: config.mopidyToggleWithPlayerRightClick, mopidyHideTopPanel: config.mopidyHideTopPanel, mopidyTopPanelHoverHeight: config.mopidyTopPanelHoverHeight, mopidyTopPanelOffsetY: config.mopidyTopPanelOffsetY, mopidyTopPanelBackground: config.mopidyTopPanelBackground, mopidyHoverMode: config.mopidyHoverMode, mopidyHoverColor: config.mopidyHoverColor,
            mopidyStopIcon: config.mopidyStopIcon, mopidyStopIconSize: config.mopidyStopIconSize, mopidyStopIconColor: config.mopidyStopIconColor, mopidyStopIconX: config.mopidyStopIconX, mopidyStopIconY: config.mopidyStopIconY,
            mopidyRefreshIcon: config.mopidyRefreshIcon, mopidyRefreshIconSize: config.mopidyRefreshIconSize, mopidyRefreshIconColor: config.mopidyRefreshIconColor, mopidyRefreshIconX: config.mopidyRefreshIconX, mopidyRefreshIconY: config.mopidyRefreshIconY,
            mopidyClearIcon: config.mopidyClearIcon, mopidyClearIconSize: config.mopidyClearIconSize, mopidyClearIconColor: config.mopidyClearIconColor, mopidyClearIconX: config.mopidyClearIconX, mopidyClearIconY: config.mopidyClearIconY, mopidyControlIconColor: config.mopidyControlIconColor, mopidyShowStopIcon: config.mopidyShowStopIcon, mopidyShowRefreshIcon: config.mopidyShowRefreshIcon, mopidyShowClearIcon: config.mopidyShowClearIcon, mopidyShowQueueTotalDuration: config.mopidyShowQueueTotalDuration, mopidyQueueDurationMode: config.mopidyQueueDurationMode, mopidyQueueDurationFont: config.mopidyQueueDurationFont, mopidyQueueDurationFontSize: config.mopidyQueueDurationFontSize, mopidyQueueDurationColor: config.mopidyQueueDurationColor, mopidyQueueDurationX: config.mopidyQueueDurationX, mopidyQueueDurationY: config.mopidyQueueDurationY, mopidyQueueDurationAlignment: config.mopidyQueueDurationAlignment, mopidyShowAlbumRemaining: config.mopidyShowAlbumRemaining, mopidyShowTrackRemaining: config.mopidyShowTrackRemaining, mopidyShuffleIcon: config.mopidyShuffleIcon, mopidyShuffleIconSize: config.mopidyShuffleIconSize, mopidyShuffleIconColor: config.mopidyShuffleIconColor, mopidyShuffleIconX: config.mopidyShuffleIconX, mopidyShuffleIconY: config.mopidyShuffleIconY, mopidyShowShuffleIcon: config.mopidyShowShuffleIcon, mopidyRepeatIcon: config.mopidyRepeatIcon, mopidyRepeatIconSize: config.mopidyRepeatIconSize, mopidyRepeatIconColor: config.mopidyRepeatIconColor, mopidyRepeatIconX: config.mopidyRepeatIconX, mopidyRepeatIconY: config.mopidyRepeatIconY, mopidyShowRepeatIcon: config.mopidyShowRepeatIcon, mopidyOpenAddIcon: config.mopidyOpenAddIcon, mopidyOpenAddIconSize: config.mopidyOpenAddIconSize, mopidyOpenAddIconColor: config.mopidyOpenAddIconColor, mopidyOpenAddIconX: config.mopidyOpenAddIconX, mopidyOpenAddIconY: config.mopidyOpenAddIconY, mopidyShowOpenAddIcon: config.mopidyShowOpenAddIcon, mopidyAddIcon: config.mopidyAddIcon, mopidyAddIconSize: config.mopidyAddIconSize, mopidyAddIconColor: config.mopidyAddIconColor, mopidyAddIconX: config.mopidyAddIconX, mopidyAddIconY: config.mopidyAddIconY, mopidyShowAddIcon: config.mopidyShowAddIcon, mopidySwitchPlaylistIcon: config.mopidySwitchPlaylistIcon, mopidySwitchPlaylistIconSize: config.mopidySwitchPlaylistIconSize, mopidySwitchPlaylistIconColor: config.mopidySwitchPlaylistIconColor, mopidySwitchPlaylistIconX: config.mopidySwitchPlaylistIconX, mopidySwitchPlaylistIconY: config.mopidySwitchPlaylistIconY, mopidyShowSwitchPlaylistIcon: config.mopidyShowSwitchPlaylistIcon, mopidyPlaylistDeleteIcon: config.mopidyPlaylistDeleteIcon, mopidyPlaylistDeleteIconSize: config.mopidyPlaylistDeleteIconSize, mopidyPlaylistDeleteIconColor: config.mopidyPlaylistDeleteIconColor, mopidyPlaylistDeleteIconX: config.mopidyPlaylistDeleteIconX, mopidyPlaylistDeleteIconY: config.mopidyPlaylistDeleteIconY, mopidyShowPlaylistDeleteIcon: config.mopidyShowPlaylistDeleteIcon,
            mopidyEmptyQueueText: config.mopidyEmptyQueueText, mopidyUnavailableText: config.mopidyUnavailableText, mopidyDropAddText: config.mopidyDropAddText, mopidyDropReplaceText: config.mopidyDropReplaceText, mopidyDropAddFont: config.mopidyDropAddFont, mopidyDropAddFontSize: config.mopidyDropAddFontSize, mopidyDropAddColor: config.mopidyDropAddColor, mopidyDropAddX: config.mopidyDropAddX, mopidyDropAddY: config.mopidyDropAddY, mopidyDropReplaceFont: config.mopidyDropReplaceFont, mopidyDropReplaceFontSize: config.mopidyDropReplaceFontSize, mopidyDropReplaceColor: config.mopidyDropReplaceColor, mopidyDropReplaceX: config.mopidyDropReplaceX, mopidyDropReplaceY: config.mopidyDropReplaceY, mopidyStatusFont: config.mopidyStatusFont, mopidyStatusFontSize: config.mopidyStatusFontSize, mopidyStatusColor: config.mopidyStatusColor, mopidyStatusX: config.mopidyStatusX, mopidyStatusY: config.mopidyStatusY, mopidyStatusLongFontSize: config.mopidyStatusLongFontSize, mopidyStatusWidth: config.mopidyStatusWidth,
            mopidyVolumeIcon: config.mopidyVolumeIcon, mopidyMutedIcon: config.mopidyMutedIcon,
            mopidyVolumeIconSize: config.mopidyVolumeIconSize, mopidyVolumeIconColor: config.mopidyVolumeIconColor, mopidyVolumeIconX: config.mopidyVolumeIconX, mopidyVolumeIconY: config.mopidyVolumeIconY,
            mopidyMutedIconSize: config.mopidyMutedIconSize, mopidyMutedIconColor: config.mopidyMutedIconColor, mopidyMutedIconX: config.mopidyMutedIconX, mopidyMutedIconY: config.mopidyMutedIconY,
            mopidyShowVolumeIcon: config.mopidyShowVolumeIcon, mopidyShowMutedIcon: config.mopidyShowMutedIcon, mopidyShowVolumePercent: config.mopidyShowVolumePercent, mopidyVolumePercentFont: config.mopidyVolumePercentFont, mopidyVolumePercentFontSize: config.mopidyVolumePercentFontSize, mopidyVolumePercentColor: config.mopidyVolumePercentColor, mopidyVolumePercentX: config.mopidyVolumePercentX, mopidyVolumePercentY: config.mopidyVolumePercentY, mopidyVolumeStep: config.mopidyVolumeStep,
            calendarPreviousIcon: config.calendarPreviousIcon, calendarNextIcon: config.calendarNextIcon,
            calendarPreviousSize: config.calendarPreviousSize, calendarNextSize: config.calendarNextSize,
            calendarPreviousColor: config.calendarPreviousColor, calendarNextColor: config.calendarNextColor,
            calendarPreviousX: config.calendarPreviousX, calendarNextX: config.calendarNextX,
            calendarPreviousY: config.calendarPreviousY, calendarNextY: config.calendarNextY,
            calendarPreviousEnabled: config.calendarPreviousEnabled, calendarNextEnabled: config.calendarNextEnabled,
            calendarTitleFontSize: config.calendarTitleFontSize, calendarTitleX: config.calendarTitleX, calendarTitleY: config.calendarTitleY, calendarTitleFont: config.calendarTitleFont, calendarTitleColor: config.calendarTitleColor,
            calendarWeekdayFontSize: config.calendarWeekdayFontSize, calendarWeekdayX: config.calendarWeekdayX, calendarWeekdayY: config.calendarWeekdayY, calendarWeekdayFont: config.calendarWeekdayFont, calendarWeekdayColor: config.calendarWeekdayColor,
            calendarDayFontSize: config.calendarDayFontSize, calendarDayX: config.calendarDayX, calendarDayY: config.calendarDayY, calendarDayFont: config.calendarDayFont, calendarDayColor: config.calendarDayColor,
            calendarAdjacentDaysColor: config.calendarAdjacentDaysColor,
            calendarWeekendColor: config.calendarWeekendColor,
            calendarPastDaysColorEnabled: config.calendarPastDaysColorEnabled, calendarPastDaysColor: config.calendarPastDaysColor,
            calendarAlwaysVisible: config.calendarAlwaysVisible,
            calendarNoteMarkerStyle: config.calendarNoteMarkerStyle,
            calendarNoteMarkerPosition: config.calendarNoteMarkerPosition,
            calendarNoteMarkerIcon: config.calendarNoteMarkerIcon,
            calendarNoteMarkerIconSize: config.calendarNoteMarkerIconSize,
            calendarNoteMarkerIconColor: config.calendarNoteMarkerIconColor,
            calendarNoteMarkerIconX: config.calendarNoteMarkerIconX,
            calendarNoteMarkerIconY: config.calendarNoteMarkerIconY,
            calendarNoteMarkerIconEnabled: config.calendarNoteMarkerIconEnabled,
            calendarNoteFrameColor: config.calendarNoteFrameColor,
            calendarMarkDayIcon: config.calendarMarkDayIcon,
            calendarMarkDayIconSize: config.calendarMarkDayIconSize,
            calendarMarkDayIconColor: config.calendarMarkDayIconColor,
            calendarMarkDayIconX: config.calendarMarkDayIconX,
            calendarMarkDayIconY: config.calendarMarkDayIconY,
            weatherFont: config.weatherFont,
            weatherPlaceholderMessageFont: config.weatherPlaceholderMessageFont, weatherPlaceholderMessageFontSize: config.weatherPlaceholderMessageFontSize,
            weatherPlaceholderMessageColor: config.weatherPlaceholderMessageColor, weatherPlaceholderMessageX: config.weatherPlaceholderMessageX, weatherPlaceholderMessageY: config.weatherPlaceholderMessageY,
            weatherPlaceholderButtonFont: config.weatherPlaceholderButtonFont, weatherPlaceholderButtonFontSize: config.weatherPlaceholderButtonFontSize,
            weatherPlaceholderButtonColor: config.weatherPlaceholderButtonColor, weatherPlaceholderButtonX: config.weatherPlaceholderButtonX, weatherPlaceholderButtonY: config.weatherPlaceholderButtonY,
            weatherNowTemperatureFont: config.weatherNowTemperatureFont, weatherNowTemperatureColor: config.weatherNowTemperatureColor,
            weatherNowComfortFont: config.weatherNowComfortFont, weatherNowComfortColor: config.weatherNowComfortColor,
            weatherNowWindSpeedFont: config.weatherNowWindSpeedFont, weatherNowWindSpeedColor: config.weatherNowWindSpeedColor,
            weatherNowWindUnitFont: config.weatherNowWindUnitFont, weatherNowWindUnitColor: config.weatherNowWindUnitColor,
            weatherNowPressureFont: config.weatherNowPressureFont, weatherNowPressureColor: config.weatherNowPressureColor, weatherNowPressureTextY: config.weatherNowPressureTextY,
            weatherNowPressureUnitFont: config.weatherNowPressureUnitFont, weatherNowPressureUnitColor: config.weatherNowPressureUnitColor,
            weatherNowDescriptionFont: config.weatherNowDescriptionFont, weatherNowDescriptionColor: config.weatherNowDescriptionColor, weatherIconColor: config.weatherIconColor,
            weatherIconSize: config.weatherIconSize, weatherArrowSize: config.weatherArrowSize, weatherArrowColor: config.weatherArrowColor, weatherArrowYOffset: config.weatherArrowYOffset, weatherArrowOffsetX: config.weatherArrowOffsetX, weatherArrowEnabled: config.weatherArrowEnabled,
            weatherHourlyCount: config.weatherHourlyCount, weatherDailyCount: config.weatherDailyCount,
            weatherIconX: config.weatherIconX, weatherIconY: config.weatherIconY, weatherWindColumnX: config.weatherWindColumnX, weatherWindColumnY: config.weatherWindColumnY, weatherWindSpeedFontSize: config.weatherWindSpeedFontSize, weatherWindUnitFontSize: config.weatherWindUnitFontSize,
            weatherPressureX: config.weatherPressureX, weatherPressureY: config.weatherPressureY, weatherDescriptionX: config.weatherDescriptionX, weatherDescriptionY: config.weatherDescriptionY, weatherDescriptionWidth: config.weatherDescriptionWidth, weatherDescriptionFontSize: config.weatherDescriptionFontSize, weatherTempFontSize: config.weatherTempFontSize, weatherComfortFontSize: config.weatherComfortFontSize, weatherComfortOutlineColor: String(config.weatherComfortOutlineColor), weatherComfortOutlineWidth: config.weatherComfortOutlineWidth, weatherShowComfort: config.weatherShowComfort,
            weatherTempColumnWidth: config.weatherTempColumnWidth, weatherMiddleBlockWidth: config.weatherMiddleBlockWidth, weatherLeftBlockAlignment: config.weatherLeftBlockAlignment, weatherMiddleBlockAlignment: config.weatherMiddleBlockAlignment, weatherRightBlockAlignment: config.weatherRightBlockAlignment, weatherIconPlacement: config.weatherIconPlacement, weatherTempX: config.weatherTempX, weatherTempWidth: config.weatherTempWidth, weatherTempOffsetX: config.weatherTempOffsetX, weatherTempOffsetY: config.weatherTempOffsetY, weatherComfortY: config.weatherComfortY, weatherComfortOffsetX: config.weatherComfortOffsetX, weatherComfortOffsetY: config.weatherComfortOffsetY, weatherComfortHeight: config.weatherComfortHeight,
            weatherWindColumnWidth: config.weatherWindColumnWidth, weatherWindArrowWidth: config.weatherWindArrowWidth, weatherWindIcon: config.weatherWindIcon, weatherWindArrowHeight: config.weatherWindArrowHeight, weatherWindCalmIcon: config.weatherWindCalmIcon, weatherWindCalmFont: config.weatherWindCalmFont, weatherWindNIcon: config.weatherWindNIcon, weatherWindNFont: config.weatherWindNFont, weatherWindNEIcon: config.weatherWindNEIcon, weatherWindNEFont: config.weatherWindNEFont, weatherWindEIcon: config.weatherWindEIcon, weatherWindEFont: config.weatherWindEFont, weatherWindSEIcon: config.weatherWindSEIcon, weatherWindSEFont: config.weatherWindSEFont, weatherWindSIcon: config.weatherWindSIcon, weatherWindSFont: config.weatherWindSFont, weatherWindSWIcon: config.weatherWindSWIcon, weatherWindSWFont: config.weatherWindSWFont, weatherWindWIcon: config.weatherWindWIcon, weatherWindWFont: config.weatherWindWFont, weatherWindNWIcon: config.weatherWindNWIcon, weatherWindNWFont: config.weatherWindNWFont, weatherWindSpeedX: config.weatherWindSpeedX, weatherWindSpeedY: config.weatherWindSpeedY, weatherWindSpeedWidth: config.weatherWindSpeedWidth,
            weatherWindUnitX: config.weatherWindUnitX, weatherWindUnitY: config.weatherWindUnitY, weatherWindUnitWidth: config.weatherWindUnitWidth, weatherPressureValueWidth: config.weatherPressureValueWidth, weatherPressureFontSize: config.weatherPressureFontSize,
            weatherPressureUnitX: config.weatherPressureUnitX, weatherPressureUnitY: config.weatherPressureUnitY, weatherPressureUnitFontSize: config.weatherPressureUnitFontSize, weatherDescriptionHeight: config.weatherDescriptionHeight,
            weatherHourlyTopPadding: config.weatherHourlyTopPadding, weatherHourlyDayX: config.weatherHourlyDayX, weatherHourlyDayY: config.weatherHourlyDayY, weatherHourlyDayFontSize: config.weatherHourlyDayFontSize, weatherHourlyDayFont: config.weatherHourlyDayFont, weatherHourlyDayColor: config.weatherHourlyDayColor,
            weatherHourlyIconWidth: config.weatherHourlyIconWidth, weatherHourlyIconY: config.weatherHourlyIconY,
            weatherHourlyTempX: config.weatherHourlyTempX, weatherHourlyTempY: config.weatherHourlyTempY, weatherHourlyTempHeight: config.weatherHourlyTempHeight, weatherHourlyTempFontSize: config.weatherHourlyTempFontSize, weatherHourlyTempFont: config.weatherHourlyTempFont, weatherHourlyTempColor: config.weatherHourlyTempColor,
            weatherDailyTopPadding: config.weatherDailyTopPadding, weatherDailyDayX: config.weatherDailyDayX, weatherDailyDayY: config.weatherDailyDayY, weatherDailyDayFontSize: config.weatherDailyDayFontSize, weatherDailyDayFont: config.weatherDailyDayFont, weatherDailyDayColor: config.weatherDailyDayColor,
            weatherDailyIconWidth: config.weatherDailyIconWidth, weatherDailyIconY: config.weatherDailyIconY,
            weatherDailyHighTempX: config.weatherDailyHighTempX, weatherDailyHighTempY: config.weatherDailyHighTempY, weatherDailyHighTempFontSize: config.weatherDailyHighTempFontSize, weatherDailyHighTempFont: config.weatherDailyHighTempFont, weatherDailyHighTempColor: config.weatherDailyHighTempColor,
            weatherDailyLowTempX: config.weatherDailyLowTempX, weatherDailyLowTempY: config.weatherDailyLowTempY, weatherDailyLowTempFontSize: config.weatherDailyLowTempFontSize, weatherDailyLowTempFont: config.weatherDailyLowTempFont, weatherDailyLowTempColor: config.weatherDailyLowTempColor,
            cavaBars: config.cavaBars, cavaBarColor: config.cavaBarColor, cavaBarOutlineColor: config.cavaBarOutlineColor, cavaBarOutlineWidth: config.cavaBarOutlineWidth, cavaFramerate: config.cavaFramerate, cavaRowSpacing: config.cavaRowSpacing, cavaBarWidthRatio: config.cavaBarWidthRatio, cavaMode: config.cavaMode, cavaHideWhenSilent: config.cavaHideWhenSilent, cavaHideZeroBars: config.cavaHideZeroBars, frameBorderWidth: config.frameBorderWidth, frameRadius: config.frameRadius,
            cornerRadiusScale: config.cornerRadiusScale, buttonBordersEnabled: config.buttonBordersEnabled !== false,
            inputBordersEnabled: config.inputBordersEnabled !== false, popupBordersEnabled: config.popupBordersEnabled !== false,
            cardBordersEnabled: config.cardBordersEnabled !== false,
            cpuBarThickness: config.cpuBarThickness, cpuBarWidth: config.cpuBarWidth, cpuRowHeight: config.cpuRowHeight, cpuRowSpacing: config.cpuRowSpacing, cpuLabelLeftPadding: config.cpuLabelLeftPadding, cpuBarLeftOffset: config.cpuBarLeftOffset, cpuBarRadius: config.cpuBarRadius, cpuBarDirection: config.cpuBarDirection, cpuCoreIcon: config.cpuCoreIcon, cpuCoreIconSize: config.cpuCoreIconSize, cpuCoreIconColor: config.cpuCoreIconColor, cpuCoreIconX: config.cpuCoreIconX, cpuCoreIconY: config.cpuCoreIconY, cpuCoreIconEnabled: config.cpuCoreIconEnabled, cpuRamIcon: config.cpuRamIcon, cpuRamIconSize: config.cpuRamIconSize, cpuRamIconColor: config.cpuRamIconColor, cpuRamIconX: config.cpuRamIconX, cpuRamIconY: config.cpuRamIconY, cpuRamIconEnabled: config.cpuRamIconEnabled, animationCpuMorphDuration: config.animationCpuMorphDuration, animationCpuMorphProfile: config.animationCpuMorphProfile, cpuGraphSegmentSlotWidth: config.cpuGraphSegmentSlotWidth, cpuGraphBarWidth: config.cpuGraphBarWidth, cpuGraphAnimationFps: config.cpuGraphAnimationFps, cpuGraphMode: config.cpuGraphMode, cpuShowRam: config.cpuShowRam, topAppsShowHeaders: config.topAppsShowHeaders, topAppsCpuHeaderTitle: config.topAppsCpuHeaderTitle, topAppsCpuHeaderSubtitle: config.topAppsCpuHeaderSubtitle, topAppsRamHeaderTitle: config.topAppsRamHeaderTitle, topAppsRamHeaderSubtitle: config.topAppsRamHeaderSubtitle, topAppsHeaderTitleFontSize: config.topAppsHeaderTitleFontSize, topAppsHeaderTitleFont: config.topAppsHeaderTitleFont, topAppsHeaderTitleColor: config.topAppsHeaderTitleColor, topAppsHeaderTitleX: config.topAppsHeaderTitleX, topAppsHeaderTitleY: config.topAppsHeaderTitleY, topAppsHeaderSubtitleFontSize: config.topAppsHeaderSubtitleFontSize, topAppsHeaderSubtitleFont: config.topAppsHeaderSubtitleFont, topAppsHeaderSubtitleColor: config.topAppsHeaderSubtitleColor, topAppsHeaderSubtitleX: config.topAppsHeaderSubtitleX, topAppsHeaderSubtitleY: config.topAppsHeaderSubtitleY, topAppsCpuTitleFont: config.topAppsCpuTitleFont, topAppsCpuTitleFontSize: config.topAppsCpuTitleFontSize, topAppsCpuTitleColor: config.topAppsCpuTitleColor, topAppsCpuTitleX: config.topAppsCpuTitleX, topAppsCpuTitleY: config.topAppsCpuTitleY, topAppsCpuSubtitleFont: config.topAppsCpuSubtitleFont, topAppsCpuSubtitleFontSize: config.topAppsCpuSubtitleFontSize, topAppsCpuSubtitleColor: config.topAppsCpuSubtitleColor, topAppsCpuSubtitleX: config.topAppsCpuSubtitleX, topAppsCpuSubtitleY: config.topAppsCpuSubtitleY, topAppsRamTitleFont: config.topAppsRamTitleFont, topAppsRamTitleFontSize: config.topAppsRamTitleFontSize, topAppsRamTitleColor: config.topAppsRamTitleColor, topAppsRamTitleX: config.topAppsRamTitleX, topAppsRamTitleY: config.topAppsRamTitleY, topAppsRamSubtitleFont: config.topAppsRamSubtitleFont, topAppsRamSubtitleFontSize: config.topAppsRamSubtitleFontSize, topAppsRamSubtitleColor: config.topAppsRamSubtitleColor, topAppsRamSubtitleX: config.topAppsRamSubtitleX, topAppsRamSubtitleY: config.topAppsRamSubtitleY, topAppsProcessNameFont: config.topAppsProcessNameFont, topAppsProcessNameFontSize: config.topAppsProcessNameFontSize, topAppsProcessNameColor: config.topAppsProcessNameColor, topAppsProcessNameX: config.topAppsProcessNameX, topAppsProcessNameY: config.topAppsProcessNameY, topAppsProcessValueFont: config.topAppsProcessValueFont, topAppsProcessValueFontSize: config.topAppsProcessValueFontSize, topAppsProcessValueColor: config.topAppsProcessValueColor, topAppsProcessValueX: config.topAppsProcessValueX, topAppsProcessValueY: config.topAppsProcessValueY, topAppsShowBars: config.topAppsShowBars, topAppsBarX: config.topAppsBarX, topAppsBarY: config.topAppsBarY, topAppsBarHeight: config.topAppsBarHeight, topAppsBarWidth: config.topAppsBarWidth, topAppsShowSystemRemainder: config.topAppsShowSystemRemainder, topAppsSystemRemainderLabel: config.topAppsSystemRemainderLabel, topAppsFont: config.topAppsFont, topAppsFontSize: config.topAppsFontSize, topAppsColor: config.topAppsColor, topAppsX: config.topAppsX, topAppsY: config.topAppsY, topAppsRowSpacing: config.topAppsRowSpacing, topAppsTopOffset: config.topAppsTopOffset,
            networkShowUpload: config.networkShowUpload, networkShowDownload: config.networkShowDownload,
            networkUploadFirst: config.networkUploadFirst,
            networkUploadIcon: config.networkUploadIcon, networkUploadIconSize: config.networkUploadIconSize,
            networkUploadIconColor: config.networkUploadIconColor, networkUploadIconX: config.networkUploadIconX,
            networkUploadIconY: config.networkUploadIconY, networkUploadIconEnabled: config.networkUploadIconEnabled,
            networkDownloadIcon: config.networkDownloadIcon, networkDownloadIconSize: config.networkDownloadIconSize,
            networkDownloadIconColor: config.networkDownloadIconColor, networkDownloadIconX: config.networkDownloadIconX,
            networkDownloadIconY: config.networkDownloadIconY, networkDownloadIconEnabled: config.networkDownloadIconEnabled,
            networksAlwaysVisible: config.networksAlwaysVisible, networkSpacing: config.networkSpacing,
            networkTopPadding: config.networkTopPadding,
            networkUploadTextFont: config.networkUploadTextFont, networkUploadTextFontSize: config.networkUploadTextFontSize, networkUploadTextColor: config.networkUploadTextColor, networkUploadTextX: config.networkUploadTextX, networkUploadTextY: config.networkUploadTextY, networkDownloadTextFont: config.networkDownloadTextFont, networkDownloadTextFontSize: config.networkDownloadTextFontSize, networkDownloadTextColor: config.networkDownloadTextColor, networkDownloadTextX: config.networkDownloadTextX, networkDownloadTextY: config.networkDownloadTextY, networkRightPadding: config.networkRightPadding,
            networkIconLeftPadding: config.networkIconLeftPadding,
            volumeUpdateInterval: config.volumeUpdateInterval, volumeIcon: config.volumeIcon, volumeIconSize: config.volumeIconSize, volumeIconColor: config.volumeIconColor, volumeIconX: config.volumeIconX, volumeIconY: config.volumeIconY, volumeIconEnabled: config.volumeIconEnabled, volumeMutedIcon: config.volumeMutedIcon, volumeMutedIconSize: config.volumeMutedIconSize, volumeMutedIconColor: config.volumeMutedIconColor, volumeMutedIconX: config.volumeMutedIconX, volumeMutedIconY: config.volumeMutedIconY, volumeMutedIconEnabled: config.volumeMutedIconEnabled, volumeMainRowHeight: config.volumeMainRowHeight, volumeStreamRowHeight: config.volumeStreamRowHeight, volumeStreamSpacing: config.volumeStreamSpacing, volumeShowStreams: config.volumeShowStreams, volumeHorizontalPadding: config.volumeHorizontalPadding, volumeVerticalPadding: config.volumeVerticalPadding, volumeMainTrackWidth: config.volumeMainTrackWidth, volumeMainTrackHeight: config.volumeMainTrackHeight, volumeStreamTrackHeight: config.volumeStreamTrackHeight, volumeMainTrackOffsetY: config.volumeMainTrackOffsetY, volumeStreamTrackOffsetY: config.volumeStreamTrackOffsetY, volumeMainIconWidth: config.volumeMainIconWidth, volumeStreamLabelFont: config.volumeStreamLabelFont, volumeStreamLabelFontSize: config.volumeStreamLabelFontSize, volumeStreamLabelColor: config.volumeStreamLabelColor, volumeStreamLabelX: config.volumeStreamLabelX, volumeStreamLabelY: config.volumeStreamLabelY, volumeTrackRadius: config.volumeTrackRadius,
            timerPresetDefaults: owner.timerPresetDefaults, modules: modules, moduleFrames: owner.moduleFrames, moduleBackgrounds: owner.moduleBackgrounds, moduleBlurEnabled: owner.moduleBlurEnabled, moduleMonitors: owner.moduleMonitors, moduleBottomOrder: cloneValue(owner.moduleBottomOrder || owner.defaultModuleBottomOrder || []), geometry: owner.geometry, settingsGeometry: owner.settingsGeometry, settingsMonitorName: owner.settingsMonitorName, colors: colors, activeTheme: owner.activeTheme
        }
    
}

function updateResetOverridesCache(owner, overrides) {
    if (!owner) return
    var next = isPlainObject(overrides) ? overrides : {}
    var current = isPlainObject(owner.resetOverrides) ? owner.resetOverrides : {}
    // Keep the cache stable if a save leaves the sparse override set unchanged.
    if (!sameValue(current, next))
        owner.resetOverrides = cloneValue(next)
}

function payloadObject(owner, config, currentSnapshot) {
    // Settings.qml exposes the canonical snapshot through owner.snapshotObject();
    // reuse it when available so profile capture and persistence compare the exact
    // same effective key set (also useful for isolated persistence tests).
    var full = currentSnapshot || (typeof owner.snapshotObject === "function" ? owner.snapshotObject() : snapshotObject(owner, config))
    var state = cloneValue(full)
    delete state.weatherToken
    // Navigation expansion and last selection are UI preferences, not named-profile data.
    // Keep them at the settings.json root so navigation never creates sparse overrides
    // or exposes unrelated Save/Reset actions.
    delete state.settingsNavigationCollapsedGroups
    // The selected page is global navigation UI state, never a profile override.
    delete state.settingsLastActivePageId

    var base = activeProfileBase(owner)
    delete base.weatherToken
    delete base.settingsLastActivePageId
    var overrides = diffValue(base, state) || {}

    // Without an active profile, colors are installation-level preferences.
    // Persist the complete map even when a value equals today's defaults, so a
    // future release changing its palette cannot silently replace the user's
    // saved color. With an active profile, the profile owns its full palette
    // and only deliberate differences remain in profileOverrides.
    var activeProfileName = String(owner.activeProfile || "")
    var hasActiveProfile = activeProfileName !== "" && owner.profiles
        && Object.prototype.hasOwnProperty.call(owner.profiles, activeProfileName)
    if (!hasActiveProfile && isPlainObject(state.colors))
        overrides.colors = cloneValue(state.colors)

    // The writer removes these legacy full-snapshot keys before merging this
    // compact payload. Include keys for known maps separately so unknown future
    // nested entries can survive without retaining duplicate current values.
    var managedKeys = Object.keys(full);
    if (managedKeys.indexOf("settingsNavigationCollapsedGroups") < 0)
        managedKeys.push("settingsNavigationCollapsedGroups");
    if (managedKeys.indexOf("settingsLastActivePageId") < 0)
        managedKeys.push("settingsLastActivePageId");
    if (managedKeys.indexOf("settingsNavigationOrder") < 0)
        managedKeys.push("settingsNavigationOrder");
    if (managedKeys.indexOf("moduleBottomOrder") < 0)
        managedKeys.push("moduleBottomOrder");
    // Remove the obsolete flat field from persisted roots after migration.
    if (managedKeys.indexOf("settingsTabOrder") < 0)
        managedKeys.push("settingsTabOrder");
    ["playerControlIconSize", "timerFinishedImageTopMargin", "timerFinishedImageBottomMargin", "mopidyShowMoveButtons", "topApps", "timerPresets", "notificationsMargin", "notificationsPosition", "notificationsOffsetX", "notificationsOffsetY", "animationMopidyMorphEnabled", "animationPlayerMorphEnabled", "animationWeatherMorphEnabled", "animationTimerMorphEnabled", "osdIntegrateWithNotifications", "osdShowTimeoutIndicator", "osdTimeoutIndicatorColor", "osdTimeoutIndicatorStyle", "osdTimeoutIndicatorDirection"].forEach(function(key) {
        if (managedKeys.indexOf(key) < 0) managedKeys.push(key)
    })
    var managedNestedKeys = {};
    ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry", "colors"].forEach(function(key) {
        var value = full[key]
        managedNestedKeys[key] = value && typeof value === "object" && !Array.isArray(value) ? Object.keys(value) : []
    })

    return {
        settingsPersistenceFormat: STORAGE_FORMAT,
        settingsSchemaVersion: SETTINGS_SCHEMA_VERSION,
        weatherToken: String(full.weatherToken || "").trim(),
        profiles: owner.profiles || {},
        profileStorageFormat: PROFILE_STORAGE_FORMAT,
        activeProfile: owner.activeProfile || "",
        customThemes: owner.customThemes || {},
        settingsNavigationCollapsedGroups: cloneValue(config.settingsNavigationCollapsedGroups || { appearance: false, modules: false, dashboard: false, launcher: false, bar: false, notifications: false, general: false }),
        settingsLastActivePageId: String(config.settingsLastActivePageId || "interface"),
        profileOverrides: overrides,
        managedKeys: managedKeys,
        managedNestedKeys: managedNestedKeys
    }
}

// Qt Quick Process.running may become false before StdioCollector emits
// onStreamFinished (or vice versa). Keep the writer reserved until both
// completion signals have been observed and finalizeWriteIfReady has reset
// their flags; otherwise a second save can reuse the Process and erase the
// first write's result/exit state.
// Recalculate the live sparse diff without writing settings.json. The
// Settings.qml snapshot probe batches edits from any page and updates the
// shared Save/Reset state even when a particular editor does not call save().
function refreshResetOverridesCache(owner, config) {
    var current = typeof owner.snapshotObject === "function" ? owner.snapshotObject() : snapshotObject(owner, config)
    var payload = payloadObject(owner, config, current)
    updateResetOverridesCache(owner, resetVisibilityOverrides(owner, config, current))
    return payload.profileOverrides
}

function writerBusy(writer) {
    if (!writer)
        return false
    return !!writer.running || !!writer.processExited || !!writer.tokenOutputFinished
}

function save(owner, config) {
    // The initial disk snapshot must be applied before any UI-triggered save.
    // Otherwise a quick interaction during startup could overwrite existing
    // settings with the QML defaults before the loader finishes.
    if (!owner.loaded) {
        owner.pendingWriteRequested = true
        owner.saved()
        return
    }

    if (!owner.writer)
        owner.writer = owner.writerComponent.createObject(owner)

    if (writerBusy(owner.writer)) {
        // Defer one fresh snapshot until both the process exit and stdout
        // completion callbacks have been observed and finalized.
        owner.pendingWriteRequested = true
        owner.saved()
        return
    }

    // This current snapshot includes every request queued before the write
    // started, so no extra stale pending write is needed.
    owner.pendingWriteRequested = false
    owner.profileStorageFormat = "sparse-v1"
    owner.writer.tokenBaseline = String(owner.persistedWeatherToken || "").trim()
    owner.writer.tokenRequested = String(owner.weatherToken || "").trim()
    owner.writer.tokenResult = ""
    owner.writer.tokenOutputFinished = false
    owner.writer.processExited = false
    owner.writer.writerExitCode = -1
    owner.writer.commandMode = "set-json-ui"
    var current = typeof owner.snapshotObject === "function" ? owner.snapshotObject() : snapshotObject(owner, config)
    var payload = payloadObject(owner, config, current)
    updateResetOverridesCache(owner, resetVisibilityOverrides(owner, config, current))
    owner.writer.payload = JSON.stringify(payload)
    owner.writer.running = true
    owner.saved()
}

function flushPendingWrite(owner, config) {
    if (!owner.loaded || !owner.pendingWriteRequested || writerBusy(owner.writer))
        return false

    owner.pendingWriteRequested = false
    owner.profileStorageFormat = "sparse-v1"
    owner.writer.tokenBaseline = String(owner.persistedWeatherToken || "").trim()
    owner.writer.tokenRequested = String(owner.weatherToken || "").trim()
    owner.writer.tokenResult = ""
    owner.writer.tokenOutputFinished = false
    owner.writer.processExited = false
    owner.writer.writerExitCode = -1
    owner.writer.commandMode = "set-json-ui"
    var current = typeof owner.snapshotObject === "function" ? owner.snapshotObject() : snapshotObject(owner, config)
    var payload = payloadObject(owner, config, current)
    updateResetOverridesCache(owner, resetVisibilityOverrides(owner, config, current))
    owner.writer.payload = JSON.stringify(payload)
    owner.writer.running = true
    return true
}
