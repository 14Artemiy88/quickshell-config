// Settings reset logic extracted from Settings.qml.

.pragma library

.import "SettingsScopeRegistry.js" as ScopeRegistry
.import "SettingsSchema.js" as Schema
.import "SettingsDefaults.js" as SettingsDefaults
.import "SettingsBottomOrder.js" as BottomOrder
.import "../power/PowerWindowActions.js" as PowerWindowActions
.import "../player/PlayerImage.js" as PlayerImage
.import "../bar/BarSettings.js" as BarSettings

var activeResetScopeContext = null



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

function normalizeLauncherDynamicSchemeVariant(value) {
    var candidate = String(value === undefined || value === null ? "" : value).trim()
    var supported = ["scheme-content", "scheme-expressive", "scheme-fidelity", "scheme-fruit-salad", "scheme-monochrome", "scheme-neutral", "scheme-rainbow", "scheme-tonal-spot"]
    return supported.indexOf(candidate) >= 0 ? candidate : "scheme-tonal-spot"
}


function restoreProfileTheme(owner, profile, themes, colorNames) {
    var themeName = profile && profile.activeTheme !== undefined ? String(profile.activeTheme) : ""
    if (themeName && themes && themes.palette) {
        var knownNames = themes.builtinThemeNames || []
        var custom = owner.customThemes || {}
        if (knownNames.indexOf(themeName) >= 0 || custom[themeName] !== undefined) {
            owner.activeTheme = themeName
        } else {
            themeName = ""
        }
    }

    if (!themeName && themes && themes.builtinThemeNames && profile && profile.colors) {
        var candidates = themes.builtinThemeNames.slice()
        Object.keys(owner.customThemes || {}).sort().forEach(function(name) { candidates.push(name) })
        for (var i = 0; i < candidates.length; ++i) {
            var palette = themes.palette(candidates[i], owner.customThemes)
            var matches = true
            var comparableColors = owner && Array.isArray(owner.themeManagedColorNames)
                ? owner.themeManagedColorNames
                : (colorNames || []).filter(function(key) {
                    return ["settingsBackground", "playerProgressTrack", "playerProgressFill",
                        "topAppsCpuBarColor", "topAppsRamBarColor", "topAppsCpuBarTrackColor", "topAppsRamBarTrackColor"].indexOf(key) < 0
                })
            for (var j = 0; j < comparableColors.length; ++j) {
                var key = comparableColors[j]
                if (profile.colors[key] === undefined) continue
                if (String(profile.colors[key]) !== String(palette[key] !== undefined ? palette[key] : "")) {
                    matches = false
                    break
                }
            }
            if (matches) {
                owner.activeTheme = candidates[i]
                themeName = candidates[i]
                break
            }
        }
    }

    if (themeName && themes && themes.palette) {
        var p = themes.palette(themeName, owner.customThemes)
        owner.themeDraft = JSON.parse(JSON.stringify(p))
        owner.themeDraftSource = themeName
        owner.themeDraftRevision++
    }
    owner.themeStateRevision++
}

function resetScopeContext(owner) {
    return activeResetScopeContext
}

function resetScopeAllows(owner, path) {
    var context = resetScopeContext(owner)
    return !context || ScopeRegistry.pathMatches(owner, context.scope, context.argument, path)
}

function resetScopeNames(owner, names) {
    if (!Array.isArray(names)) return []
    var context = resetScopeContext(owner)
    if (!context) return names
    return names.filter(function(name) { return resetScopeAllows(owner, [String(name)]) })
}

function withResetScope(owner, scope, argument, callback) {
    if (!owner || typeof callback !== "function") return false
    // Keep the scope synchronous and module-local. Writing an ad-hoc property
    // onto a QML QObject is not portable and may be rejected by Qt's meta-object.
    // Save/Reset handlers are synchronous, so a stack-safe temporary context is
    // sufficient and nested reset operations restore their caller's scope.
    var previous = activeResetScopeContext
    activeResetScopeContext = { scope: String(scope || ""), argument: argument }
    try {
        return callback()
    } finally {
        activeResetScopeContext = previous
    }
}

function applyScopedTextStyleOutlineMap(owner, config, source) {
    var current = config.textStyleOutlineSettings && typeof config.textStyleOutlineSettings === "object"
        ? JSON.parse(JSON.stringify(config.textStyleOutlineSettings)) : ({})
    var desired = source && typeof source === "object" ? source : ({})
    var candidates = Object.keys(current)
    var desiredKeys = Object.keys(desired)
    for (var i = 0; i < desiredKeys.length; ++i)
        if (candidates.indexOf(desiredKeys[i]) < 0) candidates.push(desiredKeys[i])
    var changed = false
    for (var j = 0; j < candidates.length; ++j) {
        var roleId = candidates[j]
        if (!resetScopeAllows(owner, ["textStyleOutlineSettings", roleId])) continue
        if (Object.prototype.hasOwnProperty.call(desired, roleId)) {
            current[roleId] = JSON.parse(JSON.stringify(desired[roleId]))
        } else {
            delete current[roleId]
        }
        changed = true
    }
    if (changed) config.textStyleOutlineSettings = current
}

function resetConfigKeys(owner, config, names) {
    names = resetScopeNames(owner, names)
    if (!Array.isArray(names)) return
    for (var i = 0; i < names.length; ++i) {
        var name = names[i]
        if (owner.defaultConfig[name] !== undefined) config[name] = cloneResetScopeValue(owner.defaultConfig[name])
    }
    applyScopedTextStyleOutlineMap(owner, config, owner.defaultConfig.textStyleOutlineSettings || ({}))
}

function activeProfileData(owner) {
    if (owner.activeProfile && owner.profiles
            && Object.prototype.hasOwnProperty.call(owner.profiles, owner.activeProfile)
            && owner.profiles[owner.activeProfile]) {
        if (owner.expandedProfileData)
            return owner.expandedProfileData(owner.activeProfile)
        return owner.profiles[owner.activeProfile]
    }
    owner.resetUnavailable("Сначала сохраните профиль")
    return null
}

function applyConfigKeysFromProfile(owner, config, profile, names) {
    names = resetScopeNames(owner, names)
    if (!profile || !(Array.isArray(names))) return
    for (var i = 0; i < names.length; ++i) {
        var name = names[i]
        if (name === "launcherWallpaperDirectoryOverrides") {
            var profileOverrides = profile[name] !== undefined
                ? profile[name] : ((owner && owner.defaultConfig) ? owner.defaultConfig[name] : ({}))
            config[name] = cloneLauncherWallpaperDirectoryOverrides(profileOverrides)
        } else if (name === "playerPriority") {
            var profilePriority = profile[name] !== undefined
                ? profile[name] : ((owner && owner.defaultConfig) ? owner.defaultConfig[name] : [])
            config[name] = PlayerImage.normalizePriority(profilePriority)
        } else if (profile[name] !== undefined) {
            config[name] = profile[name]
        } else if (/^animation[A-Za-z]+VisibilityProfile$/.test(String(name))
                && owner && owner.defaultConfig && owner.defaultConfig[name] !== undefined) {
            // Profiles saved before visibility curves existed use the current
            // default curve when that scope is reset, rather than retaining a
            // stale value from a different profile.
            config[name] = cloneResetScopeValue(owner.defaultConfig[name])
        } else if (name === "cpuGraphAnimationFps"
                && owner && owner.defaultConfig && owner.defaultConfig[name] !== undefined) {
            // Older profiles predate the configurable graph frame rate.
            config[name] = owner.defaultConfig[name]
        }
    }

    // Older profiles stored an independent master checkbox. Translate a
    // disabled legacy value into the new explicit "none" profile on reset.
    var legacyAnimationPairs = [
        ["animationMopidyMorphEnabled", "animationMopidyMorphProfile"],
        ["animationPlayerMorphEnabled", "animationPlayerMorphProfile"],
        ["animationWeatherMorphEnabled", "animationWeatherMorphProfile"],
        ["animationTimerMorphEnabled", "animationTimerMorphProfile"]
    ]
    for (var a = 0; a < legacyAnimationPairs.length; ++a) {
        var enabledKey = legacyAnimationPairs[a][0]
        var profileKey = legacyAnimationPairs[a][1]
        if (names.indexOf(enabledKey) < 0) continue
        config[enabledKey] = true
        if (profile[enabledKey] === false)
            config[profileKey] = "none"
    }
    applyScopedTextStyleOutlineMap(owner, config, profile.textStyleOutlineSettings || ({}))
}

function resetColorsFromProfileImplementation(owner, config, names, themes, colorNames) {
    var profile = activeProfileData(owner)
    if (!profile) return
    var colors = profile.colors || {}
    if (!Array.isArray(names)) return
    for (var i = 0; i < names.length; ++i) {
        var name = names[i]
        if (resetScopeAllows(owner, ["colors", name]) && colors[name] !== undefined)
            config[name] = colors[name]
    }
    // A plain color-group Reset must not silently change the active theme; that
    // identity belongs to the Themes scope and is restored only there.
    var context = resetScopeContext(owner)
    if (!context || context.scope === "themes")
        restoreProfileTheme(owner, profile, themes, colorNames)
    owner.save()
}

function resetSettingsWindowFromProfileImplementation(owner, config) {
    var profile = activeProfileData(owner)
    if (!profile) return
    if (resetScopeAllows(owner, ["settingsGeometry"]) && profile.settingsGeometry && profile.settingsGeometry.length === 4)
        owner.settingsGeometry = profile.settingsGeometry.slice()
    if (resetScopeAllows(owner, ["settingsMonitorName"])) {
        if (profile.settingsMonitorName !== undefined && String(profile.settingsMonitorName).trim() !== "")
            owner.settingsMonitorName = String(profile.settingsMonitorName)
        else
            owner.settingsMonitorName = config.monitorName
    }
    applyConfigKeysFromProfile(owner, config, profile, ["animationSettingsVisibilityStyle", "animationSettingsVisibilityProfile", "settingsFont", "settingsFontSize", "settingsFontScale", "settingsUiScale", "settingsShowDescriptions", "settingsDescriptionIcon", "settingsDescriptionIconSize", "settingsDescriptionIconColor", "settingsDescriptionIconX", "settingsDescriptionIconY", "settingsSidebarActiveTabStyle", "settingsSubTabActiveTabStyle", "settingsActiveTabColor", "settingsPadding", "settingsSpacing", "settingsSearchHighlightColor", "settingsSearchHighlightBorderWidth", "settingsSearchMatchCountFontSize", "settingsSearchVisible", "settingsNavigationOrder", "settingsTabLabels"])
    if (resetScopeAllows(owner, ["settingsNavigationOrder"])) {
        if (profile.settingsNavigationOrder !== undefined)
            config.settingsNavigationOrder = owner && typeof owner.normalizeSettingsNavigationOrder === "function"
                ? owner.normalizeSettingsNavigationOrder(profile.settingsNavigationOrder) : profile.settingsNavigationOrder
        else if (profile.settingsTabOrder !== undefined)
            config.settingsNavigationOrder = owner && typeof owner.settingsNavigationOrderFromLegacyTabOrder === "function"
                ? owner.settingsNavigationOrderFromLegacyTabOrder(profile.settingsTabOrder) : config.settingsNavigationOrder
    }
    if (profile.settingsSearchHighlightColor === undefined)
        config.settingsSearchHighlightColor = owner.defaultConfig.settingsSearchHighlightColor
    if (profile.settingsSearchHighlightBorderWidth === undefined)
        config.settingsSearchHighlightBorderWidth = owner.defaultConfig.settingsSearchHighlightBorderWidth
    if (profile.settingsSearchMatchCountFontSize === undefined)
        config.settingsSearchMatchCountFontSize = owner.defaultConfig.settingsSearchMatchCountFontSize
    if (profile.settingsSearchVisible === undefined)
        config.settingsSearchVisible = owner.defaultConfig.settingsSearchVisible
    if (profile.settingsShowDescriptions === undefined)
        config.settingsShowDescriptions = owner.defaultConfig.settingsShowDescriptions !== false
    if (profile.settingsDescriptionIcon === undefined)
        config.settingsDescriptionIcon = String(owner.defaultConfig.settingsDescriptionIcon || "")
    if (profile.settingsDescriptionIconSize === undefined)
        config.settingsDescriptionIconSize = Number(owner.defaultConfig.settingsDescriptionIconSize || 10)
    if (profile.settingsDescriptionIconColor === undefined)
        config.settingsDescriptionIconColor = String(owner.defaultConfig.settingsDescriptionIconColor || "")
    if (profile.settingsDescriptionIconX === undefined)
        config.settingsDescriptionIconX = Number(owner.defaultConfig.settingsDescriptionIconX || 0)
    if (profile.settingsDescriptionIconY === undefined)
        config.settingsDescriptionIconY = Number(owner.defaultConfig.settingsDescriptionIconY || 0)
    if (resetScopeAllows(owner, ["settingsSidebarActiveTabStyle"]) && profile.settingsSidebarActiveTabStyle === undefined)
        config.settingsSidebarActiveTabStyle = String(owner.defaultConfig.settingsSidebarActiveTabStyle || "border_text")
    if (resetScopeAllows(owner, ["settingsSubTabActiveTabStyle"]) && profile.settingsSubTabActiveTabStyle === undefined)
        config.settingsSubTabActiveTabStyle = String(owner.defaultConfig.settingsSubTabActiveTabStyle || "border_text")
    if (resetScopeAllows(owner, ["settingsActiveTabColor"]) && profile.settingsActiveTabColor === undefined)
        config.settingsActiveTabColor = String(owner.defaultConfig.settingsActiveTabColor || "")
    if (resetScopeAllows(owner, ["colors", "settingsBackground"])
            && profile.colors && profile.colors.settingsBackground !== undefined)
        config.settingsBackground = profile.colors.settingsBackground
    if (resetScopeAllows(owner, ["colors", "settingsBorder"])
            && profile.colors && profile.colors.settingsBorder !== undefined)
        config.settingsBorder = profile.colors.settingsBorder
    if (resetScopeAllows(owner, ["moduleBlurEnabled", "settings"])) {
        var blur = Object.assign({}, owner.moduleBlurEnabled || {})
        blur.settings = profile.moduleBlurEnabled && profile.moduleBlurEnabled.settings !== undefined
            ? !!profile.moduleBlurEnabled.settings : !!(owner.defaultModuleBlurEnabled || {}).settings
        if (resetScopeAllows(owner, ["moduleBlurEnabled", "settings"])) owner.moduleBlurEnabled = blur
    }
    owner.save()
}

