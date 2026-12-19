.pragma library

// Keep image path handling shared between the Player module and Dashboard.
// Local paths may contain spaces, Cyrillic characters, URL-reserved characters
// or an existing file:// prefix; encode them exactly once before giving them
// to QtQuick.Image. Known transparent/default cover assets are not artwork.
function isPlaceholderImage(value, shellDir) {
    var path = String(value || "")
    if (path === "") return true
    if (path === String(shellDir || "") + "/assets/1px.png") return true
    return path.endsWith("/album_cover.png")
}

function imageSourceForPath(value, shellDir) {
    var path = String(value || "")
    // Player historically renders album_cover.png as its visible fallback;
    // only an empty path and the transparent 1px sentinel have no image source.
    if (path === "" || path === String(shellDir || "") + "/assets/1px.png")
        return ""

    // Preserve non-file image URLs and Qt resource/image-provider URLs.
    if (/^(https?:|data:|qrc:|image:)/i.test(path))
        return path

    var localPath = path
    if (path.startsWith("file://")) {
        localPath = path.substring(7)
        if (localPath.startsWith("localhost/"))
            localPath = localPath.substring("localhost".length)
        // Existing file URLs may already contain percent-encoding. Decode
        // first so they can be normalized once rather than double-encoded.
        try { localPath = decodeURIComponent(localPath) } catch (e) {}
    } else if (/^[A-Za-z][A-Za-z0-9+.-]*:/.test(path)) {
        return path
    }

    var encodedPath = encodeURIComponent(localPath).replace(/%2F/gi, "/")
    return "file://" + encodedPath
}

// The cover preference lives on each playerPriority entry so it follows the
// existing player order, profile snapshot, and Player General save/reset scope.
// Missing values deliberately default to visible for legacy profiles.
function isCoverEnabled(backendValue, priorityValue) {
    var backend = String(backendValue || "").trim().toLowerCase()
    if (!backend) return true
    var priority = Array.isArray(priorityValue) ? priorityValue : []
    for (var i = 0; i < priority.length; ++i) {
        var item = priority[i]
        var id = typeof item === "string" ? item : String(item && item.id || "")
        if (id.trim().toLowerCase() !== backend) continue
        return typeof item === "string" || !item || item.showCover !== false
    }
    return true
}

function normalizePriority(value) {
    var defaults = [
        "deadbeef", "mopidy", "mpv", "spotify",
        "plasma-browser-integration", "org.telegram.desktop"
    ]
    var source = Array.isArray(value) ? value : []
    var result = []
    var used = ({})
    for (var i = 0; i < source.length; ++i) {
        var item = source[i]
        var id = typeof item === "string" ? item : String(item && item.id || "")
        id = id.trim()
        if (defaults.indexOf(id) < 0 || used[id]) continue
        used[id] = true
        result.push({
            id: id,
            enabled: typeof item === "string" || !item ? true : item.enabled !== false,
            showCover: typeof item === "string" || !item ? true : item.showCover !== false
        })
    }
    for (var j = 0; j < defaults.length; ++j) {
        var defaultId = defaults[j]
        if (used[defaultId]) continue
        result.push({ id: defaultId, enabled: true, showCover: true })
    }
    return result
}
