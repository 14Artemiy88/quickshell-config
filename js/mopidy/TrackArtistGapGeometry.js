.pragma library

// Shared row-split math for the two-line Mopidy track/artist presentation.
// Keeping these calculations in one module lets QML parity tests execute the
// exact production geometry instead of reimplementing its arithmetic.
function normalizedGap(value) {
    return Math.max(0, Math.min(8, Number(value) || 0))
}

function baseSplitY(rowHeight) {
    return Math.round(Number(rowHeight) * 0.57)
}

function artistLineY(baseY, gap) {
    return Number(baseY) + Math.ceil(normalizedGap(gap) / 2)
}

function artistLineHeight(rowHeight, baseY, gap) {
    return Math.max(0, Number(rowHeight) - Number(baseY) - Math.ceil(normalizedGap(gap) / 2))
}

function titleHeight(splitY, gap, progress) {
    return Math.max(1, Number(splitY) - normalizedGap(gap) * Number(progress))
}
