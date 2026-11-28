.pragma library

// Keep the launcher surface fully visible on smaller screens when the
// requested module scale would make its configured logical dimensions overflow.
function fitScale(requestedScale, logicalWidth, logicalHeight, screenWidth, screenHeight) {
    var requested = Number(requestedScale)
    if (!isFinite(requested) || requested <= 0)
        requested = 1

    var width = Number(logicalWidth)
    var height = Number(logicalHeight)
    var availableWidth = Number(screenWidth)
    var availableHeight = Number(screenHeight)
    if (!isFinite(width) || width <= 0 || !isFinite(height) || height <= 0
            || !isFinite(availableWidth) || availableWidth <= 0
            || !isFinite(availableHeight) || availableHeight <= 0)
        return requested

    var widthFit = availableWidth / width
    var heightFit = availableHeight / height
    return Math.max(0.01, Math.min(requested, widthFit, heightFit))
}

// Geometry coordinates are stored as the visible top-left edge. A scaled
// QQuickItem transforms around its center, so convert that visual edge back to
// the unscaled item's x/y and clamp it to the selected screen.
function itemPosition(storedCoordinate, logicalSize, scale, availableSize) {
    var logical = Number(logicalSize)
    if (!isFinite(logical) || logical <= 0)
        logical = 1

    var factor = Number(scale)
    if (!isFinite(factor) || factor <= 0)
        factor = 1

    var available = Number(availableSize)
    if (!isFinite(available) || available <= 0)
        available = logical * factor

    var visualSize = logical * factor
    var coordinate = Number(storedCoordinate)
    var visualOrigin = isFinite(coordinate) && coordinate >= -10000
        ? coordinate
        : (available - visualSize) / 2
    visualOrigin = Math.max(0, Math.min(visualOrigin, Math.max(0, available - visualSize)))

    return Math.round(visualOrigin + (visualSize - logical) / 2)
}
