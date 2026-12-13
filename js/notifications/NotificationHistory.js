.pragma library

function appLabel(entry) {
    var name = String(entry && (entry.appName || entry.desktopEntry) || "").trim()
    return name || "Приложение"
}

// Groups are ordered by the newest notification in each app; items inside a
// group remain newest-first. A flat model keeps ListView's section support cheap.
function groupedEntries(history) {
    var source = Array.isArray(history) ? history : []
    var groups = ({})
    var order = []
    for (var i = 0; i < source.length; ++i) {
        var entry = source[i]
        if (!entry) continue
        var label = appLabel(entry)
        var key = label.toLowerCase()
        if (!groups[key]) {
            groups[key] = { label: label, latest: Number(entry.receivedAt) || 0, entries: [] }
            order.push(key)
        }
        groups[key].entries.push(entry)
        groups[key].latest = Math.max(groups[key].latest, Number(entry.receivedAt) || 0)
    }
    order.sort(function(a, b) { return groups[b].latest - groups[a].latest })
    var result = []
    for (var g = 0; g < order.length; ++g) {
        var group = groups[order[g]]
        group.entries.sort(function(a, b) { return (Number(b.receivedAt) || 0) - (Number(a.receivedAt) || 0) })
        for (var j = 0; j < group.entries.length; ++j) {
            var item = Object.assign({}, group.entries[j])
            item.appGroup = group.label
            result.push(item)
        }
    }
    return result
}

// Filters the already grouped history model without changing its order or
// appGroup labels, so ListView section headers and group-level actions keep
// working while the search is active. Every query token must occur somewhere
// across the sender, title or body fields.
function applicationNames(history) {
    var grouped = groupedEntries(history)
    var names = []
    var seen = Object.create(null)
    for (var i = 0; i < grouped.length; ++i) {
        var name = String(grouped[i] && grouped[i].appGroup || "").trim()
        var key = name.toLowerCase()
        if (name !== "" && !seen[key]) {
            seen[key] = true
            names.push(name)
        }
    }
    return names
}

// Expanded app groups are kept as a small case-insensitive list of labels.
// Groups absent from this list start collapsed, so newly appearing applications
// are compact by default. Returning new arrays keeps QML bindings deterministic.
function isGroupExpanded(expandedGroups, groupLabel) {
    var target = String(groupLabel === undefined || groupLabel === null ? "" : groupLabel).trim().toLowerCase()
    if (target === "") return false
    var source = Array.isArray(expandedGroups) ? expandedGroups : []
    for (var i = 0; i < source.length; ++i)
        if (String(source[i] === undefined || source[i] === null ? "" : source[i]).trim().toLowerCase() === target) return true
    return false
}

function toggleExpandedGroup(expandedGroups, groupLabel) {
    var target = String(groupLabel === undefined || groupLabel === null ? "" : groupLabel).trim()
    if (target === "") return Array.isArray(expandedGroups) ? expandedGroups.slice() : []
    var source = Array.isArray(expandedGroups) ? expandedGroups : []
    var result = []
    var found = false
    for (var i = 0; i < source.length; ++i) {
        var current = String(source[i] === undefined || source[i] === null ? "" : source[i]).trim()
        if (current.toLowerCase() === target.toLowerCase()) {
            found = true
            continue
        }
        if (current !== "") result.push(current)
    }
    if (!found) result.push(target)
    return result
}

function removeExpandedGroup(expandedGroups, groupLabel) {
    var target = String(groupLabel === undefined || groupLabel === null ? "" : groupLabel).trim().toLowerCase()
    var source = Array.isArray(expandedGroups) ? expandedGroups : []
    if (target === "") return source.slice()
    return source.filter(function(label) {
        return String(label === undefined || label === null ? "" : label).trim().toLowerCase() !== target
    })
}

