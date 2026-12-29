.pragma library

// ToplevelManager supplies every window reported by the Wayland compositor.
// Group windows by desktop app id so a multi-window application occupies one
// small icon slot in the Bar, while preserving the compositor's order.
function runningApplications(toplevels, targetScreen, firstScreen) {
    var source = Array.isArray(toplevels) ? toplevels : []
    var result = []
    var countedRoots = []
    for (var i = 0; i < source.length; ++i) {
        var toplevel = source[i]
        if (!toplevel) continue

        // Wayland exposes modal/dialog windows as child toplevels. Treat them
        // as activity belonging to their root application instead of creating
        // a second app entry or inflating the root window count.
        var rootToplevel = toplevel
        var visitedParents = []
        while (rootToplevel && rootToplevel.parent) {
            var parent = rootToplevel.parent
            if (visitedParents.indexOf(parent) >= 0) break
            visitedParents.push(rootToplevel)
            rootToplevel = parent
        }
        if (!rootToplevel) rootToplevel = toplevel

        var appId = String(rootToplevel.appId || toplevel.appId || "").trim()
        if (!appId) continue

        var screens = toplevel.screens
        if ((!screens || screens.length === 0) && rootToplevel !== toplevel)
            screens = rootToplevel.screens
        if (screens && screens.length > 0) {
            var visibleHere = false
            for (var si = 0; si < screens.length; ++si) {
                if (screens[si] === targetScreen) {
                    visibleHere = true
                    break
                }
            }
            if (!visibleHere) continue
        } else if (targetScreen !== firstScreen) {
            // Some compositor implementations temporarily expose an empty
            // screen list. Assign those windows to the primary screen only;
            // duplicating them on every monitor is more confusing than hiding
            // uncertain placement on secondary outputs.
            continue
        }

        var rootScreens = rootToplevel.screens
        var rootVisibleHere = false
        if (rootScreens && rootScreens.length > 0) {
            for (var rsi = 0; rsi < rootScreens.length; ++rsi) {
                if (rootScreens[rsi] === targetScreen) {
                    rootVisibleHere = true
                    break
                }
            }
        } else {
            rootVisibleHere = targetScreen === firstScreen
        }
        var rootIsListedHere = source.indexOf(rootToplevel) >= 0 && rootVisibleHere
        var contributesWindowCount = !toplevel.parent || !rootIsListedHere
        var index = -1
        for (var ri = 0; ri < result.length; ++ri) {
            if (result[ri].appId.toLowerCase() === appId.toLowerCase()) {
                index = ri
                break
            }
        }
        if (index < 0) {
            result.push({
                appId: appId,
                count: 0,
                active: !!toplevel.activated || !!rootToplevel.activated
            })
            countedRoots.push([])
            index = result.length - 1
        } else {
            result[index].active = result[index].active || !!toplevel.activated || !!rootToplevel.activated
        }
        // Count each independent root window only once. When the root is not
        // present in the current compositor snapshot, its first child dialog
        // stands in for it; additional dialogs do not inflate the count.
        if (contributesWindowCount && countedRoots[index].indexOf(rootToplevel) < 0) {
            countedRoots[index].push(rootToplevel)
            result[index].count += 1
        }
    }
    return result
}

// Resolve the best window to activate for an application icon on compositors
// exposing Quickshell's foreign-toplevel API. Prefer the focused window (or
// focused modal child); otherwise use the first window visible on this Bar's
// output. KDE Plasma uses its own TaskManager activation path instead.
function toplevelForApplication(toplevels, appId, targetScreen, firstScreen) {
    var source = Array.isArray(toplevels) ? toplevels : []
    var wanted = String(appId || "").trim().toLowerCase()
    if (!wanted) return null
    var fallback = null
    var activeRoot = null
    for (var i = 0; i < source.length; ++i) {
        var toplevel = source[i]
        if (!toplevel) continue
        var rootToplevel = toplevel
        var visitedParents = []
        while (rootToplevel && rootToplevel.parent) {
            if (visitedParents.indexOf(rootToplevel) >= 0) break
            visitedParents.push(rootToplevel)
            rootToplevel = rootToplevel.parent
        }
        if (!rootToplevel) rootToplevel = toplevel
        var actualId = String(rootToplevel.appId || toplevel.appId || "").trim().toLowerCase()
        if (actualId !== wanted) continue

        var screens = toplevel.screens
        if ((!screens || screens.length === 0) && rootToplevel !== toplevel)
            screens = rootToplevel.screens
        if (screens && screens.length > 0) {
            var visibleHere = false
            for (var si = 0; si < screens.length; ++si) {
                if (screens[si] === targetScreen) { visibleHere = true; break }
            }
            if (!visibleHere) continue
        } else if (targetScreen !== firstScreen) {
            continue
        }

        if (toplevel.activated === true) return toplevel
        if (rootToplevel.activated === true) activeRoot = rootToplevel
        if (!fallback) fallback = toplevel
    }
    return activeRoot || fallback
}

