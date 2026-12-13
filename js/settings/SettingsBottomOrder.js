.pragma library

function normalize(order, defaults) {
    var allowed = Array.isArray(defaults) ? defaults : []
    var requested = Array.isArray(order) ? order : []
    var result = []

    for (var i = 0; i < requested.length; ++i) {
        var candidate = String(requested[i] === undefined || requested[i] === null ? "" : requested[i])
        if (candidate.length === 0 || allowed.indexOf(candidate) < 0 || result.indexOf(candidate) >= 0)
            continue
        result.push(candidate)
    }

    for (var j = 0; j < allowed.length; ++j) {
        var fallback = String(allowed[j] === undefined || allowed[j] === null ? "" : allowed[j])
        if (fallback.length > 0 && result.indexOf(fallback) < 0)
            result.push(fallback)
    }

    return result
}

// SettingsSortOrder lists the highest item first. A larger QQuickItem.z is
// painted above a smaller one, so reverse the array index for the visual stack.
function zValue(order, moduleName) {
    var values = Array.isArray(order) ? order : []
    var index = values.indexOf(String(moduleName || ""))
    return index < 0 ? 0 : values.length - index
}
