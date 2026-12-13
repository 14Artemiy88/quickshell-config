.pragma library

// Keep a stable ListModel for the CAVA bars. The caller keeps a plain JS
// snapshot of the last normalized frame, so the hot path does not call
// per-row ListModel lookup across the QML/JavaScript boundary for every bar.
function sync(model, samples, targetCount, previousValues) {
    if (!model || typeof model.append !== "function" ||
        typeof model.remove !== "function" || typeof model.setProperty !== "function") {
        return { peak: 0, changedCount: 0, values: Array.isArray(previousValues) ? previousValues : [] }
    }

    var count = Math.max(0, Math.floor(Number(targetCount) || 0))
    while (model.count > count)
        model.remove(model.count - 1)
    while (model.count < count)
        model.append({ value: 0.0 })

    // Reuse the caller-owned JS array instead of allocating a new snapshot on
    // every audio frame. Preserve its old length for correct appended-row diffing.
    var nextValues = Array.isArray(previousValues) ? previousValues : []
    var previousCount = nextValues.length
    nextValues.length = count
    var sampleCount = Array.isArray(samples) ? samples.length : 0
    var peak = 0
    var changedCount = 0
    var scanCount = Math.max(count, sampleCount)

    for (var i = 0; i < scanCount; ++i) {
        var value = i < sampleCount ? samples[i] : 0
        if (typeof value !== "number") value = Number(value)
        if (!isFinite(value)) value = 0
        if (value > peak) peak = value

        if (i < count) {
            // Newly appended ListModel rows start at zero. For existing rows,
            // the caller's snapshot is authoritative and avoids a per-row model read.
            var previousValue = i < previousCount ? nextValues[i] : 0
            if (previousValue !== value) {
                model.setProperty(i, "value", value)
                changedCount++
            }
            nextValues[i] = value
        }
    }

    return { peak: peak, changedCount: changedCount, values: nextValues }
}
