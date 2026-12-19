.pragma library

var MAX_WALLPAPERS = 300
var MAX_WALLPAPER_USAGE = 100
var MAX_RECENT_WALLPAPERS = 12
var MAX_APPLIED_WALLPAPERS = 32
var IMAGE_EXTENSION_PATTERN = /\.(?:jpe?g|png|webp|avif|bmp|gif)$/i

function isValidLocalImagePath(value) {
    var path = String(value === undefined || value === null ? "" : value).trim()
    if (!path || path === "/" || path.charAt(0) !== "/" || path.charAt(path.length - 1) === "/")
        return false
    var fileName = path.slice(path.lastIndexOf("/") + 1)
    if (!fileName || fileName === "." || fileName === "..")
        return false
    return IMAGE_EXTENSION_PATTERN.test(fileName)
}

function localFileUrl(value) {
    var path = String(value === undefined || value === null ? "" : value).trim()
    if (!isValidLocalImagePath(path))
        return ""
    var parts = path.split("/")
    for (var i = 0; i < parts.length; ++i)
        parts[i] = encodeURIComponent(parts[i])
    return "file://" + parts.join("/")
}

function normalize(value) {
    return String(value === undefined || value === null ? "" : value)
        .toLowerCase()
        .trim()
}

// Plasma owns and persists its per-output wallpaper configuration itself.
// Re-applying saved wallpapers when the Launcher is first opened is both
// unnecessary and unsafe: Qt screen order is not guaranteed to match
// Plasma's ScreenPool order. Other wallpaper backends (for example swww)
// still need the saved per-output images restored after their daemon starts.
function isPlasmaSession(currentDesktop, sessionDesktop, kdeFullSession, kdeSessionVersion) {
    var desktopHint = String(currentDesktop === undefined || currentDesktop === null ? "" : currentDesktop).trim()
    if (!desktopHint)
        desktopHint = String(sessionDesktop === undefined || sessionDesktop === null ? "" : sessionDesktop).trim()
    if (desktopHint)
        return /kde|plasma/i.test(desktopHint)
    return String(kdeFullSession === undefined || kdeFullSession === null ? "" : kdeFullSession).toLowerCase() === "true"
        || /^\d+$/.test(String(kdeSessionVersion === undefined || kdeSessionVersion === null ? "" : kdeSessionVersion).trim())
}

function shouldRestoreAppliedWallpapers(currentDesktop, sessionDesktop, kdeFullSession, kdeSessionVersion) {
    return !isPlasmaSession(currentDesktop, sessionDesktop, kdeFullSession, kdeSessionVersion)
}

function parseQuery(value) {
    var query = String(value === undefined || value === null ? "" : value).trim()
    var match = /^(?:wallpaper|wallpapers|обои)(?:\s+|$)/i.exec(query)
    if (!match)
        return { active: false, query: "", scope: "all" }

    var remainder = query.slice(match[0].length).trim()
    var firstSpace = remainder.search(/\s/)
    var firstToken = firstSpace < 0 ? remainder : remainder.slice(0, firstSpace)
    var token = normalize(firstToken)
    var randomAliases = ["random", "shuffle", "рандом", "случайно", "случайный", "случайная", "случайные", "перемешать"]
    if (randomAliases.indexOf(token) >= 0) {
        return {
            active: true,
            query: firstSpace < 0 ? "" : remainder.slice(firstSpace).trim(),
            scope: "all",
            random: true
        }
    }
    var scope = "all"
    var scopedAliases = {
        favorites: "favorites", favorite: "favorites", fav: "favorites", starred: "favorites",
        "избранное": "favorites", "избранные": "favorites",
        recent: "recent", recents: "recent", recently: "recent", history: "recent", used: "recent",
        "недавние": "recent", "последние": "recent", "история": "recent"
    }
    if (scopedAliases[token]) {
        scope = scopedAliases[token]
        remainder = firstSpace < 0 ? "" : remainder.slice(firstSpace).trim()
    }
    return { active: true, query: remainder, scope: scope }
}

function displayName(value) {
    var name = String(value === undefined || value === null ? "" : value)
    return name.replace(/\.(?:jpe?g|png|webp|avif|bmp|gif)$/i, "")
}

