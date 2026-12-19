.pragma library

function isUsableScreen(screen) {
    if (!screen) return false
    var width = Number(screen.width)
    var height = Number(screen.height)
    return isFinite(width) && isFinite(height) && width > 0 && height > 0
}

function hasUsableScreens(screens) {
    if (!screens || Number(screens.length) <= 0) return false
    for (var i = 0; i < screens.length; ++i) {
        if (!isUsableScreen(screens[i])) return false
    }
    return true
}

function containsScreen(screens, target) {
    if (!screens || !target) return false
    for (var i = 0; i < screens.length; ++i) {
        if (screens[i] === target) return true
    }
    return false
}

function sameScreenObjects(left, right) {
    if (!left || !right || Number(left.length) !== Number(right.length)) return false
    for (var i = 0; i < left.length; ++i) {
        if (left[i] !== right[i]) return false
    }
    return true
}

function screenMatchesName(screen, name) {
    if (!screen || !name) return false
    var wanted = String(name).trim().toLowerCase()
    if (wanted === "") return false
    return String(screen.name || "").trim().toLowerCase() === wanted
        || String(screen.model || "").trim().toLowerCase() === wanted
        || String(screen).trim().toLowerCase() === wanted
}

function resolveScreen(screens, preferredName, fallbackName) {
    if (!hasUsableScreens(screens)) return null
    var preferred = String(preferredName || "").trim()
    var fallback = String(fallbackName || "").trim()
    for (var i = 0; i < screens.length; ++i) {
        if (screenMatchesName(screens[i], preferred)) return screens[i]
    }
    if (fallback !== "" && fallback !== preferred) {
        for (var j = 0; j < screens.length; ++j) {
            if (screenMatchesName(screens[j], fallback)) return screens[j]
        }
    }
    return screens[0]
}

function firstScreen(screens) {
    return hasUsableScreens(screens) ? screens[0] : null
}

function topologySignature(screens) {
    if (!hasUsableScreens(screens)) return ""
    var entries = []
    for (var i = 0; i < screens.length; ++i) {
        var screen = screens[i]
        entries.push([
            storageName(screen),
            Number(screen.x) || 0,
            Number(screen.y) || 0,
            Number(screen.width) || 0,
            Number(screen.height) || 0
        ].join("@"))
    }
    entries.sort()
    return entries.join("|")
}

function storageName(screen) {
    if (!screen) return ""
    if (screen.name && String(screen.name).trim() !== "") return String(screen.name)
    if (screen.model && String(screen.model).trim() !== "") return String(screen.model)
    return ""
}
