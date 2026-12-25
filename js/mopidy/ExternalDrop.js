.pragma library

function normalizeLocalFileUrl(value) {
    var url = String(value === undefined || value === null ? "" : value).trim()
    if (!url || /[\r\n]/.test(url))
        return ""

    // QUrl.toString() normally returns file:///... for local files. Some
    // file managers still publish the equivalent file://localhost/... form.
    if (/^file:\/\/localhost\//i.test(url))
        url = url.replace(/^file:\/\/localhost\//i, "file:///")

    // Do not accept remote file authorities, HTTP links or arbitrary text.
    // The file backend is local and Mopidy owns the media-root restrictions.
    if (!/^file:\/\/\//i.test(url))
        return ""

    return url
}

function uniqueLocalFileUrls(values) {
    if (!values || typeof values.length !== "number")
        return []

    var result = []
    for (var i = 0; i < values.length; ++i) {
        var value = values[i]
        var raw = value && typeof value.toString === "function"
            ? value.toString() : String(value === undefined || value === null ? "" : value)
        var url = normalizeLocalFileUrl(raw)
        if (url && result.indexOf(url) < 0)
            result.push(url)
    }
    return result
}

function targetForVerticalPosition(y, height, queueEmpty) {
    // An empty queue has nothing to replace, so the whole drop surface is Add.
    if (queueEmpty === true)
        return "add"

    var point = Number(y)
    var span = Number(height)
    if (!isFinite(point) || !isFinite(span) || span <= 0)
        return "add"
    return point >= span / 2 ? "replace" : "add"
}