function normalizeEntries(value) {
    var source = Array.isArray(value) ? value : []
    var result = []
    var seen = Object.create(null)
    for (var i = 0; i < source.length && result.length < MAX_WALLPAPERS; ++i) {
        var item = source[i]
        if (!item || typeof item !== "object")
            continue
        var path = String(item.path === undefined || item.path === null ? "" : item.path).trim()
        // Catalog entries must be absolute image files, never the selected
        // directory itself (which QQuickImage would try to load as file:///).
        if (!isValidLocalImagePath(path) || seen["$" + path])
            continue
        var name = String(item.name === undefined || item.name === null ? "" : item.name).trim()
        if (!name)
            name = path.slice(path.lastIndexOf("/") + 1)
        seen["$" + path] = true
        result.push({ path: path, name: name, displayName: displayName(name) })
    }
    result.sort(function(a, b) {
        var order = a.displayName.localeCompare(b.displayName)
        return order !== 0 ? order : a.path.localeCompare(b.path)
    })
    return result
}

function emptyData() {
    return { version: 1, favorites: [], usage: [], applied: [] }
}

function normalizeData(value) {
    var source = value && typeof value === "object" ? value : {}
    var favorites = []
    var favoriteSeen = Object.create(null)
    var rawFavorites = Array.isArray(source.favorites) ? source.favorites : []
    for (var i = 0; i < rawFavorites.length && favorites.length < MAX_WALLPAPERS; ++i) {
        var path = String(rawFavorites[i] === undefined || rawFavorites[i] === null ? "" : rawFavorites[i]).trim()
        if (!isValidLocalImagePath(path) || favoriteSeen["$" + path])
            continue
        favoriteSeen["$" + path] = true
        favorites.push(path)
    }

    var usage = []
    var usageByKey = Object.create(null)
    var rawUsage = Array.isArray(source.usage) ? source.usage : []
    for (var j = 0; j < rawUsage.length; ++j) {
        var entry = rawUsage[j]
        if (!entry || typeof entry !== "object")
            continue
        var usagePath = String(entry.path === undefined || entry.path === null ? "" : entry.path).trim()
        var screen = String(entry.screenName === undefined || entry.screenName === null ? "" : entry.screenName).trim()
        var count = Math.max(0, Math.floor(Number(entry.count) || 0))
        var lastUsed = Math.max(0, Number(entry.lastUsed) || 0)
        if (!isValidLocalImagePath(usagePath) || !screen || count < 1 || lastUsed <= 0)
            continue
        var key = usagePath + "\n" + screen.toLowerCase()
        var normalized = { path: usagePath, screenName: screen, count: count, lastUsed: lastUsed }
        var old = usageByKey["$" + key]
        if (!old || normalized.lastUsed > old.lastUsed || (normalized.lastUsed === old.lastUsed && normalized.count > old.count))
            usageByKey["$" + key] = normalized
    }
    Object.keys(usageByKey).forEach(function(key) { usage.push(usageByKey[key]) })
    usage.sort(function(a, b) { return b.lastUsed - a.lastUsed })
    if (usage.length > MAX_WALLPAPER_USAGE)
        usage = usage.slice(0, MAX_WALLPAPER_USAGE)

    // Keep the last successfully installed wallpaper per output separately
    // from bounded usage history. Older v1 files have no `applied` field, so
    // migrate their latest successful usage entry for each screen.
    var appliedByScreen = Object.create(null)
    var rawApplied = Array.isArray(source.applied) ? source.applied : []
    for (var k = 0; k < rawApplied.length; ++k) {
        var appliedEntry = rawApplied[k]
        if (!appliedEntry || typeof appliedEntry !== "object")
            continue
        var appliedPath = String(appliedEntry.path === undefined || appliedEntry.path === null ? "" : appliedEntry.path).trim()
        var appliedScreen = String(appliedEntry.screenName === undefined || appliedEntry.screenName === null ? "" : appliedEntry.screenName).trim()
        var appliedAt = Math.max(0, Number(appliedEntry.lastApplied === undefined ? appliedEntry.lastUsed : appliedEntry.lastApplied) || 0)
        if (!isValidLocalImagePath(appliedPath) || !appliedScreen || appliedAt <= 0)
            continue
        var appliedKey = "$" + appliedScreen.toLowerCase()
        var oldApplied = appliedByScreen[appliedKey]
        if (!oldApplied || appliedAt >= oldApplied.lastApplied)
            appliedByScreen[appliedKey] = { path: appliedPath, screenName: appliedScreen, lastApplied: appliedAt }
    }
    for (var u = 0; u < usage.length; ++u) {
        var usageEntry = usage[u]
        var usageKey = "$" + usageEntry.screenName.toLowerCase()
        var currentApplied = appliedByScreen[usageKey]
        if (!currentApplied || usageEntry.lastUsed > currentApplied.lastApplied)
            appliedByScreen[usageKey] = {
                path: usageEntry.path,
                screenName: usageEntry.screenName,
                lastApplied: usageEntry.lastUsed
            }
    }
    var applied = Object.keys(appliedByScreen).map(function(key) { return appliedByScreen[key] })
    applied.sort(function(a, b) { return b.lastApplied - a.lastApplied })
    if (applied.length > MAX_APPLIED_WALLPAPERS)
        applied = applied.slice(0, MAX_APPLIED_WALLPAPERS)

    return { version: 1, favorites: favorites, usage: usage, applied: applied }
}

