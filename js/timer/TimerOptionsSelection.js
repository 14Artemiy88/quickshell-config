.pragma library

// Keep a single options popup mounted. Selecting a different timer first
// dismisses the current card, then opens the latest requested timer when the
// exit transition finishes. Repeated clicks remain toggle-to-close.
function requestSelection(currentFile, pendingFile, closing, requestedFile) {
    var current = String(currentFile || "")
    var pending = String(pendingFile || "")
    var requested = String(requestedFile || "")

    if (requested === "")
        return { selectedFile: current, pendingFile: pending }

    if (closing) {
        // Clicking the current timer or the queued target cancels a pending
        // reopen; another timer replaces the pending target.
        if (requested === current || requested === pending)
            pending = ""
        else
            pending = requested
        return { selectedFile: current, pendingFile: pending }
    }

    if (current === requested)
        return { selectedFile: "", pendingFile: "" }

    if (current !== "")
        return { selectedFile: "", pendingFile: requested }

    return { selectedFile: requested, pendingFile: "" }
}

function takePendingFile(pendingFile) {
    return String(pendingFile || "")
}

function discardPendingFile(pendingFile, removedFile) {
    var pending = String(pendingFile || "")
    return pending !== "" && pending === String(removedFile || "") ? "" : pending
}

// While an options card is exiting, keep its original row anchor even after
// selectedFile is cleared (selectedIndex then becomes -1). The live anchor is
// used again after the next selection is committed.
function resolveAnchorRowCenterY(frozenValid, frozenCenterY, liveCenterY) {
    var frozen = Number(frozenCenterY)
    if (frozenValid && isFinite(frozen))
        return frozen
    var live = Number(liveCenterY)
    return isFinite(live) ? live : 0
}
