.pragma library

var ACTION_IDS = ["lock", "suspend", "hibernate", "reboot", "poweroff"]

function isLegacyFullActionSet(values) {
    var legacy = ["lock", "suspend", "reboot", "poweroff"]
    if (!Array.isArray(values) || values.length !== legacy.length) return false
    var seen = []
    for (var i = 0; i < values.length; ++i) {
        var id = String(values[i])
        if (legacy.indexOf(id) < 0 || seen.indexOf(id) >= 0) return false
        seen.push(id)
    }
    return seen.length === legacy.length
}

function isLegacyDefaultActionOrder(values) {
    var legacy = ["lock", "suspend", "reboot", "poweroff"]
    if (!Array.isArray(values) || values.length !== legacy.length) return false
    for (var i = 0; i < legacy.length; ++i)
        if (String(values[i]) !== legacy[i]) return false
    return true
}

function normalizeEnabledActions(values) {
    if (isLegacyFullActionSet(values)) {
        var migrated = values.map(function(value) { return String(value) })
        migrated.push("hibernate")
        return migrated
    }
    var source = Array.isArray(values) ? values : ACTION_IDS
    var result = []
    for (var i = 0; i < source.length; ++i) {
        var id = String(source[i] === undefined || source[i] === null ? "" : source[i])
        if (ACTION_IDS.indexOf(id) >= 0 && result.indexOf(id) < 0)
            result.push(id)
    }
    // Keep the Power window usable even if an old/corrupt profile contains an
    // empty or entirely unknown selection.
    return result.length > 0 ? result : ACTION_IDS.slice()
}

function normalizeActionOrder(values) {
    if (isLegacyDefaultActionOrder(values)) return ACTION_IDS.slice()
    var source = Array.isArray(values) ? values : ACTION_IDS
    var result = []
    for (var i = 0; i < source.length; ++i) {
        var id = String(source[i] === undefined || source[i] === null ? "" : source[i])
        if (ACTION_IDS.indexOf(id) >= 0 && result.indexOf(id) < 0)
            result.push(id)
    }
    for (var j = 0; j < ACTION_IDS.length; ++j)
        if (result.indexOf(ACTION_IDS[j]) < 0) result.push(ACTION_IDS[j])
    return result
}

function setActionEnabled(values, actionId, enabled) {
    var id = String(actionId || "")
    if (ACTION_IDS.indexOf(id) < 0) return normalizeEnabledActions(values)
    var result = normalizeEnabledActions(values)
    var index = result.indexOf(id)
    if (enabled && index < 0) result.push(id)
    else if (!enabled && index >= 0 && result.length > 1) result.splice(index, 1)
    return result
}

function visibleActions(allActions, enabledValues, orderValues) {
    var enabled = normalizeEnabledActions(enabledValues)
    var order = normalizeActionOrder(orderValues)
    var source = Array.isArray(allActions) ? allActions : []
    var result = []
    for (var i = 0; i < order.length; ++i) {
        if (enabled.indexOf(order[i]) < 0) continue
        for (var j = 0; j < source.length; ++j) {
            if (String(source[j] && source[j].id || "") === order[i]) {
                result.push(source[j])
                break
            }
        }
    }
    return result
}

function orderItems(enabledValues) {
    var enabled = normalizeEnabledActions(enabledValues)
    return [
        { id: "lock", label: enabled.indexOf("lock") >= 0 ? "Блокировка" : "Блокировка (отключена)" },
        { id: "suspend", label: enabled.indexOf("suspend") >= 0 ? "Спящий режим" : "Спящий режим (отключён)" },
        { id: "hibernate", label: enabled.indexOf("hibernate") >= 0 ? "Гибернация" : "Гибернация (отключена)" },
        { id: "reboot", label: enabled.indexOf("reboot") >= 0 ? "Перезагрузка" : "Перезагрузка (отключена)" },
        { id: "poweroff", label: enabled.indexOf("poweroff") >= 0 ? "Выключение" : "Выключение (отключено)" }
    ]
}


function gridColumns(actionCount) {
    var count = Number(actionCount)
    if (!isFinite(count) || count < 1) count = 1
    return count <= 1 ? 1 : 2
}

function isCenteredGridItem(actionCount, index) {
    var count = Number(actionCount)
    var itemIndex = Number(index)
    if (!isFinite(count) || !isFinite(itemIndex)) return false
    return count === 1 || (count > 2 && count % 2 === 1 && itemIndex === count - 1)
}

function gridColumnSpan(actionCount, index) {
    return isCenteredGridItem(actionCount, index) && Number(actionCount) > 1 ? 2 : 1
}

function cardPreferredWidth(panelWidth, actionCount) {
    var width = Number(panelWidth)
    if (!isFinite(width) || width < 1) width = 1
    var count = Number(actionCount)
    if (!isFinite(count) || count < 1) count = 1
    if (count <= 1) return Math.max(1, Math.min(280, width - 52))
    return Math.max(1, (width - 64) / 2)
}

function panelHeight(actionCount, confirmationPending) {
    var count = Number(actionCount)
    if (!isFinite(count) || count < 1) count = 1
    return (count <= 2 ? 300 : (count <= 4 ? 410 : 480)) + (confirmationPending === true ? 60 : 0)
}
