.pragma library

// The daemon owns timer runtime and durable schedule execution, not the
// visibility of the Timer widget. Keep it alive whenever settings are loaded;
// hiding the visual module must not suspend scheduled or already-running timers.
// Process exits can be transient or repeated, so recovery stays bounded.
function shouldKeepDaemonRunning(settingsLoaded) {
    return settingsLoaded === true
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
