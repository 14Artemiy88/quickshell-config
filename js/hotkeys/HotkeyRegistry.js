.pragma library

// Stable IDs represent actions owned by the shared hotkey manager. Contexts
// define where each action can fire and which bindings may safely overlap.
var ACTIONS = [
    { id: "shell.toggleLauncher", category: "Лаунчер", label: "Показать или скрыть лаунчер", description: "Работает, когда Settings и Dashboard закрыты.", defaultSequence: "", context: "shell" },
    { id: "shell.openDashboard", category: "Dashboard", label: "Открыть Dashboard", description: "Открывает панель Dashboard.", defaultSequence: "", context: "shell" },
    { id: "shell.openSettings", category: "Окно настроек", label: "Открыть настройки", description: "Открывает окно настроек.", defaultSequence: "", context: "shell" },
    { id: "shell.toggleDnd", category: "Dashboard", label: "Переключить режим Не беспокоить", description: "Включает или выключает DND, если модуль Уведомления включён.", defaultSequence: "", context: "shell" },
    { id: "shell.togglePowerWindow", category: "Питание", label: "Открыть или скрыть окно питания", description: "Открывает отдельное окно блокировки, сна, перезагрузки и выключения.", defaultSequence: "", context: "shell" },
    { id: "powerWindow.close", category: "Питание", label: "Закрыть окно питания", description: "Закрывает окно питания.", defaultSequence: "Esc", context: "powerWindow" },
    { id: "launcher.tab.1", category: "Лаунчер", label: "Перейти к вкладке 1", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+1", context: "launcher" },
    { id: "launcher.tab.2", category: "Лаунчер", label: "Перейти к вкладке 2", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+2", context: "launcher" },
    { id: "launcher.tab.3", category: "Лаунчер", label: "Перейти к вкладке 3", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+3", context: "launcher" },
    { id: "launcher.tab.4", category: "Лаунчер", label: "Перейти к вкладке 4", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+4", context: "launcher" },
    { id: "launcher.tab.5", category: "Лаунчер", label: "Перейти к вкладке 5", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+5", context: "launcher" },
    { id: "launcher.tab.6", category: "Лаунчер", label: "Перейти к вкладке 6", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+6", context: "launcher" },
    { id: "launcher.tab.7", category: "Лаунчер", label: "Перейти к вкладке 7", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+7", context: "launcher" },
    { id: "launcher.tab.8", category: "Лаунчер", label: "Перейти к вкладке 8", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+8", context: "launcher" },
    { id: "launcher.tab.9", category: "Лаунчер", label: "Перейти к вкладке 9", description: "Вкладка по текущему видимому порядку.", defaultSequence: "Alt+9", context: "launcher" },
    { id: "launcher.tab.0", category: "Лаунчер", label: "Перейти к вкладке 10", description: "Десятая вкладка по текущему видимому порядку.", defaultSequence: "Alt+0", context: "launcher" },
    { id: "launcher.showApps", category: "Лаунчер", label: "Открыть вкладку приложений", description: "Возвращает лаунчер к вкладке Apps.", defaultSequence: "Ctrl+0", context: "launcher" },
    { id: "launcher.emoji.toggleFavorite", category: "Лаунчер", label: "Добавить или убрать эмодзи из избранного", description: "Работает на вкладке Apps, когда поле поиска активно.", defaultSequence: "Ctrl+Shift+F", context: "launcher" },
    { id: "launcher.nix.openAddCommand", category: "Лаунчер", label: "Открыть команду добавления Nix-пакета", description: "Работает на вкладке Nix, когда поле поиска активно.", defaultSequence: "Ctrl+Enter", context: "launcher" },
    { id: "settings.exitMoveMode", category: "Окно настроек", label: "Завершить перемещение окна", description: "Возвращает окно настроек после перетаскивания.", defaultSequence: "Esc", context: "settingsMove" },
    { id: "settings.close", category: "Окно настроек", label: "Закрыть настройки", description: "Закрывает окно настроек.", defaultSequence: "Esc", context: "settings" },
    { id: "settings.search.next", category: "Окно настроек", label: "Следующее совпадение поиска", description: "Переходит к следующему совпадению, когда поиск не пуст.", defaultSequence: "F3", context: "settings" },
    { id: "settings.search.previous", category: "Окно настроек", label: "Предыдущее совпадение поиска", description: "Переходит к предыдущему совпадению, когда поиск не пуст.", defaultSequence: "Shift+F3", context: "settings" },
    { id: "dashboard.openNotificationHistory", category: "Dashboard", label: "Открыть историю уведомлений", description: "Открывает историю, когда Dashboard виден и история доступна.", defaultSequence: "", context: "dashboard" },
    { id: "dashboard.backOrClose", category: "Dashboard", label: "Назад или закрыть Dashboard", description: "Возвращает из истории или закрывает Dashboard.", defaultSequence: "Esc", context: "dashboard" },
    { id: "dashboard.toggleCardEditMode", category: "Dashboard", label: "Включить или выключить редактирование карточек", description: "Переключает режим редактирования карточек Dashboard.", defaultSequence: "", context: "dashboard" }
]

var MODIFIER_ORDER = ["Ctrl", "Alt", "Shift", "Meta"]
var SPECIAL_KEYS = {
    ESC: "Esc", ESCAPE: "Esc", TAB: "Tab", BACKTAB: "Backtab",
    BACKSPACE: "Backspace", RETURN: "Return", ENTER: "Enter", DELETE: "Del",
    DEL: "Del", INSERT: "Ins", INS: "Ins", HOME: "Home", END: "End",
    LEFT: "Left", RIGHT: "Right", UP: "Up", DOWN: "Down",
    SPACE: "Space", PAGEUP: "PgUp", PGUP: "PgUp", PAGEDOWN: "PgDown", PGDOWN: "PgDown"
}

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function actionById(id) {
    var wanted = String(id || "")
    for (var i = 0; i < ACTIONS.length; ++i)
        if (ACTIONS[i].id === wanted) return ACTIONS[i]
    return null
}

function normalizeKeyName(value) {
    var key = String(value || "").trim().toUpperCase()
    if (Object.prototype.hasOwnProperty.call(SPECIAL_KEYS, key))
        return SPECIAL_KEYS[key]
    if (/^[A-Z]$/.test(key) || /^[0-9]$/.test(key)) return key
    if (/^F([1-9]|[12][0-9]|3[0-5])$/.test(key)) return key
    return ""
}

function normalizeSequence(value) {
    if (typeof value !== "string") return ""
    var source = value.trim()
    if (source === "") return ""
    var parts = source.split("+")
    if (parts.length < 1 || parts.length > 5) return ""

    var modifiers = []
    var keyPart = ""
    for (var i = 0; i < parts.length; ++i) {
        var token = String(parts[i] || "").trim()
        if (!token) return ""
        var upper = token.toUpperCase()
        if (upper === "CTRL" || upper === "CONTROL") {
            if (modifiers.indexOf("Ctrl") >= 0) return ""
            modifiers.push("Ctrl")
        } else if (upper === "ALT" || upper === "OPTION") {
            if (modifiers.indexOf("Alt") >= 0) return ""
            modifiers.push("Alt")
        } else if (upper === "SHIFT") {
            if (modifiers.indexOf("Shift") >= 0) return ""
            modifiers.push("Shift")
        } else if (upper === "META" || upper === "SUPER" || upper === "WIN") {
            if (modifiers.indexOf("Meta") >= 0) return ""
            modifiers.push("Meta")
        } else {
            if (keyPart !== "") return ""
            keyPart = normalizeKeyName(token)
            if (!keyPart) return ""
        }
    }
    // KDE's KGlobalAccel supports modifier-only chords. Require at least two
    // modifiers so a single Meta/Alt press cannot shadow common desktop actions.
    if (!keyPart && modifiers.length < 2) return ""
    // Printable keys require a modifier to avoid stealing ordinary text input.
    if (keyPart && /^[A-Z0-9]$/.test(keyPart) && modifiers.length === 0) return ""
    var ordered = []
    for (var m = 0; m < MODIFIER_ORDER.length; ++m)
        if (modifiers.indexOf(MODIFIER_ORDER[m]) >= 0) ordered.push(MODIFIER_ORDER[m])
    if (keyPart) ordered.push(keyPart)
    return ordered.join("+")
}

function isModifierOnlySequence(value) {
    var normalized = normalizeSequence(value)
    if (!normalized) return false
    var parts = normalized.split("+")
    if (parts.length < 2) return false
    for (var i = 0; i < parts.length; ++i)
        if (MODIFIER_ORDER.indexOf(parts[i]) < 0) return false
    return true
}

function normalizeModifierSequence(values) {
    if (!Array.isArray(values)) return ""
    var parts = []
    for (var i = 0; i < values.length; ++i) {
        var value = String(values[i] || "").trim()
        if (!value) return ""
        parts.push(value)
    }
    var normalized = normalizeSequence(parts.join("+"))
    return isModifierOnlySequence(normalized) ? normalized : ""
}

function modifierNameFromKeyEvent(keyCode) {
    var key = Number(keyCode)
    if (key === 0x01000021) return "Ctrl"  // Qt.Key_Control
    if (key === 0x01000023) return "Alt"   // Qt.Key_Alt
    if (key === 0x01000020) return "Shift" // Qt.Key_Shift
    if (key === 0x01000022) return "Meta"  // Qt.Key_Meta
    return ""
}

function normalizeBindings(source) {
    var input = isObject(source) ? source : {}
    var result = {}
    for (var i = 0; i < ACTIONS.length; ++i) {
        var action = ACTIONS[i]
        if (!Object.prototype.hasOwnProperty.call(input, action.id)) continue
        var raw = input[action.id]
        if (raw === "") {
            if (action.defaultSequence !== "") result[action.id] = ""
            continue
        }
        var sequence = normalizeSequence(raw)
        if (sequence && !(isModifierOnlySequence(sequence) && action.context !== "shell")
                && sequence !== action.defaultSequence)
            result[action.id] = sequence
    }
    return result
}

function sequenceFor(source, id) {
    var action = actionById(id)
    if (!action) return ""
    var bindings = normalizeBindings(source)
    return Object.prototype.hasOwnProperty.call(bindings, action.id)
        ? bindings[action.id] : action.defaultSequence
}

function contextFor(id) {
    var action = actionById(id)
    return action ? action.context : ""
}

function contextsOverlap(leftContext, rightContext) {
    var left = String(leftContext || "")
    var right = String(rightContext || "")
    if (left === right) return true
    // Shell-level actions remain enabled while Launcher is visible (for example,
    // the global toggle action). Their bindings must therefore conflict with
    // Launcher tab shortcuts even though dispatch is context-gated.
    return (left === "shell" && right === "launcher")
        || (left === "launcher" && right === "shell")
}

function conflictFor(source, id, sequence) {
    var action = actionById(id)
    var normalized = normalizeSequence(sequence)
    if (!action || !normalized) return null
    var bindings = normalizeBindings(source)
    for (var i = 0; i < ACTIONS.length; ++i) {
        var other = ACTIONS[i]
        if (other.id === action.id || !contextsOverlap(other.context, action.context)) continue
        if (sequenceFor(bindings, other.id) === normalized)
            return { id: other.id, label: other.label }
    }
    return null
}

function setBinding(source, id, sequence) {
    var action = actionById(id)
    if (!action) return { ok: false, bindings: normalizeBindings(source), error: "Неизвестное действие." }
    var normalized = sequence === "" ? "" : normalizeSequence(sequence)
    if (sequence !== "" && !normalized)
        return { ok: false, bindings: normalizeBindings(source), error: "Неподдерживаемое сочетание клавиш." }
    if (isModifierOnlySequence(normalized) && action.context !== "shell")
        return { ok: false, bindings: normalizeBindings(source), error: "Сочетания только из модификаторов доступны для глобальных действий оболочки." }
    var conflict = conflictFor(source, action.id, normalized)
    if (conflict)
        return { ok: false, bindings: normalizeBindings(source), error: "Это сочетание уже назначено: " + conflict.label + "." }
    var next = normalizeBindings(source)
    if (normalized === action.defaultSequence) {
        delete next[action.id]
    } else if (normalized === "" && action.defaultSequence === "") {
        delete next[action.id]
    } else {
        next[action.id] = normalized
    }
    return { ok: true, bindings: next, sequence: sequenceFor(next, action.id), error: "" }
}

function resetBinding(source, id) {
    var action = actionById(id)
    var next = normalizeBindings(source)
    if (action) delete next[action.id]
    return next
}

function sequenceFromKeyEvent(keyCode, modifiers) {
    var key = Number(keyCode)
    var modifierBits = Number(modifiers) || 0
    // Qt::KeyboardModifier values are stable across the Qt Quick targets.
    var modifierMap = [
        { bit: 0x04000000, name: "Ctrl" },
        { bit: 0x08000000, name: "Alt" },
        { bit: 0x02000000, name: "Shift" },
        { bit: 0x10000000, name: "Meta" }
    ]
    var modifiersOut = []
    for (var i = 0; i < modifierMap.length; ++i)
        if ((modifierBits & modifierMap[i].bit) !== 0) modifiersOut.push(modifierMap[i].name)

    var keyName = ""
    if (key >= 65 && key <= 90) keyName = String.fromCharCode(key)
    else if (key >= 48 && key <= 57) keyName = String.fromCharCode(key)
    else if (key >= 0x01000030 && key <= 0x01000052)
        keyName = "F" + String(key - 0x01000030 + 1)
    else {
        var qtKeys = {
            0x01000000: "Esc", 0x01000001: "Tab", 0x01000002: "Backtab",
            0x01000003: "Backspace", 0x01000004: "Return", 0x01000005: "Enter",
            0x01000006: "Ins", 0x01000007: "Del", 0x01000010: "Home",
            0x01000011: "End", 0x01000012: "Left", 0x01000013: "Up",
            0x01000014: "Right", 0x01000015: "Down", 0x01000016: "PgUp",
            0x01000017: "PgDown", 0x20: "Space"
        }
        keyName = qtKeys[key] || ""
    }
    if (!keyName) return ""
    var chunks = modifiersOut.slice()
    chunks.push(keyName)
    return normalizeSequence(chunks.join("+"))
}


function qtCombinedKeyCode(sequence) {
    var normalized = normalizeSequence(sequence)
    if (!normalized) return 0
    var parts = normalized.split("+")
    var modifierBits = {
        Ctrl: 0x04000000,
        Alt: 0x08000000,
        Shift: 0x02000000,
        Meta: 0x10000000
    }
    var keyCodes = {
        Esc: 0x01000000, Tab: 0x01000001, Backtab: 0x01000002,
        Backspace: 0x01000003, Return: 0x01000004, Enter: 0x01000005,
        Ins: 0x01000006, Del: 0x01000007, Home: 0x01000010,
        End: 0x01000011, Left: 0x01000012, Up: 0x01000013,
        Right: 0x01000014, Down: 0x01000015, PgUp: 0x01000016,
        PgDown: 0x01000017, Space: 0x20
    }
    var combined = 0
    var modifierOnly = true
    for (var i = 0; i < parts.length; ++i) {
        if (!Object.prototype.hasOwnProperty.call(modifierBits, parts[i])) {
            modifierOnly = false
            break
        }
        combined |= modifierBits[parts[i]]
    }
    if (modifierOnly)
        return parts.length >= 2 ? combined : 0

    combined = 0
    for (var m = 0; m < parts.length - 1; ++m)
        combined |= modifierBits[parts[m]] || 0
    var key = parts[parts.length - 1]
    var keyCode = 0
    if (/^[A-Z]$/.test(key) || /^[0-9]$/.test(key))
        keyCode = key.charCodeAt(0)
    else if (/^F([1-9]|[12][0-9]|3[0-5])$/.test(key))
        keyCode = 0x01000030 + Number(key.slice(1)) - 1
    else
        keyCode = keyCodes[key] || 0
    return keyCode > 0 ? (combined | keyCode) : 0
}

function actionsForCategory(category) {
    var result = []
    var wanted = String(category || "")
    for (var i = 0; i < ACTIONS.length; ++i) {
        if (ACTIONS[i].category === wanted)
            result.push({ id: ACTIONS[i].id, label: ACTIONS[i].label, description: ACTIONS[i].description, defaultSequence: ACTIONS[i].defaultSequence })
    }
    return result
}

function actionsForIds(ids) {
    var result = []
    if (!Array.isArray(ids)) return result
    for (var i = 0; i < ids.length; ++i) {
        var action = actionById(ids[i])
        if (action)
            result.push({ id: action.id, category: action.category, label: action.label,
                          description: action.description, defaultSequence: action.defaultSequence })
    }
    return result
}