// Plasma's AppId is already a KService storage ID (desktop-file name
// without the file extension). Do not strip a trailing ".desktop" from it:
// names such as "org.telegram.desktop" legitimately end with that suffix.
function plasmaLauncherDesktopId(launcherUrl) {
    var value = String(launcherUrl || "").trim()
    if (!value) return ""

    var queryIndex = value.indexOf("?")
    if (queryIndex >= 0) value = value.slice(0, queryIndex)
    var hashIndex = value.indexOf("#")
    if (hashIndex >= 0) value = value.slice(0, hashIndex)
    if (value.indexOf("applications:") === 0) {
        value = value.slice("applications:".length)
    } else {
        var slash = value.lastIndexOf("/")
        if (slash >= 0) value = value.slice(slash + 1)
        try { value = decodeURIComponent(value) } catch (error) {}
    }
    if (value.toLowerCase().endsWith(".desktop")) value = value.slice(0, -8)
    return value.trim()
}

function plasmaApplicationId(appId, launcherUrl, appName) {
    var value = String(appId || "").trim()
    if (value) return value
    value = plasmaLauncherDesktopId(launcherUrl)
    if (value) return value
    return String(appName || "").trim()
}

// Exact desktop-entry candidates in strongest-to-weakest order. DesktopEntries
// heuristicLookup() is deliberately avoided because it may guess an unrelated
// icon when an application ID has an ambiguous or uncommon name.
function plasmaDesktopEntryCandidates(appId, launcherUrl) {
    var candidates = []
    function add(value, isLauncherUrl) {
        var id = isLauncherUrl ? plasmaLauncherDesktopId(value) : String(value || "").trim()
        if (!id) return
        if (candidates.indexOf(id) < 0) candidates.push(id)
        // AppId is a storage ID, so even an ID whose own name ends in
        // ".desktop" still needs a second candidate for the filename form.
        var withExtension = id + ".desktop"
        if (candidates.indexOf(withExtension) < 0) candidates.push(withExtension)
    }
    add(appId, false)
    add(launcherUrl, true)
    return candidates
}

// Freedesktop Icon= accepts either a theme icon name or an absolute image
// path. Quickshell.iconPath() resolves theme names; passing a filesystem path
// to it treats that path as a theme name and loses icons such as Tor Browser
// and JetBrains IDEs that ship an absolute PNG/SVG path in their desktop file.
function isDesktopEntryIconPath(icon) {
    var value = String(icon || "").trim()
    return value.startsWith("/") || /^(file|qrc|image|https?):/i.test(value)
}

