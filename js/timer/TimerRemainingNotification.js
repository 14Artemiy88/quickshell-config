.pragma library

// Resolve the notifier action from an authoritative settings state and a
// complete daemon snapshot. A settings reload is transient/unknown, not proof
// that timers disappeared; only a loaded disabled state may close notifications.
function resolveSyncRequest(settingsLoaded, timerEnabled, notificationEnabled, items, fallbackItems) {
    if (settingsLoaded !== true)
        return { action: "defer", items: [] }

    if (timerEnabled !== true || notificationEnabled !== true)
        return { action: "close", items: [] }

    if (Array.isArray(items))
        return { action: "update", items: items }

    if (Array.isArray(fallbackItems))
        return { action: "update", items: fallbackItems }

    // Without a complete snapshot, preserve the last accepted notifications.
    return { action: "defer", items: [] }
}


// Timer daemon snapshots are complete collections. Keep only the newest pending
// notifier command while one Process is active; intermediate progress snapshots
// are redundant and must not create an unbounded queue of detached processes.
function enqueueLatestDispatch(pendingCommand, incomingCommand) {
    var previous = Array.isArray(pendingCommand) ? pendingCommand : []
    var incoming = Array.isArray(incomingCommand) ? incomingCommand : []
    if (incoming.length === 0) {
        return {
            pending: previous.slice(),
            accepted: false,
            coalesced: false
        }
    }
    return {
        pending: incoming.slice(),
        accepted: true,
        coalesced: previous.length > 0
    }
}

function takeLatestDispatch(pendingCommand) {
    var pending = Array.isArray(pendingCommand) ? pendingCommand : []
    if (pending.length === 0)
        return { command: [], pending: [], hasCommand: false }
    return {
        command: pending.slice(),
        pending: [],
        hasCommand: true
    }
}
