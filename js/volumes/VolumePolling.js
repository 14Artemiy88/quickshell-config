.pragma library

// A failed volume query can finish with empty stdout while PipeWire is
// reconnecting. Never coerce that empty result to Number("") === 0: it would
// make the widget flash a false muted/zero-volume state.
function parseBackendVolumeOutput(rawOutput) {
    var output = String(rawOutput === null || rawOutput === undefined ? "" : rawOutput).trim()
    if (output === "") return null

    var fields = output.split(/\s+/)
    var volumeText = fields[0]
    if (!/^\d+(?:\.\d+)?$/.test(volumeText)) return null

    var volume = Number(volumeText)
    if (!isFinite(volume)) return null

    var muted
    if (fields.length > 1 && (fields[1] === "0" || fields[1] === "1"))
        muted = Number(fields[1])

    return { volume: volume, muted: muted }
}
