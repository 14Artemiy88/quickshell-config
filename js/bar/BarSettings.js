.pragma library

// Persisted user-facing options for the compact informational Bar.
// Internal timers, retry delays and protocol details intentionally stay fixed.
var DEFAULTS = ({
    widgetOrder: ["applications", "separator-1", "systemTray", "separator-2", "keyboard", "updates", "gmail", "custom"],
    showCustomWidgets: true,
    customWidgets: [],
    orientation: "horizontal",
    showApplications: true,
    showSystemTray: true,
    systemTrayMenuFont: "",
    systemTrayMenuFontSize: 12,
    systemTrayMenuHorizontalPadding: 5,
    systemTrayMenuVerticalPadding: 8,
    systemTrayMenuOffset: 0,
    showMinimized: true,
    currentDesktopOnly: false,
    applicationIconSize: 21,
    groupApplications: true,
    showWindowCount: true,
    showActiveIndicator: true,
    showKeyboardLayout: true,
    showUpdates: true,
    updatesIcon: "↑",
    updatesIconEnabled: true,
    updatesIconSize: 15,
    updatesIconColor: "",
    updatesIconX: 0,
    updatesIconY: 0,
    showGmail: true,
    keyboardIcons: {},
    keyboardIconFonts: {},
    keyboardIconSize: 12,
    keyboardIconColor: "",
    keyboardIconX: 0,
    keyboardIconY: 0,
    gmailIcon: "✉",
    gmailIconEnabled: true,
    gmailIconSize: 13,
    gmailIconColor: "",
    gmailIconX: 0,
    gmailIconY: 0,
    gmailCountFont: "",
    gmailCountFontSize: 11,
    gmailCountTextColor: "",
    gmailCountTextX: 0,
    gmailCountTextY: 0
})

var BOOLEAN_KEYS = [
    "showApplications", "showSystemTray", "showCustomWidgets", "showMinimized", "currentDesktopOnly", "groupApplications", "showWindowCount",
    "showActiveIndicator", "showKeyboardLayout", "showUpdates", "updatesIconEnabled", "showGmail", "gmailIconEnabled"
]
var NUMBER_RULES = ({
    keyboardIconSize: [6, 32], keyboardIconX: [-10, 10], keyboardIconY: [-10, 10],
    updatesIconSize: [6, 32], updatesIconX: [-10, 10], updatesIconY: [-10, 10],
    gmailIconSize: [6, 32], gmailIconX: [-10, 10], gmailIconY: [-10, 10],
    gmailCountFontSize: [6, 48], gmailCountTextX: [-20, 20], gmailCountTextY: [-20, 20],
    applicationIconSize: [12, 26],
    systemTrayMenuFontSize: [8, 24],
    systemTrayMenuHorizontalPadding: [0, 24],
    systemTrayMenuVerticalPadding: [0, 20],
    systemTrayMenuOffset: [0, 60]
})
var STRING_LIMITS = ({ keyboardIconColor: 32, updatesIcon: 32, updatesIconColor: 32, gmailIcon: 32, gmailIconColor: 32,
    gmailCountFont: 128, gmailCountTextColor: 32, systemTrayMenuFont: 128 })

function defaults() {
    var result = Object.assign({}, DEFAULTS)
    result.widgetOrder = DEFAULTS.widgetOrder.slice(0)
    result.keyboardIcons = {}
    result.keyboardIconFonts = {}
    return result
}

function normalizeLayoutKey(value) {
    var key = String(value || "").trim().toLowerCase()
    if (!/^[a-z0-9_-]{1,16}(:[a-z0-9_-]{1,24})?$/.test(key)) return ""
    return key
}

function normalizeLayoutMap(value, maxLength) {
    var source = value && typeof value === "object" && !Array.isArray(value) ? value : ({})
    var result = {}
    Object.keys(source).sort().forEach(function(rawKey) {
        var key = normalizeLayoutKey(rawKey)
        if (!key) return
        var entry = String(source[rawKey] === undefined || source[rawKey] === null ? "" : source[rawKey])
            .replace(/[\r\n\t]/g, " ").trim().slice(0, maxLength)
        if (entry) result[key] = entry
    })
    return result
}

function normalizeKeyboardIcons(value) {
    return normalizeLayoutMap(value, 16)
}

function normalizeKeyboardIconFonts(value) {
    return normalizeLayoutMap(value, 128)
}

