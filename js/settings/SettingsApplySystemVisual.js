.pragma library

.import "SettingsLauncherProjects.js" as LauncherProjects
.import "SettingsLauncherActions.js" as LauncherActions
.import "../launcher/LauncherAppPreferences.js" as LauncherAppPreferences
.import "../launcher/LauncherBuiltinActions.js" as LauncherBuiltinActions
.import "../launcher/LauncherSchemeVariantPicker.js" as LauncherSchemeVariantPicker
.import "SettingsSchema.js" as Schema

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

function isPlainObject(value) {
    if (!value || typeof value !== "object" || Array.isArray(value)) return false
    var prototype = Object.getPrototypeOf(value)
    return prototype === Object.prototype || prototype === null
}

function cloneLauncherWallpaperDirectoryOverrides(value) {
    if (!isPlainObject(value)) return ({})
    try {
        var cloned = JSON.parse(JSON.stringify(value))
        return isPlainObject(cloned) ? cloned : ({})
    } catch (error) {
        return ({})
    }
}

function apply(Config, o) {
        if (o.dashboardVisibleCards !== undefined)
            Config.dashboardVisibleCards = normalizeDashboardCards(o.dashboardVisibleCards, o.dashboardCardOrder)

        // Shared typography contract for Dashboard heading, cards and Today summary.
        var dashboardFontKeys = [
            "dashboardHeaderFont",
            "dashboardCardTitleFont",
            "dashboardTodayTimeFont",
            "dashboardTodayDateFont",
            "dashboardCardPrimaryFont",
            "dashboardCardSecondaryFont",
            "dashboardCardMicroFont",
            "dashboardCardDetailFont",
            "dashboardCardMetricFont",
        ]
        for (var df = 0; df < dashboardFontKeys.length; ++df) {
            var dashboardFontKey = dashboardFontKeys[df]
            Config[dashboardFontKey] = o[dashboardFontKey] === undefined
                ? "" : String(o[dashboardFontKey] || "").replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        }
        var dashboardSizeFields = [
            ["dashboardHeaderFontSize", 6, 48, 23],
            ["dashboardCardTitleFontSize", 6, 32, 13],
            ["dashboardTodayTimeFontSize", 10, 72, 34],
            ["dashboardTodayDateFontSize", 6, 36, 11],
            ["dashboardCardPrimaryFontSize", 6, 48, 18],
            ["dashboardCardSecondaryFontSize", 6, 36, 12],
            ["dashboardCardMicroFontSize", 5, 24, 8],
            ["dashboardCardDetailFontSize", 6, 36, 10],
            ["dashboardCardMetricFontSize", 5, 48, 17],
        ]
        for (var ds = 0; ds < dashboardSizeFields.length; ++ds) {
            var dashboardSizeName = dashboardSizeFields[ds][0]
            if (o[dashboardSizeName] === undefined) {
                Config[dashboardSizeName] = dashboardSizeFields[ds][3]
            } else {
                var dashboardSizeValue = Number(o[dashboardSizeName])
                if (isFinite(dashboardSizeValue))
                    Config[dashboardSizeName] = Math.max(dashboardSizeFields[ds][1], Math.min(dashboardSizeFields[ds][2], Math.round(dashboardSizeValue)))
            }
        }
        var dashboardOffsetKeys = [
            "dashboardHeaderX", "dashboardHeaderY",
            "dashboardCardTitleX", "dashboardCardTitleY",
            "dashboardTodayTimeX", "dashboardTodayTimeY",
            "dashboardTodayDateX", "dashboardTodayDateY",
            "dashboardCardPrimaryX", "dashboardCardPrimaryY",
            "dashboardCardSecondaryX", "dashboardCardSecondaryY",
            "dashboardCardMicroX", "dashboardCardMicroY",
            "dashboardCardDetailX", "dashboardCardDetailY",
            "dashboardCardMetricX", "dashboardCardMetricY",
        ]
        for (var dp = 0; dp < dashboardOffsetKeys.length; ++dp) {
            var dashboardOffsetName = dashboardOffsetKeys[dp]
            if (o[dashboardOffsetName] === undefined) {
                Config[dashboardOffsetName] = 0
            } else {
                var dashboardOffsetValue = Number(o[dashboardOffsetName])
                if (isFinite(dashboardOffsetValue))
                    Config[dashboardOffsetName] = Math.max(-100, Math.min(100, Math.round(dashboardOffsetValue)))
            }
        }
        var dashboardColorKeys = [
            "dashboardHeaderColor",
            "dashboardCardTitleColor",
            "dashboardTodayTimeColor",
            "dashboardTodayDateColor",
            "dashboardCardPrimaryColor",
            "dashboardCardSecondaryColor",
            "dashboardCardMicroColor",
            "dashboardCardDetailColor",
            "dashboardCardMetricColor",
        ]
        for (var dc = 0; dc < dashboardColorKeys.length; ++dc) {
            var dashboardColorName = dashboardColorKeys[dc]
            var dashboardColorValue = String(o[dashboardColorName] === undefined ? "" : (o[dashboardColorName] || ""))
            Config[dashboardColorName] = dashboardColorValue.trim() === "" ? "" : Schema.normalizeSavedColor(dashboardColorValue, "")
        }
        // Older profiles do not carry the order key yet; normalize missing values
        // to the original card order instead of inheriting another profile's order.
        Config.dashboardCardOrder = normalizeDashboardCardOrder(o.dashboardCardOrder)
        Config.dashboardColumnsMode = normalizeDashboardColumnsMode(o.dashboardColumnsMode)
        // Missing size maps in older profiles return every card to the compact baseline.
        Config.dashboardCardSizes = normalizeDashboardCardSizes(o.dashboardCardSizes)
        // Launcher module enable flag.
        if (o.launcherEnabled !== undefined) Config.launcherEnabled = !!o.launcherEnabled

        // Launcher geometry and opacity.
        var launcherNumberFields = [
            ["launcherWidth", 500, 1400],
            ["launcherHeight", 400, 1200],
            ["launcherItemHeight", 36, 110],
            ["launcherItemRadius", 0, 30],
            ["launcherRadius", 0, 40],
            ["launcherTitleFontSize", 6, 40],
            ["launcherTitleX", -40, 40],
            ["launcherTitleY", -40, 40],
            ["launcherTitleLetterSpacing", 0, 12],
            ["launcherSearchFontSize", 8, 40],
            ["launcherSearchTextX", -100, 100],
            ["launcherSearchTextY", -100, 100],
            ["launcherSearchHeight", 36, 100],
            ["launcherSearchRadius", 0, 36],
            ["launcherNavigationHintsHeight", 0, 48],
            ["launcherNavigationHintsFontSize", 8, 18],
            ["launcherNavigationHintsTextX", -48, 48],
            ["launcherNavigationHintsTextY", -48, 48]
        ]
        for (var lf = 0; lf < launcherNumberFields.length; ++lf) {
            var launcherName = launcherNumberFields[lf][0]
            if (o[launcherName] !== undefined) {
                var launcherValue = Number(o[launcherName])
                if (isFinite(launcherValue))
                    Config[launcherName] = Math.max(launcherNumberFields[lf][1], Math.min(launcherNumberFields[lf][2], Math.round(launcherValue)))
            }
        }
        if (o.launcherBackdropOpacity !== undefined) {
            var launcherOpacity = Number(o.launcherBackdropOpacity)
            if (isFinite(launcherOpacity))
                Config.launcherBackdropOpacity = Math.max(0, Math.min(0.95, launcherOpacity))
        }
        if (o.launcherBackground !== undefined)
            Config.launcherBackground = Schema.normalizeSavedColor(o.launcherBackground, String(Config.launcherBackground))
        if (o.launcherTitleText !== undefined)
            Config.launcherTitleText = String(o.launcherTitleText).replace(/[\r\n\t]/g, " ").trim().slice(0, 64) || "LAUNCHER"
        if (o.launcherTitleFont !== undefined)
            Config.launcherTitleFont = String(o.launcherTitleFont).replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        if (o.launcherTitleColor !== undefined)
            Config.launcherTitleColor = Schema.normalizeSavedColor(o.launcherTitleColor, String(Config.launcherTitleColor))
        if (o.launcherTitleBold !== undefined)
            Config.launcherTitleBold = !!o.launcherTitleBold
        if (o.launcherSearchFont !== undefined)
            Config.launcherSearchFont = String(o.launcherSearchFont).replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        if (o.launcherSearchTextColor !== undefined) {
            var launcherSearchTextColor = String(o.launcherSearchTextColor)
            Config.launcherSearchTextColor = launcherSearchTextColor.trim() === "" ? "" : Schema.normalizeSavedColor(launcherSearchTextColor, "")
        }
        if (o.launcherSearchPlaceholder !== undefined)
            Config.launcherSearchPlaceholder = String(o.launcherSearchPlaceholder).replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        if (o.launcherSearchBackground !== undefined)
            Config.launcherSearchBackground = Schema.normalizeSavedColor(o.launcherSearchBackground, String(Config.launcherSearchBackground))
        if (o.launcherDefaultMode !== undefined) {
            var launcherMode = Number(o.launcherDefaultMode)
            Config.launcherDefaultMode = isFinite(launcherMode)
                    ? Math.max(0, Math.min(9, Math.round(launcherMode))) : 0
        }
        if (o.launcherShowResultCount !== undefined)
            Config.launcherShowResultCount = !!o.launcherShowResultCount
        if (o.launcherVimKeybinds !== undefined)
            Config.launcherVimKeybinds = !!o.launcherVimKeybinds
        if (o.launcherShowNavigationHints !== undefined)
            Config.launcherShowNavigationHints = !!o.launcherShowNavigationHints
        else if (o.launcherHideNavigationHints !== undefined)
            // Legacy profiles used an inverted hide flag. The new visible-by-default
            // preference intentionally supersedes that old default.
            Config.launcherShowNavigationHints = true
        if (o.launcherNavigationHintsFont !== undefined)
            Config.launcherNavigationHintsFont = String(o.launcherNavigationHintsFont).replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        if (o.launcherNavigationHintsColor !== undefined) {
            var launcherHintsColor = String(o.launcherNavigationHintsColor)
            Config.launcherNavigationHintsColor = launcherHintsColor.trim() === "" ? "" : Schema.normalizeSavedColor(launcherHintsColor, "")
        }
        if (o.launcherFuzzySearchApps !== undefined)
            Config.launcherFuzzySearchApps = !!o.launcherFuzzySearchApps
        if (o.launcherFuzzySearchActions !== undefined)
            Config.launcherFuzzySearchActions = !!o.launcherFuzzySearchActions
        if (o.launcherFuzzySearchSchemes !== undefined)
            Config.launcherFuzzySearchSchemes = !!o.launcherFuzzySearchSchemes
        if (o.launcherFuzzySearchWallpapers !== undefined)
            Config.launcherFuzzySearchWallpapers = !!o.launcherFuzzySearchWallpapers
        if (o.launcherDynamicSchemeVariant !== undefined)
            Config.launcherDynamicSchemeVariant = LauncherSchemeVariantPicker.normalizeVariant(o.launcherDynamicSchemeVariant) || LauncherSchemeVariantPicker.DEFAULT_VARIANT
        if (o.launcherWallpaperDirectory !== undefined)
            Config.launcherWallpaperDirectory = String(o.launcherWallpaperDirectory || "")
        if (o.launcherWallpaperDirectoryOverrides !== undefined)
            Config.launcherWallpaperDirectoryOverrides = cloneLauncherWallpaperDirectoryOverrides(o.launcherWallpaperDirectoryOverrides)
        if (o.launcherCrossSearchProjects !== undefined)
            Config.launcherCrossSearchProjects = !!o.launcherCrossSearchProjects
        if (o.launcherCrossSearchRunHistory !== undefined)
            Config.launcherCrossSearchRunHistory = !!o.launcherCrossSearchRunHistory
        if (o.launcherCrossSearchCalculator !== undefined)
            Config.launcherCrossSearchCalculator = !!o.launcherCrossSearchCalculator
        if (o.launcherTabOrder instanceof Array) {
            var validLauncherOrder = []
            for (var lto = 0; lto < o.launcherTabOrder.length; ++lto) {
                var tabId = Number(o.launcherTabOrder[lto])
                if (isFinite(tabId) && Math.floor(tabId) === tabId && tabId >= 0 && tabId <= 9 && validLauncherOrder.indexOf(tabId) < 0)
                    validLauncherOrder.push(tabId)
            }
            for (var lta = 0; lta < 10; ++lta) {
                if (validLauncherOrder.indexOf(lta) < 0) validLauncherOrder.push(lta)
            }
            Config.launcherTabOrder = validLauncherOrder
        }
        if (o.launcherTabVisible instanceof Array) {
            var validLauncherVisibility = []
            for (var ltv = 0; ltv < 10; ++ltv)
                validLauncherVisibility.push(o.launcherTabVisible[ltv] === undefined ? true : !!o.launcherTabVisible[ltv])
            Config.launcherTabVisible = validLauncherVisibility
        }
        var defaultLauncherTabLabels = ["Apps", "Run", "Windows", "Clipboard", "Power", "Network", "Packages", "Pass", "Projects", "Calculator"]
        var defaultLauncherTabIcons = ["󰀻", "", "󰖯", "󰅇", "", "󰖩", "󱄅", "󰌋", "", "󰃬"]
        var sourceLauncherLabels = o.launcherTabLabels instanceof Array ? o.launcherTabLabels : defaultLauncherTabLabels
        var validLauncherLabels = []
        for (var ltl = 0; ltl < defaultLauncherTabLabels.length; ++ltl) {
            var label = sourceLauncherLabels[ltl] === undefined
                    ? defaultLauncherTabLabels[ltl]
                    : String(sourceLauncherLabels[ltl]).replace(/[\r\n\t]/g, " ").trim().slice(0, 32)
            validLauncherLabels.push(label || defaultLauncherTabLabels[ltl])
        }
        Config.launcherTabLabels = validLauncherLabels

        var sourceLauncherIcons = o.launcherTabIcons instanceof Array ? o.launcherTabIcons : defaultLauncherTabIcons
        var validLauncherIcons = []
        for (var lti = 0; lti < defaultLauncherTabIcons.length; ++lti) {
            var icon = sourceLauncherIcons[lti] === undefined
                    ? defaultLauncherTabIcons[lti]
                    : String(sourceLauncherIcons[lti]).replace(/[\r\n\t]/g, " ").slice(0, 16)
            validLauncherIcons.push(icon)
        }
        Config.launcherTabIcons = validLauncherIcons
        if (o.launcherProjects instanceof Array)
            Config.launcherProjects = LauncherProjects.normalize(o.launcherProjects)
        if (Array.isArray(o.launcherCustomActions))
            Config.launcherCustomActions = LauncherActions.normalize(o.launcherCustomActions)
        if (Array.isArray(o.launcherDisabledBuiltinActions))
            Config.launcherDisabledBuiltinActions = LauncherBuiltinActions.normalizeDisabledIds(o.launcherDisabledBuiltinActions)
        if (o.launcherFavoriteApps instanceof Array || (o.launcherFavoriteApps && typeof o.launcherFavoriteApps.length === "number"))
            Config.launcherFavoriteApps = LauncherAppPreferences.normalizeIds(o.launcherFavoriteApps)
        if (o.launcherHiddenApps instanceof Array || (o.launcherHiddenApps && typeof o.launcherHiddenApps.length === "number"))
            Config.launcherHiddenApps = LauncherAppPreferences.normalizeIds(o.launcherHiddenApps)

        // CPU / RAM tuning
        var cpuNumberFields = [
            ["cpuBarThickness", 1, 30], ["cpuBarWidth", 40, 1000],
            ["cpuRowHeight", 10, 60], ["cpuRowSpacing", 0, 30],
            ["cpuLabelLeftPadding", 0, 40], ["cpuBarLeftOffset", 0, 200],
            ["cpuBarRadius", 0, 40], ["cpuGraphSegmentSlotWidth", 1, 20],
            ["cpuGraphBarWidth", 1, 10]
        ]
        for (var cf = 0; cf < cpuNumberFields.length; ++cf) {
            var cname = cpuNumberFields[cf][0]
            if (o[cname] !== undefined) {
                var cv = Number(o[cname])
                if (isFinite(cv)) Config[cname] = Math.max(cpuNumberFields[cf][1], Math.min(cpuNumberFields[cf][2], Math.round(cv)))
            }
        }
        if (o.cpuBarDirection !== undefined) { var cbd = String(o.cpuBarDirection); Config.cpuBarDirection = ["leftToRight", "rightToLeft", "topToBottom", "bottomToTop"].indexOf(cbd) >= 0 ? cbd : "leftToRight" }
        // Profiles created before this setting existed use the original 30 FPS default.
        Config.cpuGraphAnimationFps = o.cpuGraphAnimationFps === undefined
            ? 30 : Number(o.cpuGraphAnimationFps)
        if (o.cpuGraphMode !== undefined) { var cgm = String(o.cpuGraphMode); Config.cpuGraphMode = ["both", "top", "bottom"].indexOf(cgm) >= 0 ? cgm : "both" }
        if (o.cpuShowRam !== undefined) Config.cpuShowRam = !!o.cpuShowRam
        var cpuIconStringFields = ["cpuCoreIcon", "cpuRamIcon"]
        for (var cis = 0; cis < cpuIconStringFields.length; ++cis) {
            var cisName = cpuIconStringFields[cis]
            if (o[cisName] !== undefined) Config[cisName] = String(o[cisName]).replace(/[\r\n\t]/g, " ").slice(0, 32)
        }
        var cpuIconNumberFields = [
            ["cpuCoreIconSize", 6, 64], ["cpuRamIconSize", 6, 64],
            ["cpuCoreIconX", -20, 20], ["cpuCoreIconY", -20, 20],
            ["cpuRamIconX", -20, 20], ["cpuRamIconY", -20, 20]
        ]
        for (var cin = 0; cin < cpuIconNumberFields.length; ++cin) {
            var cinName = cpuIconNumberFields[cin][0]
            if (o[cinName] !== undefined) {
                var cinValue = Number(o[cinName])
                if (isFinite(cinValue)) Config[cinName] = Math.max(cpuIconNumberFields[cin][1], Math.min(cpuIconNumberFields[cin][2], Math.round(cinValue)))
            }
        }
        var cpuIconColorFields = ["cpuCoreIconColor", "cpuRamIconColor"]
        for (var cic = 0; cic < cpuIconColorFields.length; ++cic) {
            var cicName = cpuIconColorFields[cic]
            if (o[cicName] !== undefined) Config[cicName] = String(o[cicName])
        }
        if (o.cpuCoreIconEnabled !== undefined) Config.cpuCoreIconEnabled = !!o.cpuCoreIconEnabled
        if (o.cpuRamIconEnabled !== undefined) Config.cpuRamIconEnabled = !!o.cpuRamIconEnabled
        if (o.topAppsShowHeaders !== undefined) Config.topAppsShowHeaders = !!o.topAppsShowHeaders
        var topAppsHeaderTextFields = [
            ["topAppsCpuHeaderTitle", 64], ["topAppsCpuHeaderSubtitle", 64],
            ["topAppsRamHeaderTitle", 64], ["topAppsRamHeaderSubtitle", 64]
        ]
        for (var thf = 0; thf < topAppsHeaderTextFields.length; ++thf) {
            var thname = topAppsHeaderTextFields[thf][0]
            if (o[thname] !== undefined) Config[thname] = String(o[thname]).replace(/[\r\n\t]/g, " ").trim().slice(0, topAppsHeaderTextFields[thf][1])
        }
        if (o.topAppsShowBars !== undefined) Config.topAppsShowBars = !!o.topAppsShowBars
        if (o.topAppsShowSystemRemainder !== undefined) Config.topAppsShowSystemRemainder = !!o.topAppsShowSystemRemainder
        if (o.topAppsSystemRemainderLabel !== undefined) { var remainderLabel = String(o.topAppsSystemRemainderLabel).replace(/[\r\n\t]/g, " ").trim().slice(0, 64); Config.topAppsSystemRemainderLabel = remainderLabel || "Система/прочее" }
        if (o.topAppsFont !== undefined) Config.topAppsFont = String(o.topAppsFont).slice(0, 128)
        var topAppsFontFields = ["topAppsHeaderTitleFont", "topAppsHeaderSubtitleFont", "topAppsCpuTitleFont", "topAppsCpuSubtitleFont", "topAppsRamTitleFont", "topAppsRamSubtitleFont", "topAppsProcessNameFont", "topAppsProcessValueFont"]
        for (var tff = 0; tff < topAppsFontFields.length; ++tff) {
            var tffName = topAppsFontFields[tff]
            if (o[tffName] !== undefined) Config[tffName] = String(o[tffName]).replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        }
        var topAppsTextColorFields = ["topAppsColor", "topAppsHeaderTitleColor", "topAppsHeaderSubtitleColor", "topAppsCpuTitleColor", "topAppsCpuSubtitleColor", "topAppsRamTitleColor", "topAppsRamSubtitleColor", "topAppsProcessNameColor", "topAppsProcessValueColor"]
        for (var tcf = 0; tcf < topAppsTextColorFields.length; ++tcf) {
            var tcfName = topAppsTextColorFields[tcf]
            if (o[tcfName] !== undefined) {
                var tcfValue = String(o[tcfName]).trim()
                Config[tcfName] = tcfValue === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(tcfValue) || tcfValue.toLowerCase() === "transparent" ? tcfValue : ""
            }
        }
        // User-tuned Top Apps typography/layout: keep lower bounds that prevent invalid sizes, but no artificial upper bounds.
        var topAppsNumberFields = [
            ["topAppsFontSize", 1, Infinity], ["topAppsX", -100, 100], ["topAppsY", -100, 100],
            ["topAppsHeaderTitleX", -100, 100], ["topAppsHeaderTitleY", -100, 100],
            ["topAppsHeaderSubtitleX", -100, 100], ["topAppsHeaderSubtitleY", -100, 100],
            ["topAppsCpuTitleFontSize", 6, 32], ["topAppsCpuTitleX", -100, 100], ["topAppsCpuTitleY", -100, 100],
            ["topAppsCpuSubtitleFontSize", 6, 32], ["topAppsCpuSubtitleX", -100, 100], ["topAppsCpuSubtitleY", -100, 100],
            ["topAppsRamTitleFontSize", 6, 32], ["topAppsRamTitleX", -100, 100], ["topAppsRamTitleY", -100, 100],
            ["topAppsRamSubtitleFontSize", 6, 32], ["topAppsRamSubtitleX", -100, 100], ["topAppsRamSubtitleY", -100, 100],
            ["topAppsProcessNameFontSize", 1, Infinity], ["topAppsProcessNameX", -100, 100], ["topAppsProcessNameY", -100, 100],
            ["topAppsProcessValueFontSize", 1, Infinity], ["topAppsProcessValueX", -100, 100], ["topAppsProcessValueY", -100, 100],
            ["topAppsRowSpacing", 0, Infinity],
            ["topAppsTopOffset", 0, Infinity], ["topAppsHeaderTitleFontSize", 6, 32],
            ["topAppsHeaderSubtitleFontSize", 6, 32], ["topAppsBarX", 45, 240],
            ["topAppsBarY", -10, 10], ["topAppsBarHeight", 1, 30], ["topAppsBarWidth", 1, 300]
        ]
        for (var taf = 0; taf < topAppsNumberFields.length; ++taf) {
            var taname = topAppsNumberFields[taf][0]
            if (o[taname] !== undefined) {
                var tav = Number(o[taname])
                if (isFinite(tav)) Config[taname] = Math.max(topAppsNumberFields[taf][1], Math.min(topAppsNumberFields[taf][2], Math.round(tav)))
            }
        }

        // Migrate legacy Top Apps styles into the new independent roles only
        // when the modern key is absent; explicit role values always win.
        var topAppsRoleMigrations = [
            { target: "topAppsCpuTitle", legacy: "topAppsHeaderTitle" },
            { target: "topAppsRamTitle", legacy: "topAppsHeaderTitle" },
            { target: "topAppsCpuSubtitle", legacy: "topAppsHeaderSubtitle" },
            { target: "topAppsRamSubtitle", legacy: "topAppsHeaderSubtitle" },
            { target: "topAppsProcessName", legacy: "topApps" },
            { target: "topAppsProcessValue", legacy: "topApps" },
        ]
        for (var tmr = 0; tmr < topAppsRoleMigrations.length; ++tmr) {
            var migration = topAppsRoleMigrations[tmr]
            var suffixes = ["Font", "FontSize", "Color", "X", "Y"]
            for (var tms = 0; tms < suffixes.length; ++tms) {
                var targetKey = migration.target + suffixes[tms]
                var legacyKey = migration.legacy + suffixes[tms]
                if (o[targetKey] === undefined && o[legacyKey] !== undefined)
                    Config[targetKey] = o[legacyKey]
            }
        }

        // Upload and Download now each own one text style for the complete row.
        // Older profiles used separate speed/total styles; fold those into the
        // direction style once while allowing canonical row keys to take priority.
        var legacyNetworkFont = String(o.networkSpeedFont || "").trim()
        if (legacyNetworkFont === "") legacyNetworkFont = String(o.networkTotalFont || "").trim()
        if (legacyNetworkFont === "" && o.networkFont !== undefined)
            legacyNetworkFont = String(o.networkFont || "").replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        var hasLegacyNetworkFont = o.networkSpeedFont !== undefined || o.networkTotalFont !== undefined || o.networkFont !== undefined

        var legacyNetworkSize = o.networkSpeedFontSize
        if (legacyNetworkSize === undefined || Number(legacyNetworkSize) === 13) {
            if (o.networkTotalFontSize !== undefined && Number(o.networkTotalFontSize) !== 12)
                legacyNetworkSize = o.networkTotalFontSize
            else if (legacyNetworkSize === undefined && o.networkValueFontSize !== undefined)
                legacyNetworkSize = o.networkValueFontSize
        }
        var legacyNetworkColor = String(o.networkSpeedColor || "").trim()
        if (legacyNetworkColor === "") legacyNetworkColor = String(o.networkTotalColor || "").trim()
        if (legacyNetworkColor === "") legacyNetworkColor = String(o.networkValueColor || "").trim()
        var hasLegacyNetworkColor = o.networkSpeedColor !== undefined || o.networkTotalColor !== undefined || o.networkValueColor !== undefined
        var hasLegacyNetworkX = o.networkSpeedX !== undefined || o.networkTotalX !== undefined || o.networkValueX !== undefined
        var hasLegacyNetworkY = o.networkSpeedY !== undefined || o.networkTotalY !== undefined || o.networkValueY !== undefined
        var legacyNetworkX = Number(o.networkSpeedX || 0)
        var legacyNetworkY = Number(o.networkSpeedY || 0)
        if (legacyNetworkX === 0) legacyNetworkX = Number(o.networkTotalX || o.networkValueX || 0)
        if (legacyNetworkY === 0) legacyNetworkY = Number(o.networkTotalY || o.networkValueY || 0)

        var networkTextRoles = ["networkUploadText", "networkDownloadText"]
        for (var ntr = 0; ntr < networkTextRoles.length; ++ntr) {
            var networkRole = networkTextRoles[ntr]
            var networkFontKey = networkRole + "Font"
            var networkSizeKey = networkRole + "FontSize"
            var networkColorKey = networkRole + "Color"
            var networkXKey = networkRole + "X"
            var networkYKey = networkRole + "Y"
            if (o[networkFontKey] !== undefined || hasLegacyNetworkFont) {
                var chosenNetworkFont = o[networkFontKey] !== undefined ? o[networkFontKey] : legacyNetworkFont
                Config[networkFontKey] = String(chosenNetworkFont || "").replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
            }
            if (o[networkSizeKey] !== undefined || legacyNetworkSize !== undefined) {
                var chosenNetworkSize = Number(o[networkSizeKey] !== undefined ? o[networkSizeKey] : legacyNetworkSize)
                if (isFinite(chosenNetworkSize)) Config[networkSizeKey] = Math.max(8, Math.min(32, Math.round(chosenNetworkSize)))
            }
            if (o[networkColorKey] !== undefined || hasLegacyNetworkColor) {
                var chosenNetworkColor = String(o[networkColorKey] !== undefined ? o[networkColorKey] : legacyNetworkColor).trim()
                Config[networkColorKey] = chosenNetworkColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(chosenNetworkColor) || chosenNetworkColor.toLowerCase() === "transparent" ? chosenNetworkColor : ""
            }
            var chosenNetworkX = Number(o[networkXKey] !== undefined ? o[networkXKey] : legacyNetworkX)
            if (o[networkXKey] !== undefined || hasLegacyNetworkX)
                Config[networkXKey] = Math.max(-100, Math.min(100, Math.round(chosenNetworkX)))
            var chosenNetworkY = Number(o[networkYKey] !== undefined ? o[networkYKey] : legacyNetworkY)
            if (o[networkYKey] !== undefined || hasLegacyNetworkY)
                Config[networkYKey] = Math.max(-100, Math.min(100, Math.round(chosenNetworkY)))
        }
        // Migrate the former shared icon size and per-row Y offsets into the
        // new independent six-field icon styles. Explicit modern values win.
        if (o.networkIconSize !== undefined) {
            var legacySharedNetworkIconSize = Number(o.networkIconSize)
            if (isFinite(legacySharedNetworkIconSize)) {
                var normalizedLegacyNetworkIconSize = Math.max(8, Math.min(40, Math.round(legacySharedNetworkIconSize)))
                if (o.networkUploadIconSize === undefined) Config.networkUploadIconSize = normalizedLegacyNetworkIconSize
                if (o.networkDownloadIconSize === undefined) Config.networkDownloadIconSize = normalizedLegacyNetworkIconSize
            }
        }
        if (o.networkUploadIconY === undefined && o.networkUploadIconOffsetY !== undefined) {
            var legacyUploadIconY = Number(o.networkUploadIconOffsetY)
            if (isFinite(legacyUploadIconY)) Config.networkUploadIconY = Math.max(-24, Math.min(24, Math.round(legacyUploadIconY)))
        }
        if (o.networkDownloadIconY === undefined && o.networkDownloadIconOffsetY !== undefined) {
            var legacyDownloadIconY = Number(o.networkDownloadIconOffsetY)
            if (isFinite(legacyDownloadIconY)) Config.networkDownloadIconY = Math.max(-24, Math.min(24, Math.round(legacyDownloadIconY)))
        }

        var networkNumberFields = [
            ["networkSpacing", 0, 20], ["networkTopPadding", 0, 40],
            ["networkUploadIconSize", 8, 40], ["networkUploadIconX", -24, 24], ["networkUploadIconY", -24, 24],
            ["networkDownloadIconSize", 8, 40], ["networkDownloadIconX", -24, 24], ["networkDownloadIconY", -24, 24],
            ["networkUploadTextFontSize", 8, 32], ["networkUploadTextX", -100, 100], ["networkUploadTextY", -100, 100],
            ["networkDownloadTextFontSize", 8, 32], ["networkDownloadTextX", -100, 100], ["networkDownloadTextY", -100, 100],
            ["networkRightPadding", 0, 40], ["networkIconLeftPadding", 0, 40]
        ]
        for (var nf = 0; nf < networkNumberFields.length; ++nf) {
            var nname = networkNumberFields[nf][0]
            if (o[nname] !== undefined) {
                var nv = Number(o[nname])
                if (isFinite(nv)) Config[nname] = Math.max(networkNumberFields[nf][1], Math.min(networkNumberFields[nf][2], Math.round(nv)))
            }
        }
        if (o.networkShowUpload !== undefined) Config.networkShowUpload = !!o.networkShowUpload
        if (o.networkShowDownload !== undefined) Config.networkShowDownload = !!o.networkShowDownload
        if (o.networkUploadFirst !== undefined) Config.networkUploadFirst = !!o.networkUploadFirst
        if (o.networkUploadIcon !== undefined) Config.networkUploadIcon = String(o.networkUploadIcon).replace(/[\r\n\t]/g, " ").slice(0, 32) || ""
        if (o.networkDownloadIcon !== undefined) Config.networkDownloadIcon = String(o.networkDownloadIcon).replace(/[\r\n\t]/g, " ").slice(0, 32) || ""
        if (o.networkUploadIconColor !== undefined) {
            var networkUploadIconColor = String(o.networkUploadIconColor).trim()
            Config.networkUploadIconColor = networkUploadIconColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(networkUploadIconColor) || networkUploadIconColor.toLowerCase() === "transparent" ? networkUploadIconColor : ""
        }
        if (o.networkDownloadIconColor !== undefined) {
            var networkDownloadIconColor = String(o.networkDownloadIconColor).trim()
            Config.networkDownloadIconColor = networkDownloadIconColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(networkDownloadIconColor) || networkDownloadIconColor.toLowerCase() === "transparent" ? networkDownloadIconColor : ""
        }
        if (o.networkUploadIconEnabled !== undefined) Config.networkUploadIconEnabled = !!o.networkUploadIconEnabled
        if (o.networkDownloadIconEnabled !== undefined) Config.networkDownloadIconEnabled = !!o.networkDownloadIconEnabled
        if (o.networksAlwaysVisible !== undefined) Config.networksAlwaysVisible = !!o.networksAlwaysVisible
        if (o.networkPersistTotalsAcrossReboots !== undefined) Config.networkPersistTotalsAcrossReboots = o.networkPersistTotalsAcrossReboots === true

        // Volume tuning
        var volumeNumberFields = [
            ["volumeUpdateInterval", 50, 5000], ["volumeMainRowHeight", 20, 80],
            ["volumeStreamRowHeight", 12, 60], ["volumeStreamSpacing", 0, 20],
            ["volumeHorizontalPadding", 0, 40], ["volumeVerticalPadding", 0, 40],
            ["volumeMainTrackWidth", 40, 1000], ["volumeMainTrackHeight", 1, 30],
            ["volumeStreamTrackHeight", 1, 20], ["volumeMainTrackOffsetY", -30, 30],
            ["volumeStreamTrackOffsetY", -20, 20], ["volumeMainIconWidth", 16, 80],
            ["volumeIconSize", 6, 64], ["volumeIconX", -20, 20], ["volumeIconY", -20, 20],
            ["volumeMutedIconSize", 6, 64], ["volumeMutedIconX", -20, 20], ["volumeMutedIconY", -20, 20],
            ["volumeStreamLabelFontSize", 8, 32], ["volumeStreamLabelX", -100, 100], ["volumeStreamLabelY", -100, 100], ["volumeTrackRadius", 0, 20]
        ]
        for (var vf = 0; vf < volumeNumberFields.length; ++vf) {
            var vname = volumeNumberFields[vf][0]
            if (o[vname] !== undefined) {
                var vv = Number(o[vname])
                if (isFinite(vv)) Config[vname] = Math.max(volumeNumberFields[vf][1], Math.min(volumeNumberFields[vf][2], Math.round(vv)))
            }
        }
        if (o.volumeStreamLabelFont !== undefined) Config.volumeStreamLabelFont = typeof o.volumeStreamLabelFont === "string"
            ? o.volumeStreamLabelFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
        if (o.volumeStreamLabelColor !== undefined) {
            var volumeLabelColor = String(o.volumeStreamLabelColor).trim()
            Config.volumeStreamLabelColor = volumeLabelColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(volumeLabelColor) || volumeLabelColor.toLowerCase() === "transparent" ? volumeLabelColor : ""
        }
        if (o.volumeShowStreams !== undefined) Config.volumeShowStreams = !!o.volumeShowStreams
        if (o.volumeIcon !== undefined) Config.volumeIcon = String(o.volumeIcon).replace(/[\r\n\t]/g, " ").slice(0, 32) || "󰕾"
        if (o.volumeMutedIcon !== undefined) Config.volumeMutedIcon = String(o.volumeMutedIcon).replace(/[\r\n\t]/g, " ").slice(0, 32) || "󰖁"
        if (o.volumeIconColor !== undefined) {
            var volumeIconColor = String(o.volumeIconColor).trim()
            Config.volumeIconColor = volumeIconColor === "" || /^#[0-9a-fA-F]{6,8}$/.test(volumeIconColor) || volumeIconColor.toLowerCase() === "transparent" ? volumeIconColor : ""
        }
        if (o.volumeMutedIconColor !== undefined) {
            var volumeMutedIconColor = String(o.volumeMutedIconColor).trim()
            Config.volumeMutedIconColor = volumeMutedIconColor === "" || /^#[0-9a-fA-F]{6,8}$/.test(volumeMutedIconColor) || volumeMutedIconColor.toLowerCase() === "transparent" ? volumeMutedIconColor : ""
        }
        if (o.volumeIconEnabled !== undefined) Config.volumeIconEnabled = !!o.volumeIconEnabled
        if (o.volumeMutedIconEnabled !== undefined) Config.volumeMutedIconEnabled = !!o.volumeMutedIconEnabled

        // Calendar tuning
        if (o.calendarPreviousIcon !== undefined) Config.calendarPreviousIcon = String(o.calendarPreviousIcon)
        if (o.calendarNextIcon !== undefined) Config.calendarNextIcon = String(o.calendarNextIcon)
        if (o.calendarPreviousEnabled !== undefined) Config.calendarPreviousEnabled = !!o.calendarPreviousEnabled
        if (o.calendarNextEnabled !== undefined) Config.calendarNextEnabled = !!o.calendarNextEnabled
        var calendarIconColorFields = ["calendarPreviousColor", "calendarNextColor"]
        for (var cic = 0; cic < calendarIconColorFields.length; ++cic) {
            var calendarIconColorName = calendarIconColorFields[cic]
            if (o[calendarIconColorName] !== undefined) {
                var calendarIconColor = String(o[calendarIconColorName]).trim()
                Config[calendarIconColorName] = calendarIconColor === "" || /^#[0-9a-fA-F]{6,8}$/.test(calendarIconColor) || calendarIconColor.toLowerCase() === "transparent" ? calendarIconColor : ""
            }
        }
        if (o.calendarTitleFont !== undefined) Config.calendarTitleFont = String(o.calendarTitleFont)
        if (o.calendarWeekdayFont !== undefined) Config.calendarWeekdayFont = String(o.calendarWeekdayFont)
        if (o.calendarDayFont !== undefined) Config.calendarDayFont = String(o.calendarDayFont)
        if (o.calendarPastDaysColorEnabled !== undefined) Config.calendarPastDaysColorEnabled = !!o.calendarPastDaysColorEnabled
        if (o.calendarAlwaysVisible !== undefined) Config.calendarAlwaysVisible = !!o.calendarAlwaysVisible
        if (o.calendarAdjacentDaysColor !== undefined) {
            var adjacentDaysColor = String(o.calendarAdjacentDaysColor)
            Config.calendarAdjacentDaysColor = /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(adjacentDaysColor) ? adjacentDaysColor : "#777777"
        }
        if (o.calendarWeekendColor !== undefined) {
            var weekendColor = String(o.calendarWeekendColor)
            Config.calendarWeekendColor = /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(weekendColor) ? weekendColor : "#d98282"
        }
        if (o.calendarPastDaysColor !== undefined) {
            var pastDaysColor = String(o.calendarPastDaysColor)
            Config.calendarPastDaysColor = /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(pastDaysColor) ? pastDaysColor : "#888888"
        }
        if (o.calendarNoteMarkerStyle !== undefined) {
            var noteMarkerStyle = String(o.calendarNoteMarkerStyle)
            Config.calendarNoteMarkerStyle = ["dot", "line", "ring", "note", "frame"].indexOf(noteMarkerStyle) >= 0 ? noteMarkerStyle : "dot"
        }
        if (o.calendarNoteMarkerPosition !== undefined) {
            var noteMarkerPosition = String(o.calendarNoteMarkerPosition)
            Config.calendarNoteMarkerPosition = ["topLeft", "topCenter", "topRight", "leftCenter", "rightCenter", "bottomLeft", "bottomCenter", "bottomRight"].indexOf(noteMarkerPosition) >= 0 ? noteMarkerPosition : "bottomCenter"
        }
        if (o.calendarNoteMarkerIcon !== undefined) {
            var noteMarkerIcon = String(o.calendarNoteMarkerIcon).replace(/[\r\n\t]/g, " ").slice(0, 32)
            Config.calendarNoteMarkerIcon = noteMarkerIcon.trim().length > 0 ? noteMarkerIcon : "✎"
        }
        if (o.calendarNoteMarkerIconColor !== undefined) {
            var noteMarkerIconColor = String(o.calendarNoteMarkerIconColor).trim()
            Config.calendarNoteMarkerIconColor = noteMarkerIconColor === "" || /^#[0-9a-fA-F]{6}$/.test(noteMarkerIconColor) ? noteMarkerIconColor : ""
        }
        if (o.calendarNoteMarkerIconEnabled !== undefined) Config.calendarNoteMarkerIconEnabled = !!o.calendarNoteMarkerIconEnabled
        if (o.calendarMarkDayIcon !== undefined) {
            var markDayIcon = String(o.calendarMarkDayIcon).replace(/[\r\n\t]/g, " ").slice(0, 32)
            Config.calendarMarkDayIcon = markDayIcon.trim().length > 0 ? markDayIcon : "★"
        }
        if (o.calendarMarkDayIconColor !== undefined) {
            var markDayIconColor = String(o.calendarMarkDayIconColor).trim()
            Config.calendarMarkDayIconColor = markDayIconColor === "" || /^#[0-9a-fA-F]{6}$/.test(markDayIconColor) ? markDayIconColor : ""
        }
        if (o.calendarNoteFrameColor !== undefined) {
            var noteMarkerColor = String(o.calendarNoteFrameColor)
            Config.calendarNoteFrameColor = /^#[0-9a-fA-F]{6,8}$/.test(noteMarkerColor) ? noteMarkerColor : "#00cccc"
        }
        var calendarTextColorFields = ["calendarTitleColor", "calendarWeekdayColor", "calendarDayColor"]
        for (var ctc = 0; ctc < calendarTextColorFields.length; ++ctc) {
            var colorName = calendarTextColorFields[ctc]
            if (o[colorName] !== undefined) {
                var textColor = String(o[colorName]).trim()
                Config[colorName] = textColor === "" || /^#[0-9a-fA-F]{6}$/.test(textColor) ? textColor : ""
            }
        }
        var calendarNumberFields = [
            ["calendarPreviousSize", 8, 64], ["calendarNextSize", 8, 64],
            ["calendarPreviousX", -20, 20], ["calendarNextX", -20, 20],
            ["calendarPreviousY", -20, 20], ["calendarNextY", -20, 20],
            ["calendarNoteMarkerIconSize", 6, 32], ["calendarNoteMarkerIconX", -20, 20], ["calendarNoteMarkerIconY", -20, 20],
            ["calendarMarkDayIconSize", 6, 48], ["calendarMarkDayIconX", -20, 20], ["calendarMarkDayIconY", -20, 20],
            ["calendarTitleFontSize", 8, 48], ["calendarTitleX", -20, 20], ["calendarTitleY", -20, 20],
            ["calendarWeekdayFontSize", 8, 32], ["calendarWeekdayX", -20, 20], ["calendarWeekdayY", -20, 20],
            ["calendarDayFontSize", 8, 32], ["calendarDayX", -20, 20], ["calendarDayY", -20, 20]
        ]
        for (var clf = 0; clf < calendarNumberFields.length; ++clf) {
            var clname = calendarNumberFields[clf][0]
            if (o[clname] !== undefined) {
                var clv = Number(o[clname])
                if (isFinite(clv)) Config[clname] = Math.max(calendarNumberFields[clf][1], Math.min(calendarNumberFields[clf][2], Math.round(clv)))
            }
        }


}
