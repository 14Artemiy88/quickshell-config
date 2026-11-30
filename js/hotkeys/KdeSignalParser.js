.pragma library

// Parses KGlobalAccel component signals and D-Bus owner notifications. The
// parser is deliberately strict: dbus-monitor output is treated as untrusted
// input, and only the expected sender/interface/path/member combinations may
// affect hotkey state.
function initialState() {
    return {
        mode: "",
        stringIndex: 0,
        component: "",
        suppressLegacyAction: "",
        ownerName: "",
        ownerOld: "",
        ownerNew: ""
    }
}

function headerField(text, name) {
    var expression = new RegExp("(?:^|[\\s;])" + name + "=([^\\s;]+)")
    var match = String(text || "").match(expression)
    return match ? match[1] : ""
}

function isUniqueBusName(value) {
    return /^:[0-9]+\.[0-9]+$/.test(String(value || ""))
}

function isValidActionId(value) {
    // KGlobalAccel action identifiers are simple non-empty tokens. Reject
    // whitespace/control characters and empty strings before dispatch.
    return /^[A-Za-z0-9_.:-]+$/.test(String(value || ""))
}

function resetMessage(state) {
    state.mode = ""
    state.stringIndex = 0
    state.component = ""
    state.ownerName = ""
    state.ownerOld = ""
    state.ownerNew = ""
}

// dbus-monitor emits NameAcquired after the connection has joined its match
// rules. Require the exact D-Bus daemon sender, object path and interface.
function isMonitorReadySignal(line) {
    var text = String(line || "").trim()
    return text.indexOf("signal ") === 0
        && headerField(text, "sender") === "org.freedesktop.DBus"
        && headerField(text, "path") === "/org/freedesktop/DBus"
        && headerField(text, "interface") === "org.freedesktop.DBus"
        && headerField(text, "member") === "NameAcquired"
}

function consumeLine(previousState, line, componentUnique) {
    var state = {
        mode: String(previousState && previousState.mode || ""),
        stringIndex: Number(previousState && previousState.stringIndex || 0),
        component: String(previousState && previousState.component || ""),
        suppressLegacyAction: String(previousState && previousState.suppressLegacyAction || ""),
        ownerName: String(previousState && previousState.ownerName || ""),
        ownerOld: String(previousState && previousState.ownerOld || ""),
        ownerNew: String(previousState && previousState.ownerNew || "")
    }
    var text = String(line || "").trim()
    var expectedComponent = String(componentUnique || "")

    // Every signal header starts a new message. Discard partial bodies even
    // when the new header is malformed or belongs to an unrelated interface.
    if (text.indexOf("signal ") === 0) {
        resetMessage(state)

        var sender = headerField(text, "sender")
        var path = headerField(text, "path")
        var iface = headerField(text, "interface")
        var member = headerField(text, "member")

        if (sender === "org.freedesktop.DBus"
                && path === "/org/freedesktop/DBus"
                && iface === "org.freedesktop.DBus"
                && member === "NameOwnerChanged") {
            state.mode = "ownerChanged"
            return { state: state, actionId: "", backendOwnerChanged: false, skippedLegacy: false }
        }

        // Component signals are emitted from a connection's unique name.
        // A well-known-name sender or a malformed sender is not accepted.
        if (!isUniqueBusName(sender)
                || path !== "/component/" + expectedComponent
                || iface !== "org.kde.kglobalaccel.Component")
            return { state: state, actionId: "", backendOwnerChanged: false, skippedLegacy: false }

        if (member === "pressed") {
            state.mode = "pressed"
            return { state: state, actionId: "", skippedLegacy: false }
        }
        if (member === "globalShortcutPressed") {
            state.mode = "legacy"
            return { state: state, actionId: "", skippedLegacy: false }
        }
        // Repeated/released and unknown component members are intentionally
        // ignored. They cannot leave a parser mode active for later body text.
        return { state: state, actionId: "", backendOwnerChanged: false, skippedLegacy: false }
    }

    if (state.mode === "")
        return { state: state, actionId: "", backendOwnerChanged: false, skippedLegacy: false }

    var match = text.match(/^string\s+"([^"\\]*(?:\\.[^"\\]*)*)"$/)
    if (!match) {
        // A non-string field inside a message makes its remaining body
        // untrustworthy. Invalidate the partial message rather than allowing
        // subsequent strings to be interpreted at the wrong argument index.
        if (text.length > 0)
            resetMessage(state)
        return { state: state, actionId: "", backendOwnerChanged: false, skippedLegacy: false }
    }
    var value = match[1]

    if (state.mode === "ownerChanged") {
        if (state.stringIndex === 0) state.ownerName = value
        else if (state.stringIndex === 1) state.ownerOld = value
        else if (state.stringIndex === 2) state.ownerNew = value
        state.stringIndex += 1
        if (state.stringIndex < 3)
            return { state: state, actionId: "", backendOwnerChanged: false, skippedLegacy: false }

        var validOwners = (state.ownerOld === "" || isUniqueBusName(state.ownerOld))
            && (state.ownerNew === "" || isUniqueBusName(state.ownerNew))
        var changed = state.ownerName === "org.kde.kglobalaccel"
            && validOwners && state.ownerOld !== state.ownerNew
        var acquired = changed && state.ownerNew !== ""
        var lost = changed && state.ownerOld !== "" && state.ownerNew === ""
        resetMessage(state)
        return { state: state, actionId: "", backendOwnerChanged: changed,
            backendOwnerAcquired: acquired, backendOwnerLost: lost, skippedLegacy: false }
    }

    if (state.mode === "pressed") {
        resetMessage(state)
        if (!isValidActionId(value))
            return { state: state, actionId: "", skippedLegacy: false }
        state.suppressLegacyAction = value
        return { state: state, actionId: value, skippedLegacy: false }
    }

    if (state.stringIndex === 0) {
        if (value !== expectedComponent) {
            resetMessage(state)
            return { state: state, actionId: "", skippedLegacy: false }
        }
        state.component = value
        state.stringIndex = 1
        return { state: state, actionId: "", skippedLegacy: false }
    }

    var action = value
    resetMessage(state)
    if (!isValidActionId(action))
        return { state: state, actionId: "", skippedLegacy: false }

    var skip = state.suppressLegacyAction === action
    state.suppressLegacyAction = ""
    return { state: state, actionId: skip ? "" : action, skippedLegacy: skip }
}

// The modern `pressed` signal is followed by a legacy companion on Plasma
// versions that emit both APIs. The manager expires this marker after a short
// correlation window so a missing companion cannot suppress a later real key.
function expireLegacySuppression(previousState) {
    return {
        mode: String(previousState && previousState.mode || ""),
        stringIndex: Number(previousState && previousState.stringIndex || 0),
        component: String(previousState && previousState.component || ""),
        suppressLegacyAction: "",
        ownerName: "",
        ownerOld: "",
        ownerNew: ""
    }
}
