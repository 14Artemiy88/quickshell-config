.pragma library

// Converts the kde_global_hotkeys.sh line protocol into a stable per-action
// presentation model. It is intentionally independent from Qt/QML for tests.
function presentationTone(state) {
    switch (String(state || "")) {
    case "active":
    case "local":
        return "success"
    case "conflict":
    case "error":
        return "danger"
    case "unknown":
    case "warning":
        return "warning"
    case "connecting":
    case "suspended":
    case "inactive":
    case "unsupported":
    case "unassigned":
    default:
        return "muted"
    }
}

var GLOBAL_ACTIONS = [
    { uniqueId: "toggle_launcher", actionId: "shell.toggleLauncher" },
    { uniqueId: "open_dashboard", actionId: "shell.openDashboard" },
    { uniqueId: "open_settings", actionId: "shell.openSettings" },
    { uniqueId: "toggle_dnd", actionId: "shell.toggleDnd" },
    { uniqueId: "toggle_power_window", actionId: "shell.togglePowerWindow" }
]

function emptyStatus() {
    return { state: "unassigned", message: "" }
}

// Background startup/reconnect checks must not look like a failed user
// assignment. Only a result produced after an explicit binding change is
// allowed to surface a red conflict/error message in Settings.
function settingsPresentationStatus(status, reportFailure) {
    if (!status) return emptyStatus()
    var state = String(status.state || "")
    if (!reportFailure && (state === "error" || state === "conflict"))
        return { state: "unknown", message: "" }
    return status
}

function hasExplicitBindingChange(previousSignature, nextSignature) {
    var previous = String(previousSignature || "")
    var next = String(nextSignature || "")
    return previous.length > 0 && next.length > 0 && previous !== next
}

function actionByUniqueId(uniqueId) {
    var wanted = String(uniqueId || "")
    for (var i = 0; i < GLOBAL_ACTIONS.length; ++i)
        if (GLOBAL_ACTIONS[i].uniqueId === wanted) return GLOBAL_ACTIONS[i]
    return null
}

function hasSequence(sequences, actionId) {
    return !!String(sequences && sequences[actionId] || "").trim()
}

function sequenceIsModifierOnly(sequence) {
    var parts = String(sequence || "").split("+")
    if (parts.length < 2) return false
    for (var i = 0; i < parts.length; ++i) {
        var token = parts[i].trim().toLowerCase()
        if (token !== "ctrl" && token !== "alt" && token !== "shift" && token !== "meta")
            return false
    }
    return true
}

function localFallbackStatuses(sequences, notificationsEnabled) {
    var result = ({})
    for (var i = 0; i < GLOBAL_ACTIONS.length; ++i) {
        var action = GLOBAL_ACTIONS[i]
        var sequence = String(sequences && sequences[action.actionId] || "").trim()
        if (!sequence) {
            result[action.actionId] = emptyStatus()
        } else if (action.actionId === "shell.toggleDnd" && !notificationsEnabled) {
            result[action.actionId] = {
                state: "inactive",
                message: "Недоступно: модуль «Уведомления» выключен."
            }
        } else if (sequenceIsModifierOnly(sequence)) {
            result[action.actionId] = {
                state: "unsupported",
                message: "В этой среде сочетания только из модификаторов не поддерживаются; требуется KDE KGlobalAccel."
            }
        } else {
            result[action.actionId] = {
                state: "local",
                message: "Работает внутри Quickshell, когда Settings и Dashboard закрыты. Для работы поверх других приложений нужна KDE Global Shortcut."
            }
        }
    }
    return result
}

function waitingStatuses(sequences, notificationsEnabled) {
    var result = ({})
    for (var i = 0; i < GLOBAL_ACTIONS.length; ++i) {
        var action = GLOBAL_ACTIONS[i]
        var sequence = String(sequences && sequences[action.actionId] || "").trim()
        if (!sequence) {
            result[action.actionId] = emptyStatus()
        } else if (action.actionId === "shell.toggleDnd" && !notificationsEnabled) {
            result[action.actionId] = {
                state: "inactive",
                message: "Недоступно: модуль «Уведомления» выключен."
            }
        } else {
            result[action.actionId] = {
                state: "connecting",
                message: "Ожидание подключения сигнального канала KDE перед регистрацией."
            }
        }
    }
    return result
}

