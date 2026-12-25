.pragma library

.import "SettingsDefaults.js" as SettingsDefaults
.import "../bar/BarSettings.js" as BarSettings
.import "../timer/TimerMouseActions.js" as TimerMouseActions

// Keep old settings readable while new snapshots contain only canonical fields.

// Persisted catalogs are keyed by user-controlled names. Define dynamic keys as
// data properties so legacy names such as "__proto__" never mutate prototypes
// or disappear during startup normalization.
function setOwn(object, key, value) {
    Object.defineProperty(object, String(key), {
        value: value, enumerable: true, configurable: true, writable: true
    })
}


function normalizeAnimationProfileValue(value) {
    var name = String(value === undefined || value === null ? "" : value).trim().toLowerCase()
    var legacy = {
        standard: "ease-out", spatial: "ease-out", effects: "ease-in",
        expressive: "ease-in-out", expressivespatial: "ease-out", expressiveeffects: "ease-in"
    }
    if (name === "none" || name === "linear" || name === "ease" || name === "ease-in"
            || name === "ease-out" || name === "ease-in-out")
        return name
    if (Object.prototype.hasOwnProperty.call(legacy, name)) return legacy[name]
    var match = name.match(/^cubic-bezier\(\s*([^)]*)\s*\)$/i)
    if (!match) return ""
    var parts = match[1].split(",")
    if (parts.length !== 4) return ""
    var values = []
    for (var i = 0; i < 4; ++i) {
        var number = Number(String(parts[i]).trim())
        if (!isFinite(number)) return ""
        values.push(number)
    }
    if (values[0] < 0 || values[0] > 1 || values[2] < 0 || values[2] > 1) return ""
    var formatted = []
    for (var j = 0; j < 4; ++j) formatted.push(String(Math.round(values[j] * 1000) / 1000))
    return "cubic-bezier(" + formatted.join(", ") + ")"
}

function normalizeSavedColor(value, fallback) {
    if (typeof value === "string") {
        var text = value.trim()
        // Canonicalize persisted colors so semantically identical hex values
        // do not spuriously mark a theme as Changed or prevent palette matching.
        if (/^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(text))
            return text.toLowerCase()
        if (text.toLowerCase() === "transparent")
            return "transparent"
        return fallback
    }
    if (value && typeof value === "object" && value.valid === true) {
        var channels = [value.a, value.r, value.g, value.b]
        for (var i = 0; i < channels.length; ++i) {
            if (typeof channels[i] !== "number" || !isFinite(channels[i])) return fallback
        }
        function hexByte(component) {
            var n = Math.max(0, Math.min(255, Math.round(component * 255)))
            return (n < 16 ? "0" : "") + n.toString(16)
        }
        return "#" + hexByte(value.a) + hexByte(value.r) + hexByte(value.g) + hexByte(value.b)
    }
    return fallback
}

// Normalize persisted custom theme palettes. Older JSON snapshots may contain
// QColor objects, and palettes created before newer color controls existed may
// omit keys that current widgets consume. Convert known colors to canonical
// ARGB/RGB strings, fill newly introduced keys from the current default theme,
// and retain any extra valid color keys for forward compatibility.
function normalizeCustomThemes(customThemes, fallbackPalette) {
    var result = {}
    if (!customThemes || typeof customThemes !== "object" || Array.isArray(customThemes))
        return result

    var fallback = fallbackPalette && typeof fallbackPalette === "object" ? fallbackPalette : {}
    for (var themeName in customThemes) {
        if (!Object.prototype.hasOwnProperty.call(customThemes, themeName)) continue
        var savedPalette = customThemes[themeName]
        if (!savedPalette || typeof savedPalette !== "object" || Array.isArray(savedPalette)) continue

        var normalized = {}
        for (var fallbackKey in fallback) {
            if (!Object.prototype.hasOwnProperty.call(fallback, fallbackKey)) continue
            var fallbackColor = normalizeSavedColor(fallback[fallbackKey], "#ffffff")
            // Older custom palettes predate the individual Top Apps bar colors.
            // Preserve their original accent/RAM identity instead of injecting
            // the built-in theme's colors into an otherwise custom palette.
            if (savedPalette[fallbackKey] === undefined) {
                if (/^cpu[1-8]Track$/.test(fallbackKey) && savedPalette.metricTrack !== undefined)
                    fallbackColor = normalizeSavedColor(savedPalette.metricTrack, fallbackColor)
                else if (fallbackKey === "topAppsCpuBarColor" && savedPalette.accent !== undefined)
                    fallbackColor = normalizeSavedColor(savedPalette.accent, fallbackColor)
                else if (fallbackKey === "topAppsRamBarColor" && savedPalette.ram !== undefined)
                    fallbackColor = normalizeSavedColor(savedPalette.ram, fallbackColor)
                else if ((fallbackKey === "topAppsCpuBarTrackColor" || fallbackKey === "topAppsRamBarTrackColor")
                        && (savedPalette.topAppsBarTrackColor !== undefined || savedPalette.metricTrack !== undefined))
                    fallbackColor = normalizeSavedColor(savedPalette.topAppsBarTrackColor !== undefined ? savedPalette.topAppsBarTrackColor : savedPalette.metricTrack, fallbackColor)
            }
            setOwn(normalized, fallbackKey, normalizeSavedColor(savedPalette[fallbackKey], fallbackColor))
        }
        for (var savedKey in savedPalette) {
            if (!Object.prototype.hasOwnProperty.call(savedPalette, savedKey) || normalized[savedKey] !== undefined) continue
            var extraColor = normalizeSavedColor(savedPalette[savedKey], null)
            if (extraColor !== null) setOwn(normalized, savedKey, extraColor)
        }
        setOwn(result, String(themeName), normalized)
    }
    return result
}

function migrateLegacyTopAppsMap(source) {
    if (!source || typeof source !== "object") return source
    var result = source
    if (result.topApps !== undefined) {
        if (result.topAppsCpu === undefined) result.topAppsCpu = result.topApps
        if (result.topAppsRam === undefined) result.topAppsRam = result.topApps
        delete result.topApps
    }
    return result
}

function splitLegacyTopAppsGeometry(geometry) {
    var x = Number(geometry[0]) || 0
    var y = Number(geometry[1]) || 0
    var width = Math.max(1, Number(geometry[2]) || 315)
    var totalHeight = Math.max(7, Number(geometry[3]) || 198)
    var gap = 5
    var sectionHeight = Math.max(1, Math.floor((totalHeight - gap) / 2))
    return [[x, y, width, sectionHeight], [x, y + sectionHeight + gap, width, sectionHeight]]
}

function normalizeProfileScale(p, key, isSparse) {
    if (p[key] === undefined || p[key] === null || !isFinite(Number(p[key]))) {
        if (isSparse) delete p[key]
        else p[key] = 100
        return
    }
    p[key] = Math.max(75, Math.min(150, Math.round(Number(p[key]))))
}

function normalizeProfileCornerScale(p, isSparse) {
    if (p.cornerRadiusScale === undefined || p.cornerRadiusScale === null || !isFinite(Number(p.cornerRadiusScale))) {
        if (isSparse) delete p.cornerRadiusScale
        else p.cornerRadiusScale = 100
        return
    }
    p.cornerRadiusScale = Math.max(50, Math.min(150, Math.round(Number(p.cornerRadiusScale))))
}

function normalizeProfileBorderToggle(p, key, isSparse) {
    if (p[key] === undefined || p[key] === null) {
        if (isSparse) delete p[key]
        else p[key] = true
        return
    }
    p[key] = p[key] !== false
}

function normalizeTextStyleOutlineSettings(source, isSparse) {
    var result = ({})
    var input = source && typeof source === "object" && !Array.isArray(source) ? source : ({})
    var names = Object.keys(input)
    for (var i = 0; i < names.length; ++i) {
        var role = String(names[i] || "")
        if (!/^[A-Za-z][A-Za-z0-9_]{0,127}$/.test(role)) continue
        var entry = input[role]
        if (!entry || typeof entry !== "object" || Array.isArray(entry)) continue
        var normalized = ({})
        if (entry.enabled !== undefined) normalized.enabled = entry.enabled === true
        else if (!isSparse) normalized.enabled = false
        if (entry.color !== undefined) normalized.color = normalizeSavedColor(entry.color, "#000000")
        else if (!isSparse) normalized.color = "#000000"
        if (entry.width !== undefined) {
            var width = Number(entry.width)
            normalized.width = isFinite(width) ? Math.max(0, Math.min(4, Math.round(width))) : 1
        } else if (!isSparse) normalized.width = 1
        if (Object.keys(normalized).length > 0)
            Object.defineProperty(result, role, { value: normalized, enumerable: true, configurable: true, writable: true })
    }
    return result
}

function migrateLegacyPlayerTextOutlineSettings(profile, normalizedMap, isSparse) {
    if (!profile || !normalizedMap || normalizedMap.playerMetaFont !== undefined) return normalizedMap
    var hasLegacy = profile.playerTextOutlineEnabled !== undefined
        || profile.playerTextOutlineColor !== undefined
        || profile.playerTextOutlineWidth !== undefined
    if (!hasLegacy) return normalizedMap
    var entry = ({})
    if (profile.playerTextOutlineEnabled !== undefined) entry.enabled = profile.playerTextOutlineEnabled === true
    else if (!isSparse) entry.enabled = false
    if (profile.playerTextOutlineColor !== undefined) entry.color = normalizeSavedColor(profile.playerTextOutlineColor, "#000000")
    else if (!isSparse) entry.color = "#000000"
    if (profile.playerTextOutlineWidth !== undefined) {
        var width = Number(profile.playerTextOutlineWidth)
        entry.width = isFinite(width) ? Math.max(0, Math.min(4, Math.round(width))) : 1
    } else if (!isSparse) entry.width = 1
    if (Object.keys(entry).length > 0)
        Object.defineProperty(normalizedMap, "playerMetaFont", { value: entry, enumerable: true, configurable: true, writable: true })
    return normalizedMap
}


function normalizeLauncherEntranceSettings(p, isSparse) {
    var allowedStyles = ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
    var style = p.launcherEntranceStyle === undefined || p.launcherEntranceStyle === null
        ? "" : String(p.launcherEntranceStyle)

    // Migrate the earlier custom entrance controls to the exact transition
    // model used by Dashboard. Direction is folded into the slide style;
    // combinations involving scale have no Dashboard equivalent and become
    // the closest simple fade/slide transition.
    var legacyDirection = String(p.launcherEntranceDirection || "right")
    var legacySlideStyle = legacyDirection === "left" ? "slideLeft"
        : (legacyDirection === "up" ? "slideUp"
            : (legacyDirection === "down" ? "slideDown" : "slideRight"))
    if (style === "slide" || style === "scale-slide" || style === "fade-slide") style = legacySlideStyle
    else if (style === "scale" || style === "fade-scale") style = "fade"
    else if (style === "fade-scale-slide") style = "auto"

    if (allowedStyles.indexOf(style) >= 0) {
        p.launcherEntranceStyle = style
    } else if (isSparse) {
        delete p.launcherEntranceStyle
    } else {
        p.launcherEntranceStyle = "auto"
    }

    // These fields belonged only to the removed bespoke transform animation.
    delete p.launcherEntranceDirection
    delete p.launcherEntranceDistance
    delete p.launcherEntranceScale

    var duration = Number(p.animationLauncherEntranceDuration)
    if (p.animationLauncherEntranceDuration === undefined || p.animationLauncherEntranceDuration === null || !isFinite(duration)) {
        if (isSparse) delete p.animationLauncherEntranceDuration
        else p.animationLauncherEntranceDuration = 300
    } else {
        p.animationLauncherEntranceDuration = Math.max(0, Math.min(5000, Math.round(duration)))
    }
}