// Plasma's TasksModel groups the desktop-wide window set by application.
// Convert only its top-level group/window rows into the small model consumed
// by the Bar; do not re-process individual child windows as separate apps.
function runningApplicationsFromPlasmaGroups(groups, groupApplications) {
    var source = Array.isArray(groups) ? groups : []
    var result = []
    for (var i = 0; i < source.length; ++i) {
        var row = source[i]
        if (!row || (row.isGroupParent !== true && row.isWindow !== true)) continue
        var appId = plasmaApplicationId(row.appId, row.launcherUrl, row.appName)
        if (!appId) continue

        var count = row.isGroupParent === true ? Number(row.childCount) : 1
        if (!Number.isFinite(count) || count < 1) count = row.isWindow === true ? 1 : 0
        if (count < 1) continue
        var active = row.active === true
        var launcherUrl = String(row.launcherUrl || "")
        if (groupApplications === false) {
            // GroupDisabled emits one window per row. Keep separate entries even
            // when AppId matches so the UI can represent every running window.
            var individual = { appId: appId, appName: String(row.appName || "").trim(), count: 1, active: active }
            if (row.taskIcon !== null && row.taskIcon !== undefined) individual.taskIcon = row.taskIcon
            if (row.taskTitle) individual.taskTitle = String(row.taskTitle)
            if (launcherUrl) individual.launcherUrl = launcherUrl
            if (Number.isInteger(Number(row.taskRow)) && Number(row.taskRow) >= 0) individual.taskRow = Number(row.taskRow)
            result.push(individual)
            continue
        }
        var index = -1
        for (var ri = 0; ri < result.length; ++ri) {
            if (result[ri].appId.toLowerCase() === appId.toLowerCase()) {
                index = ri
                break
            }
        }
        if (index < 0) {
            var app = { appId: appId, appName: String(row.appName || "").trim(), count: count, active: active }
            if (row.taskIcon !== null && row.taskIcon !== undefined) app.taskIcon = row.taskIcon
            if (row.taskTitle) app.taskTitle = String(row.taskTitle)
            if (launcherUrl) app.launcherUrl = launcherUrl
            if (Number.isInteger(Number(row.taskRow)) && Number(row.taskRow) >= 0) app.taskRow = Number(row.taskRow)
            result.push(app)
        } else {
            result[index].count += count
            result[index].active = result[index].active || active
            if (active && row.taskIcon !== null && row.taskIcon !== undefined) result[index].taskIcon = row.taskIcon
            else if ((result[index].taskIcon === null || result[index].taskIcon === undefined) && row.taskIcon !== null && row.taskIcon !== undefined) result[index].taskIcon = row.taskIcon
            if (active && Number.isInteger(Number(row.taskRow)) && Number(row.taskRow) >= 0) {
                result[index].taskRow = Number(row.taskRow)
                if (row.taskTitle) result[index].taskTitle = String(row.taskTitle)
            }
            if (!result[index].taskTitle && row.taskTitle) result[index].taskTitle = String(row.taskTitle)
            if (!result[index].appName && row.appName) result[index].appName = String(row.appName).trim()
            if (!result[index].launcherUrl && launcherUrl) result[index].launcherUrl = launcherUrl
        }
    }
    return result
}

function safeUnreadCount(status) {
    if (!status || typeof status !== "object") return -1
    if (status.unreadCount === null || status.unreadCount === undefined || status.unreadCount === "") return -1
    var count = Number(status.unreadCount)
    return Number.isFinite(count) && count >= 0 ? Math.floor(count) : -1
}

function gmailIndicatorVisible(status) {
    if (!status || typeof status !== "object") return false
    var state = String(status.state || "")
    // Hide only an account that has never been configured. A configured
    // account with no successful first poll still needs a visible warning.
    return state !== "" && state !== "not_configured"
}

// Compute the smallest non-clipping layout that allows the Gmail unread badge
// to move independently over the envelope icon. A negative X offset reduces
// the natural gap and may overlap the icon; the returned union bounds keep the
// badge visible even when it moves past the icon's leading edge.
function gmailBadgeLayout(iconWidth, gapWidth, countWidth, offsetX) {
    var icon = Number(iconWidth)
    var gap = Number(gapWidth)
    var count = Number(countWidth)
    var offset = Number(offsetX)
    if (!Number.isFinite(icon) || icon < 0) icon = 0
    if (!Number.isFinite(gap) || gap < 0) gap = 0
    if (!Number.isFinite(count) || count < 0) count = 0
    if (!Number.isFinite(offset)) offset = 0

    var countOrigin = icon + gap + offset
    var left = count > 0 ? Math.min(0, countOrigin) : 0
    var right = Math.max(icon, count > 0 ? countOrigin + count : 0)
    return {
        iconX: -left,
        countX: countOrigin - left,
        width: Math.max(0, right - left)
    }
}

function keyboardIndicatorGlyph(options, status) {
    var source = options && typeof options === "object" ? options : ({})
    var current = status && typeof status === "object" ? status : ({})
    var key = String(current.keyboardLayoutKey || current.key || current.code || "").trim().toLowerCase()
    var icons = source.keyboardIcons && typeof source.keyboardIcons === "object" ? source.keyboardIcons : ({})
    var glyph = key ? String(icons[key] || "").trim() : ""
    return glyph || String(current.keyboardLayout || current.layout || current.code || "")
}