function suspendedStatuses(sequences, notificationsEnabled) {
    var result = ({})
    for (var i = 0; i < GLOBAL_ACTIONS.length; ++i) {
        var action = GLOBAL_ACTIONS[i]
        var sequence = String(sequences && sequences[action.actionId] || "").trim()
        if (!sequence) {
            result[action.actionId] = emptyStatus()
        } else if (action.actionId === "shell.toggleDnd" && !notificationsEnabled) {
            result[action.actionId] = {
                state: "inactive",
                message: "Недоступно: модуль «Уведомления» выключен."
            }
        } else {
            result[action.actionId] = {
                state: "suspended",
                message: "Глобальная регистрация временно приостановлена, пока открыты Settings/Dashboard или идёт запись сочетания."
            }
        }
    }
    return result
}

function failureStatuses(sequences, notificationsEnabled, errorMessage) {
    var result = ({})
    var detail = String(errorMessage || "Неизвестная ошибка KGlobalAccel.")
    for (var i = 0; i < GLOBAL_ACTIONS.length; ++i) {
        var action = GLOBAL_ACTIONS[i]
        var sequence = String(sequences && sequences[action.actionId] || "").trim()
        if (!sequence) {
            result[action.actionId] = emptyStatus()
        } else if (action.actionId === "shell.toggleDnd" && !notificationsEnabled) {
            result[action.actionId] = {
                state: "inactive",
                message: "Недоступно: модуль «Уведомления» выключен."
            }
        } else {
            result[action.actionId] = {
                state: "error",
                message: detail + (sequenceIsModifierOnly(sequence)
                    ? " Локальный fallback для сочетаний только из модификаторов недоступен."
                    : " Локальный fallback остаётся доступен внутри Quickshell, когда Settings и Dashboard закрыты.")
            }
        }
    }
    return result
}