function normalizeWidgetOrder(value, source) {
    var valid = ["applications", "systemTray", "keyboard", "updates", "gmail", "custom"]
    var input = Array.isArray(value) ? value : []
    var result = []
    for (var i = 0; i < input.length; ++i) {
        var id = String(input[i] === undefined || input[i] === null ? "" : input[i])
        if ((valid.indexOf(id) >= 0 || /^separator-[1-9][0-9]{0,3}$/.test(id)) && result.indexOf(id) < 0)
            result.push(id)
    }
    for (var j = 0; j < valid.length; ++j) {
        if (result.indexOf(valid[j]) < 0) result.push(valid[j])
    }
    // Migrate the previous per-block switches into standalone separator items.
    // Preserve an already migrated order and never create duplicate separators.
    var legacy = source && typeof source === "object" ? source : ({})
    var legacySeparators = [
        { key: "separatorApplications", widget: "applications", id: "separator-1", defaultEnabled: true },
        { key: "separatorSystemTray", widget: "systemTray", id: "separator-2", defaultEnabled: true },
        { key: "separatorKeyboard", widget: "keyboard", id: "separator-3", defaultEnabled: false },
        { key: "separatorUpdates", widget: "updates", id: "separator-4", defaultEnabled: false },
        { key: "separatorGmail", widget: "gmail", id: "separator-5", defaultEnabled: false },
        { key: "separatorCustom", widget: "custom", id: "separator-6", defaultEnabled: false }
    ]
    for (var li = 0; li < legacySeparators.length; ++li) {
        var legacyItem = legacySeparators[li]
        var legacyEnabled = legacy[legacyItem.key] === true
            || (legacyItem.defaultEnabled && legacy.widgetOrder === undefined && legacy[legacyItem.key] === undefined)
        if (!legacyEnabled || result.indexOf(legacyItem.id) >= 0) continue
        var widgetIndex = result.indexOf(legacyItem.widget)
        result.splice(widgetIndex >= 0 ? widgetIndex + 1 : result.length, 0, legacyItem.id)
    }
    return result
}

function normalize(value) {
    var source = value && typeof value === "object" && !Array.isArray(value) ? value : ({})
    var result = defaults()
    result.widgetOrder = normalizeWidgetOrder(source.widgetOrder, source)
    result.orientation = String(source.orientation || "horizontal").trim().toLowerCase() === "vertical"
        ? "vertical" : "horizontal"
    BOOLEAN_KEYS.forEach(function(key) {
        if (source[key] !== undefined) result[key] = source[key] === true
    })
    Object.keys(NUMBER_RULES).forEach(function(key) {
        if (source[key] === undefined) return
        var limits = NUMBER_RULES[key]
        var number = Number(source[key])
        if (!Number.isFinite(number)) number = DEFAULTS[key]
        result[key] = Math.max(limits[0], Math.min(limits[1], Math.round(number)))
    })
    Object.keys(STRING_LIMITS).forEach(function(key) {
        if (source[key] === undefined) return
        result[key] = String(source[key] === null ? "" : source[key])
            .replace(/[\r\n\t]/g, " ").trim().slice(0, STRING_LIMITS[key])
    })
    if (source.keyboardIcons !== undefined) result.keyboardIcons = normalizeKeyboardIcons(source.keyboardIcons)
    if (Array.isArray(source.customWidgets)) {
        var seenIds = {}
        result.customWidgets = source.customWidgets.slice(0, 8).map(function(item, index) {
            if (!item || typeof item !== "object" || Array.isArray(item)) return null
            var id = String(item.id || ("widget-" + (index + 1))).trim().replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 24)
            if (!id || seenIds[id]) return null
            seenIds[id] = true
            var args = Array.isArray(item.arguments) ? item.arguments.slice(0, 24).map(function(arg) {
                return String(arg === undefined || arg === null ? "" : arg).slice(0, 512)
            }) : []
            var interval = Number(item.refreshInterval)
            var timeout = Number(item.timeoutMs)
            var outputLimit = Number(item.maxOutputBytes)
            function normalizeAction(value) {
                if (Array.isArray(value)) return value.slice(0, 25).map(function(part) { return String(part || "").slice(0, 512) })
                if (!value || typeof value !== "object") return []
                var actionCommand = String(value.command || "").trim().slice(0, 512)
                if (!actionCommand) return []
                var actionArgs = Array.isArray(value.arguments) ? value.arguments.slice(0, 24).map(function(part) {
                    return String(part || "").slice(0, 512)
                }) : []
                return [actionCommand].concat(actionArgs)
            }
            return {
                id: id,
                name: String(item.name || id).replace(/[\r\n\t]/g, " ").trim().slice(0, 40),
                enabled: item.enabled !== false,
                command: String(item.command || "").trim().slice(0, 512),
                arguments: args,
                icon: String(item.icon || "").replace(/[\r\n\t]/g, " ").slice(0, 16),
                label: String(item.label || item.text || "").replace(/[\r\n\t]/g, " ").trim().slice(0, 64),
                color: String(item.color || "").replace(/[\r\n\t]/g, " ").slice(0, 32),
                tooltip: String(item.tooltip || "").replace(/[\r\n]/g, " ").slice(0, 256),
                leftAction: normalizeAction(item.leftAction),
                middleAction: normalizeAction(item.middleAction),
                rightAction: normalizeAction(item.rightAction),
                refreshInterval: Math.max(5, Math.min(3600, Number.isFinite(interval) ? Math.round(interval) : 30)),
                timeoutMs: Math.max(500, Math.min(15000, Number.isFinite(timeout) ? Math.round(timeout) : 3000)),
                maxOutputBytes: Math.max(256, Math.min(8192, Number.isFinite(outputLimit) ? Math.round(outputLimit) : 2048))
            }
        }).filter(function(item) { return item && item.command })
    }
    if (source.keyboardIconFonts !== undefined) result.keyboardIconFonts = normalizeKeyboardIconFonts(source.keyboardIconFonts)
    return result
}

