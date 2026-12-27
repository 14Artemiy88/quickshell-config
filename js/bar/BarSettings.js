.pragma library

// Persisted user-facing options for the compact informational Bar.
// Internal timers, retry delays and protocol details intentionally stay fixed.
var DEFAULTS = ({
    widgetOrder: ["applications", "systemTray", "keyboard", "updates", "gmail"],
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
    "showApplications", "showSystemTray", "showMinimized", "currentDesktopOnly", "groupApplications", "showWindowCount",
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

function normalizeWidgetOrder(value) {
    var valid = ["applications", "systemTray", "keyboard", "updates", "gmail"]
    var source = Array.isArray(value) ? value : []
    var result = []
    for (var i = 0; i < source.length; ++i) {
        var id = String(source[i] === undefined || source[i] === null ? "" : source[i])
        if (valid.indexOf(id) >= 0 && result.indexOf(id) < 0) result.push(id)
    }
    for (var j = 0; j < valid.length; ++j) {
        if (result.indexOf(valid[j]) < 0) result.push(valid[j])
    }
    return result
}

function normalize(value) {
    var source = value && typeof value === "object" && !Array.isArray(value) ? value : ({})
    var result = defaults()
    result.widgetOrder = normalizeWidgetOrder(source.widgetOrder)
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
    if (name === "widgetOrder") return normalizeWidgetOrder(value).join("\u001f") === DEFAULTS.widgetOrder.join("\u001f")
    if (name === "keyboardIcons") return Object.keys(normalizeKeyboardIcons(value)).length === 0
    if (name === "keyboardIconFonts") return Object.keys(normalizeKeyboardIconFonts(value)).length === 0
    if (!Object.prototype.hasOwnProperty.call(DEFAULTS, name)) return true
    var normalized = normalize((function() { var source = {}; source[name] = value; return source })())[name]
    return normalized === DEFAULTS[name]
}
