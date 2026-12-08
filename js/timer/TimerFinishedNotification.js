.pragma library

function normalizedDingValue(value) {
    if (value === true || value === 1 || value === "1") return true
    if (value === false || value === 0 || value === "0") return false
    return null
}

// Track every timer in the daemon snapshot, not only the five visible rows.
// Invalid/missing ding fields preserve the last known state until a complete
// snapshot arrives. A timer already finished on first sight is not replayed.
function updateDingState(previousState, timers) {
    var nextState = Object.assign({}, previousState || ({}))
    var present = ({})
    var finished = []
    var items = Array.isArray(timers) ? timers : []

    for (var i = 0; i < items.length; ++i) {
        var item = items[i]
        if (!item || typeof item !== "object") continue
        var file = String(item.file || "")
        if (file === "") continue
        present[file] = true

        var ding = normalizedDingValue(item.ding)
        var wasKnown = Object.prototype.hasOwnProperty.call(nextState, file)
        if (ding === null) {
            // Preserve a confirmed value. For a file first seen with an
            // incomplete snapshot, remember "unknown" so a later true value
            // can still be recognized as a live completion transition.
            if (!wasKnown) nextState[file] = null
            continue
        }

        var wasDing = wasKnown && nextState[file] === true
        if (ding && wasKnown && !wasDing)
            finished.push(item)
        nextState[file] = ding
    }

    for (var key in nextState) {
        if (!Object.prototype.hasOwnProperty.call(present, key))
            delete nextState[key]
    }

    return { state: nextState, finished: finished }
}

function normalizeMode(value) {
    var mode = String(value || "popup")
    return ["popup", "system", "both"].indexOf(mode) >= 0 ? mode : "popup"
}

function shouldSendSystem(mode) {
    return mode === "system" || mode === "both"
}

function shouldShowPopup(mode) {
    return mode === "popup" || mode === "both"
}

// Resolve delivery when the timer actually finishes, not when it starts.
// The returned value is a snapshot: changing the setting later affects only
// subsequent completion events and never reroutes an already dispatched one.
function resolveCompletionDelivery(value) {
    var mode = normalizeMode(value)
    return {
        mode: mode,
        system: shouldSendSystem(mode),
        popup: shouldShowPopup(mode)
    }
}

function notificationBody(comment, timerText) {
    var first = comment === undefined || comment === null ? "" : String(comment).trim()
    if (first !== "") return first
    var second = timerText === undefined || timerText === null ? "" : String(timerText).trim()
    return second !== "" ? second : "Время вышло"
}


function createPopupEntry(file, comment, color, timerText, deliveryMode) {
    var identity = file === undefined || file === null ? "" : String(file).trim()
    if (identity === "") return null
    var normalizedComment = comment === undefined || comment === null ? "" : String(comment)
    var normalizedColor = color === undefined || color === null ? "" : String(color)
    var normalizedTimerText = timerText === undefined || timerText === null ? "" : String(timerText)
    return {
        file: identity,
        comment: normalizedComment,
        color: normalizedColor,
        timerText: normalizedTimerText,
        deliveryMode: normalizeMode(deliveryMode),
        title: notificationBody(normalizedComment, normalizedTimerText)
    }
}

// A single timer-finished popup surface cannot display two simultaneous
// completions at once. Keep every completion in FIFO order until the current
// popup is dismissed instead of silently replacing it with the last timer.
function enqueuePopup(queue, entry) {
    var result = Array.isArray(queue) ? queue.slice() : []
    if (!entry || typeof entry !== "object" || String(entry.file || "").trim() === "")
        return result
    result.push({
        file: String(entry.file),
        comment: String(entry.comment || ""),
        color: String(entry.color || ""),
        timerText: String(entry.timerText || ""),
        deliveryMode: normalizeMode(entry.deliveryMode),
        title: notificationBody(entry.comment, entry.timerText)
    })
    return result
}

function dequeuePopup(queue) {
    var result = Array.isArray(queue) ? queue.slice() : []
    var entry = result.length > 0 ? result.shift() : null
    return { entry: entry, queue: result }
}

function systemNotificationCommand(body) {
    var text = body === undefined || body === null ? "Время вышло" : String(body)
    if (text.trim() === "") text = "Время вышло"
    return [
        "notify-send",
        "--app-name=Quickshell Widgets",
        "--urgency=normal",
        "--expire-time=8000",
        "Таймер завершён",
        text
    ]
}
