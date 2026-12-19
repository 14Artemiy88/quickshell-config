.pragma library

function fontScale(mode) {
    if (mode === "compact") return 0.92
    if (mode === "wide") return 1.04
    return 1
}

function fontSize(mode, configuredSize) {
    var base = Math.max(1, Number(configuredSize) || 1)
    return Math.max(8, Math.round(base * fontScale(mode)))
}

function trackRowHeight(mode, configuredHeight) {
    var base = Math.max(1, Number(configuredHeight) || 1)
    if (mode === "compact") return Math.max(27, Math.round(base * 0.9))
    if (mode === "wide") return Math.round(base * 1.05)
    return Math.round(base)
}

function albumHeaderHeight(mode, configuredFontSize) {
    var base = Math.max(26, (Number(configuredFontSize) || 1) + 9)
    if (mode === "compact") return Math.max(24, Math.round(base * 0.92))
    if (mode === "wide") return Math.round(base * 1.04)
    return Math.round(base)
}

// Use the containing directory as a readable album label when a local track
// has no album tag. Remote/opaque Mopidy URIs deliberately keep an empty
// fallback rather than treating a host or URI token as a folder name.
function trackAlbumName(albumName, trackUri) {
    var album = String(albumName || "").trim()
    if (album) return album

    var uri = String(trackUri || "").trim()
    var path = ""
    if (uri.charAt(0) === "/") {
        path = uri.split(/[?#]/, 1)[0]
    } else if (/^file:\/\//i.test(uri)) {
        var match = uri.match(/^file:\/\/(?:localhost)?(\/[^?#]*)/i)
        if (!match) return ""
        path = match[1]
    } else {
        return ""
    }

    try {
        path = decodeURIComponent(path)
    } catch (error) {
        // A malformed escape must not make an otherwise usable local path fail.
    }
    path = path.replace(/\/+$/, "")
    var slash = path.lastIndexOf("/")
    if (slash <= 0) return ""
    var parent = path.substring(0, slash)
    var folder = parent.substring(parent.lastIndexOf("/") + 1).trim()
    return folder
}

function queueSpacing(mode) {
    if (mode === "compact") return 1
    if (mode === "wide") return 3
    return 2
}
