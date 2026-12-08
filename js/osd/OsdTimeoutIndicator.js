.pragma library

// Resolve the card-fill geometry for the shrinking and fading OSD Background.
// All coordinates are local to the card; the inset keeps the fill inside its frame.
function backgroundGeometry(width, height, inset, fraction, mode, direction) {
    var cardWidth = Math.max(0, Number(width) || 0)
    var cardHeight = Math.max(0, Number(height) || 0)
    var pad = Math.max(0, Math.min(Math.min(cardWidth, cardHeight) / 2, Number(inset) || 0))
    var availableWidth = Math.max(0, cardWidth - 2 * pad)
    var availableHeight = Math.max(0, cardHeight - 2 * pad)
    var progress = Number(fraction)
    if (!isFinite(progress)) progress = 0
    progress = Math.max(0, Math.min(1, progress))

    var shrinking = String(mode || "fade") === "shrink"
    var fillDirection = String(direction || "left-to-right")
    if (["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(fillDirection) < 0)
        fillDirection = "left-to-right"
    var horizontal = fillDirection === "left-to-right" || fillDirection === "right-to-left"
    var reverse = fillDirection === "right-to-left" || fillDirection === "bottom-to-top"
    var fillWidth = shrinking && horizontal ? availableWidth * progress : availableWidth
    var fillHeight = shrinking && !horizontal ? availableHeight * progress : availableHeight

    return {
        x: pad + (shrinking && horizontal && reverse ? availableWidth - fillWidth : 0),
        y: pad + (shrinking && !horizontal && reverse ? availableHeight - fillHeight : 0),
        width: fillWidth,
        height: fillHeight,
        opacity: shrinking ? 1 : 0.46 * progress
    }
}