function withValue(current, key, value) {
    var result = normalize(current)
    var name = String(key || "")
    if (!Object.prototype.hasOwnProperty.call(DEFAULTS, name)) return result
    result[name] = value
    return normalize(result)
}

function withKeyboardIcon(current, layoutKey, glyph) {
    var result = normalize(current)
    var key = normalizeLayoutKey(layoutKey)
    if (!key) return result
    var icons = Object.assign({}, result.keyboardIcons || {})
    var value = String(glyph === undefined || glyph === null ? "" : glyph)
        .replace(/[\r\n\t]/g, " ").trim().slice(0, 16)
    if (value) icons[key] = value
    else delete icons[key]
    result.keyboardIcons = icons
    return normalize(result)
}

function keyboardGlyph(current, layoutKey, fallback) {
    var value = normalize(current)
    var key = normalizeLayoutKey(layoutKey)
    var custom = key && value.keyboardIcons ? String(value.keyboardIcons[key] || "") : ""
    return custom || String(fallback || "")
}

function withKeyboardIconFont(current, layoutKey, fontFamily) {
    var result = normalize(current)
    var key = normalizeLayoutKey(layoutKey)
    if (!key) return result
    var fonts = Object.assign({}, result.keyboardIconFonts || {})
    var value = String(fontFamily === undefined || fontFamily === null ? "" : fontFamily)
        .replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
    if (value) fonts[key] = value
    else delete fonts[key]
    result.keyboardIconFonts = fonts
    return normalize(result)
}

function keyboardGlyphFont(current, layoutKey) {
    var value = normalize(current)
    var key = normalizeLayoutKey(layoutKey)
    return key && value.keyboardIconFonts ? String(value.keyboardIconFonts[key] || "") : ""
}

function isDefaultValue(key, value) {
    var name = String(key || "")
    if (name === "widgetOrder") {
        var normalizedOrder = normalizeWidgetOrder(value, { widgetOrder: value })
        // The pre-separator default order was persisted by older releases.
        // Treat that exact legacy sequence as the default so sparse profiles
        // inherit the new canonical order with its standalone separators.
        var legacyDefaultOrder = ["applications", "systemTray", "keyboard", "updates", "gmail"]
        var legacyOrderMatches = Array.isArray(value) && value.length === legacyDefaultOrder.length
        for (var i = 0; legacyOrderMatches && i < legacyDefaultOrder.length; ++i)
            legacyOrderMatches = String(value[i]) === legacyDefaultOrder[i]
        return normalizedOrder.join("\u001f") === DEFAULTS.widgetOrder.join("\u001f")
            || legacyOrderMatches
    }
    if (name === "keyboardIcons") return Object.keys(normalizeKeyboardIcons(value)).length === 0
    if (name === "customWidgets") return JSON.stringify(normalize({ customWidgets: value }).customWidgets) === "[]"
    if (name === "keyboardIconFonts") return Object.keys(normalizeKeyboardIconFonts(value)).length === 0
    if (!Object.prototype.hasOwnProperty.call(DEFAULTS, name)) return true
    var normalized = normalize((function() { var source = {}; source[name] = value; return source })())[name]
    return normalized === DEFAULTS[name]
}