function resetModuleImplementation(owner, config, moduleName) {
    if (!moduleName) return

    var profile = activeProfileData(owner)
    if (!profile) return

    var modules = profile.modules || {}
    var frames = profile.moduleFrames || {}
    var backgrounds = profile.moduleBackgrounds || {}
    var blurEnabled = profile.moduleBlurEnabled || {}
    var profileMonitors = profile.moduleMonitors || {}
    var profileGeometry = profile.geometry || {}

    if (resetScopeAllows(owner, ["modules", moduleName]) && modules[moduleName] !== undefined)
        owner[moduleName] = !!modules[moduleName]

    var g = JSON.parse(JSON.stringify(owner.geometry || {}))
    if (resetScopeAllows(owner, ["geometry", moduleName])) {
        if (profileGeometry[moduleName] !== undefined)
            g[moduleName] = (profileGeometry[moduleName] || []).slice()
        else if (owner.defaultGeometry && owner.defaultGeometry[moduleName])
            g[moduleName] = owner.defaultGeometry[moduleName].slice()
        owner.geometry = g
    }

    var f = Object.assign({}, owner.moduleFrames || {})
    if (frames[moduleName] !== undefined) {
        f[moduleName] = !!frames[moduleName]
    } else if ((owner.defaultModuleFrames || {})[moduleName] !== undefined) {
        // Older profiles may predate a module's appearance toggles. Fall back
        // to the current built-in module defaults instead of preserving edits.
        f[moduleName] = !!owner.defaultModuleFrames[moduleName]
    }
    if (resetScopeAllows(owner, ["moduleFrames", moduleName])) owner.moduleFrames = f

    var b = Object.assign({}, owner.moduleBackgrounds || {})
    if (backgrounds[moduleName] !== undefined) {
        b[moduleName] = !!backgrounds[moduleName]
    } else if ((owner.defaultModuleBackgrounds || {})[moduleName] !== undefined) {
        b[moduleName] = !!owner.defaultModuleBackgrounds[moduleName]
    }
    if (resetScopeAllows(owner, ["moduleBackgrounds", moduleName])) owner.moduleBackgrounds = b

    var blur = Object.assign({}, owner.moduleBlurEnabled || {})
    if (blurEnabled[moduleName] !== undefined) {
        blur[moduleName] = !!blurEnabled[moduleName]
    } else if (moduleName === "player" && profile.playerBlurEnabled !== undefined) {
        // Backward compatibility for profiles created before per-module blur.
        blur.player = !!profile.playerBlurEnabled
    } else if ((owner.defaultModuleBlurEnabled || {})[moduleName] !== undefined) {
        blur[moduleName] = !!owner.defaultModuleBlurEnabled[moduleName]
    }
    owner.moduleBlurEnabled = blur
    if (moduleName === "player") config.playerBlurEnabled = !!blur.player

    var m = Object.assign({}, owner.moduleMonitors || {})
    if (profileMonitors[moduleName] !== undefined && String(profileMonitors[moduleName]).trim() !== "")
        m[moduleName] = String(profileMonitors[moduleName])
    else
        delete m[moduleName]
    if (resetScopeAllows(owner, ["moduleMonitors", moduleName])) owner.moduleMonitors = m

    if (moduleName === "time") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "clockMouseLeftAction", "clockMouseMiddleAction", "clockMouseRightAction",
        "clockFont", "clockDateFont", "clockFontSize", "clockDateFontSize", "clockWeekdayFont", "clockWeekdayFontSize",
            "clockTimeColor", "clockDateColor", "clockWeekdayColor",
            "clockTimeOffsetX", "clockTimeOffsetY", "clockDateOffsetX", "clockDateOffsetY",
            "clockWeekdayOffsetX", "clockWeekdayOffsetY"
        ])
    } else if (moduleName === "calendar") {
    applyConfigKeysFromProfile(owner, config, profile, ["animationCalendarVisibilityStyle", "animationCalendarVisibilityProfile", "animationCalendarSlideDuration", "animationCalendarFadeDuration", "animationCalendarMorphDuration", "animationCalendarMorphProfile", "calendarNoteMarkerStyle", "calendarNoteMarkerPosition", "calendarNoteMarkerIcon", "calendarNoteMarkerIconSize", "calendarNoteMarkerIconColor", "calendarNoteMarkerIconX", "calendarNoteMarkerIconY", "calendarNoteMarkerIconEnabled", "calendarNoteFrameColor", "calendarMarkDayIcon", "calendarMarkDayIconSize", "calendarMarkDayIconColor", "calendarMarkDayIconX", "calendarMarkDayIconY", "calendarAdjacentDaysColor", "calendarWeekendColor", "calendarPastDaysColorEnabled", "calendarPastDaysColor"])
    } else if (moduleName === "cpu") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "cpuUpdateInterval", "cpuBarThickness", "cpuBarWidth", "cpuRowHeight", "cpuRowSpacing",
            "cpuLabelLeftPadding", "cpuBarLeftOffset", "cpuBarRadius", "cpuBarDirection", "cpuCoreIcon", "cpuCoreIconSize", "cpuCoreIconColor", "cpuCoreIconX", "cpuCoreIconY", "cpuCoreIconEnabled", "cpuRamIcon", "cpuRamIconSize", "cpuRamIconColor", "cpuRamIconX", "cpuRamIconY", "cpuRamIconEnabled", "cpuGraphSegmentSlotWidth",
            "cpuGraphBarWidth", "cpuGraphAnimationFps", "cpuShowRam", "animationCpuMorphDuration", "animationCpuMorphProfile"
        ])
    } else if (moduleName === "cpuGraph") {
        applyConfigKeysFromProfile(owner, config, profile, ["cpuGraphSegmentSlotWidth", "cpuGraphBarWidth", "cpuGraphAnimationFps", "cpuGraphMode"])
    } else if (moduleName === "topAppsCpu" || moduleName === "topAppsRam") {
        applyConfigKeysFromProfile(owner, config, profile, ["topAppsShowHeaders", "topAppsCpuHeaderTitle", "topAppsCpuHeaderSubtitle", "topAppsRamHeaderTitle", "topAppsRamHeaderSubtitle", "topAppsHeaderTitleFontSize", "topAppsHeaderTitleFont", "topAppsHeaderTitleColor", "topAppsHeaderTitleX", "topAppsHeaderTitleY", "topAppsHeaderSubtitleFontSize", "topAppsHeaderSubtitleFont", "topAppsHeaderSubtitleColor", "topAppsHeaderSubtitleX", "topAppsHeaderSubtitleY", "topAppsProcessValueFont", "topAppsProcessValueFontSize", "topAppsProcessValueColor", "topAppsProcessValueX", "topAppsProcessValueY", "topAppsProcessNameFont", "topAppsProcessNameFontSize", "topAppsProcessNameColor", "topAppsProcessNameX", "topAppsProcessNameY", "topAppsRamSubtitleFont", "topAppsRamSubtitleFontSize", "topAppsRamSubtitleColor", "topAppsRamSubtitleX", "topAppsRamSubtitleY", "topAppsRamTitleFont", "topAppsRamTitleFontSize", "topAppsRamTitleColor", "topAppsRamTitleX", "topAppsRamTitleY", "topAppsCpuSubtitleFont", "topAppsCpuSubtitleFontSize", "topAppsCpuSubtitleColor", "topAppsCpuSubtitleX", "topAppsCpuSubtitleY", "topAppsCpuTitleFont", "topAppsCpuTitleFontSize", "topAppsCpuTitleColor", "topAppsCpuTitleX", "topAppsCpuTitleY", "topAppsShowBars", "topAppsBarX", "topAppsBarY", "topAppsBarHeight", "topAppsBarWidth", "topAppsShowSystemRemainder", "topAppsSystemRemainderLabel", "topAppsFont", "topAppsFontSize", "topAppsColor", "topAppsX", "topAppsY", "topAppsRowSpacing", "topAppsTopOffset"])
    } else if (moduleName === "networkStat" || moduleName === "networks") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "systemMonitorInterval", "networkPersistTotalsAcrossReboots", "networkShowUpload", "networkShowDownload", "networksAlwaysVisible", "networkSpacing", "networkTopPadding",
            "networkUploadIcon", "networkUploadIconSize", "networkUploadIconColor", "networkUploadIconX", "networkUploadIconY", "networkUploadIconEnabled",
            "networkDownloadIcon", "networkDownloadIconSize", "networkDownloadIconColor", "networkDownloadIconX", "networkDownloadIconY", "networkDownloadIconEnabled",
            "networkUploadTextFont", "networkUploadTextFontSize", "networkUploadTextColor", "networkUploadTextX", "networkUploadTextY", "networkDownloadTextFont", "networkDownloadTextFontSize", "networkDownloadTextColor", "networkDownloadTextX", "networkDownloadTextY", "networkRightPadding",
            "networkIconLeftPadding"
        ])
        if (moduleName === "networks")
            applyConfigKeysFromProfile(owner, config, profile, ["animationNetworkVisibilityStyle", "animationNetworkVisibilityProfile", "animationNetworkVisibilityDuration", "animationNetworkMorphDuration", "animationNetworkMorphProfile"])
    } else if (moduleName === "weatherNow" || moduleName === "weatherHourly" || moduleName === "weatherDaily") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "animationWeatherMorphEnabled", "animationWeatherMorphDuration", "animationWeatherHourlyDuration", "animationWeatherMorphProfile",
            "weatherFont", "weatherPlaceholderMessageFont", "weatherPlaceholderMessageFontSize", "weatherPlaceholderMessageColor", "weatherPlaceholderMessageX", "weatherPlaceholderMessageY",
            "weatherPlaceholderButtonFont", "weatherPlaceholderButtonFontSize", "weatherPlaceholderButtonColor", "weatherPlaceholderButtonX", "weatherPlaceholderButtonY",
            "weatherNowTemperatureFont", "weatherNowTemperatureColor", "weatherNowComfortFont", "weatherNowComfortColor",
            "weatherNowWindSpeedFont", "weatherNowWindSpeedColor", "weatherNowWindUnitFont", "weatherNowWindUnitColor",
            "weatherNowPressureFont", "weatherNowPressureColor", "weatherNowPressureTextY", "weatherNowPressureUnitFont", "weatherNowPressureUnitColor",
            "weatherNowDescriptionFont", "weatherNowDescriptionColor", "weatherIconColor",
            "weatherMouseLeftAction", "weatherMouseMiddleAction", "weatherMouseRightAction", "weatherNowIntervalMinutes", "weatherHourlyIntervalMinutes", "weatherDailyIntervalMinutes",
            "weatherRetryDelayMinutes", "weatherManualRefreshCooldownSeconds", "weatherIconSize", "weatherIconX",
            "weatherArrowSize", "weatherArrowColor", "weatherArrowYOffset", "weatherArrowOffsetX", "weatherArrowEnabled", "weatherHourlyCount",
            "weatherDailyCount", "weatherIconY", "weatherWindColumnX", "weatherWindColumnY", "weatherPressureX", "weatherDescriptionX", "weatherDescriptionWidth", "weatherMiddleBlockWidth", "weatherLeftBlockAlignment", "weatherMiddleBlockAlignment", "weatherRightBlockAlignment", "weatherIconPlacement", "weatherWindSpeedFontSize",
            "weatherWindUnitFontSize", "weatherPressureY", "weatherDescriptionY", "weatherDescriptionFontSize",
            "weatherTempFontSize", "weatherComfortFontSize", "weatherComfortOutlineColor", "weatherComfortOutlineWidth", "weatherShowComfort", "weatherTempColumnWidth", "weatherTempX",
            "weatherTempWidth", "weatherTempOffsetX", "weatherTempOffsetY", "weatherComfortY", "weatherComfortOffsetX", "weatherComfortOffsetY", "weatherComfortHeight", "weatherWindColumnWidth",
            "weatherWindArrowWidth", "weatherWindIcon", "weatherWindCalmIcon", "weatherWindCalmFont", "weatherWindNIcon", "weatherWindNFont", "weatherWindNEIcon", "weatherWindNEFont", "weatherWindEIcon", "weatherWindEFont", "weatherWindSEIcon", "weatherWindSEFont", "weatherWindSIcon", "weatherWindSFont", "weatherWindSWIcon", "weatherWindSWFont", "weatherWindWIcon", "weatherWindWFont", "weatherWindNWIcon", "weatherWindNWFont", "weatherWindArrowHeight", "weatherWindSpeedX",
            "weatherWindSpeedY", "weatherWindSpeedWidth", "weatherWindUnitX", "weatherWindUnitY",
            "weatherWindUnitWidth", "weatherPressureValueWidth", "weatherPressureFontSize",
            "weatherPressureUnitX", "weatherPressureUnitY", "weatherPressureUnitFontSize", "weatherDescriptionHeight",
            "weatherHourlyTopPadding", "weatherHourlyDayX", "weatherHourlyDayY", "weatherHourlyDayFontSize", "weatherHourlyDayFont", "weatherHourlyDayColor", "weatherHourlyIconWidth", "weatherHourlyIconY", "weatherHourlyTempX", "weatherHourlyTempY", "weatherHourlyTempHeight",
            "weatherHourlyTempFontSize", "weatherHourlyTempFont", "weatherHourlyTempColor", "weatherDailyTopPadding", "weatherDailyDayX", "weatherDailyDayY", "weatherDailyDayFontSize", "weatherDailyDayFont", "weatherDailyDayColor",
            "weatherDailyIconWidth", "weatherDailyIconY", "weatherDailyHighTempX", "weatherDailyHighTempY", "weatherDailyHighTempFontSize", "weatherDailyHighTempFont", "weatherDailyHighTempColor", "weatherDailyLowTempX", "weatherDailyLowTempY", "weatherDailyLowTempFontSize", "weatherDailyLowTempFont", "weatherDailyLowTempColor"
        ])
        if (profile.weatherToken !== undefined)
            owner.weatherToken = String(profile.weatherToken)
    } else if (moduleName === "timer") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "timerElapsedFont", "timerElapsedFontSize", "timerElapsedColor", "timerElapsedX", "timerElapsedY", "timerCommentFont", "timerCommentFontSize", "timerCommentColor", "timerCommentX", "timerCommentY", "timerWheelStep", "timerMouseLeftAction", "timerMouseMiddleAction", "timerMouseRightAction", "timerMouseAdjustStep", "timerCommentWidth", "timerCommentMaxLength", "timerCommentGap", "timerCommentAlignFurthest", "timerRowSpacing",
            "timerIcon", "timerIconEnabled", "timerIconOrder", "timerIconSize", "timerIconX", "timerIconY", "timerIconColor", "timerAlarmIcon", "timerAlarmIconEnabled", "timerAlarmIconSize", "timerAlarmIconX", "timerAlarmIconY", "timerAlarmIconColor",
            "timerOptionsCommentIcon", "timerOptionsCommentIconEnabled", "timerOptionsCommentIconSize", "timerOptionsCommentIconColor", "timerOptionsCommentIconX", "timerOptionsCommentIconY", "timerOptionsDurationIcon", "timerOptionsDurationIconEnabled", "timerOptionsDurationIconSize", "timerOptionsDurationIconColor", "timerOptionsDurationIconX", "timerOptionsDurationIconY",
            "timerOptionsRefreshIcon", "timerOptionsRefreshIconEnabled", "timerOptionsRefreshIconSize", "timerOptionsRefreshIconColor", "timerOptionsRefreshIconX", "timerOptionsRefreshIconY", "timerOptionsPauseIcon", "timerOptionsPauseIconEnabled", "timerOptionsPauseIconSize", "timerOptionsPauseIconColor", "timerOptionsPauseIconX", "timerOptionsPauseIconY", "timerOptionsColorIcon", "timerOptionsColorIconEnabled", "timerOptionsColorIconSize", "timerOptionsColorIconColor", "timerOptionsColorIconX", "timerOptionsColorIconY", "timerOptionsActionIconOrder", "timerRandomColorMode", "timerRandomColorMin", "timerRandomColorMax",
            "timerFinishedNotificationMode", "timerRemainingNotificationEnabled", "timerRemainingIndicatorStyle", "timerRemainingIndicatorColor", "timerRemainingIndicatorDirection", "timerRemainingBackgroundMode", "timerRemainingBackgroundDirection", "timerRemainingNotificationCompact", "timerFinishedImageEnabled", "timerFinishedImagePath", "timerFinishedBorderUsesTimerColor", "timerFinishedBackgroundUsesTimerColor", "timerFinishedBackgroundColor", "timerFinishedImageWidth", "timerFinishedImageMargin", "timerFinishedTitleUsesTimerColor", "timerFinishedTitleColor", "timerFinishedTitleTextColor", "timerFinishedTitleTextX", "timerFinishedTitleTextY", "timerFinishedTitleFontSize", "timerFinishedTitleFont", "timerFinishedTitleAlignment",
            "timerRowTopMargin", "timerRowRightMargin", "timerButtonFadeDuration",
            "timerButtonSlideDuration", "timerButtonIconFadeDuration", "timerMinHeight"
        ])
        var timerDefaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})
        if (profile.timerFinishedNotificationMode === undefined && timerDefaults.timerFinishedNotificationMode !== undefined)
            config.timerFinishedNotificationMode = cloneResetScopeValue(timerDefaults.timerFinishedNotificationMode)
        if (profile.timerOptionsActionIconOrder === undefined && timerDefaults.timerOptionsActionIconOrder !== undefined)
            config.timerOptionsActionIconOrder = cloneResetScopeValue(timerDefaults.timerOptionsActionIconOrder)
        if (profile.timerPresetDefaults !== undefined) {
            owner.timerPresetDefaults = (profile.timerPresetDefaults || []).slice()
            owner.timerPresets = owner.timerPresetDefaults.slice()
        } else if (profile.timerPresets !== undefined) {
            owner.timerPresetDefaults = (profile.timerPresets || []).slice()
            owner.timerPresets = owner.timerPresetDefaults.slice()
        }
    } else if (moduleName === "volumes") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "volumeUpdateInterval", "volumeMainRowHeight", "volumeStreamRowHeight", "volumeStreamSpacing",
            "volumeShowStreams", "volumeHorizontalPadding", "volumeVerticalPadding", "volumeMainTrackWidth",
            "volumeMainTrackHeight", "volumeStreamTrackHeight", "volumeMainTrackOffsetY", "volumeStreamTrackOffsetY",
            "volumeMainIconWidth", "volumeIcon", "volumeIconSize", "volumeIconColor", "volumeIconX", "volumeIconY", "volumeIconEnabled",
            "volumeMutedIcon", "volumeMutedIconSize", "volumeMutedIconColor", "volumeMutedIconX", "volumeMutedIconY", "volumeMutedIconEnabled", "volumeStreamLabelFont", "volumeStreamLabelFontSize", "volumeStreamLabelColor", "volumeStreamLabelX", "volumeStreamLabelY",
            "volumeTrackRadius", "volumeMinHeight", "volumeMaxHeight",
            "animationVolumeStreamsVisibilityStyle", "animationVolumeStreamsVisibilityProfile", "animationVolumeMorphProfile", "volumeStreamsAnimationDuration"
        ])
    } else if (moduleName === "player") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "playerSilenceText", "playerFont", "playerMetaFont", "playerSilenceFontSize", "playerSilenceColor", "playerSilenceX", "playerSilenceY", "playerMetaColor", "playerMetaX", "playerMetaY", "playerSilenceOutlineColor", "playerSilenceOutlineWidth", "playerTextOutlineEnabled",
            "playerTextOutlineColor", "playerTextOutlineWidth", "playerSilenceLongFontSize", "playerSilenceLineSpacing", "playerMetaFontSize", "playerMetaSecondaryFontSize",
            "playerMetaLineSpacing", "playerBoldArtist", "playerShowProgress",
            "playerPlayingIconSize", "playerPausedIconSize", "playerNextIconSize",
            "playerPlayingIconColor", "playerPausedIconColor", "playerNextIconColor",
            "playerPlayingIconX", "playerPausedIconX", "playerNextIconX",
            "playerPlayingIconY", "playerPausedIconY", "playerNextIconY",
            "playerPlayingIconEnabled", "playerPausedIconEnabled", "playerNextIconEnabled",
            "playerPlayingIcon", "playerPausedIcon", "playerNextIcon",
            "playerMetadataXPadding", "playerMetadataY", "playerProgressY",
            "playerProgressTrackHeight", "playerControlTopMargin", "playerControlGap", "playerTimeFontSize",
            "playerTimeY", "playerCoverOpacity", "playerSilenceWidth", "playerProgressTrackOffsetY",
            "playerUpdateInterval"
        ])
    } else if (moduleName === "cava") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "cavaBars", "cavaBarColor", "cavaBarOutlineColor", "cavaBarOutlineWidth", "cavaFramerate", "cavaRowSpacing", "cavaBarWidthRatio", "cavaHideWhenSilent", "cavaHideZeroBars",
            "animationCavaMorphDuration", "animationCavaMorphProfile"
        ])
    } else if (moduleName === "notifications") {
        applyConfigKeysFromProfile(owner, config, profile, [
            "notificationsDoNotDisturb", "notificationsDndAllowedApps", "notificationsDndBlockedApps", "notificationsHistoryIgnoredApps", "notificationsHistoryLimit", "notificationsHistoryRetentionDays", "notificationsDefaultTimeout", "notificationsCriticalTimeout", "notificationsShowTimeoutIndicator", "notificationsTimeoutIndicatorColor", "notificationsTimeoutIndicatorStyle", "notificationsTimeoutIndicatorDirection", "notificationsTimeoutBackgroundMode", "notificationsTimeoutBackgroundDirection", "notificationsVerticalAnchor", "notificationsCardWidth", "notificationsCardSpacing",
            "notificationsImageHeight", "notificationsBackgroundColor", "notificationsSummaryFont", "notificationsSummaryFontSize", "notificationsSummaryColor", "notificationsSummaryX", "notificationsSummaryY", "notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameX", "notificationsAppNameY", "notificationsAppNameBold", "notificationsShowAppName", "notificationsLeadingVisualSize", "notificationsLeadingVisualRadius", "notificationsCardPadding", "notificationsCloseIcon", "notificationsCloseIconSize", "notificationsCloseIconColor", "notificationsCloseIconX", "notificationsCloseIconY", "notificationsCloseIconEnabled", "notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY", "notificationsShowAppIcon", "notificationsShowAppIconBackground", "notificationsShowBodyImages", "notificationsShowProgress",
            "animationNotificationsMorphDuration", "animationNotificationsMorphProfile", "animationNotificationsVisibilityStyle", "animationNotificationsVisibilityProfile"
        ])
        resetNotificationDndDefaults(owner, config, profile)
        resetNotificationTimeoutIndicatorDefaults(owner, config, profile)
        // Geometry is authoritative for module placement. Keep its width and the
        // legacy scalar aligned when resetting profiles created before this move.
        var notificationGeometry = Object.assign({}, owner.geometry || {})
        var notificationValues = (notificationGeometry.notifications || [-999999, 16, 380, 0]).slice()
        if (profile.notificationsCardWidth === undefined) {
            // Older profiles may not have the notification geometry entry at all.
            // In that case owner.geometry already contains the built-in fallback
            // restored above; use it to reset the legacy scalar width as well.
            var resetNotificationGeometry = profileGeometry.notifications
                || (owner.geometry || {}).notifications
                || (owner.defaultGeometry || {}).notifications
            if (resetNotificationGeometry && resetNotificationGeometry.length > 2) {
                config.notificationsCardWidth = Math.max(280, Math.min(600,
                    Number(resetNotificationGeometry[2]) || Number(notificationValues[2]) || 380))
            }
        }
        notificationValues[2] = Math.max(280, Math.min(600,
            Number(config.notificationsCardWidth) || Number(notificationValues[2]) || 380))
        config.notificationsCardWidth = notificationValues[2]
        notificationGeometry.notifications = notificationValues
        owner.geometry = notificationGeometry
    }

    owner.save()
}

