.pragma library

// Alarm time editing is kept separate from its QML event surface so the
// minute/hour arithmetic can be exercised by the QML-native test suite.
function adjustTarget(target, unit, direction, accelerated) {
    if (!target || !isFinite(target.getTime()) || (unit !== "hours" && unit !== "minutes"))
        return null

    const sign = Number(direction) > 0 ? 1 : -1
    const step = accelerated ? 10 : 1
    const next = new Date(target.getTime())
    if (unit === "hours")
        next.setHours(next.getHours() + sign * step)
    else
        next.setMinutes(next.getMinutes() + sign * step)
    next.setSeconds(0, 0)
    return next
}

// Middle-clicking the hour control copies only the current hour. The selected
// minute and target calendar date remain intact; alarmTarget has minute precision.
function setHourToCurrent(target, now) {
    if (!target || !isFinite(target.getTime()) || !now || !isFinite(now.getTime()))
        return null

    const next = new Date(target.getTime())
    next.setHours(now.getHours())
    next.setSeconds(0, 0)
    return next
}
