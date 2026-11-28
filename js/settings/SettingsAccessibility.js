.pragma library

// Resolve the visible SettingsRow label for nested controls. SettingsRow keeps
// the label in one shared property so search and assistive technology can use
// the same source without duplicating strings in every section.
function ancestorRowLabel(item) {
    var current = item ? item.parent : null
    while (current) {
        if (current.settingsSearchRowLabel !== undefined) {
            var label = String(current.settingsSearchRowLabel || "").trim()
            if (label.length > 0)
                return label
        }
        current = current.parent
    }
    return ""
}

function controlName(item, explicitName, fallbackName) {
    var explicit = String(explicitName || "").trim()
    if (explicit.length > 0)
        return explicit

    var rowLabel = ancestorRowLabel(item)
    if (rowLabel.length > 0)
        return rowLabel

    return String(fallbackName || "").trim()
}
