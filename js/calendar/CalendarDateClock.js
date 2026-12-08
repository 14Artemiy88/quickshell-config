.pragma library

// Calendar day state is local-time based, just like the date grid and notes
// filenames. Compare calendar days instead of elapsed 24-hour periods so DST
// changes and month/year boundaries are handled by the Date implementation.
function localDateKey(value) {
    var date = new Date(value)
    if (!isFinite(date.getTime())) return ""
    return String(date.getFullYear()).padStart(4, "0") + "-"
        + String(date.getMonth() + 1).padStart(2, "0") + "-"
        + String(date.getDate()).padStart(2, "0")
}

function shouldRefreshDate(previous, current) {
    var previousKey = localDateKey(previous)
    var currentKey = localDateKey(current)
    return currentKey !== "" && previousKey !== currentKey
}