function normalizePowerWindowVisibilitySettings(p, isSparse) {
    var allowedStyles = ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
    // Legacy Dashboard-to-Power-Window animation migration is versioned at
    // the stored-document level in SettingsProfiles/SettingsApply. Do not infer
    // it here: sparse profiles on the current schema may intentionally override
    // Dashboard while inheriting the independent Power Window default.

    var style = p.animationPowerWindowVisibilityStyle
    if (style === undefined || style === null || allowedStyles.indexOf(String(style)) < 0) {
        if (isSparse) delete p.animationPowerWindowVisibilityStyle
        else p.animationPowerWindowVisibilityStyle = String(SettingsDefaults.value("animationPowerWindowVisibilityStyle") || "auto")
    } else {
        p.animationPowerWindowVisibilityStyle = String(style)
    }

    var profile = p.animationPowerWindowVisibilityProfile
    if (profile === undefined || profile === null) {
        if (isSparse) delete p.animationPowerWindowVisibilityProfile
        else p.animationPowerWindowVisibilityProfile = String(SettingsDefaults.value("animationPowerWindowVisibilityProfile") || "ease-out")
    } else {
        var normalizedProfile = normalizeAnimationProfileValue(profile)
        if (normalizedProfile !== "") p.animationPowerWindowVisibilityProfile = normalizedProfile
        else if (isSparse) delete p.animationPowerWindowVisibilityProfile
        else p.animationPowerWindowVisibilityProfile = String(SettingsDefaults.value("animationPowerWindowVisibilityProfile") || "ease-out")
    }

    var duration = Number(p.animationPowerWindowVisibilityDuration)
    if (p.animationPowerWindowVisibilityDuration === undefined || p.animationPowerWindowVisibilityDuration === null || !isFinite(duration)) {
        if (isSparse) delete p.animationPowerWindowVisibilityDuration
        else p.animationPowerWindowVisibilityDuration = Number(SettingsDefaults.value("animationPowerWindowVisibilityDuration")) || 300
    } else {
        p.animationPowerWindowVisibilityDuration = Math.max(0, Math.min(5000, Math.round(duration)))
    }

    // v1986 briefly introduced per-button animation controls by mistake. They
    // are intentionally discarded; the supported controls animate the window.
    delete p.powerWindowButtonAnimationStyle
    delete p.powerWindowButtonAnimationProfile
    delete p.powerWindowButtonAnimationDuration
    delete p.powerWindowButtonAnimationStagger
}


function normalizePowerWindowIconSettings(profile, isSparse) {
    var roles = [
        { name: "Lock", icon: "󰌾" },
        { name: "Suspend", icon: "󰤄" },
        { name: "Hibernate", icon: "󰒲" },
        { name: "Reboot", icon: "󰜉" },
        { name: "Poweroff", icon: "󰐥" }
    ]
    for (var i = 0; i < roles.length; ++i) {
        var prefix = "powerWindow" + roles[i].name + "Icon"
        if (profile[prefix] !== undefined) {
            if (typeof profile[prefix] === "string") {
                var glyph = profile[prefix].replace(/[\r\n\t]/g, " ").trim().slice(0, 32)
                profile[prefix] = glyph || roles[i].icon
            } else if (isSparse) delete profile[prefix]
            else profile[prefix] = roles[i].icon
        } else if (!isSparse) profile[prefix] = roles[i].icon

        var sizeKey = prefix + "Size"
        if (profile[sizeKey] !== undefined) {
            var size = Number(profile[sizeKey])
            if (isFinite(size)) profile[sizeKey] = Math.max(8, Math.min(48, Math.round(size)))
            else if (isSparse) delete profile[sizeKey]
            else profile[sizeKey] = 25
        } else if (!isSparse) profile[sizeKey] = 25

        var colorKey = prefix + "Color"
        if (profile[colorKey] !== undefined) {
            var rawColor = typeof profile[colorKey] === "string" ? profile[colorKey].trim() : null
            if (rawColor === "") profile[colorKey] = ""
            else {
                var color = normalizeSavedColor(rawColor, isSparse ? null : "")
                if (color === null) delete profile[colorKey]
                else profile[colorKey] = color
            }
        } else if (!isSparse) profile[colorKey] = ""

        var xKey = prefix + "X"
        if (profile[xKey] !== undefined) {
            var offsetX = Number(profile[xKey])
            if (isFinite(offsetX)) profile[xKey] = Math.round(offsetX)
            else if (isSparse) delete profile[xKey]
            else profile[xKey] = 0
        } else if (!isSparse) profile[xKey] = 0

        var yKey = prefix + "Y"
        if (profile[yKey] !== undefined) {
            var offsetY = Number(profile[yKey])
            if (isFinite(offsetY)) profile[yKey] = Math.round(offsetY)
            else if (isSparse) delete profile[yKey]
            else profile[yKey] = 0
        } else if (!isSparse) profile[yKey] = 0

        var enabledKey = prefix + "Enabled"
        if (profile[enabledKey] !== undefined) {
            if (typeof profile[enabledKey] !== "boolean") {
                if (isSparse) delete profile[enabledKey]
                else profile[enabledKey] = true
            }
        } else if (!isSparse) profile[enabledKey] = true
    }
}