function parseData(contents) {
    try {
        return normalizeData(JSON.parse(String(contents === undefined || contents === null ? "" : contents)))
    } catch (error) {
        return emptyData()
    }
}

function serializeData(value) {
    var normalized = normalizeData(value)
    return JSON.stringify(normalized)
}

function toggleFavorite(value, path) {
    var data = normalizeData(value)
    var wanted = String(path === undefined || path === null ? "" : path).trim()
    if (!isValidLocalImagePath(wanted))
        return data
    var result = []
    var found = false
    for (var i = 0; i < data.favorites.length; ++i) {
        if (data.favorites[i] === wanted) {
            found = true
            continue
        }
        result.push(data.favorites[i])
    }
    if (!found)
        result.unshift(wanted)
    return normalizeData({ version: 1, favorites: result, usage: data.usage, applied: data.applied })
}

function recordUsage(value, path, screenNameValue, timestamp) {
    var data = normalizeData(value)
    var wanted = String(path === undefined || path === null ? "" : path).trim()
    var screen = String(screenNameValue === undefined || screenNameValue === null ? "" : screenNameValue).trim()
    var time = Math.max(0, Number(timestamp) || 0)
    if (!isValidLocalImagePath(wanted) || !screen || time <= 0)
        return data
    var key = wanted + "\n" + screen.toLowerCase()
    var nextUsage = []
    var nextCount = 1
    for (var i = 0; i < data.usage.length; ++i) {
        var item = data.usage[i]
        if ((item.path + "\n" + item.screenName.toLowerCase()) === key) {
            nextCount = item.count + 1
            continue
        }
        nextUsage.push(item)
    }
    nextUsage.unshift({ path: wanted, screenName: screen, count: nextCount, lastUsed: time })
    return normalizeData({ version: 1, favorites: data.favorites, usage: nextUsage, applied: data.applied })
}

function recordAppliedWallpaper(value, path, screenNameValue, timestamp) {
    var data = normalizeData(value)
    var wanted = String(path === undefined || path === null ? "" : path).trim()
    var screen = String(screenNameValue === undefined || screenNameValue === null ? "" : screenNameValue).trim()
    var time = Math.max(0, Number(timestamp) || 0)
    if (!isValidLocalImagePath(wanted) || !screen || time <= 0)
        return data
    var key = screen.toLowerCase()
    var applied = data.applied.filter(function(item) { return item.screenName.toLowerCase() !== key })
    applied.unshift({ path: wanted, screenName: screen, lastApplied: time })
    return normalizeData({ version: 1, favorites: data.favorites, usage: data.usage, applied: applied })
}

function recordSuccessfulApply(value, path, screenNameValue, timestamp) {
    var data = recordUsage(value, path, screenNameValue, timestamp)
    return recordAppliedWallpaper(data, path, screenNameValue, timestamp)
}

function appliedWallpapers(value) {
    return normalizeData(value).applied.slice()
}