function keyboardIndicatorFont(options, status) {
    var source = options && typeof options === "object" ? options : ({})
    var current = status && typeof status === "object" ? status : ({})
    var key = String(current.keyboardLayoutKey || current.key || current.code || "").trim().toLowerCase()
    var fonts = source.keyboardIconFonts && typeof source.keyboardIconFonts === "object"
        ? source.keyboardIconFonts : ({})
    return key ? String(fonts[key] || "").trim() : ""
}

// The status-only capsule still needs a left and right inset. Keep the
// inset alive as long as either side of the Bar has visible content; otherwise
// disabling the app strip lets the capsule border touch the keyboard glyph.
function capsuleInsetProgress(applicationProgress, indicatorProgress) {
    var apps = Number(applicationProgress)
    var indicators = Number(indicatorProgress)
    if (!Number.isFinite(apps)) apps = 0
    if (!Number.isFinite(indicators)) indicators = 0
    apps = Math.max(0, Math.min(1, apps))
    indicators = Math.max(0, Math.min(1, indicators))
    return Math.max(apps, indicators)
}

// Match the capsule's visual layout: both outer insets, the app/divider/status
// gap, and the real animated widths of the app and indicator rows.
function capsulePreferredWidth(applicationWidth, applicationProgress, indicatorProgress, indicatorWidth) {
    var appsWidth = Number(applicationWidth)
    var statusWidth = Number(indicatorWidth)
    if (!Number.isFinite(appsWidth) || appsWidth < 0) appsWidth = 0
    if (!Number.isFinite(statusWidth) || statusWidth < 0) statusWidth = 0
    var apps = Number(applicationProgress)
    var indicators = Number(indicatorProgress)
    if (!Number.isFinite(apps)) apps = 0
    if (!Number.isFinite(indicators)) indicators = 0
    apps = Math.max(0, Math.min(1, apps))
    indicators = Math.max(0, Math.min(1, indicators))
    var inset = capsuleInsetProgress(apps, indicators)
    return appsWidth + 20 * inset + 21 * apps * indicators + statusWidth
}

// Build a compact Bar layout from the user's left-to-right widget order. Each
// item's width already includes its visibility animation progress; inter-item
// gaps use the product of their neighbours' progress so spacing appears and
// disappears with the widgets instead of snapping.
function legacyBarWidgetLayout(order, widths, progress) {
    var ids = ["applications", "systemTray", "keyboard", "updates", "gmail", "custom"]
    var requested = Array.isArray(order) ? order : []
    var normalized = []
    for (var oi = 0; oi < requested.length; ++oi) {
        var id = String(requested[oi] || "")
        if (ids.indexOf(id) >= 0 && normalized.indexOf(id) < 0) normalized.push(id)
    }
    for (var di = 0; di < ids.length; ++di) if (normalized.indexOf(ids[di]) < 0) normalized.push(ids[di])
    var sourceWidths = widths && typeof widths === "object" ? widths : ({})
    var sourceProgress = progress && typeof progress === "object" ? progress : ({})
    var positions = {}, itemWidths = {}, itemProgress = {}, visibleIds = [], gaps = [], cursor = 0
    function normalizedProgress(value) {
        var number = Number(value)
        if (!Number.isFinite(number)) number = 0
        return Math.max(0, Math.min(1, number))
    }
    for (var vi = 0; vi < normalized.length; ++vi) {
        var currentId = normalized[vi], width = Number(sourceWidths[currentId])
        if (!Number.isFinite(width) || width < 0) width = 0
        itemWidths[currentId] = width
        itemProgress[currentId] = normalizedProgress(sourceProgress[currentId])
        positions[currentId] = 0
        if (itemProgress[currentId] > 0.001) visibleIds.push(currentId)
    }
    var appIndex = visibleIds.indexOf("applications"), appGap = -1
    if (appIndex >= 0 && appIndex < visibleIds.length - 1) appGap = appIndex
    else if (appIndex > 0) appGap = appIndex - 1
    var trayIndex = visibleIds.indexOf("systemTray"), trayGap = -1
    if (trayIndex >= 0 && visibleIds.length > 1) {
        var after = trayIndex < visibleIds.length - 1 ? trayIndex : -1
        var before = trayIndex > 0 ? trayIndex - 1 : -1
        trayGap = after >= 0 ? after : before
        if (trayGap === appGap) trayGap = after >= 0 && before >= 0 ? before : -1
    }
    for (var i = 0; i < visibleIds.length; ++i) {
        var item = visibleIds[i]
        if (i > 0) {
            var previous = visibleIds[i - 1]
            var gp = itemProgress[previous] * itemProgress[item]
            var isDivider = i - 1 === appGap || i - 1 === trayGap
            var gw = (isDivider ? 21 : 13) * gp
            gaps.push({ from: previous, to: item, start: cursor, width: gw, progress: gp, baseWidth: isDivider ? 21 : 13 })
            cursor += gw
        }
        positions[item] = cursor
        cursor += itemWidths[item]
    }
    var maxProgress = 0
    for (var pi = 0; pi < normalized.length; ++pi) maxProgress = Math.max(maxProgress, itemProgress[normalized[pi]])
    function dividerAt(index) {
        if (index < 0) return { visible: false, x: 0, progress: 0 }
        var gap = gaps[index]
        if (!gap || gap.progress <= 0) return { visible: false, x: 0, progress: 0 }
        return { visible: true, x: gap.start + 10 * gap.progress, progress: gap.progress }
    }
    var divider = dividerAt(appGap), systemTrayDivider = dividerAt(trayGap)
    var dividerPositions = {}, dividerProgress = {}
    if (divider.visible) { dividerPositions.applications = divider.x; dividerProgress.applications = divider.progress }
    if (systemTrayDivider.visible) { dividerPositions.systemTray = systemTrayDivider.x; dividerProgress.systemTray = systemTrayDivider.progress }
    return { order: normalized, visibleOrder: visibleIds, positions: positions, widths: itemWidths, progress: itemProgress,
        gaps: gaps, divider: divider, systemTrayDivider: systemTrayDivider, dividerPositions: dividerPositions,
        dividerProgress: dividerProgress, totalWidth: cursor, insetProgress: maxProgress }
}