function cloneResetScopeValue(value) {
    if (Array.isArray(value)) return value.slice()
    if (value && typeof value === "object") return JSON.parse(JSON.stringify(value))
    return value
}

function cloneLauncherWallpaperDirectoryOverrides(value) {
    if (!value || typeof value !== "object" || Array.isArray(value)) return ({})
    var prototype = Object.getPrototypeOf(value)
    if (prototype !== Object.prototype && prototype !== null) return ({})
    try {
        var cloned = JSON.parse(JSON.stringify(value))
        return cloned && typeof cloned === "object" && !Array.isArray(cloned) ? cloned : ({})
    } catch (error) {
        return ({})
    }
}

function restoreOverviewMap(current, profileMap, defaults, names, mapName, owner, scope, argument) {
    var result = Object.assign({}, current || {})
    var saved = profileMap || {}
    var fallback = defaults || {}
    for (var i = 0; i < names.length; ++i) {
        var name = String(names[i])
        if (owner && !ScopeRegistry.pathMatches(owner, scope, argument, [mapName, name])) continue
        if (mapName === "moduleMonitors") {
            var savedMonitor = saved[name]
            if (savedMonitor !== undefined && String(savedMonitor).trim() !== "") {
                result[name] = String(savedMonitor)
            } else if (fallback[name] !== undefined && String(fallback[name]).trim() !== "") {
                result[name] = String(fallback[name])
            } else {
                delete result[name]
            }
        } else if (saved[name] !== undefined) {
            result[name] = cloneResetScopeValue(saved[name])
        } else if (fallback[name] !== undefined) {
            result[name] = cloneResetScopeValue(fallback[name])
        } else {
            delete result[name]
        }
    }
    return result
}

