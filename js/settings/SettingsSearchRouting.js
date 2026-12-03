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
    return -1
}