function applyMutations(value, mutations) {
    var data = normalizeData(value)
    var changes = Array.isArray(mutations) ? mutations : []
    for (var i = 0; i < changes.length; ++i) {
        var mutation = changes[i] || {}
        var type = String(mutation.type || "")
        if (type === "toggleFavorite")
            data = toggleFavorite(data, mutation.path)
        else if (type === "recordUsage")
            data = recordUsage(data, mutation.path, mutation.screenName, mutation.timestamp)
        else if (type === "recordSuccessfulApply")
            data = recordSuccessfulApply(data, mutation.path, mutation.screenName, mutation.timestamp)
    }
    return data
}

function isFavorite(value, path) {
    var data = normalizeData(value)
    var wanted = String(path === undefined || path === null ? "" : path)
    return data.favorites.indexOf(wanted) !== -1
}

function recentUsageForScreen(value, screenNameValue) {
    var data = normalizeData(value)
    var wanted = String(screenNameValue === undefined || screenNameValue === null ? "" : screenNameValue).trim().toLowerCase()
    if (!wanted)
        return []
    return data.usage.filter(function(item) {
        return item.screenName.toLowerCase() === wanted
    }).sort(function(a, b) { return b.lastUsed - a.lastUsed }).slice(0, MAX_RECENT_WALLPAPERS)
}

function buildResults(query, entries, scoreFunction, maxResults, storedData, scopeValue, screenNameValue) {
    var normalizedQuery = normalize(query)
    var catalog = normalizeEntries(entries)
    var data = normalizeData(storedData)
    var scope = String(scopeValue || "all")
    if (scope !== "favorites" && scope !== "recent") scope = "all"
    var favoriteIndexes = Object.create(null)
    for (var fi = 0; fi < data.favorites.length; ++fi)
        favoriteIndexes["$" + data.favorites[fi]] = fi
    var recentEntries = recentUsageForScreen(data, screenNameValue)
    var recentByPath = Object.create(null)
    for (var ri = 0; ri < recentEntries.length; ++ri)
        recentByPath["$" + recentEntries[ri].path] = recentEntries[ri]

    var recentSet = Object.create(null)
    if (scope === "recent") {
        for (var rj = 0; rj < recentEntries.length; ++rj)
            recentSet["$" + recentEntries[rj].path] = true
    }

    var matches = []
    var limit = Math.max(1, Math.min(MAX_WALLPAPERS, Math.floor(Number(maxResults) || MAX_WALLPAPERS)))
    for (var i = 0; i < catalog.length; ++i) {
        var item = catalog[i]
        var favoriteIndex = Object.prototype.hasOwnProperty.call(favoriteIndexes, "$" + item.path)
            ? favoriteIndexes["$" + item.path] : -1
        var usage = recentByPath["$" + item.path] || null
        if (scope === "favorites" && favoriteIndex < 0)
            continue
        if (scope === "recent" && !recentSet["$" + item.path])
            continue

        var score = 0
        if (normalizedQuery !== "") {
            if (typeof scoreFunction !== "function")
                continue
            var displayScore = Number(scoreFunction(item.displayName, normalizedQuery))
            var fileScore = Number(scoreFunction(item.name, normalizedQuery))
            if (!isFinite(displayScore)) displayScore = -1
            if (!isFinite(fileScore)) fileScore = -1
            score = Math.max(displayScore, fileScore)
            if (score < 0)
                continue
        }
        matches.push({
            kind: "wallpaper",
            path: item.path,
            fileName: item.name,
            name: item.displayName,
            score: score,
            order: i,
            isFavorite: favoriteIndex >= 0,
            favoriteOrder: favoriteIndex,
            usageCount: usage ? usage.count : 0,
            lastUsed: usage ? usage.lastUsed : 0,
            recentOnSelectedScreen: !!usage
        })
    }

    matches.sort(function(a, b) {
        if (normalizedQuery !== "" && b.score !== a.score)
            return b.score - a.score
        if (scope === "favorites" && a.favoriteOrder !== b.favoriteOrder)
            return a.favoriteOrder - b.favoriteOrder
        if (scope === "recent" && b.lastUsed !== a.lastUsed)
            return b.lastUsed - a.lastUsed
        if (scope === "all") {
            if (a.isFavorite !== b.isFavorite) return a.isFavorite ? -1 : 1
            if (a.isFavorite && b.isFavorite && a.favoriteOrder !== b.favoriteOrder)
                return a.favoriteOrder - b.favoriteOrder
            if ((a.lastUsed > 0) !== (b.lastUsed > 0)) return a.lastUsed > 0 ? -1 : 1
            if (a.lastUsed > 0 && b.lastUsed > 0 && a.lastUsed !== b.lastUsed)
                return b.lastUsed - a.lastUsed
        }
        return a.order - b.order
    })
    return matches.slice(0, limit)
}


