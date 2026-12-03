.pragma library

function scaledCornerRadius(baseRadius, cornerRadiusScale) {
    var base = Number(baseRadius)
    if (!isFinite(base) || base < 0) base = 0
    var scale = Number(cornerRadiusScale)
    if (!isFinite(scale)) scale = 100
    scale = Math.max(50, Math.min(150, scale))
    return Math.max(0, Math.round(base * scale / 100))
}