function barWidgetLayout(order, widths, progress) {
    var ids = ["applications", "systemTray", "keyboard", "updates", "gmail", "custom"]
    var requested = Array.isArray(order) ? order : []
    var normalized = []
    for (var oi = 0; oi < requested.length; ++oi) {
        var id = String(requested[oi] || "")
        if ((ids.indexOf(id) >= 0 || /^separator-[1-9][0-9]{0,3}$/.test(id)) && normalized.indexOf(id) < 0)
            normalized.push(id)
    }
    for (var di = 0; di < ids.length; ++di) {
        if (normalized.indexOf(ids[di]) < 0) normalized.push(ids[di])
    }

    var sourceWidths = widths && typeof widths === "object" ? widths : ({})
    var sourceProgress = progress && typeof progress === "object" ? progress : ({})
    var positions = {}, dividerPositions = {}, itemWidths = {}, itemProgress = {}, visibleIds = [], gaps = []
    var cursor = 0
    function normalizedProgress(value) {
        var number = Number(value)
        if (!Number.isFinite(number)) number = 0
        return Math.max(0, Math.min(1, number))
    }
    function isSeparator(id) { return /^separator-[1-9][0-9]{0,3}$/.test(String(id)) }
    for (var vi = 0; vi < normalized.length; ++vi) {
        var currentId = normalized[vi]
        var isDivider = isSeparator(currentId)
        var width = isDivider ? 15 : Number(sourceWidths[currentId])
        if (!Number.isFinite(width) || width < 0) width = 0
        itemWidths[currentId] = width
        itemProgress[currentId] = isDivider ? 1 : normalizedProgress(sourceProgress[currentId])
        positions[currentId] = 0
    }
    // A standalone separator is visible only while there is visible content on both sides.
    for (var si = 0; si < normalized.length; ++si) {
        var separatorId = normalized[si]
        if (!isSeparator(separatorId)) {
            if (itemProgress[separatorId] > 0.001) visibleIds.push(separatorId)
            continue
        }
        var beforeProgress = 0, afterProgress = 0
        for (var bi = si - 1; bi >= 0; --bi) {
            if (!isSeparator(normalized[bi]) && itemProgress[normalized[bi]] > 0.001) { beforeProgress = itemProgress[normalized[bi]]; break }
        }
        for (var ai = si + 1; ai < normalized.length; ++ai) {
            if (!isSeparator(normalized[ai]) && itemProgress[normalized[ai]] > 0.001) { afterProgress = itemProgress[normalized[ai]]; break }
        }
        itemProgress[separatorId] = Math.min(beforeProgress, afterProgress)
        if (itemProgress[separatorId] > 0.001) visibleIds.push(separatorId)
    }
    for (var i = 0; i < visibleIds.length; ++i) {
        var current = visibleIds[i]
        positions[current] = cursor
        if (isSeparator(current)) {
            dividerPositions[current] = cursor + 7 * itemProgress[current]
            cursor += itemWidths[current] * itemProgress[current]
            continue
        }
        cursor += itemWidths[current]
        if (i < visibleIds.length - 1) {
            var next = visibleIds[i + 1]
            if (isSeparator(next) || isSeparator(current)) continue
            var gapProgress = itemProgress[current] * itemProgress[next]
            var gapWidth = 13 * gapProgress
            gaps.push({ from: current, to: next, start: cursor, width: gapWidth, progress: gapProgress, baseWidth: 13, separator: false })
            cursor += gapWidth
        }
    }
    var maximumProgress = 0
    for (var pi = 0; pi < normalized.length; ++pi)
        maximumProgress = Math.max(maximumProgress, itemProgress[normalized[pi]])
    return {
        order: normalized, visibleOrder: visibleIds, positions: positions, widths: itemWidths, progress: itemProgress,
        gaps: gaps, divider: { visible: false, x: 0, progress: 0 }, systemTrayDivider: { visible: false, x: 0, progress: 0 },
        dividerPositions: dividerPositions, dividerProgress: itemProgress, totalWidth: cursor, insetProgress: maximumProgress
    }
}

