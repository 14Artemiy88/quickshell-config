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

// Schedule clocks are wall-time values without a calendar date. Keep the same
// one/ten-unit wheel steps as the alarm controls, carrying minute changes into
// hours and wrapping within a 24-hour day.
function adjustClockParts(hours, minutes, unit, direction, accelerated) {
    const h = Number(hours)
    const m = Number(minutes)
    if (!Number.isInteger(h) || h < 0 || h > 23
        || !Number.isInteger(m) || m < 0 || m > 59
        || (unit !== "hours" && unit !== "minutes"))
        return null

    const sign = Number(direction) > 0 ? 1 : Number(direction) < 0 ? -1 : 0
    if (sign === 0)
        return { hours: h, minutes: m }

    const step = accelerated ? 10 : 1
    const totalMinutes = h * 60 + m + sign * step * (unit === "hours" ? 60 : 1)
    const normalized = ((totalMinutes % 1440) + 1440) % 1440
    return {
        hours: Math.floor(normalized / 60),
        minutes: normalized % 60
    }
}

// Schedule hour middle-click mirrors the alarm control: copy the current local
// hour while preserving the explicitly selected minute.
function setClockHourToCurrent(hours, minutes, now) {
    const h = Number(hours)
    const m = Number(minutes)
    if (!Number.isInteger(h) || h < 0 || h > 23
        || !Number.isInteger(m) || m < 0 || m > 59
        || !now || !isFinite(now.getTime()))
        return null
    return { hours: now.getHours(), minutes: m }
}


// Duration wheel controls mirror alarm time editing: one minute per wheel
// notch, ten minutes with Shift. Countdown duration is bounded rather than
// wrapping, because zero/negative intervals and durations above one week are
// not valid schedule values.
function adjustDuration(value, direction, accelerated) {
    const current = Number(value)
    if (!Number.isInteger(current) || current < 1 || current > 10080)
        return null

    const sign = Number(direction) > 0 ? 1 : Number(direction) < 0 ? -1 : 0
    if (sign === 0)
        return current

    const step = accelerated ? 10 : 1
    return Math.max(1, Math.min(10080, current + sign * step))
}

function defaultDuration() {
    return 30
}