function resetModulesImplementation(owner, config) {
    var profile = activeProfileData(owner)
    if (!profile) return
    var names = Array.isArray(owner.moduleOverviewNames)
        ? owner.moduleOverviewNames.slice()
        : (Array.isArray(owner.moduleNames) ? owner.moduleNames.concat(["launcher", "bar"]) : ["launcher", "bar"])
    var modules = profile.modules || {}
    var defaultModules = owner.defaultModules || {}

    // Reset only modules represented by rows on this page. Calendar is part of
    // that list; separate options such as timerOptions and Settings-window blur
    // are preserved because they have no row in this overview.
    for (var i = 0; i < names.length; ++i) {
        var name = String(names[i])
        if (name === "launcher" || !resetScopeAllows(owner, ["modules", name])) continue
        if (modules[name] !== undefined) owner[name] = !!modules[name]
        else if (defaultModules[name] !== undefined) owner[name] = !!defaultModules[name]
    }

    owner.moduleFrames = restoreOverviewMap(
        owner.moduleFrames, profile.moduleFrames, owner.defaultModuleFrames, names, "moduleFrames", owner, "modules", null)
    owner.moduleBackgrounds = restoreOverviewMap(
        owner.moduleBackgrounds, profile.moduleBackgrounds, owner.defaultModuleBackgrounds, names, "moduleBackgrounds", owner, "modules", null)

    var blurValues = restoreOverviewMap(
        owner.moduleBlurEnabled, profile.moduleBlurEnabled, owner.defaultModuleBlurEnabled, names, "moduleBlurEnabled", owner, "modules", null)
    // Older profiles stored the Player flag directly; keep that choice when no new map exists.
    if ((!profile.moduleBlurEnabled || profile.moduleBlurEnabled.player === undefined)
            && profile.playerBlurEnabled !== undefined && names.indexOf("player") >= 0)
        blurValues.player = !!profile.playerBlurEnabled
    // Settings-window blur is outside this page's controls and must be preserved.
    blurValues.settings = (owner.moduleBlurEnabled || {}).settings !== undefined
        ? !!owner.moduleBlurEnabled.settings : !!(owner.defaultModuleBlurEnabled || {}).settings
    owner.moduleBlurEnabled = blurValues
    if (config && names.indexOf("player") >= 0) config.playerBlurEnabled = !!blurValues.player

    owner.moduleMonitors = restoreOverviewMap(
        owner.moduleMonitors, profile.moduleMonitors, owner.defaultModuleMonitors, names, "moduleMonitors", owner, "modules", null)
    owner.geometry = restoreOverviewMap(
        owner.geometry, profile.geometry, owner.defaultGeometry, names, "geometry", owner, "modules", null)

    var bottomOrderDefaults = Array.isArray(owner.defaultModuleBottomOrder) ? owner.defaultModuleBottomOrder : []
    owner.moduleBottomOrder = BottomOrder.normalize(profile.moduleBottomOrder, bottomOrderDefaults)

    if (config) {
        // Launcher is a separate overview row; its enablement and dimensions
        // are profile values just like the other visible row controls.
        applyConfigKeysFromProfile(owner, config, profile, ["launcherEnabled", "launcherWidth", "launcherHeight"]);
        ["launcherEnabled", "launcherWidth", "launcherHeight"].forEach(function(key) {
            if (profile[key] === undefined && owner.defaultConfig && owner.defaultConfig[key] !== undefined)
                config[key] = owner.defaultConfig[key]
        })

        // The Notifications width exists both as a legacy config key and as the
        // third geometry component. Keep both representations identical.
        var notificationDefault = owner.defaultGeometry && owner.defaultGeometry.notifications
            ? Number(owner.defaultGeometry.notifications[2]) : undefined
        var notificationProfileGeometry = profile.geometry && profile.geometry.notifications
        var savedNotificationWidth = profile.notificationsCardWidth !== undefined
            ? Number(profile.notificationsCardWidth)
            : (notificationProfileGeometry && notificationProfileGeometry.length > 2
                ? Number(notificationProfileGeometry[2]) : notificationDefault)
        if (!isFinite(savedNotificationWidth))
            savedNotificationWidth = Number(owner.defaultConfig && owner.defaultConfig.notificationsCardWidth)
        if (!isFinite(savedNotificationWidth)) savedNotificationWidth = 380
        savedNotificationWidth = Math.max(280, Math.min(600, savedNotificationWidth))
        config.notificationsCardWidth = savedNotificationWidth
        var notificationGeometry = Object.assign({}, owner.geometry || {})
        var notificationValues = (notificationGeometry.notifications
            || (owner.defaultGeometry && owner.defaultGeometry.notifications)
            || [-999999, 16, 380, 0]).slice()
        notificationValues[2] = savedNotificationWidth
        notificationGeometry.notifications = notificationValues
        owner.geometry = notificationGeometry
    }
    owner.save()
}

function resetModuleRowImplementation(owner, config, moduleName) {
    var name = String(moduleName || "")
    if (!name) return
    var overviewNames = Array.isArray(owner && owner.moduleOverviewNames)
        ? owner.moduleOverviewNames
        : (Array.isArray(owner && owner.moduleNames) ? owner.moduleNames.concat(["launcher", "bar"]) : ["launcher", "bar"])
    if (overviewNames.indexOf(name) < 0) return
    var profile = activeProfileData(owner)
    if (!profile) return

    // Restore only the values editable in the Modules overview row. Every
    // persisted write is checked against the same registry used by Save
    // visibility and scoped profile persistence.
    if (name === "launcher") {
        applyConfigKeysFromProfile(owner, config, profile, ["launcherEnabled", "launcherWidth", "launcherHeight"])
        if (resetScopeAllows(owner, ["launcherEnabled"]) && profile.launcherEnabled === undefined)
            config.launcherEnabled = owner.defaultConfig.launcherEnabled !== undefined
                ? owner.defaultConfig.launcherEnabled : config.launcherEnabled
        if (resetScopeAllows(owner, ["launcherWidth"]) && profile.launcherWidth === undefined)
            config.launcherWidth = owner.defaultConfig.launcherWidth !== undefined
                ? owner.defaultConfig.launcherWidth : config.launcherWidth
        if (resetScopeAllows(owner, ["launcherHeight"]) && profile.launcherHeight === undefined)
            config.launcherHeight = owner.defaultConfig.launcherHeight !== undefined
                ? owner.defaultConfig.launcherHeight : config.launcherHeight
    } else if (resetScopeAllows(owner, ["modules", name])) {
        var modules = profile.modules || {}
        owner[name] = modules[name] !== undefined
            ? !!modules[name] : !!((owner.defaultModules || {})[name])
    }

    if (resetScopeAllows(owner, ["geometry", name])) {
        var profileGeometry = profile.geometry || {}
        var geometry = Object.assign({}, owner.geometry || {})
        if (profileGeometry[name] !== undefined)
            geometry[name] = Array.isArray(profileGeometry[name]) ? profileGeometry[name].slice() : profileGeometry[name]
        else if (owner.defaultGeometry && owner.defaultGeometry[name])
            geometry[name] = owner.defaultGeometry[name].slice()
        owner.geometry = geometry
    }

    if (resetScopeAllows(owner, ["moduleFrames", name])) {
        var frames = Object.assign({}, owner.moduleFrames || {})
        var profileFrames = profile.moduleFrames || {}
        if (profileFrames[name] !== undefined)
            frames[name] = !!profileFrames[name]
        else if ((owner.defaultModuleFrames || {})[name] !== undefined)
            frames[name] = !!owner.defaultModuleFrames[name]
        owner.moduleFrames = frames
    }

    if (resetScopeAllows(owner, ["moduleBackgrounds", name])) {
        var backgrounds = Object.assign({}, owner.moduleBackgrounds || {})
        var profileBackgrounds = profile.moduleBackgrounds || {}
        if (profileBackgrounds[name] !== undefined)
            backgrounds[name] = !!profileBackgrounds[name]
        else if ((owner.defaultModuleBackgrounds || {})[name] !== undefined)
            backgrounds[name] = !!owner.defaultModuleBackgrounds[name]
        owner.moduleBackgrounds = backgrounds
    }

    if (resetScopeAllows(owner, ["moduleBlurEnabled", name])) {
        var blur = Object.assign({}, owner.moduleBlurEnabled || {})
        var profileBlur = profile.moduleBlurEnabled || {}
        if (profileBlur[name] !== undefined)
            blur[name] = !!profileBlur[name]
        else if (name === "player" && profile.playerBlurEnabled !== undefined)
            blur.player = !!profile.playerBlurEnabled
        else if ((owner.defaultModuleBlurEnabled || {})[name] !== undefined)
            blur[name] = !!owner.defaultModuleBlurEnabled[name]
        owner.moduleBlurEnabled = blur
        // The legacy Player field is a runtime compatibility mirror, not a
        // profile path. Update it only as a consequence of the owned blur map.
        if (name === "player") config.playerBlurEnabled = !!blur.player
    }

    if (resetScopeAllows(owner, ["moduleMonitors", name])) {
        var monitors = Object.assign({}, owner.moduleMonitors || {})
        var profileMonitors = profile.moduleMonitors || {}
        if (profileMonitors[name] !== undefined && String(profileMonitors[name]).trim() !== "")
            monitors[name] = String(profileMonitors[name])
        else
            delete monitors[name]
        owner.moduleMonitors = monitors
    }

    if (name === "notifications" && resetScopeAllows(owner, ["notificationsCardWidth"])) {
        var notificationGeometry = Object.assign({}, owner.geometry || {})
        var values = (notificationGeometry.notifications
            || (owner.defaultGeometry && owner.defaultGeometry.notifications)
            || [-999999, 16, 380, 0]).slice()
        var savedWidth = profile.notificationsCardWidth !== undefined
            ? Number(profile.notificationsCardWidth) : NaN
        if (!isFinite(savedWidth)) {
            var savedNotificationGeometry = (profile.geometry || {}).notifications
            if (savedNotificationGeometry && savedNotificationGeometry.length > 2)
                savedWidth = Number(savedNotificationGeometry[2])
        }
        if (!isFinite(savedWidth) && owner.defaultConfig
                && owner.defaultConfig.notificationsCardWidth !== undefined)
            savedWidth = Number(owner.defaultConfig.notificationsCardWidth)
        if (!isFinite(savedWidth) && owner.defaultGeometry
                && owner.defaultGeometry.notifications)
            savedWidth = Number(owner.defaultGeometry.notifications[2])
        if (!isFinite(savedWidth)) savedWidth = 380
        values[2] = Math.max(280, Math.min(600, savedWidth))
        config.notificationsCardWidth = values[2]
        if (resetScopeAllows(owner, ["geometry", "notifications"])) {
            notificationGeometry.notifications = values
            owner.geometry = notificationGeometry
        }
    }

    owner.save()
}

function resetColorsImplementation(owner, config, names, themes, colorNames) {
    resetColorsFromProfile(owner, config, names, themes, colorNames)
}

function resetCpuSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["cpuUpdateInterval", "cpuBarThickness", "cpuBarWidth", "cpuRowHeight", "cpuRowSpacing", "cpuLabelLeftPadding", "cpuBarLeftOffset", "cpuBarRadius", "cpuBarDirection", "cpuCoreIcon", "cpuCoreIconSize", "cpuCoreIconColor", "cpuCoreIconX", "cpuCoreIconY", "cpuCoreIconEnabled", "cpuRamIcon", "cpuRamIconSize", "cpuRamIconColor", "cpuRamIconX", "cpuRamIconY", "cpuRamIconEnabled", "cpuGraphSegmentSlotWidth", "cpuGraphBarWidth", "cpuGraphAnimationFps", "cpuGraphMode", "cpuShowRam", "animationCpuMorphDuration", "animationCpuMorphProfile", "topAppsShowHeaders", "topAppsCpuHeaderTitle", "topAppsCpuHeaderSubtitle", "topAppsRamHeaderTitle", "topAppsRamHeaderSubtitle", "topAppsHeaderTitleFontSize", "topAppsHeaderTitleFont", "topAppsHeaderTitleColor", "topAppsHeaderTitleX", "topAppsHeaderTitleY", "topAppsHeaderSubtitleFontSize", "topAppsHeaderSubtitleFont", "topAppsHeaderSubtitleColor", "topAppsHeaderSubtitleX", "topAppsHeaderSubtitleY", "topAppsProcessValueFont", "topAppsProcessValueFontSize", "topAppsProcessValueColor", "topAppsProcessValueX", "topAppsProcessValueY", "topAppsProcessNameFont", "topAppsProcessNameFontSize", "topAppsProcessNameColor", "topAppsProcessNameX", "topAppsProcessNameY", "topAppsRamSubtitleFont", "topAppsRamSubtitleFontSize", "topAppsRamSubtitleColor", "topAppsRamSubtitleX", "topAppsRamSubtitleY", "topAppsRamTitleFont", "topAppsRamTitleFontSize", "topAppsRamTitleColor", "topAppsRamTitleX", "topAppsRamTitleY", "topAppsCpuSubtitleFont", "topAppsCpuSubtitleFontSize", "topAppsCpuSubtitleColor", "topAppsCpuSubtitleX", "topAppsCpuSubtitleY", "topAppsCpuTitleFont", "topAppsCpuTitleFontSize", "topAppsCpuTitleColor", "topAppsCpuTitleX", "topAppsCpuTitleY", "topAppsShowBars", "topAppsBarX", "topAppsBarY", "topAppsBarHeight", "topAppsBarWidth", "topAppsShowSystemRemainder", "topAppsSystemRemainderLabel", "topAppsFont", "topAppsFontSize", "topAppsColor", "topAppsX", "topAppsY", "topAppsRowSpacing", "topAppsTopOffset"])
    // The four Top Apps bar colors live inside profile.colors. Restore only
    // those fields here so the CPU/RAM page-level Reset action also clears
    // their sparse overrides without disturbing unrelated palette edits.
    var profileColors = profile.colors || {}
    var topAppsColorNames = ["topAppsCpuBarColor", "topAppsCpuBarTrackColor", "topAppsRamBarColor", "topAppsRamBarTrackColor"]
    for (var i = 0; i < topAppsColorNames.length; ++i) {
        var colorName = topAppsColorNames[i]
        if (resetScopeAllows(owner, ["colors", colorName]) && profileColors[colorName] !== undefined)
            config[colorName] = profileColors[colorName]
    }
    owner.save()
}

function resetNetworkSettingsImplementation(owner, config, themes, colorNames) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, [
        "systemMonitorInterval", "networkPersistTotalsAcrossReboots", "networkShowUpload", "networkShowDownload", "networkUploadFirst",
        "networkUploadIcon", "networkUploadIconSize", "networkUploadIconColor", "networkUploadIconX", "networkUploadIconY", "networkUploadIconEnabled",
        "networkDownloadIcon", "networkDownloadIconSize", "networkDownloadIconColor", "networkDownloadIconX", "networkDownloadIconY", "networkDownloadIconEnabled",
        "networksAlwaysVisible", "networkSpacing", "networkTopPadding",
        "networkRightPadding", "networkIconLeftPadding", "networkUploadTextFont", "networkUploadTextFontSize", "networkUploadTextColor", "networkUploadTextX", "networkUploadTextY", "networkDownloadTextFont", "networkDownloadTextFontSize", "networkDownloadTextColor", "networkDownloadTextX", "networkDownloadTextY", "animationNetworkVisibilityStyle",
        "animationNetworkVisibilityProfile", "animationNetworkVisibilityDuration", "animationNetworkMorphDuration",
        "animationNetworkMorphProfile"
    ])
    var profileColors = profile.colors || {}
    if (resetScopeAllows(owner, ["colors", "networkUpload"]) && profileColors.networkUpload !== undefined)
        config.networkUpload = profileColors.networkUpload
    if (resetScopeAllows(owner, ["colors", "networkDownload"]) && profileColors.networkDownload !== undefined)
        config.networkDownload = profileColors.networkDownload
    owner.save()
}

