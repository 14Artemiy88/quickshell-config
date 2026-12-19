.pragma library

var MODE_ORDER = ["volume", "media", "dnd"]

// Each OSD type owns a separate window and lifetime. This helper only computes
// the stable offset needed to avoid overlapping earlier active surfaces that
// share the same presentation group (notification-integrated or standalone).
function precedingStackHeight(mode, integrated, states, gap) {
    var currentMode = String(mode || "").trim()
    var currentIndex = MODE_ORDER.indexOf(currentMode)
    if (currentIndex <= 0)
        return 0

    var sharedStates = states && typeof states === "object" ? states : ({})
    var separation = Number(gap)
    if (!isFinite(separation) || separation < 0)
        separation = 0

    var total = 0
    for (var i = 0; i < currentIndex; ++i) {
        var previousMode = MODE_ORDER[i]
        var state = sharedStates[previousMode]
        if (!state || state.active !== true || (state.integrated === true) !== (integrated === true))
            continue

        var height = Number(state.height)
        if (!isFinite(height) || height < 0)
            height = 0
        total += height + separation
    }
    return total
}

function surfaceState(active, integrated, height) {
    var resolvedHeight = Number(height)
    if (!isFinite(resolvedHeight) || resolvedHeight < 0)
        resolvedHeight = 0
    return {
        active: active === true,
        integrated: integrated === true,
        height: active === true ? resolvedHeight : 0
    }
}
