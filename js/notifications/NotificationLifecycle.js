.pragma library

// Keep one suppression record per tracked notification ID. Reconciliation caused
// by unrelated DND/settings changes must not restart an already-running expiry
// deadline. A Notify(replacesId) update can explicitly request a fresh deadline.
function upsertSuppressedRecord(records, notification, now, timeout, resetDeadline) {
    var id = notification && notification.id !== undefined && notification.id !== null
        ? String(notification.id) : ""
    var source = Array.isArray(records) ? records : []
    if (id === "") return source.slice()

    var currentTime = Number(now)
    if (!isFinite(currentTime) || currentTime < 0) currentTime = 0
    var duration = Number(timeout)
    if (!isFinite(duration) || duration <= 0) duration = 0

    var previous = null
    var firstMatchIndex = -1
    var result = []
    for (var i = 0; i < source.length; ++i) {
        var record = source[i]
        if (record && String(record.id) === id) {
            if (previous === null) {
                previous = record
                firstMatchIndex = result.length
                result.push(null)
            }
            // Collapse malformed duplicates while preserving the first FIFO slot.
            continue
        }
        result.push(record)
    }

    var preserveDeadline = previous !== null && resetDeadline !== true
    var receivedAt = preserveDeadline ? Number(previous.receivedAt) : currentTime
    var expiresAt = preserveDeadline ? Number(previous.expiresAt) : (duration > 0 ? currentTime + duration : 0)
    if (!isFinite(receivedAt) || receivedAt < 0) receivedAt = currentTime
    if (!isFinite(expiresAt) || expiresAt < 0) expiresAt = duration > 0 ? currentTime + duration : 0

    var nextRecord = {
        id: id,
        notification: notification,
        receivedAt: receivedAt,
        expiresAt: expiresAt
    }
    if (firstMatchIndex >= 0) result[firstMatchIndex] = nextRecord
    else result.push(nextRecord)
    return result
}


// Deferred work belongs to the exact enabled generation in which it was
// scheduled. A rapid disable/enable cycle must not replay callbacks from before
// the module was turned off, even if it is enabled again by the time they run.
function canProcessDeferredRefresh(scheduledGeneration, currentGeneration, moduleEnabled) {
    var scheduled = Number(scheduledGeneration)
    var current = Number(currentGeneration)
    if (!isFinite(scheduled) || !isFinite(current)) return false
    return moduleEnabled === true && scheduled === current
}

// A callback from a previous module generation must not clear the pending-ID
// marker belonging to a newer callback scheduled after an off/on toggle.
function clearPendingRefreshForGeneration(pendingRefreshes, notificationId, scheduledGeneration) {
    var source = pendingRefreshes && typeof pendingRefreshes === "object" ? pendingRefreshes : ({})
    var id = notificationId === undefined || notificationId === null ? "" : String(notificationId)
    var expected = Number(scheduledGeneration)
    if (id === "" || !isFinite(expected) || Number(source[id]) !== expected)
        return Object.assign({}, source)
    var next = Object.assign({}, source)
    delete next[id]
    return next
}