function chooseRandomEntry(entries, storedData, screenNameValue, randomValue) {
    var catalog = normalizeEntries(entries)
    if (!catalog.length)
        return null

    // Avoid immediately selecting the wallpaper most recently applied through
    // this picker on the same display, unless it is the only available image.
    var recent = recentUsageForScreen(storedData, screenNameValue)
    var currentPath = recent.length ? String(recent[0].path || "") : ""
    var candidates = catalog.filter(function(item) { return item.path !== currentPath })
    if (!candidates.length)
        candidates = catalog

    var sample = Number(randomValue)
    if (!isFinite(sample)) sample = 0
    sample = Math.max(0, Math.min(0.999999999999, sample))
    var index = Math.floor(sample * candidates.length)
    var selected = candidates[index]
    return selected ? { path: selected.path, name: selected.displayName } : null
}

// Wallpaper backends need the actual output connector (for example DP-2),
// not a display model or a transient position in Quickshell.screens. Keep
// unnamed outputs visible in the picker, but never treat their labels as IDs.
function screenName(screen, index) {
    if (!screen || typeof screen !== "object")
        return ""
    return String(screen.name === undefined || screen.name === null ? "" : screen.name).trim()
}

function screenLabel(screen, index) {
    var outputName = screenName(screen, index)
    if (outputName)
        return outputName
    var model = String(screen && screen.model !== undefined && screen.model !== null ? screen.model : "").trim()
    var number = Math.max(1, Math.floor(Number(index) || 0) + 1)
    return model ? model + " · экран " + number + " · выход не определён" : "Экран " + number + " · выход не определён"
}

function screenIndex(screens, selectedName) {
    var wanted = String(selectedName === undefined || selectedName === null ? "" : selectedName).trim().toLowerCase()
    if (!screens || typeof screens.length !== "number" || !wanted)
        return -1
    var match = -1
    for (var i = 0; i < screens.length; ++i) {
        var screen = screens[i]
        if (screenName(screen, i).toLowerCase() !== wanted)
            continue
        // Duplicate connector identifiers are ambiguous. Refuse to guess
        // rather than silently applying a wallpaper to the first match.
        if (match >= 0)
            return -1
        match = i
    }
    return match
}

// The physical-screen indication must never fall back to a model name,
// position, or first matching output. The selected connector is exact and
// case-sensitive; screenIndex additionally rejects case-insensitive duplicates.
function isWallpaperTargetScreen(screens, candidateScreen, selectedConnector) {
    var selected = String(selectedConnector === undefined || selectedConnector === null ? "" : selectedConnector).trim()
    var candidate = screenName(candidateScreen, -1)
    if (!selected || !candidate || candidate !== selected)
        return false
    return screenIndex(screens, selected) >= 0
}

// Keep the profile representation deliberately narrow: connector names are
// exact, non-empty strings and directory values are non-empty paths. Unknown
// (currently disconnected) connector keys are retained for later reconnection.
function isPlainDirectoryOverrideMap(value) {
    if (!value || typeof value !== "object" || Array.isArray(value))
        return false
    try {
        var prototype = Object.getPrototypeOf(value)
        return prototype === Object.prototype || prototype === null
    } catch (error) {
        return false
    }
}

function setOwnDirectoryValue(target, key, value) {
    // Define __proto__ as data too; ordinary assignment would mutate the
    // result object's prototype instead of storing a connector key.
    Object.defineProperty(target, key, {
        value: value, enumerable: true, configurable: true, writable: true
    })
}

function normalizeDirectoryOverrides(value) {
    var result = {}
    if (!isPlainDirectoryOverrideMap(value))
        return result

    var keys = Object.keys(value)
    for (var i = 0; i < keys.length; ++i) {
        var key = keys[i]
        // screenName() trims the physical connector name. Reject malformed
        // stored keys instead of rewriting them into a different identity.
        if (!key || key !== key.trim())
            continue
        var path = value[key]
        if (typeof path !== "string")
            continue
        path = path.trim()
        if (!path)
            continue
        setOwnDirectoryValue(result, key, path)
    }
    return result
}