function resetOsdDefaults(owner, config, profile) {
    var defaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})
    var keys = [
        "volumeOsdEnabled", "volumeOsdHideDelay", "volumeOsdAnimationDuration", "volumeOsdShowAnimationStyle", "volumeOsdHideAnimationStyle", "animationVolumeOsdMorphProfile",
        "playerOsdEnabled", "playerOsdHideDelay", "playerOsdAnimationDuration", "playerOsdShowAnimationStyle", "playerOsdHideAnimationStyle", "animationPlayerOsdMorphProfile",
        "playerOsdFallbackIcon", "playerOsdFallbackIconSize", "playerOsdFallbackIconColor", "playerOsdFallbackIconX", "playerOsdFallbackIconY", "playerOsdFallbackIconEnabled",
        "notificationsDndOsdEnabled", "notificationsDndOsdHideDelay", "notificationsDndOsdAnimationDuration", "notificationsDndOsdShowAnimationStyle", "notificationsDndOsdHideAnimationStyle", "animationNotificationsDndOsdMorphProfile",
        "volumeOsdIntegrateWithNotifications", "playerOsdIntegrateWithNotifications", "notificationsDndOsdIntegrateWithNotifications", "volumeOsdCompactMode", "playerOsdCompactMode", "notificationsDndOsdCompactMode",
        "volumeOsdShowTimeoutIndicator", "volumeOsdTimeoutIndicatorColor", "volumeOsdTimeoutIndicatorStyle", "volumeOsdTimeoutIndicatorDirection", "volumeOsdTimeoutBackgroundMode", "volumeOsdTimeoutBackgroundDirection",
        "playerOsdShowTimeoutIndicator", "playerOsdTimeoutIndicatorColor", "playerOsdTimeoutIndicatorStyle", "playerOsdTimeoutIndicatorDirection", "playerOsdTimeoutBackgroundMode", "playerOsdTimeoutBackgroundDirection",
        "notificationsDndOsdShowTimeoutIndicator", "notificationsDndOsdTimeoutIndicatorColor", "notificationsDndOsdTimeoutIndicatorStyle", "notificationsDndOsdTimeoutIndicatorDirection", "notificationsDndOsdTimeoutBackgroundMode", "notificationsDndOsdTimeoutBackgroundDirection"
    ]
    for (var i = 0; i < keys.length; ++i) {
        var key = keys[i]
        if (!profile || profile[key] === undefined) {
            if (defaults[key] !== undefined)
                config[key] = cloneResetScopeValue(defaults[key])
        }
    }
}

function resetOsdSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, [
        "volumeOsdEnabled", "volumeOsdHideDelay", "volumeOsdAnimationDuration", "volumeOsdShowAnimationStyle", "volumeOsdHideAnimationStyle", "animationVolumeOsdMorphProfile",
        "playerOsdEnabled", "playerOsdHideDelay", "playerOsdAnimationDuration", "playerOsdShowAnimationStyle", "playerOsdHideAnimationStyle", "animationPlayerOsdMorphProfile",
        "playerOsdFallbackIcon", "playerOsdFallbackIconSize", "playerOsdFallbackIconColor", "playerOsdFallbackIconX", "playerOsdFallbackIconY", "playerOsdFallbackIconEnabled",
        "notificationsDndOsdEnabled", "notificationsDndOsdHideDelay", "notificationsDndOsdAnimationDuration", "notificationsDndOsdShowAnimationStyle", "notificationsDndOsdHideAnimationStyle", "animationNotificationsDndOsdMorphProfile",
        "volumeOsdIntegrateWithNotifications", "playerOsdIntegrateWithNotifications", "notificationsDndOsdIntegrateWithNotifications", "volumeOsdCompactMode", "playerOsdCompactMode", "notificationsDndOsdCompactMode",
        "volumeOsdShowTimeoutIndicator", "volumeOsdTimeoutIndicatorColor", "volumeOsdTimeoutIndicatorStyle", "volumeOsdTimeoutIndicatorDirection", "volumeOsdTimeoutBackgroundMode", "volumeOsdTimeoutBackgroundDirection",
        "playerOsdShowTimeoutIndicator", "playerOsdTimeoutIndicatorColor", "playerOsdTimeoutIndicatorStyle", "playerOsdTimeoutIndicatorDirection", "playerOsdTimeoutBackgroundMode", "playerOsdTimeoutBackgroundDirection",
        "notificationsDndOsdShowTimeoutIndicator", "notificationsDndOsdTimeoutIndicatorColor", "notificationsDndOsdTimeoutIndicatorStyle", "notificationsDndOsdTimeoutIndicatorDirection", "notificationsDndOsdTimeoutBackgroundMode", "notificationsDndOsdTimeoutBackgroundDirection"
    ])
    resetOsdDefaults(owner, config, profile)
    owner.save()
}

function resetVolumeSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["volumeMouseLeftAction", "volumeMouseMiddleAction", "volumeMouseRightAction", "volumeUpdateInterval", "volumeMainRowHeight", "volumeStreamRowHeight", "volumeStreamSpacing", "volumeShowStreams", "volumeHorizontalPadding", "volumeVerticalPadding", "volumeMainTrackWidth", "volumeMainTrackHeight", "volumeStreamTrackHeight", "volumeMainTrackOffsetY", "volumeStreamTrackOffsetY", "volumeMainIconWidth", "volumeIcon", "volumeIconSize", "volumeIconColor", "volumeIconX", "volumeIconY", "volumeIconEnabled", "volumeMutedIcon", "volumeMutedIconSize", "volumeMutedIconColor", "volumeMutedIconX", "volumeMutedIconY", "volumeMutedIconEnabled", "volumeStreamLabelFont", "volumeStreamLabelFontSize", "volumeStreamLabelColor", "volumeStreamLabelX", "volumeStreamLabelY", "volumeTrackRadius", "volumeMinHeight", "volumeMaxHeight", "animationVolumeStreamsVisibilityStyle", "animationVolumeStreamsVisibilityProfile", "animationVolumeMorphProfile", "volumeStreamsAnimationDuration"]); owner.save()
}

function resetTimerSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["animationTimerMorphEnabled", "animationTimerMorphDuration", "animationTimerMorphProfile", "animationTimerVisibilityStyle", "animationTimerVisibilityProfile", "animationTimerOptionsVisibilityStyle", "animationTimerOptionsVisibilityProfile", "animationTimerOptionsDuration", "timerElapsedFont", "timerElapsedFontSize", "timerElapsedColor", "timerElapsedX", "timerElapsedY", "timerCommentFont", "timerCommentFontSize", "timerCommentColor", "timerCommentX", "timerCommentY", "timerWheelStep", "timerMouseLeftAction", "timerMouseMiddleAction", "timerMouseRightAction", "timerMouseAdjustStep", "timerCommentWidth", "timerCommentMaxLength", "timerCommentGap", "timerCommentAlignFurthest", "timerRowSpacing", "timerIcon", "timerIconEnabled", "timerIconOrder", "timerIconSize", "timerIconX", "timerIconY", "timerIconColor", "timerAlarmIcon", "timerAlarmIconEnabled", "timerAlarmIconSize", "timerAlarmIconX", "timerAlarmIconY", "timerAlarmIconColor", "timerOptionsCommentIcon", "timerOptionsCommentIconEnabled", "timerOptionsCommentIconSize", "timerOptionsCommentIconColor", "timerOptionsCommentIconX", "timerOptionsCommentIconY", "timerOptionsDurationIcon", "timerOptionsDurationIconEnabled", "timerOptionsDurationIconSize", "timerOptionsDurationIconColor", "timerOptionsDurationIconX", "timerOptionsDurationIconY", "timerOptionsRefreshIcon", "timerOptionsRefreshIconEnabled", "timerOptionsRefreshIconSize", "timerOptionsRefreshIconColor", "timerOptionsRefreshIconX", "timerOptionsRefreshIconY", "timerOptionsPauseIcon", "timerOptionsPauseIconEnabled", "timerOptionsPauseIconSize", "timerOptionsPauseIconColor", "timerOptionsPauseIconX", "timerOptionsPauseIconY", "timerOptionsColorIcon", "timerOptionsColorIconEnabled", "timerOptionsColorIconSize", "timerOptionsColorIconColor", "timerOptionsColorIconX", "timerOptionsColorIconY", "timerOptionsActionIconOrder", "timerRandomColorMode", "timerRandomColorMin", "timerRandomColorMax", "timerFinishedNotificationMode", "timerRemainingNotificationEnabled", "timerRemainingIndicatorStyle", "timerRemainingIndicatorColor", "timerRemainingIndicatorDirection", "timerRemainingBackgroundMode", "timerRemainingBackgroundDirection", "timerRemainingNotificationCompact", "timerFinishedImageEnabled", "timerFinishedImagePath", "timerFinishedBorderUsesTimerColor", "timerFinishedBackgroundUsesTimerColor", "timerFinishedBackgroundColor", "timerFinishedImageWidth", "timerFinishedImageMargin", "timerFinishedTitleUsesTimerColor", "timerFinishedTitleColor", "timerFinishedTitleTextColor", "timerFinishedTitleTextX", "timerFinishedTitleTextY", "timerFinishedTitleFontSize", "timerFinishedTitleFont", "timerFinishedTitleAlignment", "timerRowTopMargin", "timerRowRightMargin", "timerButtonFadeDuration", "timerButtonSlideDuration", "timerButtonIconFadeDuration", "timerMinHeight"])
    var timerDefaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})
    var timerDefaultKeys = [
        "timerFinishedNotificationMode", "timerRemainingNotificationEnabled", "timerRemainingIndicatorStyle",
        "timerRemainingIndicatorColor", "timerRemainingIndicatorDirection", "timerRemainingBackgroundMode",
        "timerRemainingBackgroundDirection", "timerRemainingNotificationCompact", "timerOptionsActionIconOrder",
        "timerMouseLeftAction", "timerMouseMiddleAction", "timerMouseRightAction", "timerMouseAdjustStep"
    ]
    for (var timerDefaultIndex = 0; timerDefaultIndex < timerDefaultKeys.length; ++timerDefaultIndex) {
        var timerDefaultKey = timerDefaultKeys[timerDefaultIndex]
        if (profile[timerDefaultKey] === undefined && timerDefaults[timerDefaultKey] !== undefined)
            config[timerDefaultKey] = cloneResetScopeValue(timerDefaults[timerDefaultKey])
    }
    if (profile.timerIconOrder === undefined) {
        if (timerDefaults.timerIconOrder !== undefined)
            config.timerIconOrder = cloneResetScopeValue(timerDefaults.timerIconOrder)
        var legacyTimerX = Number(profile.timerIconX)
        var legacyAlarmX = Number(profile.timerAlarmIconX)
        if (isFinite(legacyTimerX) && isFinite(legacyAlarmX)) {
            config.timerIconX = legacyAlarmX
            config.timerAlarmIconX = legacyTimerX
        }
    }
    if (profile.timerPresetDefaults !== undefined) owner.timerPresetDefaults = (profile.timerPresetDefaults || []).slice()
    else if (profile.timerPresets !== undefined) owner.timerPresetDefaults = (profile.timerPresets || []).slice()
    owner.timerPresets = owner.timerPresetDefaults.slice()
    owner.save()
}
function resetPlayerSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["playerSilenceText", "playerFont", "playerMetaFont", "playerSilenceFontSize", "playerSilenceColor", "playerSilenceX", "playerSilenceY", "playerMetaColor", "playerMetaX", "playerMetaY", "playerSilenceOutlineColor", "playerSilenceOutlineWidth", "playerTextOutlineEnabled", "playerTextOutlineColor", "playerTextOutlineWidth", "playerSilenceLongFontSize", "playerSilenceLineSpacing", "playerMetaFontSize", "playerMetaSecondaryFontSize", "playerMetaLineSpacing", "playerBoldArtist", "playerShowProgress", "playerPlayingIconSize", "playerPausedIconSize", "playerNextIconSize", "playerPlayingIconColor", "playerPausedIconColor", "playerNextIconColor", "playerPlayingIconX", "playerPausedIconX", "playerNextIconX", "playerPlayingIconY", "playerPausedIconY", "playerNextIconY", "playerPlayingIconEnabled", "playerPausedIconEnabled", "playerNextIconEnabled", "playerPlayingIcon", "playerPausedIcon", "playerNextIcon", "playerMetadataXPadding", "playerMetadataY", "playerProgressY", "playerProgressTrackHeight", "playerControlTopMargin", "playerControlGap", "playerTimeFontSize", "playerTimeFont", "playerTimeColor", "playerTimeX", "playerTimeY", "playerCoverOpacity", "playerSilenceWidth", "playerProgressTrackOffsetY", "playerMouseLeftAction", "playerMouseMiddleAction", "playerMouseRightAction", "playerPriority", "playerUpdateInterval", "animationPlayerMorphEnabled", "animationPlayerMorphDuration", "animationPlayerMorphProfile"]); owner.save()
}

function resetMopidySettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["mopidyUnavailableMouseLeftAction", "mopidyUnavailableMouseMiddleAction", "mopidyUnavailableMouseRightAction", "mopidyQueueMouseLeftAction", "mopidyQueueMouseMiddleAction", "mopidyQueueMouseRightAction", "mopidyAlbumMouseLeftAction", "mopidyAlbumMouseMiddleAction", "mopidyAlbumMouseRightAction", "mopidyPlaylistItemMouseLeftAction", "mopidyPlaylistItemMouseMiddleAction", "mopidyPlaylistItemMouseRightAction", "mopidyBrowseItemMouseLeftAction", "mopidyBrowseItemMouseMiddleAction", "mopidyBrowseItemMouseRightAction", "mopidyPlaylistMouseLeftAction", "mopidyPlaylistMouseMiddleAction", "mopidyPlaylistMouseRightAction", "mopidySearchResultMouseLeftAction", "mopidySearchResultMouseMiddleAction", "mopidySearchResultMouseRightAction", "mopidyVolumeMouseLeftAction", "mopidyVolumeMouseMiddleAction", "mopidyVolumeMouseRightAction", "animationMopidyVisibilityStyle", "animationMopidyVisibilityProfile", "animationMopidyMorphEnabled", "animationMopidyMorphDuration", "animationMopidyMorphProfile", "mopidyShowTrackNumbers", "mopidyTopIconOrder", "mopidyMoveUpIcon", "mopidyMoveUpIconSize", "mopidyMoveUpIconX", "mopidyMoveUpIconY", "mopidyShowMoveUpIcon", "mopidyMoveDownIcon", "mopidyMoveDownIconSize", "mopidyMoveDownIconX", "mopidyMoveDownIconY", "mopidyShowMoveDownIcon", "mopidyGroupAlbums", "mopidyBrowseCoverMode", "mopidyBrowseCoverKeepSelectedVisible", "mopidyBrowseParentIcon", "mopidyBrowseParentIconSize", "mopidyBrowseParentIconColor", "mopidyBrowseParentIconX", "mopidyBrowseParentIconY", "mopidyShowBrowseParentIcon", "mopidyBrowseFolderIcon", "mopidyBrowseFolderIconSize", "mopidyBrowseFolderIconColor", "mopidyBrowseFolderIconX", "mopidyBrowseFolderIconY", "mopidyShowBrowseFolderIcon", "mopidyBrowseTrackIcon", "mopidyBrowseTrackIconSize", "mopidyBrowseTrackIconColor", "mopidyBrowseTrackIconX", "mopidyBrowseTrackIconY", "mopidyShowBrowseTrackIcon", "mopidyPlaylistRenameIcon", "mopidyPlaylistRenameIconSize", "mopidyPlaylistRenameIconColor", "mopidyPlaylistRenameIconX", "mopidyPlaylistRenameIconY", "mopidyShowPlaylistRenameIcon", "mopidyPlaylistHeaderDeleteIcon", "mopidyPlaylistHeaderDeleteIconSize", "mopidyPlaylistHeaderDeleteIconColor", "mopidyPlaylistHeaderDeleteIconX", "mopidyPlaylistHeaderDeleteIconY", "mopidyShowPlaylistHeaderDeleteIcon", "mopidyAlbumFont", "mopidyAlbumFontSize", "mopidyAlbumColor", "mopidyAlbumX", "mopidyAlbumY", "mopidyAlbumBold", "mopidyTrackFont", "mopidyTrackFontSize", "mopidyTrackColor", "mopidyTrackX", "mopidyTrackY", "mopidyTrackRowHeight", "mopidyArtistFont", "mopidyArtistFontSize", "mopidyArtistColor", "mopidyArtistX", "mopidyArtistY", "mopidyArtistBold", "mopidyArtistItalic", "mopidyTrackArtistDisplayMode", "mopidyTrackArtistGap", "mopidyTrackArtistSeparator", "mopidyDurationFont", "mopidyDurationFontSize", "mopidyDurationColor", "mopidyDurationX", "mopidyDurationY", "mopidyAlbumSeparator", "mopidyBackground", "mopidyToggleWithPlayerRightClick", "mopidyHideTopPanel", "mopidyTopPanelHoverHeight", "mopidyTopPanelOffsetY", "mopidyTopPanelBackground", "mopidyHoverMode", "mopidyHoverColor", "mopidyStopIcon", "mopidyStopIconSize", "mopidyStopIconColor", "mopidyStopIconX", "mopidyStopIconY", "mopidyRefreshIcon", "mopidyRefreshIconSize", "mopidyRefreshIconColor", "mopidyRefreshIconX", "mopidyRefreshIconY", "mopidyClearIcon", "mopidyClearIconSize", "mopidyClearIconColor", "mopidyClearIconX", "mopidyClearIconY", "mopidyControlIconColor", "mopidyShowStopIcon", "mopidyShowRefreshIcon", "mopidyShowClearIcon", "mopidyShowQueueTotalDuration", "mopidyQueueDurationMode", "mopidyQueueDurationFont", "mopidyQueueDurationFontSize", "mopidyQueueDurationColor", "mopidyQueueDurationX", "mopidyQueueDurationY", "mopidyQueueDurationAlignment", "mopidyShowAlbumRemaining", "mopidyShowTrackRemaining", "mopidyShuffleIcon", "mopidyShuffleIconSize", "mopidyShuffleIconColor", "mopidyShuffleIconX", "mopidyShuffleIconY", "mopidyShowShuffleIcon", "mopidyRepeatIcon", "mopidyRepeatIconSize", "mopidyRepeatIconColor", "mopidyRepeatIconX", "mopidyRepeatIconY", "mopidyShowRepeatIcon", "mopidyOpenAddIcon", "mopidyOpenAddIconSize", "mopidyOpenAddIconColor", "mopidyOpenAddIconX", "mopidyOpenAddIconY", "mopidyShowOpenAddIcon", "mopidyAddIcon", "mopidyAddIconSize", "mopidyAddIconColor", "mopidyAddIconX", "mopidyAddIconY", "mopidyShowAddIcon", "mopidySwitchPlaylistIcon", "mopidySwitchPlaylistIconSize", "mopidySwitchPlaylistIconColor", "mopidySwitchPlaylistIconX", "mopidySwitchPlaylistIconY", "mopidyShowSwitchPlaylistIcon", "mopidyPlaylistDeleteIcon", "mopidyPlaylistDeleteIconSize", "mopidyPlaylistDeleteIconColor", "mopidyPlaylistDeleteIconX", "mopidyPlaylistDeleteIconY", "mopidyShowPlaylistDeleteIcon", "mopidyVolumeIcon", "mopidyMutedIcon", "mopidyVolumeIconSize", "mopidyVolumeIconColor", "mopidyVolumeIconX", "mopidyVolumeIconY", "mopidyMutedIconSize", "mopidyMutedIconColor", "mopidyMutedIconX", "mopidyMutedIconY", "mopidyShowVolumeIcon", "mopidyShowMutedIcon", "mopidyShowVolumePercent", "mopidyVolumePercentFont", "mopidyVolumePercentFontSize", "mopidyVolumePercentColor", "mopidyVolumePercentX", "mopidyVolumePercentY", "mopidyVolumeStep", "mopidyEmptyQueueText", "mopidyUnavailableText", "mopidyDropAddText", "mopidyDropReplaceText", "mopidyDropAddFont", "mopidyDropAddFontSize", "mopidyDropAddColor", "mopidyDropAddX", "mopidyDropAddY", "mopidyDropReplaceFont", "mopidyDropReplaceFontSize", "mopidyDropReplaceColor", "mopidyDropReplaceX", "mopidyDropReplaceY", "mopidyStatusFont", "mopidyStatusFontSize", "mopidyStatusColor", "mopidyStatusX", "mopidyStatusY", "mopidyStatusLongFontSize", "mopidyStatusWidth"]); owner.save()
}

function resetWeatherSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["animationWeatherMorphEnabled", "animationWeatherMorphDuration", "animationWeatherHourlyDuration", "animationWeatherMorphProfile", "weatherFont", "weatherPlaceholderMessageFont", "weatherPlaceholderMessageFontSize", "weatherPlaceholderMessageColor", "weatherPlaceholderMessageX", "weatherPlaceholderMessageY", "weatherPlaceholderButtonFont", "weatherPlaceholderButtonFontSize", "weatherPlaceholderButtonColor", "weatherPlaceholderButtonX", "weatherPlaceholderButtonY", "weatherNowTemperatureFont", "weatherNowTemperatureColor", "weatherNowComfortFont", "weatherNowComfortColor", "weatherNowWindSpeedFont", "weatherNowWindSpeedColor", "weatherNowWindUnitFont", "weatherNowWindUnitColor", "weatherNowPressureFont", "weatherNowPressureColor", "weatherNowPressureTextY", "weatherNowPressureUnitFont", "weatherNowPressureUnitColor", "weatherNowDescriptionFont", "weatherNowDescriptionColor", "weatherIconColor", "weatherProvider", "weatherFallbackLatitude", "weatherFallbackLongitude", "weatherMouseLeftAction", "weatherMouseMiddleAction", "weatherMouseRightAction", "weatherNowIntervalMinutes", "weatherHourlyIntervalMinutes", "weatherDailyIntervalMinutes", "weatherRetryDelayMinutes", "weatherManualRefreshCooldownSeconds", "weatherIconSize", "weatherIconX", "weatherArrowSize", "weatherArrowColor", "weatherArrowYOffset", "weatherArrowOffsetX", "weatherArrowEnabled", "weatherHourlyCount", "weatherDailyCount", "weatherIconY", "weatherWindColumnX", "weatherWindColumnY", "weatherPressureX", "weatherDescriptionX", "weatherDescriptionWidth", "weatherMiddleBlockWidth", "weatherLeftBlockAlignment", "weatherMiddleBlockAlignment", "weatherRightBlockAlignment", "weatherIconPlacement", "weatherWindSpeedFontSize", "weatherWindUnitFontSize", "weatherPressureY", "weatherDescriptionY", "weatherDescriptionFontSize", "weatherTempFontSize", "weatherComfortFontSize", "weatherComfortOutlineColor", "weatherComfortOutlineWidth", "weatherShowComfort", "weatherTempColumnWidth", "weatherTempX", "weatherTempWidth", "weatherTempOffsetX", "weatherTempOffsetY", "weatherComfortY", "weatherComfortOffsetX", "weatherComfortOffsetY", "weatherComfortHeight", "weatherWindColumnWidth", "weatherWindArrowWidth", "weatherWindIcon", "weatherWindCalmIcon", "weatherWindCalmFont", "weatherWindNIcon", "weatherWindNFont", "weatherWindNEIcon", "weatherWindNEFont", "weatherWindEIcon", "weatherWindEFont", "weatherWindSEIcon", "weatherWindSEFont", "weatherWindSIcon", "weatherWindSFont", "weatherWindSWIcon", "weatherWindSWFont", "weatherWindWIcon", "weatherWindWFont", "weatherWindNWIcon", "weatherWindNWFont", "weatherWindArrowHeight", "weatherWindSpeedX", "weatherWindSpeedY", "weatherWindSpeedWidth", "weatherWindUnitX", "weatherWindUnitY", "weatherWindUnitWidth", "weatherPressureValueWidth", "weatherPressureFontSize", "weatherPressureUnitX", "weatherPressureUnitY", "weatherPressureUnitFontSize", "weatherDescriptionHeight", "weatherHourlyTopPadding", "weatherHourlyDayX", "weatherHourlyDayY", "weatherHourlyDayFontSize", "weatherHourlyDayFont", "weatherHourlyDayColor", "weatherHourlyIconWidth", "weatherHourlyIconY", "weatherHourlyTempX", "weatherHourlyTempY", "weatherHourlyTempHeight", "weatherHourlyTempFontSize", "weatherHourlyTempFont", "weatherHourlyTempColor", "weatherDailyTopPadding", "weatherDailyDayX", "weatherDailyDayY", "weatherDailyDayFontSize", "weatherDailyDayFont", "weatherDailyDayColor", "weatherDailyIconWidth", "weatherDailyIconY", "weatherDailyHighTempX", "weatherDailyHighTempY", "weatherDailyHighTempFontSize", "weatherDailyHighTempFont", "weatherDailyHighTempColor", "weatherDailyLowTempX", "weatherDailyLowTempY", "weatherDailyLowTempFontSize", "weatherDailyLowTempFont", "weatherDailyLowTempColor"]);
    if (profile.weatherToken !== undefined) owner.weatherToken = String(profile.weatherToken)
    owner.save()
}

function resetCalendarSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["calendarPreviousIcon", "calendarNextIcon", "calendarPreviousSize", "calendarNextSize", "calendarPreviousColor", "calendarNextColor", "calendarPreviousX", "calendarNextX", "calendarPreviousY", "calendarNextY", "calendarPreviousEnabled", "calendarNextEnabled", "calendarTitleFontSize", "calendarTitleX", "calendarTitleY", "calendarTitleFont", "calendarTitleColor", "calendarWeekdayFontSize", "calendarWeekdayX", "calendarWeekdayY", "calendarWeekdayFont", "calendarWeekdayColor", "calendarDayFontSize", "calendarDayX", "calendarDayY", "calendarDayFont", "calendarDayColor", "calendarAlwaysVisible", "calendarNoteMarkerStyle", "calendarNoteMarkerPosition", "calendarNoteMarkerIcon", "calendarNoteMarkerIconSize", "calendarNoteMarkerIconColor", "calendarNoteMarkerIconX", "calendarNoteMarkerIconY", "calendarNoteMarkerIconEnabled", "calendarNoteFrameColor", "calendarMarkDayIcon", "calendarMarkDayIconSize", "calendarMarkDayIconColor", "calendarMarkDayIconX", "calendarMarkDayIconY", "calendarAdjacentDaysColor", "calendarWeekendColor", "calendarPastDaysColorEnabled", "calendarPastDaysColor", "animationCalendarVisibilityStyle", "animationCalendarVisibilityProfile", "animationCalendarSlideDuration", "animationCalendarFadeDuration", "animationCalendarMorphDuration", "animationCalendarMorphProfile"]); owner.save()
}

function resetCavaSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["cavaMouseLeftAction", "cavaMouseMiddleAction", "cavaMouseRightAction", "cavaBars", "cavaBarColor", "cavaBarOutlineColor", "cavaBarOutlineWidth", "cavaFramerate", "cavaRowSpacing", "cavaBarWidthRatio", "cavaMode", "cavaHideWhenSilent", "cavaHideZeroBars", "animationCavaMorphDuration", "animationCavaMorphProfile"]); owner.save()
}

function resetClockSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, [
        "clockMouseLeftAction", "clockMouseMiddleAction", "clockMouseRightAction",
        "clockFont", "clockDateFont", "clockFontSize", "clockDateFontSize", "clockWeekdayFont", "clockWeekdayFontSize",
        "clockTimeColor", "clockDateColor", "clockWeekdayColor",
        "clockTimeOffsetX", "clockTimeOffsetY", "clockDateOffsetX", "clockDateOffsetY",
        "clockWeekdayOffsetX", "clockWeekdayOffsetY"
    ])
    owner.save()
}

function resetHotkeysSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    var defaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})
    if (profile.hotkeyBindings !== undefined)
        config.hotkeyBindings = profile.hotkeyBindings
    else
        config.hotkeyBindings = cloneResetScopeValue(defaults.hotkeyBindings || ({}))
    owner.save()
}

function resetPowerWindowSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    var defaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})
    config.powerWindowBackdropEnabled = profile.powerWindowBackdropEnabled === undefined
        ? defaults.powerWindowBackdropEnabled !== false : profile.powerWindowBackdropEnabled !== false
    config.powerWindowEnabledActions = PowerWindowActions.normalizeEnabledActions(
        profile.powerWindowEnabledActions === undefined ? defaults.powerWindowEnabledActions : profile.powerWindowEnabledActions)
    config.powerWindowActionOrder = PowerWindowActions.normalizeActionOrder(
        profile.powerWindowActionOrder === undefined ? defaults.powerWindowActionOrder : profile.powerWindowActionOrder)
    var powerWindowIconRoles = ["Lock", "Suspend", "Hibernate", "Reboot", "Poweroff"]
    for (var powerIconIndex = 0; powerIconIndex < powerWindowIconRoles.length; ++powerIconIndex) {
        var powerIconPrefix = "powerWindow" + powerWindowIconRoles[powerIconIndex] + "Icon"
        config[powerIconPrefix] = profile[powerIconPrefix] === undefined ? (defaults[powerIconPrefix] === undefined ? SettingsDefaults.value(powerIconPrefix) : defaults[powerIconPrefix]) : profile[powerIconPrefix]
        config[powerIconPrefix + "Size"] = profile[powerIconPrefix + "Size"] === undefined ? (defaults[powerIconPrefix + "Size"] === undefined ? SettingsDefaults.value(powerIconPrefix + "Size") : defaults[powerIconPrefix + "Size"]) : profile[powerIconPrefix + "Size"]
        config[powerIconPrefix + "Color"] = profile[powerIconPrefix + "Color"] === undefined ? (defaults[powerIconPrefix + "Color"] === undefined ? SettingsDefaults.value(powerIconPrefix + "Color") : defaults[powerIconPrefix + "Color"]) : profile[powerIconPrefix + "Color"]
        config[powerIconPrefix + "X"] = profile[powerIconPrefix + "X"] === undefined ? (defaults[powerIconPrefix + "X"] === undefined ? SettingsDefaults.value(powerIconPrefix + "X") : defaults[powerIconPrefix + "X"]) : profile[powerIconPrefix + "X"]
        config[powerIconPrefix + "Y"] = profile[powerIconPrefix + "Y"] === undefined ? (defaults[powerIconPrefix + "Y"] === undefined ? SettingsDefaults.value(powerIconPrefix + "Y") : defaults[powerIconPrefix + "Y"]) : profile[powerIconPrefix + "Y"]
        config[powerIconPrefix + "Enabled"] = profile[powerIconPrefix + "Enabled"] === undefined ? (defaults[powerIconPrefix + "Enabled"] === undefined ? SettingsDefaults.value(powerIconPrefix + "Enabled") : defaults[powerIconPrefix + "Enabled"]) : profile[powerIconPrefix + "Enabled"]
    }
    config.animationPowerWindowVisibilityStyle = ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"].indexOf(String(
        profile.animationPowerWindowVisibilityStyle === undefined ? defaults.animationPowerWindowVisibilityStyle : profile.animationPowerWindowVisibilityStyle)) >= 0
        ? String(profile.animationPowerWindowVisibilityStyle === undefined ? defaults.animationPowerWindowVisibilityStyle : profile.animationPowerWindowVisibilityStyle)
        : String(defaults.animationPowerWindowVisibilityStyle || "auto")
    config.animationPowerWindowVisibilityProfile = Schema.normalizeAnimationProfileValue(
        profile.animationPowerWindowVisibilityProfile === undefined ? defaults.animationPowerWindowVisibilityProfile : profile.animationPowerWindowVisibilityProfile)
        || String(defaults.animationPowerWindowVisibilityProfile || "ease-out")
    var powerWindowVisibilityDuration = Number(profile.animationPowerWindowVisibilityDuration === undefined
        ? defaults.animationPowerWindowVisibilityDuration : profile.animationPowerWindowVisibilityDuration)
    config.animationPowerWindowVisibilityDuration = isFinite(powerWindowVisibilityDuration)
        ? Math.max(0, Math.min(5000, Math.round(powerWindowVisibilityDuration)))
        : Number(defaults.animationPowerWindowVisibilityDuration || 300)
    owner.save()
}

function resetGeneralSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner); if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, ["font", "fontSize", "fontScale", "uiScale", "ledFont", "frameBorderWidth", "frameRadius", "cornerRadiusScale", "buttonBordersEnabled", "inputBordersEnabled", "popupBordersEnabled", "cardBordersEnabled", "backgroundBlurRadius"]); owner.save()
}

function resetSettingsWindowImplementation(owner, config) {
    resetSettingsWindowFromProfile(owner, config)
}

function resetNotificationDndDefaults(owner, config, profile) {
    var defaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})
    if (!profile || profile.notificationsDoNotDisturb === undefined)
        config.notificationsDoNotDisturb = defaults.notificationsDoNotDisturb === true
    if (!profile || profile.notificationsDndAllowedApps === undefined)
        config.notificationsDndAllowedApps = String(defaults.notificationsDndAllowedApps)
    if (!profile || profile.notificationsDndBlockedApps === undefined)
        config.notificationsDndBlockedApps = String(defaults.notificationsDndBlockedApps)
    if (!profile || profile.notificationsHistoryIgnoredApps === undefined)
        config.notificationsHistoryIgnoredApps = String(defaults.notificationsHistoryIgnoredApps)
    if (!profile || profile.notificationsHistoryLimit === undefined)
        config.notificationsHistoryLimit = Math.max(1, Math.min(200, Number(defaults.notificationsHistoryLimit)))
    if (!profile || profile.notificationsHistoryRetentionDays === undefined)
        config.notificationsHistoryRetentionDays = Math.max(0, Math.min(365, Number(defaults.notificationsHistoryRetentionDays)))
}

function resetNotificationTimeoutIndicatorDefaults(owner, config, profile) {
    var defaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})
    if (!profile || profile.notificationsTimeoutIndicatorColor === undefined)
        config.notificationsTimeoutIndicatorColor = cloneResetScopeValue(defaults.notificationsTimeoutIndicatorColor)
    if (!profile || profile.notificationsTimeoutIndicatorStyle === undefined)
        config.notificationsTimeoutIndicatorStyle = defaults.notificationsTimeoutIndicatorStyle
    if (!profile || profile.notificationsTimeoutIndicatorDirection === undefined)
        config.notificationsTimeoutIndicatorDirection = defaults.notificationsTimeoutIndicatorDirection
    if (!profile || profile.notificationsTimeoutBackgroundMode === undefined)
        config.notificationsTimeoutBackgroundMode = defaults.notificationsTimeoutBackgroundMode
    if (!profile || profile.notificationsTimeoutBackgroundDirection === undefined)
        config.notificationsTimeoutBackgroundDirection = defaults.notificationsTimeoutBackgroundDirection
}

function resetNotificationsSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner)
    if (!profile) return
    applyConfigKeysFromProfile(owner, config, profile, [
        "notificationsDoNotDisturb", "notificationsDndAllowedApps", "notificationsDndBlockedApps", "notificationsHistoryIgnoredApps", "notificationsHistoryLimit", "notificationsHistoryRetentionDays", "notificationsDefaultTimeout", "notificationsCriticalTimeout", "notificationsShowTimeoutIndicator", "notificationsTimeoutIndicatorColor", "notificationsTimeoutIndicatorStyle", "notificationsTimeoutIndicatorDirection", "notificationsTimeoutBackgroundMode", "notificationsTimeoutBackgroundDirection", "notificationsVerticalAnchor", "notificationsCardSpacing",
        "notificationsImageHeight", "notificationsBackgroundColor", "notificationsSummaryFont", "notificationsSummaryFontSize", "notificationsSummaryColor", "notificationsSummaryX", "notificationsSummaryY", "notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameX", "notificationsAppNameY", "notificationsAppNameBold", "notificationsShowAppName", "notificationsLeadingVisualSize", "notificationsLeadingVisualRadius", "notificationsCardPadding", "notificationsCloseIcon", "notificationsCloseIconSize", "notificationsCloseIconColor", "notificationsCloseIconX", "notificationsCloseIconY", "notificationsCloseIconEnabled", "notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY", "notificationsShowAppIcon", "notificationsShowAppIconBackground", "notificationsShowBodyImages",
        "notificationsShowProgress", "animationNotificationsMorphDuration", "animationNotificationsMorphProfile", "animationNotificationsVisibilityStyle", "animationNotificationsVisibilityProfile"
    ])
    resetNotificationDndDefaults(owner, config, profile)
    resetNotificationTimeoutIndicatorDefaults(owner, config, profile)
    owner.save()
}

function resetDashboardModuleImplementation(owner, config) {
    // Restore the common module placement/surface controls and the Dashboard-
    // specific card composition from the same active profile.
    resetModule(owner, config, "dashboard")
    resetDashboardSettings(owner, config, true)
}

function resetDashboardSettingsImplementation(owner, config, includeModule) {
    var profile = activeProfileData(owner)
    if (!profile) return
    // Keep the raw profile order for legacy detection: an absent order means
    // the profile predates Today, even though the normalized reset value will
    // use the current five-card default below.
    if (includeModule) {
        var profileModules = profile.modules || {}
        owner.dashboard = profileModules.dashboard !== undefined
            ? !!profileModules.dashboard : !!(owner.defaultModules || {}).dashboard
    }
    var profileCardOrder = profile.dashboardCardOrder
    config.dashboardVisibleCards = normalizeDashboardCards(
        profile.dashboardVisibleCards === undefined ? owner.defaultConfig.dashboardVisibleCards : profile.dashboardVisibleCards,
        profileCardOrder
    )
    config.dashboardCardOrder = normalizeDashboardCardOrder(
        profile.dashboardCardOrder === undefined ? owner.defaultConfig.dashboardCardOrder : profile.dashboardCardOrder
    )
    config.dashboardColumnsMode = normalizeDashboardColumnsMode(
        profile.dashboardColumnsMode === undefined ? owner.defaultConfig.dashboardColumnsMode : profile.dashboardColumnsMode
    )
    config.dashboardCardSizes = normalizeDashboardCardSizes(
        profile.dashboardCardSizes === undefined ? owner.defaultConfig.dashboardCardSizes : profile.dashboardCardSizes
    )
    // Dashboard text controls were added after the original card-layout profile schema.
    // Restore neutral/default values for older profiles before applying any saved overrides.
    var dashboardTextKeys = [
        "dashboardHeaderFont",
        "dashboardHeaderFontSize",
        "dashboardHeaderColor",
        "dashboardHeaderX",
        "dashboardHeaderY",
        "dashboardCardTitleFont",
        "dashboardCardTitleFontSize",
        "dashboardCardTitleColor",
        "dashboardCardTitleX",
        "dashboardCardTitleY",
        "dashboardTodayTimeFont",
        "dashboardTodayTimeFontSize",
        "dashboardTodayTimeColor",
        "dashboardTodayTimeX",
        "dashboardTodayTimeY",
        "dashboardTodayDateFont",
        "dashboardTodayDateFontSize",
        "dashboardTodayDateColor",
        "dashboardTodayDateX",
        "dashboardTodayDateY",
        "dashboardCardPrimaryFont",
        "dashboardCardPrimaryFontSize",
        "dashboardCardPrimaryColor",
        "dashboardCardPrimaryX",
        "dashboardCardPrimaryY",
        "dashboardCardSecondaryFont",
        "dashboardCardSecondaryFontSize",
        "dashboardCardSecondaryColor",
        "dashboardCardSecondaryX",
        "dashboardCardSecondaryY",
        "dashboardCardMicroFont",
        "dashboardCardMicroFontSize",
        "dashboardCardMicroColor",
        "dashboardCardMicroX",
        "dashboardCardMicroY",
        "dashboardCardDetailFont",
        "dashboardCardDetailFontSize",
        "dashboardCardDetailColor",
        "dashboardCardDetailX",
        "dashboardCardDetailY",
        "dashboardCardMetricFont",
        "dashboardCardMetricFontSize",
        "dashboardCardMetricColor",
        "dashboardCardMetricX",
        "dashboardCardMetricY",
    ]
    resetConfigKeys(owner, config, dashboardTextKeys)
    applyConfigKeysFromProfile(owner, config, profile, dashboardTextKeys)
    applyConfigKeysFromProfile(owner, config, profile, ["animationDashboardVisibilityStyle", "animationDashboardVisibilityProfile", "animationDashboardVisibilityDuration"])
    if (profile.animationDashboardVisibilityStyle === undefined)
        config.animationDashboardVisibilityStyle = cloneResetScopeValue(owner.defaultConfig.animationDashboardVisibilityStyle)
    if (profile.animationDashboardVisibilityDuration === undefined)
        config.animationDashboardVisibilityDuration = Number(owner.defaultConfig.animationDashboardVisibilityDuration)
    owner.save()
}

function resetLauncherSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner)
    if (!profile) return
    var defaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})
    applyConfigKeysFromProfile(owner, config, profile, ["launcherEnabled", "launcherWidth", "launcherHeight", "launcherItemHeight", "launcherItemRadius", "launcherRadius", "launcherBackdropOpacity", "launcherBackground", "launcherTitleText", "launcherTitleFont", "launcherTitleFontSize", "launcherTitleX", "launcherTitleY", "launcherTitleColor", "launcherTitleLetterSpacing", "launcherTitleBold", "launcherSearchFont", "launcherSearchFontSize", "launcherSearchTextColor", "launcherSearchTextX", "launcherSearchTextY", "launcherSearchHeight", "launcherSearchRadius", "launcherSearchBackground", "launcherSearchPlaceholder", "launcherDefaultMode", "launcherShowResultCount", "launcherVimKeybinds", "launcherShowNavigationHints", "launcherNavigationHintsHeight", "launcherNavigationHintsFont", "launcherNavigationHintsFontSize", "launcherNavigationHintsColor", "launcherNavigationHintsTextX", "launcherNavigationHintsTextY", "launcherFuzzySearchApps", "launcherFuzzySearchActions", "launcherFuzzySearchSchemes", "launcherFuzzySearchWallpapers", "launcherDynamicSchemeVariant", "launcherWallpaperDirectory", "launcherWallpaperDirectoryOverrides", "launcherCrossSearchProjects", "launcherCrossSearchRunHistory", "launcherCrossSearchCalculator", "launcherTabOrder", "launcherTabVisible", "launcherTabLabels", "launcherTabIcons", "launcherDisabledBuiltinActions", "launcherProjects", "launcherCustomActions", "launcherFavoriteApps", "launcherHiddenApps", "launcherEntranceStyle", "animationLauncherMorphDuration", "animationLauncherMorphProfile", "animationLauncherEntranceDuration", "animationLauncherEntranceProfile"])
    if (profile.launcherEntranceStyle === undefined)
        config.launcherEntranceStyle = cloneResetScopeValue(defaults.launcherEntranceStyle)
    if (profile.animationLauncherEntranceDuration === undefined)
        config.animationLauncherEntranceDuration = Number(defaults.animationLauncherEntranceDuration)
    if (profile.animationLauncherEntranceProfile === undefined)
        config.animationLauncherEntranceProfile = cloneResetScopeValue(defaults.animationLauncherEntranceProfile)
    // Older profiles predate calculator cross-search and editable launcher tabs.
    var launcherDefaultKeys = ["launcherCrossSearchCalculator", "launcherVimKeybinds", "launcherShowNavigationHints"]
    for (var launcherDefaultIndex = 0; launcherDefaultIndex < launcherDefaultKeys.length; ++launcherDefaultIndex) {
        var launcherDefaultKey = launcherDefaultKeys[launcherDefaultIndex]
        if (profile[launcherDefaultKey] === undefined && defaults[launcherDefaultKey] !== undefined)
            config[launcherDefaultKey] = cloneResetScopeValue(defaults[launcherDefaultKey])
    }
    var hintHeight = profile.launcherNavigationHintsHeight === undefined
        ? Number(defaults.launcherNavigationHintsHeight) : Number(config.launcherNavigationHintsHeight)
    config.launcherNavigationHintsHeight = isFinite(hintHeight) ? Math.max(0, Math.min(48, Math.round(hintHeight))) : Number(defaults.launcherNavigationHintsHeight)
    var hintFontSize = profile.launcherNavigationHintsFontSize === undefined
        ? Number(defaults.launcherNavigationHintsFontSize) : Number(config.launcherNavigationHintsFontSize)
    config.launcherNavigationHintsFontSize = isFinite(hintFontSize) ? Math.max(8, Math.min(18, Math.round(hintFontSize))) : Number(defaults.launcherNavigationHintsFontSize)
    var hintTextY = profile.launcherNavigationHintsTextY === undefined
        ? Number(defaults.launcherNavigationHintsTextY) : Number(config.launcherNavigationHintsTextY)
    config.launcherNavigationHintsTextY = isFinite(hintTextY) ? Math.max(-48, Math.min(48, Math.round(hintTextY))) : Number(defaults.launcherNavigationHintsTextY)
    var launcherLegacyDefaults = [
        "launcherFuzzySearchApps", "launcherFuzzySearchActions", "launcherFuzzySearchSchemes", "launcherFuzzySearchWallpapers",
        "launcherDynamicSchemeVariant", "launcherWallpaperDirectory", "launcherWallpaperDirectoryOverrides", "launcherTabLabels", "launcherTabIcons",
        "launcherDisabledBuiltinActions", "launcherCustomActions", "launcherFavoriteApps", "launcherHiddenApps",
        "launcherTitleX", "launcherTitleY", "launcherTitleColor", "launcherSearchTextColor", "launcherSearchTextX",
        "launcherSearchTextY", "launcherNavigationHintsFont", "launcherNavigationHintsColor", "launcherNavigationHintsTextX"
    ]
    for (var legacyIndex = 0; legacyIndex < launcherLegacyDefaults.length; ++legacyIndex) {
        var legacyKey = launcherLegacyDefaults[legacyIndex]
        if (profile[legacyKey] === undefined && defaults[legacyKey] !== undefined)
            config[legacyKey] = cloneResetScopeValue(defaults[legacyKey])
    }
    if (profile.launcherDisabledBuiltinActions !== undefined)
        config.launcherDisabledBuiltinActions = Array.isArray(profile.launcherDisabledBuiltinActions)
            ? profile.launcherDisabledBuiltinActions.slice() : []
    if (profile.launcherDynamicSchemeVariant !== undefined)
        config.launcherDynamicSchemeVariant = normalizeLauncherDynamicSchemeVariant(profile.launcherDynamicSchemeVariant)

    // Position and monitor are part of the launcher module configuration too.
    var geometry = Object.assign({}, owner.geometry || {})
    geometry.launcher = profile.geometry && profile.geometry.launcher
        ? profile.geometry.launcher.slice()
        : ((owner.defaultGeometry && owner.defaultGeometry.launcher) || [-999999, -999999, Number(config.launcherWidth) || 720, Number(config.launcherHeight) || 640]).slice()
    owner.geometry = geometry
    var monitors = Object.assign({}, owner.moduleMonitors || {})
    var profileMonitors = profile.moduleMonitors || {}
    if (profileMonitors.launcher !== undefined && String(profileMonitors.launcher).trim() !== "")
        monitors.launcher = String(profileMonitors.launcher)
    else
        delete monitors.launcher
    owner.moduleMonitors = monitors

    // Restore the launcher row's Frame and Background flags along with its detailed settings.
    var profileFrames = profile.moduleFrames || {}
    var frames = Object.assign({}, owner.moduleFrames || {})
    frames.launcher = profileFrames.launcher !== undefined ? !!profileFrames.launcher : true
    owner.moduleFrames = frames

    var profileBackgrounds = profile.moduleBackgrounds || {}
    var backgrounds = Object.assign({}, owner.moduleBackgrounds || {})
    backgrounds.launcher = profileBackgrounds.launcher !== undefined ? !!profileBackgrounds.launcher : true
    owner.moduleBackgrounds = backgrounds
    var profileBlurEnabled = profile.moduleBlurEnabled || {}
    var blurEnabled = Object.assign({}, owner.moduleBlurEnabled || {})
    blurEnabled.launcher = profileBlurEnabled.launcher !== undefined ? !!profileBlurEnabled.launcher : !!(owner.defaultModuleBlurEnabled || {}).launcher
    owner.moduleBlurEnabled = blurEnabled
    owner.save()
}

function resetAllSettingsImplementation(owner, themes, colorNames) {
    var profile = activeProfileData(owner)
    if (!profile) return false

    // Total Reset is a profile reload, not a profile save. Work from a clone so
    // migrations/normalization performed by applyObject cannot mutate the
    // profile object kept in owner.profiles.
    var snapshot = JSON.parse(JSON.stringify(profile))
    var currentProfile = String(owner.activeProfile || "")
    owner.applyObject(snapshot)
    restoreProfileTheme(owner, snapshot, themes, colorNames)
    owner.activeProfile = currentProfile
    if (typeof owner.rebuildProfileList === "function") owner.rebuildProfileList()
    owner.save()
    return true
}


// Public Reset entry points establish the same path-ownership scope used by
// Save availability and persistence. The implementation-specific migration
// handling remains in each operation, but it cannot apply out-of-scope fields.
function resetBarSettings(owner, config) {
    return withResetScope(owner, "bar", null, function() {
        return resetBarSettingsImplementation(owner, config)
    })
}

function resetBarSettingsPage(owner, config, pageScope) {
    var scope = String(pageScope || "")
    var allowed = ["barGeneral", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"]
    if (allowed.indexOf(scope) < 0) return false
    return withResetScope(owner, scope, null, function() {
        return resetBarSettingsImplementation(owner, config)
    })
}

function resetColorsFromProfile(owner, config, names, themes, colorNames) {
    return withResetScope(owner, "colors", names, function() {
        return resetColorsFromProfileImplementation(owner, config, names, themes, colorNames)
    })
}

function resetSettingsWindowFromProfile(owner, config) {
    return withResetScope(owner, "settingsWindow", null, function() {
        return resetSettingsWindowFromProfileImplementation(owner, config)
    })
}

function resetModule(owner, config, moduleName) {
    return withResetScope(owner, "module", moduleName, function() {
        return resetModuleImplementation(owner, config, moduleName)
    })
}

function resetModuleRow(owner, config, moduleName) {
    return withResetScope(owner, "moduleRow", moduleName, function() {
        return resetModuleRowImplementation(owner, config, moduleName)
    })
}

function resetModules(owner, config) {
    return withResetScope(owner, "modules", null, function() {
        return resetModulesImplementation(owner, config)
    })
}

function resetBarSettingsImplementation(owner, config) {
    var profile = activeProfileData(owner)
    if (!profile) return false
    var source = BarSettings.normalize(profile.barSettings !== undefined ? profile.barSettings : owner.defaultBarSettings)
    var activeBarResetScope = resetScopeContext(owner)
    if (!activeBarResetScope || activeBarResetScope.scope === "bar") {
        owner.barSettings = source
    } else {
        var current = BarSettings.normalize(owner.barSettings)
        var next = Object.assign({}, current)
        for (var key in source) {
            if (Object.prototype.hasOwnProperty.call(source, key)
                    && resetScopeAllows(owner, ["barSettings", key]))
                next[key] = cloneResetScopeValue(source[key])
        }
        owner.barSettings = BarSettings.normalize(next)
    }
    // Gmail's count outline shares the Gmail page scope; other outline roles
    // remain untouched when a different Bar page is reset.
    applyScopedTextStyleOutlineMap(owner, config, profile.textStyleOutlineSettings || ({}))
    owner.save()
    return true
}

function resetColors(owner, config, names, themes, colorNames) {
    return withResetScope(owner, "colors", names, function() {
        return resetColorsImplementation(owner, config, names, themes, colorNames)
    })
}

function resetThemesSettings(owner, config, themes, colorNames) {
    return withResetScope(owner, "themes", null, function() {
        return resetColorsFromProfileImplementation(owner, config, colorNames, themes, colorNames)
    })
}

function resetCpuSettings(owner, config) {
    return withResetScope(owner, "cpu", null, function() {
        return resetCpuSettingsImplementation(owner, config)
    })
}

function resetNetworkSettings(owner, config, themes, colorNames) {
    return withResetScope(owner, "network", null, function() {
        return resetNetworkSettingsImplementation(owner, config, themes, colorNames)
    })
}

function resetOsdSettings(owner, config) {
    return withResetScope(owner, "osd", null, function() {
        return resetOsdSettingsImplementation(owner, config)
    })
}

function resetVolumeSettings(owner, config) {
    return withResetScope(owner, "volume", null, function() {
        return resetVolumeSettingsImplementation(owner, config)
    })
}

function resetTimerSettings(owner, config) {
    return withResetScope(owner, "timer", null, function() {
        return resetTimerSettingsImplementation(owner, config)
    })
}

function resetPlayerSettings(owner, config) {
    return withResetScope(owner, "player", null, function() {
        return resetPlayerSettingsImplementation(owner, config)
    })
}

function resetMopidySettings(owner, config) {
    return withResetScope(owner, "mopidy", null, function() {
        return resetMopidySettingsImplementation(owner, config)
    })
}

function resetWeatherSettings(owner, config) {
    return withResetScope(owner, "weather", null, function() {
        return resetWeatherSettingsImplementation(owner, config)
    })
}

function resetCalendarSettings(owner, config) {
    return withResetScope(owner, "calendar", null, function() {
        return resetCalendarSettingsImplementation(owner, config)
    })
}

function resetCavaSettings(owner, config) {
    return withResetScope(owner, "cava", null, function() {
        return resetCavaSettingsImplementation(owner, config)
    })
}

function resetClockSettings(owner, config) {
    return withResetScope(owner, "clock", null, function() {
        return resetClockSettingsImplementation(owner, config)
    })
}

function resetHotkeysSettings(owner, config) {
    return withResetScope(owner, "hotkeys", null, function() {
        return resetHotkeysSettingsImplementation(owner, config)
    })
}

function resetPowerWindowSettings(owner, config) {
    return withResetScope(owner, "powerWindow", null, function() {
        return resetPowerWindowSettingsImplementation(owner, config)
    })
}

function resetGeneralSettings(owner, config) {
    return withResetScope(owner, "general", null, function() {
        return resetGeneralSettingsImplementation(owner, config)
    })
}

function resetSettingsWindow(owner, config) {
    return withResetScope(owner, "settingsWindow", null, function() {
        return resetSettingsWindowImplementation(owner, config)
    })
}

function resetDashboardModule(owner, config) {
    return withResetScope(owner, "dashboardModule", null, function() {
        return resetDashboardModuleImplementation(owner, config)
    })
}

function resetDashboardSettings(owner, config, includeModule) {
    return withResetScope(owner, "dashboard", null, function() {
        return resetDashboardSettingsImplementation(owner, config, includeModule)
    })
}

function resetLauncherSettings(owner, config) {
    return withResetScope(owner, "launcher", null, function() {
        return resetLauncherSettingsImplementation(owner, config)
    })
}

function resetNotificationsSettings(owner, config) {
    return withResetScope(owner, "notifications", null, function() {
        return resetNotificationsSettingsImplementation(owner, config)
    })
}

function resetAllSettings(owner, themes, colorNames) {
    return withResetScope(owner, "all", null, function() {
        return resetAllSettingsImplementation(owner, themes, colorNames)
    })
}

