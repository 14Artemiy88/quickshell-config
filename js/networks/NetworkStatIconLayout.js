// Layout helpers for NetworkStat. Icon offsets are intentionally excluded
// from rowHeight so moving one direction's icon never moves the other row.
.pragma library

function rowHeight(iconSize, textSize, spacing, textOffsetY) {
    var safeIconSize = Math.max(0, Number(iconSize) || 0)
    var safeTextSize = Math.max(0, Number(textSize) || 0)
    var safeSpacing = Math.max(0, Number(spacing) || 0)
    var safeTextOffset = Math.abs(Number(textOffsetY) || 0)
    return Math.max(safeIconSize, safeTextSize) + 2 * Math.max(safeSpacing, safeTextOffset)
}

function iconY(iconSize, textSize, spacing, textOffsetY, iconOffsetY) {
    var safeIconSize = Math.max(0, Number(iconSize) || 0)
    var safeTextSize = Math.max(0, Number(textSize) || 0)
    var safeSpacing = Math.max(0, Number(spacing) || 0)
    var safeTextOffset = Math.abs(Number(textOffsetY) || 0)
    var rowTopPadding = Math.max(safeSpacing, safeTextOffset)
        + Math.max(0, (Math.max(safeIconSize, safeTextSize) - safeIconSize) / 2)
    return rowTopPadding + (Number(iconOffsetY) || 0)
}
