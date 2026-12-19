.pragma library

var VALID_ACTIONS = [
    "none",
    "options",
    "delete",
    "toggle_pause",
    "random_color",
    "restart",
    "increase_time",
    "decrease_time"
]

var ACTION_LABELS = [
    "Ничего",
    "Открыть / закрыть опции",
    "Удалить таймер",
    "Пауза / продолжить",
    "Случайный цвет",
    "Перезапустить отсчёт",
    "Добавить время",
    "Уменьшить время"
]

function actionIds() {
    return VALID_ACTIONS.slice()
}

function actionLabels() {
    return ACTION_LABELS.slice()
}

function normalizeAction(value, fallback) {
    var action = String(value === undefined || value === null ? "" : value).trim()
    if (VALID_ACTIONS.indexOf(action) >= 0)
        return action
    var safeFallback = String(fallback === undefined || fallback === null ? "" : fallback).trim()
    return VALID_ACTIONS.indexOf(safeFallback) >= 0 ? safeFallback : ""
}

function actionIndex(value) {
    return VALID_ACTIONS.indexOf(normalizeAction(value, ""))
}

function actionFromIndex(index) {
    var position = Number(index)
    if (!isFinite(position) || Math.floor(position) !== position || position < 0 || position >= VALID_ACTIONS.length)
        return "none"
    return VALID_ACTIONS[position]
}

function normalizeAdjustStep(value) {
    var step = Number(value)
    return [1, 5, 10].indexOf(step) >= 0 ? step : 1
}

function adjustStepIndex(value) {
    return [1, 5, 10].indexOf(normalizeAdjustStep(value))
}

function adjustStepFromIndex(index) {
    var values = [1, 5, 10]
    var position = Number(index)
    if (!isFinite(position) || Math.floor(position) !== position || position < 0 || position >= values.length)
        return 1
    return values[position]
}

function actionForButton(button, leftAction, middleAction, rightAction) {
    var name = String(button || "").toLowerCase()
    if (name === "left") return normalizeAction(leftAction, "options")
    if (name === "middle") return normalizeAction(middleAction, "delete")
    if (name === "right") return normalizeAction(rightAction, "random_color")
    return "none"
}

function usesAdjustStep(leftAction, middleAction, rightAction) {
    var actions = [leftAction, middleAction, rightAction]
    for (var i = 0; i < actions.length; ++i) {
        var action = normalizeAction(actions[i], "none")
        if (action === "increase_time" || action === "decrease_time")
            return true
    }
    return false
}
