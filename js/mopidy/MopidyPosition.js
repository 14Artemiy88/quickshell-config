.pragma library

// Apply a lightweight playback-position snapshot without forcing a full queue
// refresh unless the current track, tracklist revision, or availability changes.
// Kept as a pure JS helper so QML and isolated regression tests exercise the
// exact same transition logic.
function applyPlaybackPositionSnapshot(owner, data) {
    if (!owner || !data || data.ok !== true) return false

    var nextTlid = data.current_tlid === null || data.current_tlid === undefined
        ? -1 : Number(data.current_tlid)
    if (!isFinite(nextTlid)) nextTlid = -1
    var nextPosition = Math.max(0, Number(data.position_ms ?? 0) || 0)
    var version = data.tracklist_version === null || data.tracklist_version === undefined
        ? -1 : Number(data.tracklist_version)
    if (!isFinite(version) || version < 0) version = -1

    var currentChanged = nextTlid !== Number(owner.currentTlid)
    var versionChanged = version >= 0 && version !== Number(owner.tracklistVersion)
    var refreshFullQueue = !owner.queueAvailable || currentChanged || versionChanged

    owner.currentTlid = nextTlid
    owner.currentPositionMs = nextPosition
    if (version >= 0 && !(versionChanged && owner.queueReorderDragging))
        owner.tracklistVersion = version
    if (versionChanged && owner.queueReorderDragging) {
        owner.queueRefreshPending = true
        return false
    }
    return refreshFullQueue
}