function exactDirectoryOverride(overrides, connectorName) {
    var name = String(connectorName === undefined || connectorName === null ? "" : connectorName)
    if (!name || name !== name.trim() || !isPlainDirectoryOverrideMap(overrides))
        return ""
    if (!Object.prototype.hasOwnProperty.call(overrides, name))
        return ""
    var path = overrides[name]
    return typeof path === "string" ? path.trim() : ""
}

// Return a fresh map for Settings edits. Empty paths remove the exact key;
// unrelated and disconnected connector entries are preserved.
function setDirectoryOverride(value, connectorName, pathValue) {
    var key = String(connectorName === undefined || connectorName === null ? "" : connectorName)
    var next = normalizeDirectoryOverrides(value)
    if (!key || key !== key.trim())
        return next
    var path = String(pathValue === undefined || pathValue === null ? "" : pathValue).trim()
    if (path)
        setOwnDirectoryValue(next, key, path)
    else
        delete next[key]
    return next
}

// Match the legacy Launcher path expansion exactly, including the empty global
// default and home-relative paths. This helper does not touch the filesystem.
function expandWallpaperDirectory(configuredPath, homeDirectory) {
    var configured = String(configuredPath === undefined || configuredPath === null ? "" : configuredPath).trim()
    var home = String(homeDirectory === undefined || homeDirectory === null ? "" : homeDirectory)
    if (configured === "")
        return home + "/Pictures/Wallpapers"
    if (configured === "~") return home
    if (configured.indexOf("~/") === 0) return home + "/" + configured.slice(2)
    if (configured === "$HOME") return home
    if (configured.indexOf("$HOME/") === 0) return home + "/" + configured.slice(6)
    if (configured.charAt(0) === "/") return configured
    return home !== "" ? home + "/" + configured : configured
}

// Only a uniquely resolvable live connector may receive its own override. The
// lookup key is taken from the connected Screen object itself, preserving its
// exact case; missing and ambiguous selections use the unchanged global path.
function effectiveWallpaperDirectory(overrides, screens, selectedScreenName, globalDirectory, homeDirectory) {
    var configured = globalDirectory
    var index = screenIndex(screens, selectedScreenName)
    if (index >= 0) {
        var connector = screenName(screens[index], index)
        var override = exactDirectoryOverride(overrides, connector)
        if (override)
            configured = override
    }
    return expandWallpaperDirectory(configured, homeDirectory)
}

// Catalogue responses are asynchronous and a cancelled process may still emit
// stdout/exit notifications after a newer request has started. Keep the
// generation decisions pure so the exact acceptance boundary can be tested
// independently of a live Quickshell Process instance.
function isWallpaperCatalogResponseCurrent(response, pendingGeneration) {
    if (!response || typeof response !== "object" || Array.isArray(response)
            || !Array.isArray(response.items)
            || response.generation === undefined || response.generation === null
            || String(response.generation).trim() === "")
        return false
    var generation = Number(response.generation)
    var pending = Number(pendingGeneration)
    return isFinite(generation) && isFinite(pending)
        && generation >= 0 && Math.floor(generation) === generation
        && pending >= 0 && Math.floor(pending) === pending
        && generation === pending
}

function shouldAcceptWallpaperCatalogExit(processRunning, catalogLoading, processGeneration,
        pendingGeneration, completedGeneration) {
    var process = Number(processGeneration)
    var pending = Number(pendingGeneration)
    var completed = Number(completedGeneration)
    return !processRunning && !!catalogLoading
        && isFinite(process) && isFinite(pending) && process === pending
        && completed !== process
}