function parseOutput(output, sequences, notificationsEnabled, targetActionIds) {
    var statuses = ({})
    var conflicts = []
    var errors = []
    var seen = ({})
    var suspended = false
    var backendError = ""
    var retryableActionIds = []
    var targetSet = ({})
    var targets = Array.isArray(targetActionIds)
        ? targetActionIds : GLOBAL_ACTIONS.map(function(item) { return item.actionId })
    for (var targetIndex = 0; targetIndex < targets.length; ++targetIndex)
        targetSet[String(targets[targetIndex] || "")] = true
    var requestId = ""
    var hasProtocolOutput = false
    var lines = String(output || "").split("\n")

    for (var i = 0; i < lines.length; ++i) {
        var parts = lines[i].trim().split("|")
        if (parts[0] === "REQUEST" && parts.length >= 2 && /^[0-9]+$/.test(parts[1])) {
            requestId = parts[1]
        } else if (parts[0] === "RESULT" && parts.length >= 3) {
            var action = actionByUniqueId(parts[1])
            if (!action || !targetSet[action.actionId]) continue
            hasProtocolOutput = true
            seen[action.actionId] = true
            var sequence = String(sequences && sequences[action.actionId] || "").trim()
            if (parts[2] === "OK") {
                statuses[action.actionId] = action.actionId === "shell.toggleDnd" && !notificationsEnabled
                    ? {
                        state: "inactive",
                        message: "Сочетание сохранено в KDE, но действие недоступно: модуль «Уведомления» выключен."
                    }
                    : {
                        state: "active",
                        message: "Глобально зарегистрировано в KDE."
                    }
            } else if (parts[2] === "CONFLICT") {
                var conflictMessage = "KDE не принял сочетание: оно занято другим глобальным shortcut. Освободи его в Параметры системы → Клавиатура → Комбинации клавиш."
                if (!sequenceIsModifierOnly(sequence))
                    conflictMessage += " Локальный fallback остаётся доступен внутри Quickshell, когда Settings и Dashboard закрыты."
                statuses[action.actionId] = { state: "conflict", message: conflictMessage }
                conflicts.push(action.actionId)
            } else if (parts[2] === "ERROR") {
                var errorCode = parts[3] || "unknown-error"
                var errorDetail = parts.slice(4).join("|").trim()
                var errorMessage = errorDetail.length > 0
                    ? "KDE отклонил регистрацию: " + errorDetail
                    : "KDE не смог активировать это сочетание."
                if (!sequenceIsModifierOnly(sequence))
                    errorMessage += " Локальный fallback остаётся доступен внутри Quickshell, когда Settings и Dashboard закрыты."
                else
                    errorMessage += " Локальный fallback для сочетаний только из модификаторов недоступен."
                statuses[action.actionId] = { state: "error", message: errorMessage }
                errors.push(parts[1])
                if (errorCode === "register-failed" || errorCode === "clear-failed"
                        || errorCode === "registration-failed")
                    retryableActionIds.push(action.actionId)
            } else if (parts[2] === "DISABLED") {
                if (!sequence) {
                    statuses[action.actionId] = emptyStatus()
                } else if (action.actionId === "shell.toggleDnd" && !notificationsEnabled) {
                    statuses[action.actionId] = {
                        state: "inactive",
                        message: "Недоступно: модуль «Уведомления» выключен."
                    }
                } else {
                    statuses[action.actionId] = {
                        state: "error",
                        message: "KDE сообщил, что назначенное сочетание неожиданно отключено. Повтори регистрацию."
                    }
                    errors.push(parts[1] + ": unexpected DISABLED")
                    retryableActionIds.push(action.actionId)
                }
            } else {
                statuses[action.actionId] = {
                    state: "error",
                    message: "KDE вернул неизвестный статус регистрации: " + String(parts[2]) + "."
                }
                errors.push(parts[1] + ": unknown status " + String(parts[2]))
                retryableActionIds.push(action.actionId)
            }
        } else if (parts[0] === "BACKEND" && parts[1] === "ERROR") {
            hasProtocolOutput = true
            backendError = parts.slice(2).join(" ") || "KGlobalAccel недоступен."
            errors.push(backendError)
        } else if (parts[0] === "STATUS" && parts[1] === "SUSPENDED") {
            hasProtocolOutput = true
            suspended = true
        }
    }

    var fallbackMessage = backendError || "KDE не вернул состояние этой регистрации. Проверь доступность KGlobalAccel."
    if (suspended) {
        statuses = suspendedStatuses(sequences, notificationsEnabled)
    } else {
        for (var j = 0; j < GLOBAL_ACTIONS.length; ++j) {
            var item = GLOBAL_ACTIONS[j]
            if (!targetSet[item.actionId] || seen[item.actionId]) continue
            if (!hasSequence(sequences, item.actionId))
                statuses[item.actionId] = emptyStatus()
            else if (item.actionId === "shell.toggleDnd" && !notificationsEnabled)
                statuses[item.actionId] = {
                    state: "inactive",
                    message: "Недоступно: модуль «Уведомления» выключен."
                }
            else if (backendError) {
                statuses[item.actionId] = failureStatuses(sequences, notificationsEnabled, fallbackMessage)[item.actionId]
                if (statuses[item.actionId] && statuses[item.actionId].state === "error")
                    retryableActionIds.push(item.actionId)
            } else {
                statuses[item.actionId] = {
                    state: "unknown",
                    message: fallbackMessage
                }
            }
        }
    }

    return {
        statuses: statuses,
        conflicts: conflicts,
        errors: errors,
        suspended: suspended,
        requestId: requestId,
        retryable: retryableActionIds.length > 0,
        retryableActionIds: retryableActionIds.filter(function(actionId, index, all) {
            return all.indexOf(actionId) === index
        }),
        hasProtocolOutput: hasProtocolOutput
    }
}
