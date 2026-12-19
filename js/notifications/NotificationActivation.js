.pragma library

function cleanText(value, limit) {
    return String(value === undefined || value === null ? "" : value)
        .replace(/[\r\n\t]+/g, " ")
        .trim()
        .slice(0, limit || 512)
}

function normalized(value) {
    return cleanText(value, 512).toLowerCase()
}

function valuesOf(value) {
    if (Array.isArray(value)) return value
    if (typeof value === "string") return value ? [value] : []
    if (!value || typeof value.length !== "number" || !isFinite(value.length)) return []
    var result = []
    for (var index = 0; index < value.length; ++index) {
        if (value[index] !== undefined && value[index] !== null)
            result.push(value[index])
    }
    return result
}

function senderAliases(entry) {
    if (!entry) return []
    var raw = valuesOf(entry.appNameAliases)
    if (entry.appName) raw.push(entry.appName)
    if (entry.name) raw.push(entry.name)
    var result = []
    var seen = ({})
    for (var index = 0; index < raw.length; ++index) {
        var value = cleanText(raw[index], 256)
        var key = normalized(value)
        if (!key || seen[key] === true) continue
        seen[key] = true
        result.push(key)
    }
    return result
}

function appendUnique(values, value) {
    var candidate = cleanText(value, 512)
    if (!candidate) return
    var key = normalized(candidate)
    for (var index = 0; index < values.length; ++index) {
        if (normalized(values[index]) === key) return
    }
    values.push(candidate)
}

// Ordered, conservative desktop-entry candidates for notification activation.
// The protocol's explicit desktopEntry is authoritative. appName is accepted only
// when it resolves to exactly one observed desktop-backed sender or one installed
// desktop entry with an exact display-name match; ambiguous names never launch.
function desktopEntryCandidates(notification, senderEntries, installedEntries) {
    if (!notification) return []
    var result = []
    appendUnique(result, notification.desktopEntry)

    var appName = normalized(notification.appName)
    if (!appName) return result

    var observed = valuesOf(senderEntries)
    var observedIds = []
    for (var senderIndex = 0; senderIndex < observed.length; ++senderIndex) {
        var sender = observed[senderIndex]
        if (!sender || !sender.desktopEntry) continue
        var aliases = senderAliases(sender)
        if (aliases.indexOf(appName) < 0) continue
        appendUnique(observedIds, sender.desktopEntry)
    }

    if (observedIds.length === 1) {
        appendUnique(result, observedIds[0])
        return result
    }
    if (observedIds.length > 1)
        return result

    var installed = valuesOf(installedEntries)
    var exactNameIds = []
    for (var appIndex = 0; appIndex < installed.length; ++appIndex) {
        var app = installed[appIndex]
        if (!app || normalized(app.name) !== appName) continue
        appendUnique(exactNameIds, app.id || app.desktopEntry)
    }
    if (exactNameIds.length === 1)
        appendUnique(result, exactNameIds[0])

    return result
}


// Invoke the protocol-defined notification action first. A desktop-entry launch
// is only a generic application fallback and must never pre-empt a working
// conversation-specific action. Resolve the fallback lazily if the action fails.
// The caller owns notification dismissal because protocol actions and generic
// application launches have different close semantics.
function activate(defaultAction, desktopEntry, resolveDesktopEntry) {
    var defaultError = null
    var resolutionError = null

    if (defaultAction && typeof defaultAction.invoke === "function") {
        try {
            defaultAction.invoke()
            return { success: true, source: "default" }
        } catch (error) {
            defaultError = error
        }
    }

    if (!desktopEntry || typeof desktopEntry.execute !== "function") {
        desktopEntry = null
        if (typeof resolveDesktopEntry === "function") {
            try {
                desktopEntry = resolveDesktopEntry()
            } catch (error) {
                resolutionError = error
            }
        }
    }

    if (!desktopEntry || typeof desktopEntry.execute !== "function") {
        return {
            success: false,
            source: "none",
            defaultError: defaultError,
            resolutionError: resolutionError
        }
    }

    try {
        desktopEntry.execute()
        return {
            success: true,
            source: "desktopEntry",
            desktopEntry: desktopEntry,
            defaultError: defaultError
        }
    } catch (error) {
        return {
            success: false,
            source: "desktopEntry",
            error: error,
            defaultError: defaultError
        }
    }
}


// Return only conservative application identities suitable for matching a KWin
// toplevel. Notification appName is deliberately excluded: display names are not
// stable window identities and must never be used to focus an arbitrary window.
// Identify Telegram only from stable desktop/window identities. Notification
// display names are intentionally excluded because they are not authoritative.
function isTelegramNotification(notification, desktopEntry) {
    var identifiers = windowActivationIdentifiers(notification, desktopEntry)
    var telegramIds = ["org.telegram.desktop", "telegram-desktop", "telegramdesktop", "telegram"]

    for (var index = 0; index < identifiers.length; ++index) {
        var identity = normalized(identifiers[index])
        if (telegramIds.indexOf(identity) >= 0)
            return true
        // Some launchers expose the desktop-file name rather than the desktop
        // application ID; strip one suffix only after checking the full value.
        if (identity.slice(-8) === ".desktop"
                && telegramIds.indexOf(identity.slice(0, -8)) >= 0)
            return true
    }
    return false
}


function windowActivationIdentifiers(notification, desktopEntry) {
    var raw = []
    if (notification)
        appendUnique(raw, notification.desktopEntry)
    if (desktopEntry) {
        appendUnique(raw, desktopEntry.id)
        appendUnique(raw, desktopEntry.startupClass)
    }

    var result = []
    for (var index = 0; index < raw.length; ++index) {
        var value = cleanText(raw[index], 256)
        if (!/^[A-Za-z0-9._-]+$/.test(value)) continue
        var duplicate = false
        for (var existing = 0; existing < result.length; ++existing) {
            if (normalized(result[existing]) === normalized(value)) {
                duplicate = true
                break
            }
        }
        if (!duplicate) result.push(value)
    }
    return result
}