// Text search and an optional multi-application filter are combined with AND
// semantics. The filter uses the same appGroup label as the visible sections.
function filterEntries(entries, query, selectedApps) {
    var source = Array.isArray(entries) ? entries : []
    var normalized = String(query === undefined || query === null ? "" : query).trim().toLowerCase()
    var tokens = normalized === "" ? [] : normalized.split(/\s+/).filter(function(token) { return token !== "" })
    var selected = []
    var appSource = Array.isArray(selectedApps) ? selectedApps : []
    for (var s = 0; s < appSource.length; ++s) {
        var appName = String(appSource[s] === undefined || appSource[s] === null ? "" : appSource[s]).trim().toLowerCase()
        if (appName !== "" && selected.indexOf(appName) === -1) selected.push(appName)
    }

    return source.filter(function(entry) {
        if (!entry) return false
        if (selected.length > 0) {
            var group = String(entry.appGroup || entry.appName || entry.desktopEntry || "Приложение").trim().toLowerCase()
            if (selected.indexOf(group) === -1) return false
        }
        if (tokens.length === 0) return true
        var searchable = [
            entry.appName, entry.appGroup, entry.desktopEntry, entry.summary, entry.body
        ].map(function(value) { return String(value || "").toLowerCase() }).join(" ")
        for (var i = 0; i < tokens.length; ++i)
            if (searchable.indexOf(tokens[i]) === -1) return false
        return true
    })
}

// Apply stable-ID upserts as one bounded linked-list batch. Repeated IDs keep
// their last snapshot and move to the last update position, matching sequential
// upsertEntry() semantics while avoiding a full array filter for every event.
function upsertEntries(history, entries, limit) {
    var source = Array.isArray(history) ? history : []
    var updates = Array.isArray(entries) ? entries : []
    if (updates.length === 0) return source.slice()

    var maxItems = Math.max(1, Math.min(200, Math.round(Number(limit) || 30)))
    var head = null
    var tail = null
    var length = 0
    var nodesById = Object.create(null)

    function unlink(node) {
        if (!node || node.active !== true) return
        if (node.previous) node.previous.next = node.next
        else head = node.next
        if (node.next) node.next.previous = node.previous
        else tail = node.previous
        node.active = false
        length -= 1

        if (node.key !== "") {
            var matches = nodesById[node.key]
            if (matches) {
                var index = matches.indexOf(node)
                if (index >= 0) matches.splice(index, 1)
                if (matches.length === 0) delete nodesById[node.key]
            }
        }
    }

    function append(entry, id) {
        var key = id === "" ? "" : "$" + id
        var node = {
            entry: entry,
            id: id,
            key: key,
            active: true,
            previous: tail,
            next: null
        }
        if (tail) tail.next = node
        else head = node
        tail = node
        length += 1
        if (key !== "") {
            if (!nodesById[key]) nodesById[key] = []
            nodesById[key].push(node)
        }
    }

    for (var sourceIndex = 0; sourceIndex < source.length; ++sourceIndex) {
        var existing = source[sourceIndex]
        var existingId = existing && existing.id !== undefined && existing.id !== null
            ? String(existing.id) : ""
        append(existing, existingId)
    }

    var hasValidUpdate = false
    for (var updateIndex = 0; updateIndex < updates.length; ++updateIndex) {
        var entry = updates[updateIndex]
        var id = entry && entry.id !== undefined && entry.id !== null ? String(entry.id) : ""
        if (id === "") continue
        hasValidUpdate = true
        var key = "$" + id
        var previousMatches = nodesById[key] ? nodesById[key].slice() : []
        for (var matchIndex = 0; matchIndex < previousMatches.length; ++matchIndex)
            unlink(previousMatches[matchIndex])
        append(entry, id)

        // The list is deliberately trimmed after each valid update, just like
        // sequential single-entry upserts. This also bounds intermediate memory
        // during a burst containing many thousands of events.
        while (length > maxItems) unlink(head)
    }

    if (!hasValidUpdate) return source.slice()
    var result = []
    var currentNode = head
    while (currentNode) {
        result.push(currentNode.entry)
        currentNode = currentNode.next
    }
    return result
}

// Keep the single-entry API for callers and tests that need one replacement.
function upsertEntry(history, entry, limit) {
    return upsertEntries(history, [entry], limit)
}

// Locate the last accepted version of a stable notification ID. Committed
// history wins; pending batch entries are the fallback before the first flush.
function previousReplacementEntry(history, pendingEntries, snapshot) {
    if (!snapshot || snapshot.id === undefined || snapshot.id === null || String(snapshot.id) === "")
        return null

    var id = String(snapshot.id)
    var previous = null
    var committed = Array.isArray(history) ? history : []
    for (var i = committed.length - 1; i >= 0; --i) {
        if (committed[i] && String(committed[i].id) === id) {
            previous = committed[i]
            break
        }
    }

    if (previous === null) {
        var pending = Array.isArray(pendingEntries) ? pendingEntries : []
        for (var j = pending.length - 1; j >= 0; --j) {
            if (pending[j] && String(pending[j].id) === id) {
                previous = pending[j]
                break
            }
        }
    }

    return previous
}

