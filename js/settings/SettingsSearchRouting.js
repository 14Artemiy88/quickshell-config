.pragma library

// Pure route helpers shared by the search-tree walker and isolated QML parity
// tests. Keeping these rules outside the QML controller lets tests execute the
// exact production logic without constructing the full Settings window.
function pageInfo(item, inheritedPageId, inheritedPageRoot) {
    var pageId = inheritedPageId || ""
    var pageRoot = inheritedPageRoot || null
    var objectName = item && item.objectName !== undefined ? String(item.objectName) : ""
    var prefix = "settings-search-page:"
    if (objectName.indexOf(prefix) === 0) {
        pageId = objectName.slice(prefix.length)
        pageRoot = item
    }
    return { id: pageId, root: pageRoot }
}

function subTabIndex(item, pageRoot) {
    var current = item || null
    while (current && current !== pageRoot) {
        if (current.settingsSearchSubTabIndex !== undefined) {
            var index = Number(current.settingsSearchSubTabIndex)
            if (isFinite(index) && index >= 0)
                return Math.floor(index)
        }
        current = current.parent
    }
    // Some Settings sections use the SettingsGroup itself as the searchable
    // page root (objectName: settings-search-page:<id>). In that layout the
    // subtab route is declared on pageRoot, so the descendant walk above must
    // include the root as a final fallback rather than silently losing it.
    if (pageRoot && pageRoot.settingsSearchSubTabIndex !== undefined) {
        var rootIndex = Number(pageRoot.settingsSearchSubTabIndex)
        if (isFinite(rootIndex) && rootIndex >= 0)
            return Math.floor(rootIndex)
    }
    return -1
}

function groupHeading(item, pageRoot) {
    var current = item ? item.parent : null
    while (current && current !== pageRoot) {
        if (current.heading !== undefined && String(current.heading).trim().length > 0)
            return String(current.heading).trim()
        if (current.renderedHeading !== undefined && String(current.renderedHeading).trim().length > 0)
            return String(current.renderedHeading).trim()
        current = current.parent
    }
    // As with subtab routing, the searchable SettingsGroup may itself be the
    // page root. Its heading is still meaningful search context and belongs in
    // the result breadcrumb / query text.
    if (pageRoot && pageRoot.heading !== undefined && String(pageRoot.heading).trim().length > 0)
        return String(pageRoot.heading).trim()
    if (pageRoot && pageRoot.renderedHeading !== undefined && String(pageRoot.renderedHeading).trim().length > 0)
        return String(pageRoot.renderedHeading).trim()
    return ""
}
