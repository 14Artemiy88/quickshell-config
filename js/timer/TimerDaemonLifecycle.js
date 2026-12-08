.pragma library

// Process exits can be transient (for example, a runtime restart) or repeated
// (for example, a missing dependency). Back off without ever spinning in a
// tight restart loop, and reset the attempt counter after a valid snapshot.
function shouldKeepDaemonRunning(settingsLoaded, timerEnabled) {
    return settingsLoaded === true && timerEnabled === true
}

function normalizedAttempt(value) {
    var attempt = Number(value)
    if (!isFinite(attempt) || attempt < 0) return 0
    return Math.min(4, Math.floor(attempt))
}

function restartDelayMs(attempt) {
    return Math.min(15000, 1000 * Math.pow(2, normalizedAttempt(attempt)))
}

function nextRestartAttempt(attempt) {
    return Math.min(4, normalizedAttempt(attempt) + 1)
}