// Calculate the available number of app slots before the application row is
// built. Status widgets reserve their full target width while entering and
// their current animated width while exiting.
function applicationSlotsForBarWidgetOrder(screenWidth, statusWidths, order, progress, applicationIconSize) {
    var width = Number(screenWidth)
    if (!Number.isFinite(width) || width <= 0) return 0
    var widths = Object.assign({ applications: 0, systemTray: 0, keyboard: 0, updates: 0, gmail: 0, custom: 0 },
        statusWidths && typeof statusWidths === "object" ? statusWidths : ({}))
    var layout = barWidgetLayout(order, widths, progress)
    var capsuleMaximum = Math.max(0, width - 334)
    var reserved = layout.totalWidth + 20 * layout.insetProgress
    var iconSize = Number(applicationIconSize)
    if (!Number.isFinite(iconSize)) iconSize = 21
    iconSize = Math.max(12, Math.min(26, Math.round(iconSize)))
    var itemWidth = Math.max(27, iconSize + 6)
    return Math.max(0, Math.floor((capsuleMaximum - reserved + 7) / (itemWidth + 7)))
}

// In vertical orientation the app strip becomes a single column: its default
// slot is 28px high plus a 7px inter-icon gap; larger icons grow that stride.
// Status groups reserve their actual animated heights in the saved widget order.
function applicationSlotsForVerticalBarWidgetOrder(maximumLength, statusHeights, order, progress, applicationIconSize) {
    var length = Number(maximumLength)
    if (!Number.isFinite(length) || length <= 0) return 0
    var heights = Object.assign({ applications: 0, systemTray: 0, keyboard: 0, updates: 0, gmail: 0, custom: 0 },
        statusHeights && typeof statusHeights === "object" ? statusHeights : ({}))
    var layout = barWidgetLayout(order, heights, progress)
    var reserved = layout.totalWidth + 20 * layout.insetProgress
    var iconSize = Number(applicationIconSize)
    if (!Number.isFinite(iconSize)) iconSize = 21
    iconSize = Math.max(12, Math.min(26, Math.round(iconSize)))
    var itemHeight = Math.max(28, iconSize + 7)
    return Math.max(0, Math.floor((length - reserved + 7) / (itemHeight + 7)))
}

// Vertical capsules need one cross-axis width large enough for the widest
// visible item. Progress is applied before selecting the maximum so an
// entering or leaving widget can smoothly grow or shrink the capsule width.
function barWidgetCrossSize(widths, progress) {
    var sourceWidths = widths && typeof widths === "object" ? widths : ({})
    var sourceProgress = progress && typeof progress === "object" ? progress : ({})
    var ids = ["applications", "systemTray", "keyboard", "updates", "gmail", "custom"]
    var result = 0
    for (var i = 0; i < ids.length; ++i) {
        var width = Number(sourceWidths[ids[i]])
        var amount = Number(sourceProgress[ids[i]])
        if (!Number.isFinite(width) || width < 0) width = 0
        if (!Number.isFinite(amount)) amount = 0
        amount = Math.max(0, Math.min(1, amount))
        result = Math.max(result, width * amount)
    }
    return result
}

