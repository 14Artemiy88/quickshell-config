.pragma library

function normalized(value) {
    return String(value === undefined || value === null ? "" : value).trim().toLowerCase()
}

function uniqueMatch(screens, wanted, propertyName) {
    var target = normalized(wanted)
    if (!target || !screens || typeof screens.length !== "number")
        return { screen: null, ambiguous: false, count: 0 }

    var match = null
    var count = 0
    for (var i = 0; i < screens.length; ++i) {
        var screen = screens[i]
        if (!screen || normalized(screen[propertyName]) !== target)
            continue
        match = screen
        count += 1
    }

    return {
        screen: count === 1 ? match : null,
        ambiguous: count > 1,
        count: count
    }
}

// Resolve a configured monitor by its stable connector name first. Older
// profiles may contain a monitor model, so accept that only when it is unique.
function matchConfiguredScreen(screens, wanted) {
    var byName = uniqueMatch(screens, wanted, "name")
    if (byName.screen || byName.ambiguous)
        return byName
    return uniqueMatch(screens, wanted, "model")
}

// Preserve keyboard focus across a live PanelWindow screen migration, but do
// not steal focus back when the user had already switched to another app.
function shouldRestoreFocusAfterMigration(hasKeyboardFocus, sessionHadFocus, focusLossPending) {
    return hasKeyboardFocus === true
        || (sessionHadFocus === true && focusLossPending !== true)
}

function containsScreen(screens, candidate) {
    if (!screens || typeof screens.length !== "number" || !candidate)
        return false
    for (var i = 0; i < screens.length; ++i) {
        if (screens[i] === candidate)
            return true
    }
    return false
}

function firstAvailableScreen(screens) {
    if (!screens || typeof screens.length !== "number")
        return null
    var first = null
    for (var i = 0; i < screens.length; ++i) {
        var screen = screens[i]
        if (!screen)
            continue
        if (!first)
            first = screen
        if (hasUsableGeometry(screen))
            return screen
    }
    return first
}

function resolveScreen(screens, preferredName, fallbackName) {
    if (!screens || typeof screens.length !== "number" || screens.length === 0)
        return null

    var preferred = matchConfiguredScreen(screens, preferredName)
    if (preferred.screen)
        return preferred.screen

    var fallback = matchConfiguredScreen(screens, fallbackName)
    if (fallback.screen)
        return fallback.screen

    // A disconnected or ambiguous saved target must not make the launcher
    // disappear. Fall back to an available output, never to a model/index match.
    return firstAvailableScreen(screens)
}

// Persist a monitor override only when its identity is unambiguous. The model
// fallback keeps older configurations usable on systems without connector IDs.
function storageName(screen, screens) {
    if (!screen)
        return ""

    var name = String(screen.name === undefined || screen.name === null ? "" : screen.name).trim()
    if (name) {
        var byName = uniqueMatch(screens, name, "name")
        if (byName.screen === screen)
            return name
    }

    // A unique model is a safe compatibility key when a connector name is
    // unavailable or duplicated. Never persist either value when ambiguous.
    var model = String(screen.model === undefined || screen.model === null ? "" : screen.model).trim()
    if (!model)
        return ""
    var byModel = uniqueMatch(screens, model, "model")
    var nameCollision = uniqueMatch(screens, model, "name")
    return byModel.screen === screen && nameCollision.count === 0 ? model : ""
}

function hasUsableGeometry(screen) {
    if (!screen)
        return false
    var x = Number(screen.x)
    var y = Number(screen.y)
    var width = Number(screen.width)
    var height = Number(screen.height)
    return isFinite(x) && isFinite(y) && isFinite(width) && width > 0
        && isFinite(height) && height > 0
}

function screenForGlobalPoint(screens, globalX, globalY, fallbackScreen) {
    if (!screens || typeof screens.length !== "number")
        return null

    var x = Number(globalX)
    var y = Number(globalY)
    if (!isFinite(x) || !isFinite(y))
        return containsScreen(screens, fallbackScreen) ? fallbackScreen : firstAvailableScreen(screens)

    var nearest = null
    var nearestDistance = Number.POSITIVE_INFINITY
    for (var i = 0; i < screens.length; ++i) {
        var candidate = screens[i]
        if (!hasUsableGeometry(candidate))
            continue

        var sx = Number(candidate.x)
        var sy = Number(candidate.y)
        var width = Number(candidate.width)
        var height = Number(candidate.height)
        if (x >= sx && x < sx + width && y >= sy && y < sy + height)
            return candidate

        var closestX = Math.max(sx, Math.min(x, sx + width))
        var closestY = Math.max(sy, Math.min(y, sy + height))
        var dx = x - closestX
        var dy = y - closestY
        var distance = dx * dx + dy * dy
        if (distance < nearestDistance) {
            nearestDistance = distance
            nearest = candidate
        }
    }

    // Without any valid display rectangles there is no safe way to map a
    // global drop point to an output. Let the caller cancel the drag.
    return nearest
}