// Build the Settings editor inventory without inventing identities. A connector
// is editable only when it is unique under the same case-insensitive ambiguity
// rule used by screenIndex(); stored keys themselves remain case-sensitive.
function directoryOverrideInventory(screens, value) {
    var overrides = normalizeDirectoryOverrides(value)
    var source = screens && typeof screens.length === "number" ? screens : []
    var namesByKey = Object.create(null)
    var unnamedCount = 0

    for (var i = 0; i < source.length; ++i) {
        var name = screenName(source[i], i)
        if (!name) {
            unnamedCount += 1
            continue
        }
        var folded = name.toLowerCase()
        var countKey = "$" + folded
        if (!namesByKey[countKey])
            namesByKey[countKey] = []
        namesByKey[countKey].push(name)
    }

    var connected = []
    var ambiguous = []
    var connectedExact = Object.create(null)
    var ambiguousFolded = Object.create(null)
    var seenConnected = Object.create(null)
    Object.keys(namesByKey).forEach(function(countKey) {
        var names = namesByKey[countKey]
        if (names.length > 1) {
            ambiguousFolded[countKey] = true
            ambiguous.push({ names: names.slice(), count: names.length })
            return
        }
        var exactName = names[0]
        connectedExact["$" + exactName] = true
        if (!seenConnected["$" + exactName]) {
            connected.push({ name: exactName })
            seenConnected["$" + exactName] = true
        }
    })

    // Preserve disconnected/renamed keys exactly as saved. Case-only
    // mismatches are not silently rebound to a different physical connector.
    var disconnected = []
    var ambiguousOverrides = []
    var keys = Object.keys(overrides).sort(function(a, b) { return a < b ? -1 : (a > b ? 1 : 0) })
    for (var j = 0; j < keys.length; ++j) {
        var key = keys[j]
        var entry = { name: key, path: overrides[key] }
        if (ambiguousFolded["$" + key.toLowerCase()])
            ambiguousOverrides.push(entry)
        else if (!connectedExact["$" + key])
            disconnected.push(entry)
    }

    return {
        connected: connected,
        ambiguous: ambiguous,
        disconnected: disconnected,
        ambiguousOverrides: ambiguousOverrides,
        unnamedCount: unnamedCount
    }
}

function moveGridIndex(currentIndex, direction, columns, count) {
    var total = Math.max(0, Math.floor(Number(count) || 0))
    var cols = Math.max(1, Math.floor(Number(columns) || 1))
    var current = Math.floor(Number(currentIndex))
    if (!total || !isFinite(current) || current < 0 || current >= total)
        return -1

    var row = Math.floor(current / cols)
    var column = current % cols
    var targetRow = row
    var targetColumn = column
    switch (String(direction || "").toLowerCase()) {
    case "left": targetColumn -= 1; break
    case "right": targetColumn += 1; break
    case "up": targetRow -= 1; break
    case "down": targetRow += 1; break
    default: return current
    }

    var rowCount = Math.ceil(total / cols)
    if (targetRow < 0)
        targetRow = rowCount - 1
    else if (targetRow >= rowCount)
        targetRow = 0
    var itemsInTargetRow = Math.min(cols, total - targetRow * cols)
    if (targetColumn < 0 || targetColumn >= cols)
        return current
    // When moving vertically into a shorter final row, select its last tile.
    if (targetColumn >= itemsInTargetRow)
        targetColumn = itemsInTargetRow - 1
    var target = targetRow * cols + targetColumn
    return target >= 0 && target < total ? target : current
}

function emptyStateMessage(loading, error, directory, hasEntries, query, scopeValue, screenNameValue) {
    var scope = String(scopeValue || "all")
    if (loading)
        return "Загружаем обои…"
    if (String(error || "") === "directory-not-found")
        return "Папка с обоями не найдена: " + String(directory || "") + "\nУкажите существующую папку в настройках Launcher."
    if (String(error || "") !== "")
        return "Не удалось прочитать каталог обоев. Проверьте права доступа к папке."
    if (scope === "favorites")
        return normalize(query) !== ""
            ? "Среди избранных обоев нет совпадений."
            : "Избранных обоев в этой папке пока нет. Нажмите ☆ на плитке, чтобы добавить изображение."
    if (scope === "recent")
        return normalize(query) !== ""
            ? "Среди недавно установленных обоев нет совпадений для этого экрана."
            : "На экране " + String(screenNameValue || "") + " пока нет недавно установленных обоев."
    if (Number(hasEntries) > 0 && normalize(query) !== "")
        return "По этому запросу обои не найдены. Попробуйте другое название."
    return "В выбранной папке пока нет изображений. Поддерживаются JPG, PNG, WebP, AVIF, BMP и GIF."
}