// A non-zero vertical thickness is an explicit size, not merely a minimum.
// Zero keeps the content-sized behavior, including the animated capsule inset.
function barWidgetConfiguredCrossSize(configuredThickness, automaticThickness, maximumThickness) {
    var configured = Number(configuredThickness)
    var automatic = Number(automaticThickness)
    var maximum = Number(maximumThickness)
    if (!Number.isFinite(maximum) || maximum < 1) maximum = 1
    var thickness = Number.isFinite(configured) && configured > 0
        ? configured
        : (Number.isFinite(automatic) && automatic > 0 ? automatic : 1)
    return Math.max(1, Math.min(maximum, thickness))
}

// Fit the grouped application list into the space left after status indicators.
// Keep the active application visible even when older/inactive groups overflow.
// Match the QML capsule geometry so the fitted app model never contains icons
// that cannot fit beside the current indicators or the reserved clock area.
function applicationSlotsForWidth(screenWidth, indicatorWidth, hasIndicators) {
    var width = Number(screenWidth)
    if (!Number.isFinite(width) || width <= 0) return 0
    var capsuleMax = Math.max(0, width - 334)
    var indicator = Number(indicatorWidth)
    if (!Number.isFinite(indicator) || indicator < 0) indicator = 0
    var reserved = hasIndicators === true ? indicator + 41 : 20
    return Math.max(0, Math.floor((capsuleMax - reserved + 7) / 34))
}

function fitRunningApplications(applications, maxSlots) {
    var source = Array.isArray(applications) ? applications : []
    var slots = Math.floor(Number(maxSlots) || 0)
    if (source.length === 0 || slots < 1) return []
    if (source.length <= slots) return source.slice()

    var activeIndex = -1
    for (var ai = 0; ai < source.length; ++ai) {
        if (source[ai] && source[ai].active === true) {
            activeIndex = ai
            break
        }
    }

    if (slots === 1) {
        if (activeIndex >= 0) {
            var activeOnly = Object.assign({}, source[activeIndex])
            activeOnly.overflowCount = source.length - 1
            return [activeOnly]
        }
        return [{ overflow: true, count: source.length }]
    }

    var visible = source.slice(0, slots - 1)
    var activeVisible = false
    if (activeIndex >= 0) {
        for (var vi = 0; vi < visible.length; ++vi) {
            if (visible[vi] === source[activeIndex]) {
                activeVisible = true
                break
            }
        }
        if (!activeVisible) visible[visible.length - 1] = source[activeIndex]
    }

    visible.push({ overflow: true, count: source.length - visible.length })
    return visible
}

// Steam's Linux StatusNotifierItem historically exposes its menu through
// ContextMenu while its primary Activate request is a no-op. Prefer that
// existing native menu on left click only for Steam; normal SNI items retain
// their own primary activation (for example, microphone mute toggles).
// Check/radio markers can live inside the configured left padding when it is
// wide enough. Only reserve the extra icon column when a real icon is shown,
// or when the padding is too narrow to host the marker without overlap.
function systemTrayMenuCheckIndicatorWidth(fontSize) {
    var size = Number(fontSize)
    if (!isFinite(size)) size = 12
    size = Math.max(8, Math.min(24, size))
    return Math.min(16, Math.max(9, Math.ceil(size * 0.9)))
}

function systemTrayMenuCheckFitsPadding(horizontalPadding, fontSize) {
    var padding = Number(horizontalPadding)
    if (!isFinite(padding)) padding = 5
    padding = Math.max(0, Math.min(24, Math.round(padding)))
    return padding >= systemTrayMenuCheckIndicatorWidth(fontSize)
}

function systemTrayMenuHasLeadingColumn(hasRenderableIcon, hasCheckIndicator, horizontalPadding, fontSize) {
    if (hasRenderableIcon === true) return true
    if (hasCheckIndicator !== true) return false
    return !systemTrayMenuCheckFitsPadding(horizontalPadding, fontSize)
}

