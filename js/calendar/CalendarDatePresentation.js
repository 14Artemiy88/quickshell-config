.pragma library

// Keep calendar date presentation logic in one plain JavaScript module so the
// same production functions can be exercised by QML and the migration tests.
function isCurrentMarkedDate(calendar, key) {
    return !!key && String(key) === calendar.currentDateKey() && calendar.isCalendarDateMarked(key)
}

function calendarDayColor(config, calendar, key, day) {
    if (day < 1 || day > calendar.daysInMonth()) return config.calendarAdjacentDaysColor
    // Today always keeps its active-date color, even when it also has an event mark.
    if (String(key || "") === calendar.currentDateKey()) return config.accent
    if (calendar.isCalendarDateMarked(key)) return config.calendarWeekendColor
    if (calendar.isWeekendDateKey(key)) return config.calendarWeekendColor
    if (config.calendarPastDaysColorEnabled && calendar.isPastDateKey(key))
        return config.calendarPastDaysColor
    return config.calendarDayColor || config.text
}

// Today always uses the active-date color; hover behavior remains unchanged
// for every other day.
function calendarDayTextColor(config, calendar, key, day, hovered) {
    if (String(key || "") === calendar.currentDateKey()) return config.accent
    if (hovered) return config.accent
    return calendarDayColor(config, calendar, key, day)
}
