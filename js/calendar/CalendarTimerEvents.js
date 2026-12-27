.pragma library

// Calendar only projects one-time timer records onto a concrete date. Weekly
// schedules have no single date and remain managed by the existing Timer UI.
function onceEventsForDate(events, dateKey) {
    var key = String(dateKey || "")
    if (!/^\d{4}-\d{2}-\d{2}$/.test(key) || !Array.isArray(events)) return []
    var result = events.filter(function(event) {
        return !!event && event.kind === "once" && String(event.date || "") === key
    })
    result.sort(function(a, b) {
        var byTime = String(a.time || "").localeCompare(String(b.time || ""))
        return byTime !== 0 ? byTime : String(a.id || "").localeCompare(String(b.id || ""))
    })
    return result
}

function hasOnceEventsForDate(events, dateKey) {
    return onceEventsForDate(events, dateKey).length > 0
}

function eventStatus(event) {
    if (!event) return ""
    if (event.missed === true) return "Пропущен"
    if (event.completed === true) return "Завершён"
    return event.enabled === true ? "Включён" : "Отключён"
}

function canEditOnceEvent(event, nowEpochSeconds) {
    if (!event || event.kind !== "once" || event.completed === true) return false
    var due = Number(event.nextRun)
    return isFinite(due) && due > Number(nowEpochSeconds || 0)
}

// Validate the local wall-clock value before invoking timer-schedule. JavaScript
// normalizes nonexistent DST-gap times (for example 02:30 -> 03:30); require a
// full round-trip so the Calendar form matches the scheduler's strict check.
function isFutureLocalDateTime(dateKey, clock, nowMilliseconds) {
    var day = String(dateKey || "")
    var time = String(clock || "")
    var dateMatch = /^(\d{4})-(\d{2})-(\d{2})$/.exec(day)
    var timeMatch = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(time)
    if (!dateMatch || !timeMatch) return false
    var year = Number(dateMatch[1])
    var month = Number(dateMatch[2])
    var date = Number(dateMatch[3])
    var hours = Number(timeMatch[1])
    var minutes = Number(timeMatch[2])
    var due = new Date(year, month - 1, date, hours, minutes, 0, 0)
    return due.getFullYear() === year
        && due.getMonth() === month - 1
        && due.getDate() === date
        && due.getHours() === hours
        && due.getMinutes() === minutes
        && due.getSeconds() === 0
        && due.getMilliseconds() === 0
        && due.getTime() > Number(nowMilliseconds)
}