function systemTrayMenuWidth(labelLength, fontSize, hasLeadingColumn, hasSubmenuColumn, horizontalPadding) {
    var length = Math.max(0, Number(labelLength) || 0)
    var size = Math.max(8, Math.min(24, Number(fontSize) || 12))
    var sidePadding = Number(horizontalPadding)
    if (!isFinite(sidePadding)) sidePadding = 5
    sidePadding = Math.max(0, Math.min(24, Math.round(sidePadding)))
    // Reserve only gaps next to columns that are present. Text-only menus
    // have no empty leading-column spacer before their first label.
    var fixedWidth = sidePadding * 2
        + (hasLeadingColumn === true ? 21 : 0) // 16px icon/check column + 5px gap
        + (hasSubmenuColumn === true ? 17 : 0) // 5px gap + 12px submenu arrow column
    var estimatedLabelWidth = length * size * 0.56
    return Math.max(124, Math.min(420, Math.ceil(fixedWidth + estimatedLabelWidth)))
}

function systemTrayMenuEntryContentHeight(fontSize) {
    var size = Number(fontSize)
    if (!isFinite(size)) size = 12
    size = Math.max(8, Math.min(24, size))
    return Math.max(14, size)
}

function systemTrayMenuEntryHeight(fontSize, verticalPadding) {
    var padding = Number(verticalPadding)
    if (!isFinite(padding)) padding = 8
    padding = Math.max(0, Math.min(20, Math.round(padding)))
    // Row content has a fixed font-driven height. Vertical padding is a
    // separate inset above and below that content, not a font/row stretch.
    return systemTrayMenuEntryContentHeight(fontSize) + padding * 2
}

function systemTrayMenuAnchorOffset(offset, orientation, barOnRight, barOnBottom) {
    var amount = Number(offset)
    if (!isFinite(amount)) amount = 0
    amount = Math.max(0, Math.min(60, Math.round(amount)))
    if (String(orientation || "horizontal").toLowerCase() === "vertical")
        return { x: barOnRight ? -amount : amount, y: 0 }
    return { x: 0, y: barOnBottom ? -amount : amount }
}

// Some StatusNotifierItem implementations expose a usable DBusMenu handle
// even when their hasMenu flag is false. Prefer the actual handle when opening
// the custom renderer; keep hasMenu semantics unchanged for primary activation.
function systemTrayHasMenuHandle(item) {
    return !!(item && item.menu !== null && item.menu !== undefined)
}

function systemTrayUsesMenuOnPrimary(item) {
    if (!item) return false
    if (item.onlyMenu === true) return true
    if (item.hasMenu !== true) return false

    var identity = [item.id, item.title, item.tooltipTitle]
        .map(function(value) { return String(value || "").toLowerCase() })
        .join(" ")
    var tokens = identity.split(/[^a-z0-9]+/).filter(Boolean)
    return tokens.indexOf("steam") >= 0 || tokens.indexOf("steamwebhelper") >= 0
}

// Unknown means unknown: never turn a missing first response into a false zero.
// A cached value remains useful while stale, but the suffix tells the user it
// is not a current server count.
function gmailDisplayText(status) {
    var count = safeUnreadCount(status)
    var needsAttention = !status || status.connected !== true || status.stale === true
    if (count >= 0) return String(count) + (needsAttention ? "!" : "")
    return status && status.connected === true ? "…" : "!"
}

function gmailNeedsAttention(status) {
    return !status || status.connected !== true || status.stale === true || safeUnreadCount(status) < 0
}



// KDE emits these D-Bus signals when the active layout changes or the configured
// layout list is reloaded. dbus-monitor presents each signal header on one line.
function isKeyboardLayoutSignalLine(line) {
    var source = String(line || "")
    if (!/(?:^|[;\s])interface=org\.kde\.KeyboardLayouts(?:[;\s]|$)/.test(source)) return false
    return /(?:^|[;\s])member=layoutChanged(?:[;\s]|$)/.test(source)
        || /(?:^|[;\s])member=layoutListChanged(?:[;\s]|$)/.test(source)
}

// Refresh expensive status providers after resume only when their last successful
// snapshot has expired. A missing timestamp or a wall-clock rollback forces a
// refresh instead of leaving an indefinitely old state on screen.
function shouldRefreshAfterResume(checkedAt, now, intervalSeconds) {
    var checked = Number(checkedAt)
    var current = Number(now)
    var interval = Number(intervalSeconds)
    if (!Number.isFinite(current) || current <= 0) return true
    if (!Number.isFinite(checked) || checked <= 0 || current < checked) return true
    if (!Number.isFinite(interval) || interval < 0) interval = 0
    return current - checked >= interval
}