function normalizeCavaOutlineSettings(profile, isSparse) {
    var legacyTransparent = false
    if (profile.cavaBarOutlineColor !== undefined) {
        var rawColor = String(profile.cavaBarOutlineColor === null ? "" : profile.cavaBarOutlineColor).trim()
        if (rawColor.toLowerCase() === "transparent") {
            // Older profiles used the color name to hide the outline. Migrate
            // that intent to the new width=0 contract without changing visuals.
            profile.cavaBarOutlineColor = SettingsDefaults.value("cavaBarOutlineColor")
            profile.cavaBarOutlineWidth = 0
            legacyTransparent = true
        } else {
            var colorDigits = rawColor.charAt(0) === "#" ? rawColor.slice(1) : rawColor
            if (/^(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(colorDigits)) {
                profile.cavaBarOutlineColor = "#" + colorDigits.toLowerCase()
            } else if (isSparse) {
                delete profile.cavaBarOutlineColor
            } else {
                profile.cavaBarOutlineColor = SettingsDefaults.value("cavaBarOutlineColor")
            }
        }
    }

    if (legacyTransparent) return
    if (profile.cavaBarOutlineWidth === undefined) {
        if (!isSparse) profile.cavaBarOutlineWidth = SettingsDefaults.value("cavaBarOutlineWidth")
        return
    }
    var width = Number(profile.cavaBarOutlineWidth)
    if (isFinite(width)) {
        profile.cavaBarOutlineWidth = Math.max(0, Math.min(4, Math.round(width)))
    } else if (isSparse) {
        delete profile.cavaBarOutlineWidth
    } else {
        profile.cavaBarOutlineWidth = SettingsDefaults.value("cavaBarOutlineWidth")
    }
}

function normalizeProfile(profile, isSparse) {
    if (!profile || typeof profile !== "object" || Array.isArray(profile)) return null
    var p = JSON.parse(JSON.stringify(profile))

    if (p.barSettings !== undefined) {
        var normalizedBarSettings = BarSettings.normalize(p.barSettings)
        if (isSparse) {
            var sourceBarSettings = p.barSettings && typeof p.barSettings === "object" ? p.barSettings : ({})
            var sparseBarSettings = {}
            Object.keys(BarSettings.DEFAULTS).forEach(function(key) {
                if (sourceBarSettings[key] !== undefined
                        && !BarSettings.isDefaultValue(key, normalizedBarSettings[key]))
                    sparseBarSettings[key] = normalizedBarSettings[key]
            })
            if (Object.keys(sparseBarSettings).length > 0) p.barSettings = sparseBarSettings
            else delete p.barSettings
        } else {
            p.barSettings = normalizedBarSettings
        }
    } else if (!isSparse) {
        p.barSettings = BarSettings.defaults()
    }

    // OSD entrance and exit directions are independent per presentation.
    var osdTransitionPrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
    var osdTransitionStyles = ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
    for (var oti = 0; oti < osdTransitionPrefixes.length; ++oti) {
        var transitionPrefix = osdTransitionPrefixes[oti]
        var transitionSuffixes = ["ShowAnimationStyle", "HideAnimationStyle"]
        transitionSuffixes.forEach(function(suffix) {
            var transitionKey = transitionPrefix + suffix
            if (p[transitionKey] !== undefined) {
                var transitionStyle = String(p[transitionKey])
                if (osdTransitionStyles.indexOf(transitionStyle) >= 0) p[transitionKey] = transitionStyle
                else if (isSparse) delete p[transitionKey]
                else p[transitionKey] = "fade"
            } else if (!isSparse) p[transitionKey] = "fade"
        })
    }

    // v1858: outline settings are owned by the shared text-style primitive and
    // stored per style role. Older Player-only fields migrate into playerMetaFont.
    p.textStyleOutlineSettings = normalizeTextStyleOutlineSettings(p.textStyleOutlineSettings, !!isSparse)
    p.textStyleOutlineSettings = migrateLegacyPlayerTextOutlineSettings(p, p.textStyleOutlineSettings, !!isSparse)

    // New global scales must not leak from the previously active profile when
    // loading an older full snapshot. Sparse profiles omit absent keys and
    // inherit the active profile baseline instead.
    normalizeProfileScale(p, "uiScale", !!isSparse)
    normalizeProfileScale(p, "fontScale", !!isSparse)
    normalizeProfileScale(p, "settingsUiScale", !!isSparse)
    normalizeProfileScale(p, "settingsFontScale", !!isSparse)
    normalizeProfileCornerScale(p, !!isSparse)
    normalizeProfileBorderToggle(p, "buttonBordersEnabled", !!isSparse)
    normalizeProfileBorderToggle(p, "inputBordersEnabled", !!isSparse)
    normalizeProfileBorderToggle(p, "popupBordersEnabled", !!isSparse)
    normalizeProfileBorderToggle(p, "cardBordersEnabled", !!isSparse)
    if (p.networkPersistTotalsAcrossReboots !== undefined) {
        if (typeof p.networkPersistTotalsAcrossReboots !== "boolean") {
            if (isSparse) delete p.networkPersistTotalsAcrossReboots
            else p.networkPersistTotalsAcrossReboots = false
        }
    } else if (!isSparse) {
        p.networkPersistTotalsAcrossReboots = false
    }
    if (p.settingsDescriptionIcon !== undefined) {
        var descriptionIcon = String(p.settingsDescriptionIcon).replace(/[\r\n\t]/g, " ").slice(0, 32).trim()
        if (descriptionIcon.length > 0) p.settingsDescriptionIcon = descriptionIcon
        else if (isSparse) delete p.settingsDescriptionIcon
        else p.settingsDescriptionIcon = ""
    } else if (!isSparse) {
        p.settingsDescriptionIcon = ""
    }
    if (p.settingsDescriptionIconSize !== undefined) {
        var descriptionIconSize = Number(p.settingsDescriptionIconSize)
        if (isFinite(descriptionIconSize)) p.settingsDescriptionIconSize = Math.max(6, Math.min(16, Math.round(descriptionIconSize)))
        else if (isSparse) delete p.settingsDescriptionIconSize
        else p.settingsDescriptionIconSize = 10
    } else if (!isSparse) {
        p.settingsDescriptionIconSize = 10
    }
    if (p.settingsDescriptionIconColor !== undefined) {
        var descriptionIconColor = String(p.settingsDescriptionIconColor || "").trim()
        p.settingsDescriptionIconColor = descriptionIconColor === "" || /^#[0-9a-fA-F]{6}$/.test(descriptionIconColor)
            || /^#[0-9a-fA-F]{8}$/.test(descriptionIconColor) ? descriptionIconColor : ""
    } else if (!isSparse) {
        p.settingsDescriptionIconColor = ""
    }
    ["settingsDescriptionIconX", "settingsDescriptionIconY"].forEach(function(key) {
        if (p[key] !== undefined) {
            var offset = Number(p[key])
            if (isFinite(offset)) p[key] = Math.max(-20, Math.min(20, Math.round(offset)))
            else if (isSparse) delete p[key]
            else p[key] = 0
        } else if (!isSparse) {
            p[key] = 0
        }
    })
    var activeTabStyles = ["border_text", "border", "background", "text", "underline"]
    var legacyActiveTabStyle = p.settingsActiveTabStyle === undefined ? "" : String(p.settingsActiveTabStyle)
    if (p.settingsSidebarActiveTabStyle === undefined && legacyActiveTabStyle !== "") {
        // The previous single selector applied to both navigation levels. Keep
        // the user's choice on the sidebar; horizontal subtabs now have a
        // separate default so a text-only sidebar does not make the top row odd.
        p.settingsSidebarActiveTabStyle = legacyActiveTabStyle === "border" ? "border_text" : legacyActiveTabStyle
    }
    if (p.settingsSidebarActiveTabStyle === undefined
            || activeTabStyles.indexOf(String(p.settingsSidebarActiveTabStyle)) < 0) {
        if (isSparse) delete p.settingsSidebarActiveTabStyle
        else p.settingsSidebarActiveTabStyle = "border_text"
    }
    if (p.settingsSubTabActiveTabStyle === undefined
            || activeTabStyles.indexOf(String(p.settingsSubTabActiveTabStyle)) < 0) {
        if (isSparse) delete p.settingsSubTabActiveTabStyle
        else p.settingsSubTabActiveTabStyle = "border_text"
    }
    var legacyBackgroundOpacity = p.settingsActiveTabBackgroundOpacity
    if (p.settingsActiveTabColor === undefined) {
        if (isSparse) delete p.settingsActiveTabColor
        else p.settingsActiveTabColor = ""
    } else {
        var activeTabColor = String(p.settingsActiveTabColor || "")
        var legacyColorIsRgb = /^#[0-9a-fA-F]{6}$/.test(activeTabColor)
        var activeTabColorIsArgb = /^#[0-9a-fA-F]{8}$/.test(activeTabColor)
        // Older profiles stored RGB and background opacity separately. Fold
        // that opacity into the leading AA byte so the profile now has one color.
        if (legacyColorIsRgb && legacyBackgroundOpacity !== undefined) {
            var legacyOpacity = Number(legacyBackgroundOpacity)
            if (isFinite(legacyOpacity)) {
                var alphaByte = Math.round(Math.max(0, Math.min(100, legacyOpacity)) * 255 / 100)
                var alphaHex = alphaByte.toString(16).padStart(2, "0").toUpperCase()
                activeTabColor = "#" + alphaHex + activeTabColor.slice(1).toUpperCase()
                activeTabColorIsArgb = true
            }
        }
        p.settingsActiveTabColor = activeTabColor === "" || legacyColorIsRgb || activeTabColorIsArgb
            ? activeTabColor : ""
    }
    // Preserve a non-default legacy opacity even when the old profile followed
    // its theme accent. Freeze that profile's accent into one ARGB override for
    // this one-time migration; the "Цвет темы" action can restore live theme-following.
    if (String(p.settingsActiveTabColor || "") === "" && legacyBackgroundOpacity !== undefined) {
        var inheritedLegacyOpacity = Number(legacyBackgroundOpacity)
        if (isFinite(inheritedLegacyOpacity)) {
            inheritedLegacyOpacity = Math.max(0, Math.min(100, Math.round(inheritedLegacyOpacity)))
            if (inheritedLegacyOpacity !== 18) {
                var legacyThemeAccent = p.colors && p.colors.accent !== undefined
                    ? String(p.colors.accent) : String(SettingsDefaults.value("accent"))
                if (/^#[0-9a-fA-F]{6}$/.test(legacyThemeAccent) || /^#[0-9a-fA-F]{8}$/.test(legacyThemeAccent)) {
                    var legacyThemeRgb = legacyThemeAccent.slice(-6)
                    var inheritedAlphaByte = Math.round(inheritedLegacyOpacity * 255 / 100)
                    var inheritedAlphaHex = inheritedAlphaByte.toString(16).padStart(2, "0").toUpperCase()
                    p.settingsActiveTabColor = "#" + inheritedAlphaHex + legacyThemeRgb.toUpperCase()
                }
            }
        }
    }
    // The legacy field is no longer part of the profile contract. An empty
    // custom color follows the current theme and keeps the familiar 18% fill.
    if (Object.prototype.hasOwnProperty.call(p, "settingsActiveTabBackgroundOpacity"))
        delete p.settingsActiveTabBackgroundOpacity
    if (Object.prototype.hasOwnProperty.call(p, "settingsActiveTabStyle"))
        delete p.settingsActiveTabStyle
    normalizeLauncherEntranceSettings(p, !!isSparse)
    normalizePowerWindowVisibilitySettings(p, !!isSparse)
    normalizePowerWindowIconSettings(p, !!isSparse)
    normalizeCavaOutlineSettings(p, !!isSparse)

    p.modules = migrateLegacyTopAppsMap(p.modules)
    p.moduleFrames = migrateLegacyTopAppsMap(p.moduleFrames)
    p.moduleBackgrounds = migrateLegacyTopAppsMap(p.moduleBackgrounds)
    p.moduleMonitors = migrateLegacyTopAppsMap(p.moduleMonitors)
    if (p.geometry && p.geometry.topApps && p.geometry.topApps.length === 4) {
        var splitTopApps = splitLegacyTopAppsGeometry(p.geometry.topApps)
        if (!p.geometry.topAppsCpu) p.geometry.topAppsCpu = splitTopApps[0]
        if (!p.geometry.topAppsRam) p.geometry.topAppsRam = splitTopApps[1]
        delete p.geometry.topApps
    }

    // Timer preset arrays were previously saved as `timerPresets`. Convert
    // the profile field before completing legacy snapshots with new defaults,
    // otherwise the newly added `timerPresetDefaults` array masks user values.
    var presetSource = Array.isArray(p.timerPresetDefaults) ? p.timerPresetDefaults : p.timerPresets
    if (Array.isArray(presetSource)) {
        var normalizedPresets = []
        for (var presetIndex = 0; presetIndex < presetSource.length; ++presetIndex) {
            var presetValue = Number(presetSource[presetIndex])
            if (isFinite(presetValue)) normalizedPresets.push(Math.max(0, Math.round(presetValue)))
        }
        p.timerPresetDefaults = normalizedPresets
    }
    delete p.timerPresets

    // Older full profiles had timer-left positions and no explicit icon-order
    // field. Match the root-settings migration before default completion adds
    // the modern `alarm-left` value and suppresses the legacy position swap.
    if (!isSparse && p.timerIconOrder === undefined) {
        var legacyTimerX = Number(p.timerIconX)
        var legacyAlarmX = Number(p.timerAlarmIconX)
        if (p.timerIconX !== undefined && p.timerAlarmIconX !== undefined
                && isFinite(legacyTimerX) && isFinite(legacyAlarmX)) {
            p.timerIconX = legacyAlarmX
            p.timerAlarmIconX = legacyTimerX
        }
        p.timerIconOrder = "alarm-left"
    }

    // v408 moved the untouched default Mopidy surface downward to prevent
    // overlap with Networks. Legacy full profiles need the same one-time
    // migration as the root geometry; sparse profiles may contain intentional
    // user-selected coordinates and therefore remain unchanged.
    if (!isSparse && p.geometry && p.geometry.mopidy && p.geometry.mopidy.length === 4
            && Number(p.geometry.mopidy[0]) === 330
            && Number(p.geometry.mopidy[1]) === 730
            && Number(p.geometry.mopidy[2]) === 300
            && Number(p.geometry.mopidy[3]) === 150) {
        p.geometry.mopidy = [330, 865, 300, 150]
    }

    // Migrate old separate finished-image margins to the current shared field.
    if (p.timerFinishedImageMargin === undefined) {
        var oldMargin = p.timerFinishedImageTopMargin !== undefined
            ? Number(p.timerFinishedImageTopMargin)
            : (p.timerFinishedImageBottomMargin !== undefined ? Number(p.timerFinishedImageBottomMargin) : NaN)
        if (isFinite(oldMargin)) p.timerFinishedImageMargin = Math.max(0, Math.min(100, Math.round(oldMargin)))
    }
    delete p.timerFinishedImageTopMargin
    delete p.timerFinishedImageBottomMargin

    // The finished-image title now uses the shared five-field text style.
    // Older profiles retain their dynamic timer-color/custom-color behavior.
    if (p.timerFinishedTitleTextColor === undefined) {
        if (p.timerFinishedTitleUsesTimerColor === false)
            p.timerFinishedTitleTextColor = normalizeSavedColor(p.timerFinishedTitleColor, "#ffffff")
        else if (!isSparse)
            p.timerFinishedTitleTextColor = ""
    } else {
        p.timerFinishedTitleTextColor = normalizeSavedColor(p.timerFinishedTitleTextColor, "")
        // Some older profiles already contain the shared-style field with its
        // empty default while still using the legacy custom-color flag.
        if (p.timerFinishedTitleTextColor.trim().length === 0 && p.timerFinishedTitleUsesTimerColor === false)
            p.timerFinishedTitleTextColor = normalizeSavedColor(p.timerFinishedTitleColor, "#ffffff")
        // The resolved shared-style color is authoritative after migration.
        p.timerFinishedTitleUsesTimerColor = p.timerFinishedTitleTextColor.trim().length === 0
        if (!p.timerFinishedTitleUsesTimerColor)
            p.timerFinishedTitleColor = p.timerFinishedTitleTextColor
    }
    var timerFinishedTitleOffsets = ["timerFinishedTitleTextX", "timerFinishedTitleTextY"]
    for (var tfto = 0; tfto < timerFinishedTitleOffsets.length; ++tfto) {
        var timerFinishedTitleOffsetKey = timerFinishedTitleOffsets[tfto]
        if (p[timerFinishedTitleOffsetKey] !== undefined) {
            var timerFinishedTitleOffset = Number(p[timerFinishedTitleOffsetKey])
            if (isFinite(timerFinishedTitleOffset)) p[timerFinishedTitleOffsetKey] = Math.max(-100, Math.min(100, Math.round(timerFinishedTitleOffset)))
            else if (isSparse) delete p[timerFinishedTitleOffsetKey]
            else p[timerFinishedTitleOffsetKey] = 0
        } else if (!isSparse) p[timerFinishedTitleOffsetKey] = 0
    }

    // Migrate the old one-size-fits-all Player icon size only by dropping it;
    // current Player controls have independent size settings.
    delete p.playerControlIconSize

    // v1857: metadata text outlines gain a configurable thickness. Legacy
    // full profiles receive the historical one-pixel appearance; sparse layers
    // omit the key so inheritance from their parent profile is preserved.
    if (p.playerTextOutlineWidth !== undefined) {
        var playerTextOutlineWidth = Number(p.playerTextOutlineWidth)
        if (isFinite(playerTextOutlineWidth))
            p.playerTextOutlineWidth = Math.max(0, Math.min(4, Math.round(playerTextOutlineWidth)))
        else if (isSparse)
            delete p.playerTextOutlineWidth
        else
            p.playerTextOutlineWidth = 1
    } else if (!isSparse) {
        p.playerTextOutlineWidth = 1
    }

    // v1851: the dedicated Player time right-padding setting is now represented
    // by playerTimeX. Fold its old value into X before removing the obsolete key.
    if (Object.prototype.hasOwnProperty.call(p, "playerTimeRightPadding")) {
        var legacyTimePadding = Number(p.playerTimeRightPadding)
        var legacyTimeX = p.playerTimeX === undefined ? 0 : Number(p.playerTimeX)
        if (isFinite(legacyTimePadding) && isFinite(legacyTimeX))
            p.playerTimeX = Math.max(-100, Math.min(100, Math.round(legacyTimeX - legacyTimePadding)))
        delete p.playerTimeRightPadding
    }

    // Player text roles now have independent color and X/Y offsets. Empty colors
    // intentionally inherit the theme text color; sparse profiles keep inheritance.
    var playerIconRoles = ["playerPlayingIcon", "playerPausedIcon", "playerNextIcon"]
    for (var pir = 0; pir < playerIconRoles.length; ++pir) {
        var playerIconRole = playerIconRoles[pir]
        var playerIconColorKey = playerIconRole + "Color"
        if (p[playerIconColorKey] !== undefined) p[playerIconColorKey] = normalizeSavedColor(p[playerIconColorKey], "")
        else if (!isSparse) p[playerIconColorKey] = ""
        var playerIconOffsetKeys = [playerIconRole + "X", playerIconRole + "Y"]
        for (var pio = 0; pio < playerIconOffsetKeys.length; ++pio) {
            var playerIconOffsetKey = playerIconOffsetKeys[pio]
            if (p[playerIconOffsetKey] !== undefined) {
                var playerIconOffsetValue = Number(p[playerIconOffsetKey])
                if (isFinite(playerIconOffsetValue)) p[playerIconOffsetKey] = Math.max(-100, Math.min(100, Math.round(playerIconOffsetValue)))
                else if (isSparse) delete p[playerIconOffsetKey]
                else p[playerIconOffsetKey] = 0
            } else if (!isSparse) p[playerIconOffsetKey] = 0
        }
        var playerIconEnabledKey = playerIconRole + "Enabled"
        if (p[playerIconEnabledKey] !== undefined) p[playerIconEnabledKey] = p[playerIconEnabledKey] !== false
        else if (!isSparse) p[playerIconEnabledKey] = true
    }

    var playerTextRoles = ["playerSilence", "playerTime", "playerMeta"]
    for (var ptr = 0; ptr < playerTextRoles.length; ++ptr) {
        var playerRole = playerTextRoles[ptr]
        var colorKey = playerRole + "Color"
        if (p[colorKey] !== undefined) p[colorKey] = normalizeSavedColor(p[colorKey], "")
        else if (!isSparse) p[colorKey] = ""
        var xKey = playerRole + "X"
        var yKey = playerRole + "Y"
        var playerOffsetKeys = [xKey, yKey]
        for (var poi = 0; poi < playerOffsetKeys.length; ++poi) {
            var offsetKey = playerOffsetKeys[poi]
            if (p[offsetKey] !== undefined) {
                var offsetValue = Number(p[offsetKey])
                if (isFinite(offsetValue)) p[offsetKey] = Math.max(-100, Math.min(100, Math.round(offsetValue)))
                else if (isSparse) delete p[offsetKey]
                else p[offsetKey] = 0
            } else if (!isSparse) p[offsetKey] = 0
        }
    }

    // Expand the former shared Top Apps and Network styles into independent
    // text roles. Existing role overrides take precedence over legacy values.
    var legacyTextMappings = [
        { target: "topAppsCpuTitle", legacy: "topAppsHeaderTitle" },
        { target: "topAppsRamTitle", legacy: "topAppsHeaderTitle" },
        { target: "topAppsCpuSubtitle", legacy: "topAppsHeaderSubtitle" },
        { target: "topAppsRamSubtitle", legacy: "topAppsHeaderSubtitle" },
        { target: "topAppsProcessName", legacy: "topApps" },
        { target: "topAppsProcessValue", legacy: "topApps" },
    ]
    for (var ltm = 0; ltm < legacyTextMappings.length; ++ltm) {
        var mapping = legacyTextMappings[ltm]
        var roleSuffixes = ["Font", "FontSize", "Color", "X", "Y"]
        for (var lts = 0; lts < roleSuffixes.length; ++lts) {
            var modernKey = mapping.target + roleSuffixes[lts]
            var legacyKey = mapping.legacy + roleSuffixes[lts]
            if (p[modernKey] === undefined && p[legacyKey] !== undefined) {
                p[modernKey] = p[legacyKey]
            }
        }
    }

    // Network typography is now configured by complete direction rows. Fold
    // the former speed/total styles into one row style for both directions.
    // Prefer an actually customized legacy value; otherwise keep the former
    // primary speed defaults. Explicit modern row keys always win.
    var networkLegacySuffixes = ["Font", "FontSize", "Color", "X", "Y"]
    var networkLegacyValues = {}
    for (var nls = 0; nls < networkLegacySuffixes.length; ++nls) {
        var suffix = networkLegacySuffixes[nls]
        var speedValue = p["networkSpeed" + suffix]
        var totalValue = p["networkTotal" + suffix]
        var oldValue = p["networkValue" + suffix]
        var picked = undefined
        if (suffix === "Font") {
            if (String(speedValue || "").trim() !== "") picked = speedValue
            else if (String(totalValue || "").trim() !== "") picked = totalValue
            else if (String(p.networkFont || "").trim() !== "") picked = p.networkFont
        } else if (suffix === "FontSize") {
            if (speedValue !== undefined && Number(speedValue) !== 13) picked = speedValue
            else if (totalValue !== undefined && Number(totalValue) !== 12) picked = totalValue
            else if (speedValue !== undefined) picked = speedValue
            else if (oldValue !== undefined) picked = oldValue
        } else if (suffix === "Color") {
            if (String(speedValue || "").trim() !== "") picked = speedValue
            else if (String(totalValue || "").trim() !== "") picked = totalValue
            else if (oldValue !== undefined) picked = oldValue
        } else {
            if (speedValue !== undefined && Number(speedValue) !== 0) picked = speedValue
            else if (totalValue !== undefined && Number(totalValue) !== 0) picked = totalValue
            else if (oldValue !== undefined) picked = oldValue
            else if (speedValue !== undefined) picked = speedValue
            else if (totalValue !== undefined) picked = totalValue
        }
        networkLegacyValues[suffix] = picked
    }
    var networkRowRoles = ["networkUploadText", "networkDownloadText"]
    for (var nrr = 0; nrr < networkRowRoles.length; ++nrr) {
        var rowRole = networkRowRoles[nrr]
        for (var nrs = 0; nrs < networkLegacySuffixes.length; ++nrs) {
            var rowKey = rowRole + networkLegacySuffixes[nrs]
            if (p[rowKey] === undefined && networkLegacyValues[networkLegacySuffixes[nrs]] !== undefined)
                p[rowKey] = networkLegacyValues[networkLegacySuffixes[nrs]]
        }
    }
    // The split keys are read only as migration sources. New profile snapshots
    // carry the two row styles instead of retaining obsolete speed/total fields.
    var obsoleteNetworkTextKeys = [
        "networkValueFontSize", "networkValueColor", "networkValueX", "networkValueY",
        "networkSpeedFont", "networkSpeedFontSize", "networkSpeedColor", "networkSpeedX", "networkSpeedY",
        "networkTotalFont", "networkTotalFontSize", "networkTotalColor", "networkTotalX", "networkTotalY"
    ]
    for (var onk = 0; onk < obsoleteNetworkTextKeys.length; ++onk) delete p[obsoleteNetworkTextKeys[onk]]
    delete p.networkFont

    // Text-style colors and offsets. Empty colors deliberately preserve the
    // runtime's semantic fallbacks (CPU/RAM accent, Upload/Download row tint).
    var systemTextStyleRoles = ["topAppsCpuTitle", "topAppsCpuSubtitle", "topAppsRamTitle", "topAppsRamSubtitle", "topAppsProcessName", "topAppsProcessValue", "networkUploadText", "networkDownloadText"]
    for (var sts = 0; sts < systemTextStyleRoles.length; ++sts) {
        var systemRole = systemTextStyleRoles[sts]
        var systemColorKey = systemRole + "Color"
        if (p[systemColorKey] !== undefined) p[systemColorKey] = normalizeSavedColor(p[systemColorKey], "")
        else if (!isSparse) p[systemColorKey] = ""
        for (var sa = 0; sa < 2; ++sa) {
            var systemOffsetKey = systemRole + (sa === 0 ? "X" : "Y")
            if (p[systemOffsetKey] !== undefined) {
                var systemOffset = Number(p[systemOffsetKey])
                if (isFinite(systemOffset)) p[systemOffsetKey] = Math.max(-100, Math.min(100, Math.round(systemOffset)))
                else if (isSparse) delete p[systemOffsetKey]
                else p[systemOffsetKey] = 0
            } else if (!isSparse) p[systemOffsetKey] = 0
        }
    }
    var topAppsHeaderFonts = ["topAppsCpuTitleFont", "topAppsCpuSubtitleFont", "topAppsRamTitleFont", "topAppsRamSubtitleFont", "topAppsProcessNameFont", "topAppsProcessValueFont"]
    for (var th = 0; th < topAppsHeaderFonts.length; ++th) {
        var topAppsHeaderFontKey = topAppsHeaderFonts[th]
        if (p[topAppsHeaderFontKey] !== undefined) {
            if (typeof p[topAppsHeaderFontKey] === "string") p[topAppsHeaderFontKey] = p[topAppsHeaderFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
            else if (isSparse) delete p[topAppsHeaderFontKey]
            else p[topAppsHeaderFontKey] = ""
        } else if (!isSparse) p[topAppsHeaderFontKey] = ""
    }

    var networkTextFonts = ["networkUploadTextFont", "networkDownloadTextFont"]
    for (var ntf = 0; ntf < networkTextFonts.length; ++ntf) {
        var networkFontKey = networkTextFonts[ntf]
        if (p[networkFontKey] !== undefined) {
            if (typeof p[networkFontKey] === "string") p[networkFontKey] = p[networkFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
            else if (isSparse) delete p[networkFontKey]
            else p[networkFontKey] = ""
        } else if (!isSparse) p[networkFontKey] = ""
    }
    var networkTextSizes = ["networkUploadTextFontSize", "networkDownloadTextFontSize"]
    for (var nts = 0; nts < networkTextSizes.length; ++nts) {
        var networkSizeKey = networkTextSizes[nts]
        if (p[networkSizeKey] !== undefined) {
            var networkSizeValue = Number(p[networkSizeKey])
            if (isFinite(networkSizeValue)) p[networkSizeKey] = Math.max(8, Math.min(32, Math.round(networkSizeValue)))
            else if (isSparse) delete p[networkSizeKey]
            else p[networkSizeKey] = 13
        } else if (!isSparse) p[networkSizeKey] = 13
    }

    // v1872: Network Upload/Download Glyphs now use the complete shared
    // six-field icon style. Migrate the former shared size and independent Y
    // offsets into direction-specific settings, then stop emitting legacy keys.
    var legacyNetworkIconSize = p.networkIconSize
    var networkIconRoles = ["networkUpload", "networkDownload"]
    for (var nir = 0; nir < networkIconRoles.length; ++nir) {
        var networkIconRole = networkIconRoles[nir]
        var networkGlyphKey = networkIconRole + "Icon"
        var networkIconSizeKey = networkIconRole + "IconSize"
        var networkIconColorKey = networkIconRole + "IconColor"
        var networkIconXKey = networkIconRole + "IconX"
        var networkIconYKey = networkIconRole + "IconY"
        var networkIconEnabledKey = networkIconRole + "IconEnabled"
        var legacyNetworkIconYKey = networkIconRole + "IconOffsetY"

        if (p[networkIconSizeKey] === undefined) {
            if (legacyNetworkIconSize !== undefined) p[networkIconSizeKey] = legacyNetworkIconSize
            else if (!isSparse) p[networkIconSizeKey] = 16
        }
        if (p[networkIconSizeKey] !== undefined) {
            var networkIconSizeValue = Number(p[networkIconSizeKey])
            if (isFinite(networkIconSizeValue)) p[networkIconSizeKey] = Math.max(8, Math.min(40, Math.round(networkIconSizeValue)))
            else if (isSparse) delete p[networkIconSizeKey]
            else p[networkIconSizeKey] = 16
        }

        if (p[networkIconColorKey] !== undefined)
            p[networkIconColorKey] = normalizeSavedColor(p[networkIconColorKey], "")
        else if (!isSparse)
            p[networkIconColorKey] = ""

        if (p[networkIconXKey] !== undefined) {
            var networkIconXValue = Number(p[networkIconXKey])
            if (isFinite(networkIconXValue)) p[networkIconXKey] = Math.max(-24, Math.min(24, Math.round(networkIconXValue)))
            else if (isSparse) delete p[networkIconXKey]
            else p[networkIconXKey] = 0
        } else if (!isSparse) {
            p[networkIconXKey] = 0
        }

        if (p[networkIconYKey] === undefined && p[legacyNetworkIconYKey] !== undefined)
            p[networkIconYKey] = p[legacyNetworkIconYKey]
        if (p[networkIconYKey] !== undefined) {
            var networkIconYValue = Number(p[networkIconYKey])
            if (isFinite(networkIconYValue)) p[networkIconYKey] = Math.max(-24, Math.min(24, Math.round(networkIconYValue)))
            else if (isSparse) delete p[networkIconYKey]
            else p[networkIconYKey] = 0
        } else if (!isSparse) {
            p[networkIconYKey] = 0
        }

        if (p[networkIconEnabledKey] !== undefined)
            p[networkIconEnabledKey] = p[networkIconEnabledKey] === true
        else if (!isSparse)
            p[networkIconEnabledKey] = true

        if (p[networkGlyphKey] !== undefined && typeof p[networkGlyphKey] === "string")
            p[networkGlyphKey] = p[networkGlyphKey].replace(/[\r\n\t]/g, " ").slice(0, 32) || (networkIconRole === "networkUpload" ? "" : "")
    }
    delete p.networkIconSize
    delete p.networkUploadIconOffsetY
    delete p.networkDownloadIconOffsetY

    // Migrate the former shared Mopidy move-button switch when split values are absent.
    if (p.mopidyShowMoveUpIcon === undefined && p.mopidyShowMoveDownIcon === undefined && p.mopidyShowMoveButtons !== undefined) {
        p.mopidyShowMoveUpIcon = !!p.mopidyShowMoveButtons
        p.mopidyShowMoveDownIcon = !!p.mopidyShowMoveButtons
    }
    delete p.mopidyShowMoveButtons

    // Volume's previous "none" style becomes the shared "none" animation profile.
    // Keep the visual direction as fade so the style selector only represents fade/slide.
    var legacyVolumeAnimationStyle = p.animationVolumeStreamsVisibilityStyle !== undefined
        ? String(p.animationVolumeStreamsVisibilityStyle) : ""
    if (p.animationVolumeMorphProfile === undefined && legacyVolumeAnimationStyle === "none")
        p.animationVolumeMorphProfile = "none"
    if (legacyVolumeAnimationStyle === "none")
        p.animationVolumeStreamsVisibilityStyle = "fade"

    if (p.notificationsDoNotDisturb !== undefined) {
        if (typeof p.notificationsDoNotDisturb === "boolean") p.notificationsDoNotDisturb = p.notificationsDoNotDisturb
        else if (isSparse) delete p.notificationsDoNotDisturb
        else p.notificationsDoNotDisturb = false
    } else if (!isSparse) {
        p.notificationsDoNotDisturb = false
    }

    // Compact layout is selected independently for each OSD presentation.
    // The former global key cannot identify which presentation the user meant,
    // so discard it instead of enabling compact mode everywhere.
    var compactModePrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
    for (var cmp = 0; cmp < compactModePrefixes.length; ++cmp) {
        var compactModeKey = compactModePrefixes[cmp] + "CompactMode"
        if (p[compactModeKey] !== undefined) {
            if (typeof p[compactModeKey] !== "boolean") {
                if (isSparse) delete p[compactModeKey]
                else p[compactModeKey] = false
            }
        } else if (!isSparse) p[compactModeKey] = false
    }
    delete p.osdCompactMode

    // v6 splits the former shared notification integration toggle into independent OSD modes.
    // Preserve the old value only where a profile has no explicit per-mode choice.
    var legacyOsdIntegration = typeof p.osdIntegrateWithNotifications === "boolean"
        ? p.osdIntegrateWithNotifications : undefined
    var osdIntegrationPrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
    for (var oii = 0; oii < osdIntegrationPrefixes.length; ++oii) {
        var integrationKey = osdIntegrationPrefixes[oii] + "IntegrateWithNotifications"
        if (typeof p[integrationKey] === "boolean") continue
        if (legacyOsdIntegration !== undefined) p[integrationKey] = legacyOsdIntegration
        else if (isSparse) delete p[integrationKey]
        else p[integrationKey] = false
    }
    delete p.osdIntegrateWithNotifications

    // v1819 splits the former shared OSD timeout indicator into three
    // presentation-owned settings. The legacy shared values are copied to all
    // three only when a presentation has no explicit value of its own.
    var legacyOsdIndicator = {
        ShowTimeoutIndicator: p.osdShowTimeoutIndicator,
        TimeoutIndicatorColor: p.osdTimeoutIndicatorColor,
        TimeoutIndicatorStyle: p.osdTimeoutIndicatorStyle,
        TimeoutIndicatorDirection: p.osdTimeoutIndicatorDirection
    }
    var osdIndicatorPrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
    for (var oip = 0; oip < osdIndicatorPrefixes.length; ++oip) {
        var osdPrefix = osdIndicatorPrefixes[oip]
        for (var osk in legacyOsdIndicator) {
            if (!Object.prototype.hasOwnProperty.call(legacyOsdIndicator, osk)) continue
            var targetOsdKey = osdPrefix + osk
            if (p[targetOsdKey] === undefined && legacyOsdIndicator[osk] !== undefined)
                p[targetOsdKey] = legacyOsdIndicator[osk]
        }
        var showKey = osdPrefix + "ShowTimeoutIndicator"
        if (p[showKey] !== undefined) {
            if (typeof p[showKey] !== "boolean") {
                if (isSparse) delete p[showKey]
                else p[showKey] = false
            }
        } else if (!isSparse) p[showKey] = false

        var colorKey = osdPrefix + "TimeoutIndicatorColor"
        if (p[colorKey] !== undefined) {
            var osdColor = p[colorKey]
            if (typeof osdColor === "string" && osdColor.trim() === "") p[colorKey] = ""
            else {
                var normalizedOsdColor = normalizeSavedColor(osdColor, isSparse ? null : "")
                if (normalizedOsdColor === null && isSparse) delete p[colorKey]
                else p[colorKey] = normalizedOsdColor
            }
        } else if (!isSparse) p[colorKey] = ""

        var styleKey = osdPrefix + "TimeoutIndicatorStyle"
        if (p[styleKey] !== undefined) {
            var osdStyle = String(p[styleKey])
            if (osdStyle === "bar" || osdStyle === "border" || osdStyle === "background") p[styleKey] = osdStyle
            else if (isSparse) delete p[styleKey]
            else p[styleKey] = "bar"
        } else if (!isSparse) p[styleKey] = "bar"

        var directionKey = osdPrefix + "TimeoutIndicatorDirection"
        if (p[directionKey] !== undefined) {
            var osdDirection = String(p[directionKey])
            if (osdDirection === "clockwise" || osdDirection === "counterclockwise") p[directionKey] = osdDirection
            else if (isSparse) delete p[directionKey]
            else p[directionKey] = "clockwise"
        } else if (!isSparse) p[directionKey] = "clockwise"

        var backgroundModeKey = osdPrefix + "TimeoutBackgroundMode"
        if (p[backgroundModeKey] !== undefined) {
            var osdBackgroundMode = String(p[backgroundModeKey])
            if (osdBackgroundMode === "shrink" || osdBackgroundMode === "fade") p[backgroundModeKey] = osdBackgroundMode
            else if (isSparse) delete p[backgroundModeKey]
            else p[backgroundModeKey] = "fade"
        } else if (!isSparse) p[backgroundModeKey] = "fade"

        var backgroundDirectionKey = osdPrefix + "TimeoutBackgroundDirection"
        if (p[backgroundDirectionKey] !== undefined) {
            var osdBackgroundDirection = String(p[backgroundDirectionKey])
            if (["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(osdBackgroundDirection) >= 0)
                p[backgroundDirectionKey] = osdBackgroundDirection
            else if (isSparse) delete p[backgroundDirectionKey]
            else p[backgroundDirectionKey] = "left-to-right"
        } else if (!isSparse) p[backgroundDirectionKey] = "left-to-right"
    }
    delete p.osdShowTimeoutIndicator
    delete p.osdTimeoutIndicatorColor
    delete p.osdTimeoutIndicatorStyle
    delete p.osdTimeoutIndicatorDirection

    if (p.notificationsDndOsdEnabled !== undefined) {
        if (typeof p.notificationsDndOsdEnabled === "boolean") p.notificationsDndOsdEnabled = p.notificationsDndOsdEnabled
        else if (isSparse) delete p.notificationsDndOsdEnabled
        else p.notificationsDndOsdEnabled = true
    } else if (!isSparse) {
        p.notificationsDndOsdEnabled = true
    }

    if (p.notificationsDndOsdHideDelay !== undefined) {
        var notificationsDndOsdHideDelay = Number(p.notificationsDndOsdHideDelay)
        if (isFinite(notificationsDndOsdHideDelay)) p.notificationsDndOsdHideDelay = Math.max(500, Math.min(10000, Math.round(notificationsDndOsdHideDelay)))
        else if (isSparse) delete p.notificationsDndOsdHideDelay
        else p.notificationsDndOsdHideDelay = 1800
    } else if (!isSparse) {
        p.notificationsDndOsdHideDelay = 1800
    }

    if (p.notificationsDndOsdAnimationDuration !== undefined) {
        var notificationsDndOsdAnimationDuration = Number(p.notificationsDndOsdAnimationDuration)
        if (isFinite(notificationsDndOsdAnimationDuration)) p.notificationsDndOsdAnimationDuration = Math.max(0, Math.min(1500, Math.round(notificationsDndOsdAnimationDuration)))
        else if (isSparse) delete p.notificationsDndOsdAnimationDuration
        else p.notificationsDndOsdAnimationDuration = 180
    } else if (!isSparse) {
        p.notificationsDndOsdAnimationDuration = 180
    }

    if (p.animationNotificationsDndOsdMorphProfile === undefined && !isSparse)
        p.animationNotificationsDndOsdMorphProfile = "ease-in-out"

    // Module entrance curves are independent of each module's internal morph
    // curve. Older full profiles did not store these fields, so give them the
    // current default instead of leaking the previous profile's active value.
    // Sparse profiles deliberately omit absent keys and inherit their baseline.
    var visibilityAnimationProfileKeys = [
        "animationDashboardVisibilityProfile", "animationCalendarVisibilityProfile",
        "animationMopidyVisibilityProfile", "animationNetworkVisibilityProfile",
        "animationTimerVisibilityProfile", "animationTimerOptionsVisibilityProfile",
        "animationSettingsVisibilityProfile", "animationVolumeStreamsVisibilityProfile",
        "animationNotificationsVisibilityProfile", "animationLauncherEntranceProfile",
        "animationPowerWindowVisibilityProfile"
    ]
    for (var visibilityIndex = 0; visibilityIndex < visibilityAnimationProfileKeys.length; ++visibilityIndex) {
        var visibilityKey = visibilityAnimationProfileKeys[visibilityIndex]
        if (p[visibilityKey] === undefined || p[visibilityKey] === null) {
            if (isSparse) delete p[visibilityKey]
            else p[visibilityKey] = "ease-out"
        } else {
            var normalizedVisibility = normalizeAnimationProfileValue(p[visibilityKey])
            if (normalizedVisibility !== "") p[visibilityKey] = normalizedVisibility
            else if (isSparse) delete p[visibilityKey]
            else p[visibilityKey] = "ease-out"
        }
    }

    // Normalize all saved easing fields before the profile is restored.
    var animationProfileKeys = [
        "animationNotificationsDndOsdMorphProfile", "animationNotificationsMorphProfile",
        "animationMopidyMorphProfile", "animationPlayerMorphProfile",
        "animationWeatherMorphProfile", "animationTimerMorphProfile",
        "animationNetworkMorphProfile", "animationCavaMorphProfile",
        "animationCalendarMorphProfile", "animationCpuMorphProfile",
        "animationLauncherMorphProfile", "animationVolumeMorphProfile",
        "animationVolumeOsdMorphProfile", "animationPlayerOsdMorphProfile",
        "animationDashboardVisibilityProfile", "animationCalendarVisibilityProfile",
        "animationMopidyVisibilityProfile", "animationNetworkVisibilityProfile",
        "animationTimerVisibilityProfile", "animationTimerOptionsVisibilityProfile",
        "animationSettingsVisibilityProfile", "animationVolumeStreamsVisibilityProfile",
        "animationNotificationsVisibilityProfile", "animationLauncherEntranceProfile"
    ]
    for (var animationIndex = 0; animationIndex < animationProfileKeys.length; ++animationIndex) {
        var animationKey = animationProfileKeys[animationIndex]
        if (p[animationKey] === undefined) continue
        var normalizedAnimation = normalizeAnimationProfileValue(p[animationKey])
        if (normalizedAnimation !== "") p[animationKey] = normalizedAnimation
        else if (isSparse) delete p[animationKey]
        else p[animationKey] = "ease-in-out"
    }

    if (p.notificationsDndAllowedApps !== undefined) {
        if (typeof p.notificationsDndAllowedApps === "string") p.notificationsDndAllowedApps = p.notificationsDndAllowedApps.slice(0, 4096)
        else if (isSparse) delete p.notificationsDndAllowedApps
        else p.notificationsDndAllowedApps = ""
    } else if (!isSparse) {
        p.notificationsDndAllowedApps = ""
    }

    if (p.notificationsDndBlockedApps !== undefined) {
        if (typeof p.notificationsDndBlockedApps === "string") p.notificationsDndBlockedApps = p.notificationsDndBlockedApps.slice(0, 4096)
        else if (isSparse) delete p.notificationsDndBlockedApps
        else p.notificationsDndBlockedApps = ""
    } else if (!isSparse) {
        p.notificationsDndBlockedApps = ""
    }

    if (p.notificationsHistoryIgnoredApps !== undefined) {
        if (typeof p.notificationsHistoryIgnoredApps === "string") p.notificationsHistoryIgnoredApps = p.notificationsHistoryIgnoredApps.slice(0, 4096)
        else if (isSparse) delete p.notificationsHistoryIgnoredApps
        else p.notificationsHistoryIgnoredApps = ""
    } else if (!isSparse) {
        p.notificationsHistoryIgnoredApps = ""
    }

    if (p.notificationsHistoryLimit !== undefined) {
        var notificationHistoryLimit = Number(p.notificationsHistoryLimit)
        if (isFinite(notificationHistoryLimit)) p.notificationsHistoryLimit = Math.max(1, Math.min(200, Math.round(notificationHistoryLimit)))
        else if (isSparse) delete p.notificationsHistoryLimit
        else p.notificationsHistoryLimit = 30
    } else if (!isSparse) {
        p.notificationsHistoryLimit = 30
    }

    if (p.notificationsHistoryRetentionDays !== undefined) {
        var notificationHistoryRetentionDays = Number(p.notificationsHistoryRetentionDays)
        if (isFinite(notificationHistoryRetentionDays)) p.notificationsHistoryRetentionDays = Math.max(0, Math.min(365, Math.round(notificationHistoryRetentionDays)))
        else if (isSparse) delete p.notificationsHistoryRetentionDays
        else p.notificationsHistoryRetentionDays = 0
    } else if (!isSparse) {
        p.notificationsHistoryRetentionDays = 0
    }

    if (p.notificationsTimeoutIndicatorStyle !== undefined) {
        var timeoutIndicatorStyle = String(p.notificationsTimeoutIndicatorStyle)
        if (timeoutIndicatorStyle === "bar" || timeoutIndicatorStyle === "border" || timeoutIndicatorStyle === "background")
            p.notificationsTimeoutIndicatorStyle = timeoutIndicatorStyle
        else if (isSparse)
            delete p.notificationsTimeoutIndicatorStyle
        else
            p.notificationsTimeoutIndicatorStyle = "bar"
    } else if (!isSparse) {
        // Profiles created before the style selector use the original progress strip.
        p.notificationsTimeoutIndicatorStyle = "bar"
    }

    if (p.notificationsTimeoutIndicatorDirection !== undefined) {
        var timeoutIndicatorDirection = String(p.notificationsTimeoutIndicatorDirection)
        if (timeoutIndicatorDirection === "clockwise" || timeoutIndicatorDirection === "counterclockwise")
            p.notificationsTimeoutIndicatorDirection = timeoutIndicatorDirection
        else if (isSparse)
            delete p.notificationsTimeoutIndicatorDirection
        else
            p.notificationsTimeoutIndicatorDirection = "clockwise"
    } else if (!isSparse) {
        // Legacy profiles predate the direction control; preserve the original clockwise path.
        p.notificationsTimeoutIndicatorDirection = "clockwise"
    }

    if (p.notificationsTimeoutBackgroundMode !== undefined) {
        var timeoutBackgroundMode = String(p.notificationsTimeoutBackgroundMode)
        if (timeoutBackgroundMode === "shrink" || timeoutBackgroundMode === "fade")
            p.notificationsTimeoutBackgroundMode = timeoutBackgroundMode
        else if (isSparse)
            delete p.notificationsTimeoutBackgroundMode
        else
            p.notificationsTimeoutBackgroundMode = "shrink"
    } else if (!isSparse) {
        // Keep the pre-selector behavior: an opaque fill that shrinks over time.
        p.notificationsTimeoutBackgroundMode = "shrink"
    }

    if (p.notificationsTimeoutBackgroundDirection !== undefined) {
        var timeoutBackgroundDirection = String(p.notificationsTimeoutBackgroundDirection)
        if (["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(timeoutBackgroundDirection) >= 0)
            p.notificationsTimeoutBackgroundDirection = timeoutBackgroundDirection
        else if (isSparse)
            delete p.notificationsTimeoutBackgroundDirection
        else
            p.notificationsTimeoutBackgroundDirection = "left-to-right"
    } else if (!isSparse) {
        p.notificationsTimeoutBackgroundDirection = "left-to-right"
    }

    if (p.notificationsBackgroundColor !== undefined)
        p.notificationsBackgroundColor = normalizeSavedColor(p.notificationsBackgroundColor, "#4d000000")
    else if (!isSparse)
        p.notificationsBackgroundColor = "#4d000000"

    if (p.notificationsCloseIcon !== undefined) {
        if (typeof p.notificationsCloseIcon === "string") {
            var closeGlyph = p.notificationsCloseIcon.replace(/[\r\n\t]/g, " ").trim().slice(0, 32)
            p.notificationsCloseIcon = closeGlyph || "×"
        } else if (isSparse) delete p.notificationsCloseIcon
        else p.notificationsCloseIcon = "×"
    } else if (!isSparse) p.notificationsCloseIcon = "×"
    if (p.notificationsCloseIconSize !== undefined) {
        var closeIconSize = Number(p.notificationsCloseIconSize)
        if (isFinite(closeIconSize)) p.notificationsCloseIconSize = Math.max(8, Math.min(48, Math.round(closeIconSize)))
        else if (isSparse) delete p.notificationsCloseIconSize
        else p.notificationsCloseIconSize = 20
    } else if (!isSparse) p.notificationsCloseIconSize = 20
    if (p.notificationsCloseIconColor !== undefined) {
        var rawCloseIconColor = typeof p.notificationsCloseIconColor === "string" ? p.notificationsCloseIconColor.trim() : null
        if (rawCloseIconColor === "") p.notificationsCloseIconColor = ""
        else {
            var closeIconColor = normalizeSavedColor(rawCloseIconColor, isSparse ? null : "")
            if (closeIconColor === null) delete p.notificationsCloseIconColor
            else p.notificationsCloseIconColor = closeIconColor
        }
    } else if (!isSparse) p.notificationsCloseIconColor = ""
    if (p.notificationsCloseIconX !== undefined) {
        var closeIconX = Number(p.notificationsCloseIconX)
        if (isFinite(closeIconX)) p.notificationsCloseIconX = Math.max(-20, Math.min(20, Math.round(closeIconX)))
        else if (isSparse) delete p.notificationsCloseIconX
        else p.notificationsCloseIconX = 0
    } else if (!isSparse) p.notificationsCloseIconX = 0
    if (p.notificationsCloseIconY !== undefined) {
        var closeIconY = Number(p.notificationsCloseIconY)
        if (isFinite(closeIconY)) p.notificationsCloseIconY = Math.max(-20, Math.min(20, Math.round(closeIconY)))
        else if (isSparse) delete p.notificationsCloseIconY
        else p.notificationsCloseIconY = 0
    } else if (!isSparse) p.notificationsCloseIconY = 0
    if (p.notificationsCloseIconEnabled !== undefined) {
        if (typeof p.notificationsCloseIconEnabled !== "boolean") {
            if (isSparse) delete p.notificationsCloseIconEnabled
            else p.notificationsCloseIconEnabled = true
        }
    } else if (!isSparse) p.notificationsCloseIconEnabled = true

    if (p.notificationsSummaryFont !== undefined) {
        if (typeof p.notificationsSummaryFont === "string")
            p.notificationsSummaryFont = p.notificationsSummaryFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        else if (isSparse)
            delete p.notificationsSummaryFont
        else
            p.notificationsSummaryFont = ""
    } else if (!isSparse) {
        p.notificationsSummaryFont = ""
    }
    if (p.notificationsSummaryFontSize !== undefined) {
        var summaryFontSize = Number(p.notificationsSummaryFontSize)
        if (isFinite(summaryFontSize)) p.notificationsSummaryFontSize = Math.max(8, Math.min(32, Math.round(summaryFontSize)))
        else delete p.notificationsSummaryFontSize
    } else if (!isSparse) {
        p.notificationsSummaryFontSize = 14
    }
    if (p.notificationsSummaryColor !== undefined) {
        var rawSummaryColor = typeof p.notificationsSummaryColor === "string" ? p.notificationsSummaryColor.trim() : null
        if (rawSummaryColor === "") p.notificationsSummaryColor = ""
        else {
            var summaryColor = normalizeSavedColor(rawSummaryColor, isSparse ? null : "")
            if (summaryColor === null) delete p.notificationsSummaryColor
            else p.notificationsSummaryColor = summaryColor
        }
    } else if (!isSparse) {
        p.notificationsSummaryColor = ""
    }
    if (p.notificationsSummaryX !== undefined) { var summaryX = Number(p.notificationsSummaryX); if (isFinite(summaryX)) p.notificationsSummaryX = Math.max(-100, Math.min(100, Math.round(summaryX))); else delete p.notificationsSummaryX }
    else if (!isSparse) p.notificationsSummaryX = 0
    if (p.notificationsSummaryY !== undefined) { var summaryY = Number(p.notificationsSummaryY); if (isFinite(summaryY)) p.notificationsSummaryY = Math.max(-100, Math.min(100, Math.round(summaryY))); else delete p.notificationsSummaryY }
    else if (!isSparse) p.notificationsSummaryY = 0
    if (p.notificationsAppNameFont !== undefined) {
        if (typeof p.notificationsAppNameFont === "string")
            p.notificationsAppNameFont = p.notificationsAppNameFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        else if (isSparse) delete p.notificationsAppNameFont
        else p.notificationsAppNameFont = ""
    } else if (!isSparse) p.notificationsAppNameFont = ""

    if (p.notificationsAppNameFontSize !== undefined) {
        var appNameFontSize = Number(p.notificationsAppNameFontSize)
        if (isFinite(appNameFontSize)) p.notificationsAppNameFontSize = Math.max(8, Math.min(24, Math.round(appNameFontSize)))
        else delete p.notificationsAppNameFontSize
    } else if (!isSparse) p.notificationsAppNameFontSize = 11

    if (p.notificationsAppNameColor !== undefined) {
        var rawAppNameColor = typeof p.notificationsAppNameColor === "string" ? p.notificationsAppNameColor.trim() : null
        if (rawAppNameColor === "") p.notificationsAppNameColor = ""
        else {
            var appNameColor = normalizeSavedColor(rawAppNameColor, isSparse ? null : "")
            if (appNameColor === null) delete p.notificationsAppNameColor
            else p.notificationsAppNameColor = appNameColor
        }
    } else if (!isSparse) p.notificationsAppNameColor = ""

    if (p.notificationsAppNameBold !== undefined) p.notificationsAppNameBold = !!p.notificationsAppNameBold
    else if (!isSparse) p.notificationsAppNameBold = false
    if (p.notificationsAppNameX !== undefined) { var appNameX = Number(p.notificationsAppNameX); if (isFinite(appNameX)) p.notificationsAppNameX = Math.max(-100, Math.min(100, Math.round(appNameX))); else delete p.notificationsAppNameX }
    else if (!isSparse) p.notificationsAppNameX = 0
    if (p.notificationsAppNameY !== undefined) { var appNameY = Number(p.notificationsAppNameY); if (isFinite(appNameY)) p.notificationsAppNameY = Math.max(-100, Math.min(100, Math.round(appNameY))); else delete p.notificationsAppNameY }
    else if (!isSparse) p.notificationsAppNameY = 0

    if (p.notificationsShowAppName !== undefined) {
        if (typeof p.notificationsShowAppName !== "boolean") {
            if (isSparse) delete p.notificationsShowAppName
            else p.notificationsShowAppName = true
        }
    } else if (!isSparse) p.notificationsShowAppName = true

    if (p.notificationsShowAppIconBackground !== undefined) {
        if (typeof p.notificationsShowAppIconBackground !== "boolean") {
            if (isSparse) delete p.notificationsShowAppIconBackground
            else p.notificationsShowAppIconBackground = true
        }
    } else if (!isSparse) p.notificationsShowAppIconBackground = true

    if (p.notificationsLeadingVisualSize !== undefined) {
        var leadingVisualSize = Number(p.notificationsLeadingVisualSize)
        if (isFinite(leadingVisualSize)) p.notificationsLeadingVisualSize = Math.max(24, Math.min(72, Math.round(leadingVisualSize)))
        else delete p.notificationsLeadingVisualSize
    } else if (!isSparse) {
        p.notificationsLeadingVisualSize = 48
    }
    if (p.notificationsLeadingVisualRadius !== undefined) {
        var leadingVisualRadius = Number(p.notificationsLeadingVisualRadius)
        if (isFinite(leadingVisualRadius)) p.notificationsLeadingVisualRadius = Math.max(0, Math.min(36, Math.round(leadingVisualRadius)))
        else delete p.notificationsLeadingVisualRadius
    } else if (!isSparse) p.notificationsLeadingVisualRadius = 10

    if (p.notificationsCardPadding !== undefined) {
        var notificationCardPadding = Number(p.notificationsCardPadding)
        if (isFinite(notificationCardPadding)) p.notificationsCardPadding = Math.max(0, Math.min(32, Math.round(notificationCardPadding)))
        else delete p.notificationsCardPadding
    } else if (!isSparse) p.notificationsCardPadding = 12

    if (p.notificationsBodyFont !== undefined) {
        if (typeof p.notificationsBodyFont === "string")
            p.notificationsBodyFont = p.notificationsBodyFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        else if (isSparse) delete p.notificationsBodyFont
        else p.notificationsBodyFont = ""
    } else if (!isSparse) p.notificationsBodyFont = ""

    if (p.notificationsBodyFontSize !== undefined) {
        var notificationBodyFontSize = Number(p.notificationsBodyFontSize)
        if (isFinite(notificationBodyFontSize)) p.notificationsBodyFontSize = Math.max(8, Math.min(32, Math.round(notificationBodyFontSize)))
        else delete p.notificationsBodyFontSize
    } else if (!isSparse) p.notificationsBodyFontSize = 12

    if (p.notificationsBodyColor !== undefined) {
        var rawBodyColor = typeof p.notificationsBodyColor === "string" ? p.notificationsBodyColor.trim() : null
        if (rawBodyColor === "") p.notificationsBodyColor = ""
        else {
            var bodyColor = normalizeSavedColor(rawBodyColor, isSparse ? null : "")
            if (bodyColor === null) delete p.notificationsBodyColor
            else p.notificationsBodyColor = bodyColor
        }
    } else if (!isSparse) p.notificationsBodyColor = ""
    if (p.notificationsBodyX !== undefined) { var bodyX = Number(p.notificationsBodyX); if (isFinite(bodyX)) p.notificationsBodyX = Math.max(-100, Math.min(100, Math.round(bodyX))); else delete p.notificationsBodyX }
    else if (!isSparse) p.notificationsBodyX = 0
    if (p.notificationsBodyY !== undefined) { var bodyY = Number(p.notificationsBodyY); if (isFinite(bodyY)) p.notificationsBodyY = Math.max(-100, Math.min(100, Math.round(bodyY))); else delete p.notificationsBodyY }
    else if (!isSparse) p.notificationsBodyY = 0

    // Notification placement is now stored in geometry.notifications as absolute X/Y.
    // Old corner/offset values are obsolete and intentionally do not survive profile normalization.
    delete p.notificationsPosition
    delete p.notificationsOffsetX
    delete p.notificationsOffsetY
    delete p.notificationsMargin

    // External file-drop target captions keep their own editable text and
    // typography; sanitize legacy/profile values without changing normal labels.
    var mopidyDropTextDefaults = { mopidyDropAddText: "Добавить", mopidyDropReplaceText: "Заменить плейлист" }
    Object.keys(mopidyDropTextDefaults).forEach(function(key) {
        if (p[key] !== undefined) {
            if (typeof p[key] === "string") p[key] = p[key].replace(/[\r\n\t]/g, " ").slice(0, 128)
            else if (isSparse) delete p[key]
            else p[key] = mopidyDropTextDefaults[key]
        } else if (!isSparse) p[key] = mopidyDropTextDefaults[key]
    })
    var mopidyDropTextRoles = ["mopidyDropAdd", "mopidyDropReplace"]
    for (var mdtr = 0; mdtr < mopidyDropTextRoles.length; ++mdtr) {
        var dropRole = mopidyDropTextRoles[mdtr]
        var dropFontKey = dropRole + "Font"
        var dropFontSizeKey = dropRole + "FontSize"
        if (p[dropFontKey] !== undefined) {
            if (typeof p[dropFontKey] === "string") p[dropFontKey] = p[dropFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
            else if (isSparse) delete p[dropFontKey]
            else p[dropFontKey] = "JetBrainsMono Nerd Font"
        } else if (!isSparse) p[dropFontKey] = "JetBrainsMono Nerd Font"
        if (p[dropFontSizeKey] !== undefined) {
            var dropFontSize = Number(p[dropFontSizeKey])
            if (isFinite(dropFontSize)) p[dropFontSizeKey] = Math.max(6, Math.min(100, Math.round(dropFontSize)))
            else if (isSparse) delete p[dropFontSizeKey]
            else p[dropFontSizeKey] = 12
        } else if (!isSparse) p[dropFontSizeKey] = 12
    }

    if (p.mopidyVolumePercentFont !== undefined) {
        if (typeof p.mopidyVolumePercentFont === "string") p.mopidyVolumePercentFont = p.mopidyVolumePercentFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        else if (isSparse) delete p.mopidyVolumePercentFont
        else p.mopidyVolumePercentFont = "Ubuntu Mono Nerd Font"
    } else if (!isSparse) p.mopidyVolumePercentFont = "Ubuntu Mono Nerd Font"
    if (p.mopidyVolumePercentFontSize !== undefined) {
        var volumePercentSize = Number(p.mopidyVolumePercentFontSize)
        if (isFinite(volumePercentSize)) p.mopidyVolumePercentFontSize = Math.max(6, Math.min(40, Math.round(volumePercentSize)))
        else if (isSparse) delete p.mopidyVolumePercentFontSize
        else p.mopidyVolumePercentFontSize = 11
    } else if (!isSparse) p.mopidyVolumePercentFontSize = 11

    // Mopidy typography is now represented by the same Font/Size/Color/X/Y
    // contract as the other migrated text groups. Old full profiles receive
    // neutral positions and inherited colors; sparse profiles keep inheritance.
    var mopidyTextStyleRoles = ["mopidyAlbum", "mopidyTrack", "mopidyArtist", "mopidyDuration", "mopidyStatus", "mopidyVolumePercent", "mopidyDropAdd", "mopidyDropReplace"]
    for (var mts = 0; mts < mopidyTextStyleRoles.length; ++mts) {
        var mopidyRole = mopidyTextStyleRoles[mts]
        var colorKey = mopidyRole + "Color"
        if (p[colorKey] !== undefined) {
            var rawMopidyColor = typeof p[colorKey] === "string" ? p[colorKey].trim() : null
            if (rawMopidyColor === "") p[colorKey] = ""
            else {
                var normalizedMopidyColor = normalizeSavedColor(rawMopidyColor, isSparse ? null : "")
                if (normalizedMopidyColor === null) delete p[colorKey]
                else p[colorKey] = normalizedMopidyColor
            }
        } else if (!isSparse) p[colorKey] = ""
        var xKey = mopidyRole + "X"
        var yKey = mopidyRole + "Y"
        if (p[xKey] !== undefined) {
            var xValue = Number(p[xKey])
            if (isFinite(xValue)) p[xKey] = Math.max(-100, Math.min(100, Math.round(xValue)))
            else if (isSparse) delete p[xKey]
            else p[xKey] = 0
        } else if (!isSparse) p[xKey] = 0
        if (p[yKey] !== undefined) {
            var yValue = Number(p[yKey])
            if (isFinite(yValue)) p[yKey] = Math.max(-100, Math.min(100, Math.round(yValue)))
            else if (isSparse) delete p[yKey]
            else p[yKey] = 0
        } else if (!isSparse) p[yKey] = 0
    }

    if (p.mopidyBrowseCoverKeepSelectedVisible !== undefined) {
        if (typeof p.mopidyBrowseCoverKeepSelectedVisible !== "boolean") {
            if (isSparse) delete p.mopidyBrowseCoverKeepSelectedVisible
            else p.mopidyBrowseCoverKeepSelectedVisible = false
        }
    } else if (!isSparse) p.mopidyBrowseCoverKeepSelectedVisible = false

    if (p.mopidyTrackArtistGap !== undefined) {
        var mopidyTrackArtistGap = Number(p.mopidyTrackArtistGap)
        if (isFinite(mopidyTrackArtistGap)) p.mopidyTrackArtistGap = Math.max(0, Math.min(8, Math.round(mopidyTrackArtistGap)))
        else if (isSparse) delete p.mopidyTrackArtistGap
        else p.mopidyTrackArtistGap = 0
    } else if (!isSparse) p.mopidyTrackArtistGap = 0

    if (!isSparse && p.mopidyAlbumBold === undefined) p.mopidyAlbumBold = true
    if (p.weatherToken !== undefined) p.weatherToken = String(p.weatherToken).trim()
    if (isSparse) delete p.weatherToken

    // Weather source is an explicit profile choice. Older installations stay
    // on Gismeteo by default; a legacy opt-in fallback flag maps to Auto.
    if (p.weatherProvider !== undefined) {
        var weatherProvider = String(p.weatherProvider || "").trim().toLowerCase()
        if (["gismeteo", "openmeteo", "auto"].indexOf(weatherProvider) >= 0)
            p.weatherProvider = weatherProvider
        else if (isSparse) delete p.weatherProvider
        else p.weatherProvider = "gismeteo"
    } else if (typeof p.weatherFallbackEnabled === "boolean") {
        p.weatherProvider = p.weatherFallbackEnabled ? "auto" : "gismeteo"
    } else if (!isSparse) {
        p.weatherProvider = "gismeteo"
    }
    delete p.weatherFallbackEnabled

    // Coordinates are explicit profile values; never infer them from the
    // legacy Gismeteo city ID.
    var fallbackLatitude = Number(p.weatherFallbackLatitude)
    if (p.weatherFallbackLatitude !== undefined) {
        if (isFinite(fallbackLatitude)) p.weatherFallbackLatitude = Math.round(Math.max(-90, Math.min(90, fallbackLatitude)) * 100000) / 100000
        else if (isSparse) delete p.weatherFallbackLatitude
        else p.weatherFallbackLatitude = 0
    } else if (!isSparse) p.weatherFallbackLatitude = 0
    var fallbackLongitude = Number(p.weatherFallbackLongitude)
    if (p.weatherFallbackLongitude !== undefined) {
        if (isFinite(fallbackLongitude)) p.weatherFallbackLongitude = Math.round(Math.max(-180, Math.min(180, fallbackLongitude)) * 100000) / 100000
        else if (isSparse) delete p.weatherFallbackLongitude
        else p.weatherFallbackLongitude = 0
    } else if (!isSparse) p.weatherFallbackLongitude = 0

    if (p.weatherIconColor !== undefined) {
        var rawWeatherIconColor = typeof p.weatherIconColor === "string" ? p.weatherIconColor.trim() : null
        if (rawWeatherIconColor === "") p.weatherIconColor = ""
        else {
            var normalizedWeatherIconColor = normalizeSavedColor(rawWeatherIconColor, isSparse ? null : "")
            if (normalizedWeatherIconColor === null) delete p.weatherIconColor
            else p.weatherIconColor = normalizedWeatherIconColor
        }
    } else if (!isSparse) p.weatherIconColor = ""

    // Wind-arrow X is now a real offset from the visible speed text. The old
    // weatherWindArrowGap value was tied to a fixed-width container and its sign
    // changed in a prior release; discard it so legacy profiles start from a
    // safe two-pixel separation instead of retaining a broken far-left value.
    if (p.weatherArrowOffsetX !== undefined) {
        var weatherArrowOffsetX = Number(p.weatherArrowOffsetX)
        if (isFinite(weatherArrowOffsetX)) p.weatherArrowOffsetX = Math.max(-40, Math.min(2, Math.round(weatherArrowOffsetX)))
        else if (isSparse) delete p.weatherArrowOffsetX
        else p.weatherArrowOffsetX = 2
    } else if (!isSparse) {
        p.weatherArrowOffsetX = 2
    }
    delete p.weatherWindArrowGap

    // Weather Now text roles use independent font/color overrides while retaining
    // the legacy weatherFont fallback and the original dynamic role colors.
    var weatherNowTextRoles = ["Temperature", "Comfort", "WindSpeed", "WindUnit", "Pressure", "PressureUnit", "Description"]
    for (var wtr = 0; wtr < weatherNowTextRoles.length; ++wtr) {
        var weatherNowRole = "weatherNow" + weatherNowTextRoles[wtr]
        var weatherNowFontKey = weatherNowRole + "Font"
        var weatherNowColorKey = weatherNowRole + "Color"
        if (p[weatherNowFontKey] !== undefined) {
            if (typeof p[weatherNowFontKey] === "string") p[weatherNowFontKey] = p[weatherNowFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
            else if (isSparse) delete p[weatherNowFontKey]
            else p[weatherNowFontKey] = ""
        } else if (!isSparse) p[weatherNowFontKey] = ""
        if (p[weatherNowColorKey] !== undefined) {
            var rawWeatherNowColor = typeof p[weatherNowColorKey] === "string" ? p[weatherNowColorKey].trim() : null
            if (rawWeatherNowColor === "") p[weatherNowColorKey] = ""
            else {
                var normalizedWeatherNowColor = normalizeSavedColor(rawWeatherNowColor, isSparse ? null : "")
                if (normalizedWeatherNowColor === null) delete p[weatherNowColorKey]
                else p[weatherNowColorKey] = normalizedWeatherNowColor
            }
        } else if (!isSparse) p[weatherNowColorKey] = ""
    }
    // Hourly and daily forecast labels/temperatures share the same five-field text contract.
    var weatherForecastTextRoles = ["weatherHourlyDay", "weatherHourlyTemp", "weatherDailyDay", "weatherDailyHighTemp", "weatherDailyLowTemp"]
    for (var wfr = 0; wfr < weatherForecastTextRoles.length; ++wfr) {
        var forecastRole = weatherForecastTextRoles[wfr]
        var forecastFontKey = forecastRole + "Font"
        var forecastColorKey = forecastRole + "Color"
        if (p[forecastFontKey] !== undefined) {
            if (typeof p[forecastFontKey] === "string") p[forecastFontKey] = p[forecastFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
            else if (isSparse) delete p[forecastFontKey]
            else p[forecastFontKey] = ""
        } else if (!isSparse) p[forecastFontKey] = ""
        if (p[forecastColorKey] !== undefined) {
            var rawForecastColor = typeof p[forecastColorKey] === "string" ? p[forecastColorKey].trim() : null
            if (rawForecastColor === "") p[forecastColorKey] = ""
            else {
                var normalizedForecastColor = normalizeSavedColor(rawForecastColor, isSparse ? null : "")
                if (normalizedForecastColor === null) delete p[forecastColorKey]
                else p[forecastColorKey] = normalizedForecastColor
            }
        } else if (!isSparse) p[forecastColorKey] = ""
    }
    // Weather placeholder message/action use the same five-field text contract.
    var weatherPlaceholderTextRoles = ["weatherPlaceholderMessage", "weatherPlaceholderButton"]
    for (var wpt = 0; wpt < weatherPlaceholderTextRoles.length; ++wpt) {
        var placeholderRole = weatherPlaceholderTextRoles[wpt]
        var placeholderFontKey = placeholderRole + "Font"
        var placeholderColorKey = placeholderRole + "Color"
        if (p[placeholderFontKey] !== undefined) {
            if (typeof p[placeholderFontKey] === "string") p[placeholderFontKey] = p[placeholderFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
            else if (isSparse) delete p[placeholderFontKey]
            else p[placeholderFontKey] = ""
        } else if (!isSparse) p[placeholderFontKey] = ""
        if (p[placeholderColorKey] !== undefined) p[placeholderColorKey] = normalizeSavedColor(p[placeholderColorKey], "")
        else if (!isSparse) p[placeholderColorKey] = ""
        var placeholderSizeKey = placeholderRole + "FontSize"
        if (p[placeholderSizeKey] !== undefined) {
            var placeholderSize = Number(p[placeholderSizeKey])
            if (isFinite(placeholderSize)) p[placeholderSizeKey] = Math.max(6, Math.min(32, Math.round(placeholderSize)))
            else if (isSparse) delete p[placeholderSizeKey]
            else p[placeholderSizeKey] = placeholderRole === "weatherPlaceholderMessage" ? 12 : 11
        } else if (!isSparse) p[placeholderSizeKey] = placeholderRole === "weatherPlaceholderMessage" ? 12 : 11
        for (var wpAxis = 0; wpAxis < 2; ++wpAxis) {
            var placeholderOffsetKey = placeholderRole + (wpAxis === 0 ? "X" : "Y")
            if (p[placeholderOffsetKey] !== undefined) {
                var placeholderOffset = Number(p[placeholderOffsetKey])
                if (isFinite(placeholderOffset)) p[placeholderOffsetKey] = Math.max(-100, Math.min(100, Math.round(placeholderOffset)))
                else if (isSparse) delete p[placeholderOffsetKey]
                else p[placeholderOffsetKey] = 0
            } else if (!isSparse) p[placeholderOffsetKey] = 0
        }
    }

    // Only the newly introduced X keys need default insertion here. Existing
    // Y and daily temperature X values were already part of legacy profiles;
    // SettingsApplyWeather clamps those values without changing omitted legacy defaults.
    var weatherForecastOffsets = [
        ["weatherHourlyDayX", -100, 100],
        ["weatherHourlyTempX", -100, 100],
        ["weatherDailyDayX", -100, 100]
    ]
    for (var wfo = 0; wfo < weatherForecastOffsets.length; ++wfo) {
        var forecastOffsetKey = weatherForecastOffsets[wfo][0]
        if (p[forecastOffsetKey] !== undefined) {
            var forecastOffsetValue = Number(p[forecastOffsetKey])
            if (isFinite(forecastOffsetValue)) p[forecastOffsetKey] = Math.max(weatherForecastOffsets[wfo][1], Math.min(weatherForecastOffsets[wfo][2], Math.round(forecastOffsetValue)))
            else if (isSparse) delete p[forecastOffsetKey]
            else p[forecastOffsetKey] = 0
        } else if (!isSparse) p[forecastOffsetKey] = 0
    }
    if (p.weatherNowPressureTextY !== undefined) {
        var weatherNowPressureTextY = Number(p.weatherNowPressureTextY)
        if (isFinite(weatherNowPressureTextY)) p.weatherNowPressureTextY = Math.max(-100, Math.min(100, Math.round(weatherNowPressureTextY)))
        else if (isSparse) delete p.weatherNowPressureTextY
        else p.weatherNowPressureTextY = 0
    } else if (!isSparse) p.weatherNowPressureTextY = 0
    delete p.timerRemainingSystemNotificationEnabled
    delete p.timerRemainingNotificationFormat
    // The old timer-row progress option was replaced by a system-notification
    // indicator. Remove the obsolete profile key so it cannot be re-applied.
    delete p.timerShowRemainingProgress
    if (p.timerRemainingNotificationEnabled !== undefined) {
        if (typeof p.timerRemainingNotificationEnabled !== "boolean") {
            if (isSparse) delete p.timerRemainingNotificationEnabled
            else p.timerRemainingNotificationEnabled = true
        }
    } else if (!isSparse) p.timerRemainingNotificationEnabled = true
    if (p.timerRemainingIndicatorStyle !== undefined) {
        var timerRemainingStyle = String(p.timerRemainingIndicatorStyle)
        if (["bar", "border", "background"].indexOf(timerRemainingStyle) >= 0)
            p.timerRemainingIndicatorStyle = timerRemainingStyle
        else if (isSparse) delete p.timerRemainingIndicatorStyle
        else p.timerRemainingIndicatorStyle = "bar"
    } else if (!isSparse) p.timerRemainingIndicatorStyle = "bar"
    if (p.timerRemainingIndicatorColor !== undefined) {
        var timerRemainingColor = normalizeSavedColor(p.timerRemainingIndicatorColor, isSparse ? null : "")
        if (timerRemainingColor === null && isSparse) delete p.timerRemainingIndicatorColor
        else p.timerRemainingIndicatorColor = timerRemainingColor
    } else if (!isSparse) p.timerRemainingIndicatorColor = ""
    if (p.timerRemainingIndicatorDirection !== undefined) {
        var timerRemainingDirection = String(p.timerRemainingIndicatorDirection)
        if (["clockwise", "counterclockwise"].indexOf(timerRemainingDirection) >= 0)
            p.timerRemainingIndicatorDirection = timerRemainingDirection
        else if (isSparse) delete p.timerRemainingIndicatorDirection
        else p.timerRemainingIndicatorDirection = "clockwise"
    } else if (!isSparse) p.timerRemainingIndicatorDirection = "clockwise"
    if (p.timerRemainingBackgroundMode !== undefined) {
        var timerRemainingBackgroundMode = String(p.timerRemainingBackgroundMode)
        if (["shrink", "fade"].indexOf(timerRemainingBackgroundMode) >= 0)
            p.timerRemainingBackgroundMode = timerRemainingBackgroundMode
        else if (isSparse) delete p.timerRemainingBackgroundMode
        else p.timerRemainingBackgroundMode = "shrink"
    } else if (!isSparse) p.timerRemainingBackgroundMode = "shrink"
    if (p.timerRemainingBackgroundDirection !== undefined) {
        var timerRemainingBackgroundDirection = String(p.timerRemainingBackgroundDirection)
        if (["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(timerRemainingBackgroundDirection) >= 0)
            p.timerRemainingBackgroundDirection = timerRemainingBackgroundDirection
        else if (isSparse) delete p.timerRemainingBackgroundDirection
        else p.timerRemainingBackgroundDirection = "left-to-right"
    } else if (!isSparse) p.timerRemainingBackgroundDirection = "left-to-right"
    if (p.timerRemainingNotificationCompact !== undefined) {
        if (typeof p.timerRemainingNotificationCompact !== "boolean") {
            if (isSparse) delete p.timerRemainingNotificationCompact
            else p.timerRemainingNotificationCompact = false
        }
    } else if (!isSparse) p.timerRemainingNotificationCompact = false
    if (p.timerFinishedNotificationMode !== undefined) {
        var finishedNotificationMode = String(p.timerFinishedNotificationMode)
        if (["popup", "system", "both"].indexOf(finishedNotificationMode) >= 0)
            p.timerFinishedNotificationMode = finishedNotificationMode
        else if (isSparse)
            delete p.timerFinishedNotificationMode
        else
            p.timerFinishedNotificationMode = "popup"
    } else if (!isSparse) {
        // Legacy full profiles keep the historical custom timer popup.
        p.timerFinishedNotificationMode = "popup"
    }
    if (p.timerFinishedBackgroundColor !== undefined)
        p.timerFinishedBackgroundColor = normalizeSavedColor(p.timerFinishedBackgroundColor, "#4d000000")
    if (p.timerFinishedTitleColor !== undefined)
        p.timerFinishedTitleColor = normalizeSavedColor(p.timerFinishedTitleColor, "#ffffff")
    if (p.timerRandomColorMin !== undefined)
        p.timerRandomColorMin = normalizeSavedColor(p.timerRandomColorMin, "#000000")
    if (p.timerRandomColorMax !== undefined)
        p.timerRandomColorMax = normalizeSavedColor(p.timerRandomColorMax, "#ffffff")
    if (p.timerRandomColorMode !== undefined && ["full", "light", "dark", "custom"].indexOf(String(p.timerRandomColorMode)) < 0)
        p.timerRandomColorMode = "full"
    var timerMouseActionFields = [
        ["timerMouseLeftAction", "options"],
        ["timerMouseMiddleAction", "delete"],
        ["timerMouseRightAction", "random_color"]
    ]
    for (var tmai = 0; tmai < timerMouseActionFields.length; ++tmai) {
        var actionKey = timerMouseActionFields[tmai][0]
        if (p[actionKey] !== undefined) {
            var normalizedAction = TimerMouseActions.normalizeAction(p[actionKey], isSparse ? "" : timerMouseActionFields[tmai][1])
            if (normalizedAction !== "") p[actionKey] = normalizedAction
            else delete p[actionKey]
        } else if (!isSparse) {
            p[actionKey] = timerMouseActionFields[tmai][1]
        }
    }
    if (p.timerMouseAdjustStep !== undefined) {
        var normalizedTimerMouseAdjustStep = Number(p.timerMouseAdjustStep)
        if ([1, 5, 10].indexOf(normalizedTimerMouseAdjustStep) >= 0)
            p.timerMouseAdjustStep = normalizedTimerMouseAdjustStep
        else if (isSparse)
            delete p.timerMouseAdjustStep
        else
            p.timerMouseAdjustStep = 1
    } else if (!isSparse) {
        p.timerMouseAdjustStep = 1
    }

    var moduleMouseDefaults = {
        cava: { left: "playback_toggle", middle: "none", right: "mopidy_toggle", valid: ["none", "playback_toggle", "mopidy_toggle"] },
        volume: { left: "none", middle: "none", right: "streams_toggle", valid: ["none", "streams_toggle"] },
        weather: { left: "none", middle: "none", right: "manual_refresh", valid: ["none", "manual_refresh"] },
        clock: { left: "calendar", middle: "none", right: "settings", valid: ["none", "calendar", "settings"] },
        player: { left: "playback_toggle", middle: "none", right: "mopidy_toggle", valid: ["none", "playback_toggle", "mopidy_toggle"] },
        mopidyQueue: { left: "play_track", middle: "remove_track", right: "none", valid: ["none", "play_track", "remove_track"] },
        mopidyAlbum: { left: "none", middle: "remove_album", right: "none", valid: ["none", "remove_album"] },
        mopidyPlaylistItem: { left: "add_track", middle: "remove_track", right: "add_track", valid: ["none", "add_track", "remove_track"] },
        mopidyBrowseItem: { left: "navigate", middle: "none", right: "add_item", valid: ["none", "navigate", "add_item"] },
        mopidyPlaylist: { left: "open_playlist", middle: "delete_playlist", right: "add_playlist", valid: ["none", "open_playlist", "add_playlist", "delete_playlist"] },
        mopidySearchResult: { left: "add_track", middle: "none", right: "add_track", valid: ["none", "add_track"] },
        mopidyVolume: { left: "toggle_mute", middle: "none", right: "none", valid: ["none", "toggle_mute"] },
        mopidyUnavailable: { left: "start_mopidy", middle: "start_mopidy", right: "start_mopidy", valid: ["none", "start_mopidy"] }
    }
    for (var moduleId in moduleMouseDefaults) {
        var moduleDefaults = moduleMouseDefaults[moduleId]
        var mouseButtons = ["left", "middle", "right"]
        for (var buttonIndex = 0; buttonIndex < mouseButtons.length; ++buttonIndex) {
            var buttonId = mouseButtons[buttonIndex]
            var mouseField = moduleId + "Mouse" + buttonId.charAt(0).toUpperCase() + buttonId.slice(1) + "Action"
            var fallbackAction = moduleDefaults[buttonId]
            if (p[mouseField] !== undefined) {
                var storedAction = String(p[mouseField])
                if (moduleDefaults.valid.indexOf(storedAction) >= 0) p[mouseField] = storedAction
                else if (isSparse) delete p[mouseField]
                else p[mouseField] = fallbackAction
            } else if (!isSparse) p[mouseField] = fallbackAction
        }
    }

    // QColor values in old JSON files are objects. Convert valid entries to
    // canonical ARGB strings; omit invalid entries so the captured defaults
    // are inherited when the profile is expanded.
    if (p.colors && typeof p.colors === "object") {
        var normalizedColors = {}
        for (var colorName in p.colors) {
            if (!Object.prototype.hasOwnProperty.call(p.colors, colorName)) continue
            var normalizedColor = normalizeSavedColor(p.colors[colorName], null)
            if (normalizedColor !== null) setOwn(normalizedColors, colorName, normalizedColor)
        }
        p.colors = normalizedColors
    }
    return p
}

function normalizeProfiles(profiles, isSparse) {
    var clean = {}
    if (!profiles || typeof profiles !== "object" || Array.isArray(profiles)) return clean
    for (var name in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, name)) continue
        var p = normalizeProfile(profiles[name], !!isSparse)
        if (p) setOwn(clean, name, p)
    }
    return clean
}

// Keep only the collapsible settings sidebar groups. Missing values preserve
// the current UI preference, while malformed values fall back to expanded.
function normalizeSettingsNavigationCollapsedGroups(source, current) {
    var ids = ["appearance", "modules", "dashboard", "launcher", "bar", "notifications", "general"]
    var result = ({})
    var sourceIsObject = source && typeof source === "object" && !Array.isArray(source)
    var currentIsObject = current && typeof current === "object" && !Array.isArray(current)
    for (var i = 0; i < ids.length; ++i) {
        var id = ids[i]
        var fallback = currentIsObject && typeof current[id] === "boolean" ? current[id] : false
        result[id] = sourceIsObject && typeof source[id] === "boolean" ? source[id] : fallback
    }
    return result
}

