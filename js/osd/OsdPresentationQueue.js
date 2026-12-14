.pragma library

// SystemOsd currently supports exactly these three presentation modes. Keep
// the shared queue bounded to the real producers even if a malformed caller
// or stale future event supplies an unknown mode.
function isSupportedMode(mode) {
    var key = String(mode || "").trim()
    return key === "volume" || key === "media" || key === "dnd"
}

// Decide how an event joins the shared OSD lifecycle. A new presentation
// must not replace content while the previous one is still animating out.
// Only updates for the currently visible mode may refresh it in place.
function requestAction(osdVisible, windowActive, activeMode, requestedMode) {
    var current = String(activeMode || "")
    var requested = String(requestedMode || "").trim()
    if (!isSupportedMode(requested))
        return "ignore"
    if (osdVisible === true && current && current === requested)
        return "update"
    if (osdVisible === true || windowActive === true)
        return "enqueue"
    return "show"
}

function currentGeneration(generations, mode) {
    var key = String(mode || "").trim()
    var value = Number((generations || ({}))[key])
    return isFinite(value) && value >= 0 ? Math.floor(value) : 0
}

// Increment a presentation's generation whenever it is disabled. A queued
// item from an earlier enabled period can then never become current again,
// even if a rapid disable/enable sequence races with queue advancement.
function advanceGeneration(generations, mode) {
    var key = String(mode || "").trim()
    var next = Object.assign({}, generations || ({}))
    if (!key)
        return { generations: next, generation: 0 }

    next[key] = currentGeneration(next, key) + 1
    return { generations: next, generation: next[key] }
}

// A queued Volume presentation represents the newest audio snapshot, but a
// device-switch notification must survive later level/mute updates while it
// waits behind Media or DND. Keep the latest non-empty output label and merge
// that one-shot presentation intent; other OSD modes remain replace-latest.
function mergeEventPayload(mode, previousPayload, nextPayload) {
    if (mode !== "volume") return nextPayload

    var previous = previousPayload && typeof previousPayload === "object"
        ? previousPayload : ({})
    var next = nextPayload && typeof nextPayload === "object"
        ? nextPayload : ({})
    var deviceChangePending = previous.outputDeviceChanged === true
        || next.outputDeviceChanged === true
    if (!deviceChangePending) return nextPayload

    var outputName = String(next.outputDeviceName || "").trim()
    if (outputName === "")
        outputName = String(previous.outputDeviceName || "").trim()

    var merged = Object.assign({}, next)
    merged.outputDeviceChanged = true
    merged.outputDeviceName = outputName
    return merged
}

// Keep at most one pending event per OSD presentation. Repeated updates for a
// mode replace its payload and generation without changing its queue position.
function enqueue(queue, mode, payload, generation) {
    var source = Array.isArray(queue) ? queue : []
    var key = String(mode || "").trim()
    if (!isSupportedMode(key)) return source.slice()

    var itemGeneration = Number(generation)
    if (!isFinite(itemGeneration) || itemGeneration < 0)
        itemGeneration = 0
    itemGeneration = Math.floor(itemGeneration)

    // Rebuild rather than replacing the first matching entry in place. This
    // also repairs duplicate same-mode entries defensively: stale generations
    // are discarded, the first current-generation slot keeps its FIFO place,
    // and the latest payload wins even if the source already had duplicates.
    var next = []
    var matchingIndex = -1
    for (var i = 0; i < source.length; ++i) {
        var item = source[i]
        if (!item || String(item.mode || "") !== key) {
            next.push(item)
            continue
        }

        var existingGeneration = Number(item.generation)
        if (!isFinite(existingGeneration) || existingGeneration < 0)
            existingGeneration = 0
        existingGeneration = Math.floor(existingGeneration)
        if (existingGeneration !== itemGeneration)
            continue

        if (matchingIndex < 0) {
            matchingIndex = next.length
            next.push({
                mode: key,
                payload: mergeEventPayload(key, item.payload, payload),
                generation: itemGeneration
            })
        } else {
            // Keep a single slot for this mode and let the most recent event
            // replace its payload without moving it behind later OSD types.
            next[matchingIndex] = {
                mode: key,
                payload: mergeEventPayload(key, next[matchingIndex].payload, payload),
                generation: itemGeneration
            }
        }
    }

    if (matchingIndex < 0)
        next.push({ mode: key, payload: payload, generation: itemGeneration })
    return next
}

// Drop queued events from disabled modes and from an earlier enabled period.
// This is a second line of defence in addition to immediate cancellation.
function retainCurrent(queue, generations, enabledModes) {
    var source = Array.isArray(queue) ? queue : []
    var enabled = enabledModes || ({})
    var next = []
    // The first valid slot determines FIFO order; later duplicates only
    // replace its payload. A null-prototype lookup keeps reconciliation O(n)
    // even when repairing a corrupted queue containing many duplicate items.
    var positions = Object.create(null)
    for (var i = 0; i < source.length; ++i) {
        var item = source[i]
        if (!item) continue
        var key = String(item.mode || "").trim()
        if (!isSupportedMode(key) || enabled[key] !== true) continue

        var expected = currentGeneration(generations, key)
        var actual = Number(item.generation)
        if (!isFinite(actual) || actual < 0)
            actual = 0
        actual = Math.floor(actual)
        if (actual !== expected) continue

        var normalized = { mode: key, payload: item.payload, generation: actual }
        if (Object.prototype.hasOwnProperty.call(positions, key)) {
            var existing = next[positions[key]]
            existing.payload = mergeEventPayload(key, existing.payload, item.payload)
        } else {
            positions[key] = next.length
            next.push(normalized)
        }
    }
    return next
}

// The next presentation may start only after the shared visibility host has
// completed its exit transition. This predicate is shared by the animation
// completion signal and the timer fallback used when animations are disabled.
function canAdvanceAfterHide(osdVisible, windowActive, transitionRunning) {
    return osdVisible !== true && windowActive === true && transitionRunning !== true
}

function dequeue(queue) {
    var next = Array.isArray(queue) ? queue.slice() : []
    if (next.length === 0)
        return { queue: next, item: null }

    var item = next.shift()
    return { queue: next, item: item }
}

function removeMode(queue, mode) {
    var source = Array.isArray(queue) ? queue : []
    var key = String(mode || "")
    var next = []
    for (var i = 0; i < source.length; ++i) {
        if (source[i] && String(source[i].mode || "") !== key)
            next.push(source[i])
    }
    return next
}

// Cancel one presentation without disturbing the lifecycle of the shared
// window. The caller hides the active card only when hideActive is true;
// a card already animating out must be allowed to finish that same transition.
function cancelMode(queue, activeMode, requestedMode, osdVisible, windowActive) {
    var key = String(requestedMode || "").trim()
    var active = String(activeMode || "").trim()
    var isActive = key.length > 0 && active === key && windowActive === true
    var isVisible = isActive && osdVisible === true

    return {
        queue: removeMode(queue, key),
        matchedMode: key,
        activeModeCancelled: isActive,
        hideActive: isVisible,
        preserveHideTransition: isActive && osdVisible !== true
    }
}