// Timer progress notifications can leave DND and later be suppressed again
// while the same D-Bus notification is still tracked. Recover the original
// receipt time from history so a DND toggle cannot make an old timer look new.
function preservedReceiptTime(history, pendingEntries, snapshot) {
    var fallback = Number(snapshot && snapshot.receivedAt)
    if (!isFinite(fallback) || fallback < 0) fallback = 0
    var previous = previousReplacementEntry(history, pendingEntries, snapshot)
    if (previous === null) return fallback
    var receivedAt = Number(previous.receivedAt)
    return isFinite(receivedAt) && receivedAt >= 0 ? receivedAt : fallback
}

// Persistent timer-remaining notifications are updated in place once per timer
// tick. They are progress refreshes of one event, not new events: preserve the
// original receipt time and read state while allowing the displayed snapshot
// (summary/body) to advance. The committed history is authoritative; pending
// snapshots are the fallback before the first batch has been flushed.
function preserveReplacementState(history, pendingEntries, snapshot) {
    var previous = previousReplacementEntry(history, pendingEntries, snapshot)
    if (previous === null) return snapshot

    var result = Object.assign({}, snapshot)
    result.unread = previous.unread === true
    result.receivedAt = preservedReceiptTime(history, pendingEntries, snapshot)
    return result
}

function unreadCount(history) {
    var source = Array.isArray(history) ? history : []
    var count = 0
    for (var i = 0; i < source.length; ++i)
        if (source[i] && source[i].unread === true) count += 1
    return count
}

function markAllRead(history) {
    var source = Array.isArray(history) ? history : []
    return source.map(function(entry) {
        if (!entry || entry.unread !== true) return entry
        var copy = Object.assign({}, entry)
        copy.unread = false
        return copy
    })
}

// Removes one retained notification by its stable D-Bus notification ID.
// Only the first matching item is removed so a malformed duplicate cannot
// accidentally erase multiple history entries in a single user action.
function removeEntryById(history, entryId) {
    var source = Array.isArray(history) ? history : []
    var target = String(entryId === undefined || entryId === null ? "" : entryId)
    if (target === "") return source.slice()

    var result = []
    var removed = false
    for (var i = 0; i < source.length; ++i) {
        var entry = source[i]
        if (!removed && entry && String(entry.id) === target) {
            removed = true
            continue
        }
        result.push(entry)
    }
    return result
}

// Removes every notification in the visible app group. Group identity follows
// groupedEntries(): appName is preferred, desktopEntry is the fallback, and
// labels compare case-insensitively. The history array remains immutable.
function removeGroupByApp(history, groupLabel) {
    var source = Array.isArray(history) ? history : []
    var target = String(groupLabel === undefined || groupLabel === null ? "" : groupLabel).trim().toLowerCase()
    if (target === "") return source.slice()

    return source.filter(function(entry) {
        return !entry || appLabel(entry).toLowerCase() !== target
    })
}

// Return the earliest absolute expiry timestamp for an age-retained history.
// A zero-day retention disables age expiry, so callers should stop their
// one-shot scheduler instead of periodically scanning the list.
function nextExpiryAt(history, retentionDays) {
    var source = Array.isArray(history) ? history : []
    var days = Math.max(0, Math.min(365, Math.round(Number(retentionDays) || 0)))
    if (days <= 0 || source.length === 0) return 0

    var retentionMs = days * 86400000
    var earliest = Infinity
    for (var i = 0; i < source.length; ++i) {
        var entry = source[i]
        if (!entry) continue
        var receivedAt = Number(entry.receivedAt)
        if (!isFinite(receivedAt) || receivedAt < 0) receivedAt = 0
        earliest = Math.min(earliest, receivedAt + retentionMs)
    }
    return isFinite(earliest) ? earliest : 0
}

// Age expiry and item-count retention are applied together. A zero-day
// retention disables age expiry but never disables the item-count bound.
function pruneEntries(history, now, retentionDays, limit) {
    var source = Array.isArray(history) ? history : []
    var days = Math.max(0, Math.min(365, Math.round(Number(retentionDays) || 0)))
    var maxItems = Math.max(1, Math.min(200, Math.round(Number(limit) || 30)))
    var cutoff = days > 0 ? (Number(now) || Date.now()) - days * 86400000 : 0
    var retained = source.filter(function(entry) {
        if (!entry) return false
        return days <= 0 || (Number(entry.receivedAt) || 0) >= cutoff
    })
    if (retained.length > maxItems) retained = retained.slice(retained.length - maxItems)
    return retained
}
