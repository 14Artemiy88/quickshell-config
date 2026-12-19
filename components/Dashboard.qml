import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import ".."
import "./primitives" as Primitives
import "./settings/primitives" as SettingsPrimitives
import "../js/dashboard/DashboardCards.js" as DashboardCards
import "../js/dashboard/DashboardAnimation.js" as DashboardAnimation
import "../js/notifications/NotificationHistory.js" as NotificationHistory
import "../js/player/PlayerImage.js" as PlayerImage

PanelWindow {
    id: root

    property bool open: false
    // Escape is owned by the Dashboard window itself. ApplicationShortcut on
    // ShellRoot can lose to a focused child inside a Quickshell PanelWindow.
    property string backOrCloseSequence: ""
    property bool backOrCloseShortcutEnabled: false
    signal backOrCloseRequested()
    property bool historyViewActive: false
    property var notificationHistoryModel: []
    property string notificationHistorySearchText: ""
    property var notificationHistorySelectedApps: []
    property var notificationHistoryExpandedApps: []
    readonly property var notificationHistoryAppOptions: NotificationHistory.applicationNames(root.notificationHistoryModel)
    readonly property var filteredNotificationHistoryModel: NotificationHistory.filterEntries(
        root.notificationHistoryModel, root.notificationHistorySearchText, root.notificationHistorySelectedApps
    )
    property int notificationHistoryLimit: 30
    property int notificationHistoryRetentionDays: 0
    property bool historyClearConfirmationPending: false
    property string historyGroupDeleteConfirmationPending: ""
    property int notificationHistoryUnreadCount: 0
    property bool layoutEditMode: false
    property var layoutEditor: null
    property bool layoutDragging: false
    property bool layoutDragHidden: false
    property real layoutDragBaseGlobalX: 0
    property real layoutDragBaseGlobalY: 0
    property real layoutDragPressX: 0
    property real layoutDragPressY: 0
    readonly property string configuredMonitorName: String((Settings.moduleMonitors || {}).dashboard || Config.monitorName || "")

    Shortcut {
        sequence: root.backOrCloseSequence
        context: Qt.WindowShortcut
        enabled: root.open && root.backOrCloseShortcutEnabled && root.backOrCloseSequence.length > 0
        onActivated: root.backOrCloseRequested()
    }

    function isHistoryAppSelected(appName) {
        var target = String(appName || "").trim().toLowerCase()
        var selected = Array.isArray(root.notificationHistorySelectedApps) ? root.notificationHistorySelectedApps : []
        for (var i = 0; i < selected.length; ++i)
            if (String(selected[i] || "").trim().toLowerCase() === target) return true
        return false
    }

    function setHistoryAppSelected(appName, checked) {
        var target = String(appName || "").trim()
        var key = target.toLowerCase()
        if (key === "") return
        var selected = Array.isArray(root.notificationHistorySelectedApps)
            ? root.notificationHistorySelectedApps.slice() : []
        var next = []
        var found = false
        for (var i = 0; i < selected.length; ++i) {
            var current = String(selected[i] || "").trim()
            if (current.toLowerCase() === key) {
                found = true
                if (checked) next.push(current)
            } else if (current !== "") {
                next.push(current)
            }
        }
        if (checked && !found) next.push(target)
        root.notificationHistorySelectedApps = next
    }

    function clearHistoryAppFilters() {
        root.notificationHistorySelectedApps = []
    }

    function isNotificationHistoryGroupCollapsed(appGroup) {
        return !NotificationHistory.isGroupExpanded(root.notificationHistoryExpandedApps, appGroup)
    }

    function toggleNotificationHistoryGroup(appGroup) {
        root.notificationHistoryExpandedApps = NotificationHistory.toggleExpandedGroup(root.notificationHistoryExpandedApps, appGroup)
        root.historyGroupDeleteConfirmationPending = ""
    }

    function forgetNotificationHistoryGroupCollapse(appGroup) {
        root.notificationHistoryExpandedApps = NotificationHistory.removeExpandedGroup(root.notificationHistoryExpandedApps, appGroup)
    }

    function resolveDashboardScreen() {
        return ScreenTopology.resolveScreen(root.configuredMonitorName, Config.monitorName)
    }

    // Resolve the target independently from PanelWindow.screen. Reading the
    // effective screen from visible can form a binding cycle while the
    // compositor maps/unmaps the layer surface.
    readonly property var dashboardTargetScreen: ScreenTopology.surfacesReady
        ? root.resolveDashboardScreen() : null

    function screenStorageName(screen) {
        if (!screen) return ""
        if (screen.name && String(screen.name).trim() !== "") return String(screen.name)
        if (screen.model && String(screen.model).trim() !== "") return String(screen.model)
        return ""
    }

    function findScreenForGlobalPoint(globalX, globalY) {
        if (!ScreenTopology.surfacesReady)
            return null
        var nearest = null
        var nearestDistance = Number.POSITIVE_INFINITY
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var candidate = Quickshell.screens[i]
            if (!candidate) continue
            var sx = Number(candidate.x || 0)
            var sy = Number(candidate.y || 0)
            var sw = Number(candidate.width || 0)
            var sh = Number(candidate.height || 0)
            if (globalX >= sx && globalX < sx + sw && globalY >= sy && globalY < sy + sh)
                return candidate
            var cx = Math.max(sx, Math.min(globalX, sx + sw))
            var cy = Math.max(sy, Math.min(globalY, sy + sh))
            var dx = globalX - cx
            var dy = globalY - cy
            var distance = dx * dx + dy * dy
            if (distance < nearestDistance) {
                nearestDistance = distance
                nearest = candidate
            }
        }
        return nearest || ScreenTopology.firstScreen()
    }

    function beginDashboardLayoutDrag(mouse) {
        if (!root.layoutEditMode || root.layoutDragging || !root.layoutEditor || !drawer)
            return
        root.layoutDragPressX = Number(mouse.x) * root.drawerUiScale
        root.layoutDragPressY = Number(mouse.y) * root.drawerUiScale
        root.layoutDragBaseGlobalX = Number(root.screen && root.screen.x || 0) + Number(drawer.x || 0)
        root.layoutDragBaseGlobalY = Number(root.screen && root.screen.y || 0) + Number(drawer.y || 0)
        root.layoutDragging = true
        root.layoutDragHidden = false
        Settings.beginGeometryDrag("dashboard")
        root.layoutEditor.beginProxyDrag(
            "dashboard", root.layoutDragBaseGlobalX, root.layoutDragBaseGlobalY,
            drawer.width * root.drawerUiScale, drawer.height * root.drawerUiScale
        )
        drawer.grabToImage(function(result) {
            if (!root.layoutDragging) return
            root.layoutDragHidden = true
            if (root.layoutEditor) root.layoutEditor.setProxySource(result.url)
        }, Qt.size(Math.max(1, Math.round(drawer.width * root.drawerUiScale)), Math.max(1, Math.round(drawer.height * root.drawerUiScale))))
    }

    function updateDashboardLayoutDrag(mouse) {
        if (!root.layoutEditMode || !root.layoutDragging || !root.layoutEditor)
            return
        var globalX = root.layoutDragBaseGlobalX + Number(mouse.x) * root.drawerUiScale - root.layoutDragPressX
        var globalY = root.layoutDragBaseGlobalY + Number(mouse.y) * root.drawerUiScale - root.layoutDragPressY
        root.layoutEditor.updateProxyDrag(globalX, globalY, drawer.width * root.drawerUiScale, drawer.height * root.drawerUiScale)
    }

    function finishDashboardLayoutDrag(mouseX, mouseY) {
        if (!root.layoutDragging) return
        var globalX = root.layoutDragBaseGlobalX + Number(mouseX) * root.drawerUiScale - root.layoutDragPressX
        var globalY = root.layoutDragBaseGlobalY + Number(mouseY) * root.drawerUiScale - root.layoutDragPressY
        var targetScreen = root.findScreenForGlobalPoint(
            globalX + drawer.width * root.drawerUiScale / 2, globalY + drawer.height * root.drawerUiScale / 2
        )
        if (!targetScreen || !ScreenTopology.isCurrentScreen(targetScreen)) {
            root.cancelDashboardLayoutDrag()
            return
        }
        var localX = globalX - Number(targetScreen.x || 0)
        var localY = globalY - Number(targetScreen.y || 0)
        if (root.layoutEditor) root.layoutEditor.endProxyDrag()
        Settings.endGeometryDrag("dashboard", root.screenStorageName(targetScreen), localX, localY)
        root.layoutDragging = false
        root.layoutDragHidden = false
    }

    function cancelDashboardLayoutDrag() {
        if (!root.layoutDragging) return
        if (root.layoutEditor) root.layoutEditor.endProxyDrag()
        Settings.cancelGeometryDrag("dashboard")
        root.layoutDragging = false
        root.layoutDragHidden = false
    }

    onLayoutEditModeChanged: {
        if (!root.layoutEditMode)
            root.cancelDashboardLayoutDrag()
    }

    Connections {
        target: ScreenTopology
        function onSurfacesReadyChanged() {
            if (!ScreenTopology.surfacesReady)
                root.cancelDashboardLayoutDrag()
            else
                root.invalidateVisibilityGeometryCache()
        }
    }

    screen: root.dashboardTargetScreen

    readonly property real drawerUiScale: Config.moduleUiScale()
    readonly property bool dashboardFrameVisible: !Settings.loaded || Settings.moduleFrames.dashboard !== false
    readonly property bool dashboardBackgroundVisible: !Settings.loaded || Settings.moduleBackgrounds.dashboard !== false
    readonly property bool dashboardBlurEnabled: Settings.loaded && Settings.moduleBlurEnabled.dashboard === true

    // Keep the full-screen click-catcher alive only while opening/closing the
    // drawer. It must not create a transparent desktop-sized surface at startup.
    property bool keepWindowDuringClose: false
    // Wait for the fullscreen PanelWindow and drawer geometry to settle before
    // enabling the first opening transition. A newly shown PanelWindow can
    // briefly report a 1x1/partial size; animating against that transient size
    // makes a thin edge of the drawer travel across the monitor first.
    property bool visibilityAnimationReady: false
    property var visibilityReadyScreen: null
    property real visibilityReadyWidth: 0
    property real visibilityReadyHeight: 0
    property real visibilityReadyScreenWidth: 0
    property real visibilityReadyScreenHeight: 0
    property real visibilityReadyDrawerWidth: 0
    property real visibilityReadyDrawerHeight: 0

    function visibilityGeometryCacheIsCurrent() {
        if (!root.visibilityAnimationReady || !root.screen)
            return false
        return root.visibilityReadyScreen === root.screen
            && Math.abs(Number(root.width) - Number(root.visibilityReadyWidth)) <= 1
            && Math.abs(Number(root.height) - Number(root.visibilityReadyHeight)) <= 1
            && Math.abs(Number(root.screen.width) - Number(root.visibilityReadyScreenWidth)) <= 1
            && Math.abs(Number(root.screen.height) - Number(root.visibilityReadyScreenHeight)) <= 1
            && Math.abs(Number(drawer.width) - Number(root.visibilityReadyDrawerWidth)) <= 1
            && Math.abs(Number(drawer.height) - Number(root.visibilityReadyDrawerHeight)) <= 1
    }

    function invalidateVisibilityGeometryCache() {
        root.visibilityAnimationReady = false
        root.visibilityReadyScreen = null
        root.visibilityReadyWidth = 0
        root.visibilityReadyHeight = 0
        root.visibilityReadyScreenWidth = 0
        root.visibilityReadyScreenHeight = 0
        root.visibilityReadyDrawerWidth = 0
        root.visibilityReadyDrawerHeight = 0
        if (root.open)
            visibilityAnimationReadyTimer.restart()
    }

    onDrawerUiScaleChanged: root.invalidateVisibilityGeometryCache()
    onScreenChanged: root.invalidateVisibilityGeometryCache()
    onWidthChanged: root.invalidateVisibilityGeometryCache()
    onHeightChanged: root.invalidateVisibilityGeometryCache()

    property var clock: null
    property var cpuSource: null
    property var playerSource: null
    property var weatherSource: null
    property var monitorSource: null
    // Arrow-key navigation is spatial and starts without selecting a control.
    // The drawer itself receives keys until the user moves focus to a target.
    property var navigationTargets: []
    property var currentNavigationTarget: null
    // Retain the last focused target and its drawer-relative centre. If that
    // target is hidden, disabled, or destroyed while the Dashboard is open,
    // focus can move to the nearest remaining actionable element.
    property var lastNavigationTarget: null
    property point navigationAnchor: Qt.point(0, 0)
    property bool hasNavigationAnchor: false
    property bool navigationStarted: false
    // The in-panel editor changes card order and presentation without opening
    // Settings. It is transient UI state; card choices remain profile-backed.
    property bool cardEditMode: false
    // A non-empty id means the focused drag handle is in keyboard reorder mode.
    property string keyboardReorderCardId: ""
    property bool mediaSourcePickerExpanded: false
    property string draggingCardId: ""
    property string cardDropTargetId: ""
    property point dashboardDragScenePosition: Qt.point(0, 0)
    // Distinguish spatial keyboard focus from pointer focus so a model rebuild
    // never leaves an unrelated card visually selected under the mouse.
    property bool keyboardNavigationActive: false
    // Short-lived card IDs drive appearance/removal transitions without
    // changing the profile-backed visibility list until a removal fades out.
    property string pendingDashboardCardAppearanceId: ""
    property string pendingDashboardCardRemovalId: ""
    // Preserve a card's logical identity across Repeater model rebuilds. The
    // focused Item may be destroyed/reused when Bento orientation or order
    // changes, but the card id remains the stable navigation target.
    property string navigationCardId: ""
    property bool cardsScrollClampScheduled: false
    property bool navigationLayoutRestoreScheduled: false

    signal closeRequested()
    signal settingsRequested()
    signal historyRequested()
    signal historyClearRequested()
    signal historyEntryDeleteRequested(string entryId)
    signal historyGroupDeleteRequested(string appGroup)

    readonly property var playerData: {
        var source = root.playerSource
        if (!source)
            return ({})
        var selected = source.dashboardPlayer
        // The primary Player snapshot is the Dashboard fallback when no
        // independently discovered backend is selected. Its playback clock is
        // published separately from static metadata to avoid full-widget churn.
        if (selected && selected !== source.player && typeof selected === "object")
            return selected
        if (source.currentPlayerSnapshot && typeof source.currentPlayerSnapshot === "object")
            return source.currentPlayerSnapshot
        return source.player || ({})
    }
    readonly property var weatherData: root.weatherSource && root.weatherSource.now
                                       ? root.weatherSource.now : ({})
    readonly property int cpuUsage: {
        if (!Settings.cpu || !root.cpuSource || !root.cpuSource.stats
                || !Array.isArray(root.cpuSource.stats.cpu)
                || root.cpuSource.stats.cpu.length === 0)
            return -1
        var values = root.cpuSource.stats.cpu
        var total = 0
        var count = 0
        for (var i = 0; i < values.length; ++i) {
            var value = Number(values[i])
            if (!isFinite(value)) continue
            total += Math.max(0, Math.min(100, value))
            count++
        }
        return count > 0 ? Math.round(total / count) : -1
    }
    readonly property int ramUsage: {
        if (!Settings.cpu || !root.cpuSource || !root.cpuSource.stats)
            return -1

        // CpuWidget starts with a zero-valued placeholder before its first
        // sampler snapshot. Do not present that placeholder as real 0% RAM.
        // The snapshot's CPU array and RAM field become available together
        // when cpu_stats_once has returned a valid payload.
        var cpuSamples = root.cpuSource.stats.cpu
        var rawRam = root.cpuSource.stats.ram
        if (!Array.isArray(cpuSamples) || cpuSamples.length === 0
                || rawRam === undefined || rawRam === null || String(rawRam).trim() === "")
            return -1

        var value = Number(rawRam)
        return isFinite(value) ? Math.max(0, Math.min(100, Math.round(value))) : -1
    }
    // Expose the used/total RAM capacity from the exact same CpuWidget
    // snapshot as the percentage. /proc/meminfo reports KiB; format as GiB
    // for people and announce the full relationship to screen readers.
    readonly property var ramCapacity: {
        if (!Settings.cpu || !root.cpuSource || !root.cpuSource.stats)
            return ({ compact: "", accessible: "" })
        var usedRaw = root.cpuSource.stats.ram_used_kib
        var totalRaw = root.cpuSource.stats.ram_total_kib
        if (usedRaw === undefined || usedRaw === null
                || totalRaw === undefined || totalRaw === null
                || String(usedRaw).trim() === "" || String(totalRaw).trim() === "")
            return ({ compact: "", accessible: "" })
        var used = Number(usedRaw)
        var total = Number(totalRaw)
        if (!isFinite(used) || !isFinite(total) || used < 0 || total <= 0 || used > total)
            return ({ compact: "", accessible: "" })
        var usedGiB = used / 1048576
        var totalGiB = total / 1048576
        var usedText = usedGiB.toFixed(1)
        var totalText = totalGiB.toFixed(1)
        return ({
            compact: usedText + " / " + totalText + " GiB",
            accessible: "Использовано " + usedText + " из " + totalText + " гибибайт"
        })
    }

    // Swap is optional on Linux systems. Reuse the same CpuWidget snapshot
    // and show it only when the sampler received a complete, valid pair.
    readonly property var swapCapacity: {
        if (!Settings.cpu || !root.cpuSource || !root.cpuSource.stats)
            return ({ compact: "", accessible: "" })
        var usedRaw = root.cpuSource.stats.swap_used_kib
        var totalRaw = root.cpuSource.stats.swap_total_kib
        if (usedRaw === undefined || usedRaw === null
                || totalRaw === undefined || totalRaw === null
                || String(usedRaw).trim() === "" || String(totalRaw).trim() === "")
            return ({ compact: "", accessible: "" })
        var used = Number(usedRaw)
        var total = Number(totalRaw)
        if (!isFinite(used) || !isFinite(total) || used < 0 || total <= 0 || used > total)
            return ({ compact: "", accessible: "" })
        var usedGiB = used / 1048576
        var totalGiB = total / 1048576
        var usedText = usedGiB.toFixed(1)
        var totalText = totalGiB.toFixed(1)
        var percent = Math.max(0, Math.min(100, Math.round(used * 100 / total)))
        return ({
            compact: usedText + " / " + totalText + " GiB · " + percent + "%",
            accessible: "Использовано в файле подкачки " + usedText + " из "
                        + totalText + " гибибайт, " + percent + " процентов"
        })
    }

    // The expanded System card adds a logical-CPU perspective using the same
    // CpuWidget snapshot. This reveals one saturated logical processor that
    // can be hidden by the average, without another sampler or process.
    readonly property var cpuCoreStats: {
        if (!Settings.cpu || !root.cpuSource || !root.cpuSource.stats
                || !Array.isArray(root.cpuSource.stats.cpu))
            return ({ count: 0, peak: -1, peakId: "" })

        var values = root.cpuSource.stats.cpu
        var cpuIds = root.cpuSource.stats.cpu_ids
        var count = 0
        var peak = -1
        var peakId = ""
        for (var i = 0; i < values.length; ++i) {
            var rawValue = values[i]
            if (rawValue === null || rawValue === undefined || String(rawValue).trim() === "")
                continue
            var value = Number(rawValue)
            if (!isFinite(value) || value < 0 || value > 100)
                continue
            count++
            if (value > peak) {
                peak = Math.round(value)
                // cpu_ids is optional for compatibility with an older or
                // externally supplied snapshot. Never infer an id from array
                // position because offline logical CPUs can leave gaps.
                var candidateId = Array.isArray(cpuIds) && i < cpuIds.length
                    ? String(cpuIds[i] || "") : ""
                peakId = /^cpu[0-9]+$/.test(candidateId)
                    ? "CPU " + Number(candidateId.slice(3)) : ""
            }
        }
        return { count: count, peak: peak, peakId: peakId }
    }
    // Linux load average is complementary to CPU percentage: it describes the
    // average number of runnable and uninterruptible tasks over 1/5/15 minutes.
    // The sampler reads /proc/loadavg during the existing CPU/RAM poll.
    readonly property var cpuLoadAverage: {
        if (!Settings.cpu || !root.cpuSource || !root.cpuSource.stats
                || !Array.isArray(root.cpuSource.stats.load_avg)
                || root.cpuSource.stats.load_avg.length < 3)
            return ({ text: "", accessible: "" })
        var values = []
        for (var i = 0; i < 3; ++i) {
            var rawValue = root.cpuSource.stats.load_avg[i]
            if (rawValue === null || rawValue === undefined || String(rawValue).trim() === "")
                return ({ text: "", accessible: "" })
            var value = Number(rawValue)
            if (!isFinite(value) || value < 0)
                return ({ text: "", accessible: "" })
            values.push(value.toFixed(2))
        }
        return ({
            text: "Нагрузка · 1/5/15 мин: " + values.join(" / "),
            accessible: "Средняя системная нагрузка: за 1 минуту — " + values[0]
                        + "; за 5 минут — " + values[1]
                        + "; за 15 минут — " + values[2]
        })
    }
    // Reuse the existing System Monitor Top Apps rankings in the expanded
    // System card. Prefer the leading CPU application; if no positive CPU
    // leader is available, fall back to the leading RAM application when its
    // sampler is enabled. Never start another process snapshot or invent zeroes.
    readonly property var dashboardTopResourceApp: {
        if (!Settings.cpu || !root.monitorSource || !root.monitorSource.data)
            return ({ text: "", label: "", name: "", processCount: "", value: "", accessible: "" })
        var topApps = root.monitorSource.data.top_apps
        var systemRemainderLabel = String(Config.topAppsSystemRemainderLabel || "Система/прочее").trim()
        if (Settings.topAppsCpu) {
            var cpuRows = topApps && Array.isArray(topApps.cpu) ? topApps.cpu : []
            for (var i = 0; i < cpuRows.length; ++i) {
                var cpuItem = cpuRows[i]
                if (!cpuItem || typeof cpuItem !== "object")
                    continue
                var cpuName = String(cpuItem.name || "").replace(/\s+/g, " ").trim()
                var cpuValue = String(cpuItem.value || "").trim()
                var cpuRatio = Number(cpuItem.ratio)
                var displayedPercent = Number(cpuValue.replace(/%$/, ""))
                var cpuProcessCount = Number(cpuItem.processCount)
                var hasCpuProcessGroup = isFinite(cpuProcessCount) && cpuProcessCount > 1
                        && Math.floor(cpuProcessCount) === cpuProcessCount
                var cpuGroupDescription = hasCpuProcessGroup
                    ? ", количество процессов в группе — " + cpuProcessCount : ""
                var cpuDisplayProcessCount = hasCpuProcessGroup ? "×" + cpuProcessCount : ""
                if (cpuName === "" || cpuName === systemRemainderLabel
                        || !/^[0-9]+([.][0-9]+)?%$/.test(cpuValue)
                        || !isFinite(cpuRatio) || cpuRatio <= 0
                        || !isFinite(displayedPercent) || displayedPercent <= 0)
                    continue
                return ({
                    text: "Топ CPU · " + cpuName + " · " + cpuValue,
                    label: "Топ CPU",
                    name: cpuName,
                    processCount: cpuDisplayProcessCount,
                    value: cpuValue,
                    accessible: "Приложение с наибольшей долей загрузки CPU: " + cpuName
                                + ", " + cpuValue.replace(/%$/, "")
                                + " процента от общей мощности процессора" + cpuGroupDescription
                })
            }
        }
        if (Settings.topAppsRam) {
            var memoryRows = topApps && Array.isArray(topApps.mem) ? topApps.mem : []
            for (var j = 0; j < memoryRows.length; ++j) {
                var memoryItem = memoryRows[j]
                if (!memoryItem || typeof memoryItem !== "object")
                    continue
                var memoryName = String(memoryItem.name || "").replace(/\s+/g, " ").trim()
                var memoryValue = String(memoryItem.value || "").trim()
                var memoryRatio = Number(memoryItem.ratio)
                var memoryValueMatch = /^([0-9]+([.][0-9]+)?) (Kb|Mb|Gb)$/.exec(memoryValue)
                var memoryProcessCount = Number(memoryItem.processCount)
                var hasMemoryProcessGroup = isFinite(memoryProcessCount) && memoryProcessCount > 1
                        && Math.floor(memoryProcessCount) === memoryProcessCount
                var memoryGroupDescription = hasMemoryProcessGroup
                    ? ", количество процессов в группе — " + memoryProcessCount : ""
                var memoryDisplayProcessCount = hasMemoryProcessGroup ? "×" + memoryProcessCount : ""
                if (memoryName === "" || memoryName === systemRemainderLabel
                        || !memoryValueMatch || Number(memoryValueMatch[1]) <= 0
                        || !isFinite(memoryRatio) || memoryRatio <= 0)
                    continue
                var memoryUnitAccessible = memoryValueMatch[3] === "Gb" ? "гигабайта"
                        : memoryValueMatch[3] === "Mb" ? "мегабайта" : "килобайта"
                var memorySharePercent = (memoryRatio * 100).toFixed(1)
                return ({
                    text: "Топ RAM · " + memoryName + " · " + memoryValue,
                    label: "Топ RAM",
                    name: memoryName,
                    processCount: memoryDisplayProcessCount,
                    value: memoryValue + " · " + memorySharePercent + "%",
                    accessible: "Приложение с наибольшим использованием оперативной памяти: "
                                + memoryName + ", " + memoryValueMatch[1] + " "
                                + memoryUnitAccessible + " оперативной памяти, "
                                + memorySharePercent
                                + " процента от общего объёма физической памяти"
                                + memoryGroupDescription
                })
            }
        }
        return ({ text: "", label: "", name: "", processCount: "", value: "", accessible: "" })
    }
    // System uptime is part of the same CPU/RAM sampler snapshot. Keep the
    // footer compact while exposing full, correctly inflected wording to
    // screen readers. Invalid data retains the generic CPU footer.
    readonly property var systemUptime: {
        if (!Settings.cpu || !root.cpuSource || !root.cpuSource.stats)
            return ({ text: "", accessible: "" })
        var rawSeconds = root.cpuSource.stats.uptime_seconds
        if (rawSeconds === undefined || rawSeconds === null || String(rawSeconds).trim() === "")
            return ({ text: "", accessible: "" })
        var seconds = Number(rawSeconds)
        if (!isFinite(seconds) || seconds < 0 || Math.floor(seconds) !== seconds)
            return ({ text: "", accessible: "" })

        var totalMinutes = Math.floor(seconds / 60)
        var days = Math.floor(totalMinutes / 1440)
        var hours = Math.floor((totalMinutes % 1440) / 60)
        var minutes = totalMinutes % 60
        var compact = []
        var spoken = []
        if (days > 0) {
            compact.push(days + " д")
            spoken.push(root.russianCountUnit(days, "день", "дня", "дней"))
        }
        if (hours > 0) {
            compact.push(hours + " ч")
            spoken.push(root.russianCountUnit(hours, "час", "часа", "часов"))
        }
        if (days === 0 && minutes > 0) {
            compact.push(minutes + " мин")
            spoken.push(root.russianCountUnit(minutes, "минута", "минуты", "минут"))
        } else if (days === 0 && hours === 0 && minutes === 0) {
            compact.push("<1 мин")
            spoken.push("менее минуты")
        } else if (days > 0 && minutes > 0) {
            // Keep the visible footer short when days are present, but retain
            // the remaining minutes in the full screen-reader description.
            spoken.push(root.russianCountUnit(minutes, "минута", "минуты", "минут"))
        }
        return ({
            text: "Время работы · " + compact.join(" "),
            accessible: "Время работы системы: " + spoken.join(" ")
        })
    }
    readonly property var networkData: root.monitorSource && root.monitorSource.data
                                       ? (root.monitorSource.data.net_stat || ({})) : ({})
    // System Monitor already receives NetworkManager's connection list for
    // the Networks module. Reuse its connected profiles in the expanded card;
    // never create another nmcli process or infer a connection from counters.
    readonly property var networkConnectionNames: {
        var connections = root.monitorSource && root.monitorSource.data
                && Array.isArray(root.monitorSource.data.network)
            ? root.monitorSource.data.network : []
        var names = []
        for (var i = 0; i < connections.length; ++i) {
            var connection = connections[i]
            if (!connection || String(connection.status || "").trim() !== "on")
                continue
            var name = String(connection.name || "").trim()
            if (name === "")
                continue
            var device = String(connection.device || "").trim()
            // The shared NetworkManager payload already carries the same type
            // glyph used by the Networks module. Reuse it for quick visual
            // recognition without starting another lookup or process.
            var icon = String(connection.type || "").trim()
            // Keep the semantic NetworkManager type separately from the glyph:
            // the accessible description needs a readable type, not a font icon.
            var kind = String(connection.kind || "").trim()
            var duplicate = false
            for (var j = 0; j < names.length; ++j) {
                // One profile name may be active on more than one device.
                // Keep those rows distinct, suppressing only exact duplicates.
                if (names[j].name === name && names[j].device === device) {
                    duplicate = true
                    break
                }
            }
            if (duplicate)
                continue
            names.push({
                name: name,
                device: device,
                icon: icon,
                kind: kind
            })
        }
        return names
    }
    readonly property string networkConnectionText: {
        var names = root.networkConnectionNames
        if (!Array.isArray(names) || names.length === 0)
            return ""
        var visibleNames = []
        for (var i = 0; i < Math.min(2, names.length); ++i) {
            var item = names[i]
            var label = item.device !== ""
                ? item.name + " (" + item.device + ")" : item.name
            visibleNames.push(item.icon !== "" ? item.icon + " " + label : label)
        }
        // Keep the total active-connection count before the potentially
        // elided names, so narrow cards still reveal that more links exist.
        var heading = names.length === 1
            ? "Подключено"
            : "Подключения (" + names.length + ")"
        return heading + " · " + visibleNames.join(" · ")
    }
    readonly property string networkConnectionAccessibleText: {
        var names = root.networkConnectionNames
        if (!Array.isArray(names) || names.length === 0)
            return ""
        var descriptions = []
        for (var i = 0; i < names.length; ++i) {
            var item = names[i]
            var details = [item.name]
            var typeLabel = root.networkConnectionTypeLabel(item.kind)
            if (typeLabel !== "")
                details.push("тип " + typeLabel)
            if (item.device !== "")
                details.push("устройство " + item.device)
            descriptions.push(details.join(", "))
        }
        var heading = names.length === 1
            ? "Активное сетевое подключение"
            : "Активные сетевые подключения (" + names.length + ")"
        // A semicolon separates complete connections from the comma-separated
        // attributes within each one, making the spoken list unambiguous.
        return heading + ": " + descriptions.join("; ")
    }
    // The first network counter snapshot establishes a baseline only. Totals
    // are usable after that sample, but rates remain unavailable until a valid
    // second sample can be compared against the baseline.
    readonly property bool networkSampleReady: Settings.networkStat
                                               && root.networkData.sample_ready === true
                                               && root.networkFieldAvailable("down")
                                               && root.networkFieldAvailable("up")
    readonly property bool networkSpeedReady: root.networkSampleReady
                                              && root.networkData.speed_ready === true
                                              && root.networkFieldAvailable("speed_down")
                                              && root.networkFieldAvailable("speed_up")
    readonly property string weatherTemperature: {
        var value = root.weatherData && root.weatherData.temperature
                    ? root.weatherData.temperature.air : null
        var celsius = DashboardCards.normalizeWeatherTemperature(value ? value.C : null)
        return celsius !== "" ? celsius + "°C" : "—"
    }
    readonly property string weatherDescription: {
        var description = root.weatherData && root.weatherData.description
                          ? String(root.weatherData.description.full || "") : ""
        if (description !== "") return description
        return root.weatherSource ? String(root.weatherSource.nowStatusMessage || "Погода недоступна") : "Погода отключена"
    }
    // Player backends use different line layouts. Normalize their payloads
    // here so the Dashboard always presents title first, artist second, and
    // album/extra metadata last without changing the shared Player protocol.
    readonly property string mediaBackendId: String(root.playerData.player || "").trim().toLowerCase()
    readonly property string mediaTitle: {
        if (root.mediaBackendId === "deadbeef") {
            var deadbeefTitle = String(root.playerData.third_line || "").trim()
            return deadbeefTitle !== "" ? deadbeefTitle : "Название недоступно"
        }

        var title = String(root.playerData.first_line || "").trim()
        if (title !== "") return title
        // A backend id means the Player has a current source payload. Do not
        // describe that state as idle merely because a backend omitted its title.
        return root.mediaBackendId !== "" ? "Название недоступно" : "Ничего не воспроизводится"
    }
    readonly property string mediaSubtitle: {
        if (root.mediaBackendId === "deadbeef")
            return String(root.playerData.text || root.playerData.first_line || "").trim()
        if (root.mediaBackendId === "mopidy") {
            // Mopidy's Player payload uses the literal "music" as a fallback
            // when no artist tag exists. It is not an artist name for Dashboard.
            var mopidyArtist = String(root.playerData.text || "").trim()
            return mopidyArtist === "music" ? "" : mopidyArtist
        }
        return String(root.playerData.second_line || "").trim()
    }
    readonly property string mediaDetail: {
        if (root.mediaBackendId === "deadbeef" || root.mediaBackendId === "mopidy")
            return String(root.playerData.second_line || "")
        return String(root.playerData.third_line || "")
    }
    readonly property string mediaDetailLabel: {
        if (root.mediaBackendId === "deadbeef" || root.mediaBackendId === "mopidy")
            return "Альбом"
        return "Дополнительные данные"
    }
    // Player backends expose playback state through the existing status icon.
    // MPV currently does not provide that field, so keep its state explicitly unknown.
    readonly property string mediaPlaybackState: {
        var status = String(root.playerData.status || "")
        if (status === "\uF04C") return "playing"
        if (status === "\uF04B") return "paused"
        return "unknown"
    }
    // Reuse the same player-control script and the backend IDs already
    // supported by Player.qml. Keep the Dashboard control hidden for a source
    // whose pause command is not implemented rather than presenting a dead
    // button.
    readonly property bool mediaPlaybackControlSupported: Settings.player
        && ["deadbeef", "mopidy", "mpv", "org.telegram.desktop",
            "plasma-browser-integration", "spotify"].indexOf(root.mediaBackendId) !== -1
    readonly property string mediaPlaybackActionIcon: root.mediaPlaybackState === "playing"
        ? Config.playerPlayingIcon : Config.playerPausedIcon
    readonly property string mediaPlaybackActionName: root.mediaPlaybackState === "playing"
        ? "Приостановить воспроизведение"
        : (root.mediaPlaybackState === "paused"
           ? "Продолжить воспроизведение" : "Переключить воспроизведение")
    // Exclude the currently displayed backend from alternatives. With one
    // alternative the header becomes a direct-switch button; with several it
    // reveals a compact inline row of choices inside the Media card.
    readonly property var mediaAlternativePlayers: {
        var sources = root.playerSource && Array.isArray(root.playerSource.dashboardPlayers)
            ? root.playerSource.dashboardPlayers : []
        var activeBackend = root.mediaBackendId
        var alternatives = []
        for (var i = 0; i < sources.length; ++i) {
            var source = sources[i]
            var backend = String(source && source.player || "").trim().toLowerCase()
            if (backend !== "" && backend !== activeBackend)
                alternatives.push(source)
        }
        return alternatives
    }
    readonly property int mediaAlternativePlayerCount: root.mediaAlternativePlayers.length
    readonly property bool mediaSourceSwitchSupported: Settings.player && root.playerSource
        && root.mediaAlternativePlayerCount > 0
        && typeof root.playerSource.selectDashboardPlayer === "function"
    readonly property string mediaSourceSwitchActionName: root.mediaAlternativePlayerCount === 1
        ? "Переключить на " + root.mediaBackendLabelFor(root.mediaAlternativePlayers[0].player)
        : "Показать другие активные плееры"

    function selectDashboardMediaSource(backendValue) {
        var backend = String(backendValue || "").trim().toLowerCase()
        if (!Settings.player || !root.playerSource || backend === "")
            return false
        if (typeof root.playerSource.selectDashboardPlayer !== "function")
            return false
        var sources = Array.isArray(root.playerSource.dashboardPlayers)
            ? root.playerSource.dashboardPlayers : []
        var available = false
        for (var i = 0; i < sources.length; ++i) {
            if (String(sources[i] && sources[i].player || "").trim().toLowerCase() === backend) {
                available = true
                break
            }
        }
        if (!available || !root.playerSource.selectDashboardPlayer(backend))
            return false
        root.mediaSourcePickerExpanded = false
        return true
    }

    function activateDashboardMediaSourceControl() {
        if (!root.mediaSourceSwitchSupported)
            return false
        if (root.mediaAlternativePlayerCount === 1)
            return root.selectDashboardMediaSource(root.mediaAlternativePlayers[0].player)
        root.mediaSourcePickerExpanded = !root.mediaSourcePickerExpanded
        return true
    }

    function toggleDashboardMediaPlayback() {
        var backend = String(root.playerData.player || "").trim().toLowerCase()
        if (!root.mediaPlaybackControlSupported || backend === "" || !root.playerSource)
            return false
        if (typeof root.playerSource.togglePlaybackForBackend === "function")
            return root.playerSource.togglePlaybackForBackend(backend)
        if (typeof root.playerSource.togglePlayback !== "function")
            return false
        return root.playerSource.togglePlayback()
    }
    // Seeking is exposed only for backends with an implemented absolute seek
    // route and while the shared Player payload contains a valid time range.
    readonly property bool mediaSeekSupported: Settings.player
        && root.mediaProgressPercent >= 0
        && Number(root.playerData.duration || 0) > 0
        && ["deadbeef", "mopidy", "mpv", "org.telegram.desktop",
            "plasma-browser-integration", "spotify"].indexOf(root.mediaBackendId) !== -1

    function seekDashboardMediaToPercent(percent) {
        var target = Number(percent)
        var backend = String(root.playerData.player || "").trim().toLowerCase()
        var duration = Number(root.playerData.duration || 0)
        if (!root.mediaSeekSupported || !isFinite(target) || !root.playerSource || backend === "")
            return false
        target = Math.max(0, Math.min(100, target))
        if (typeof root.playerSource.seekToPercentForBackend === "function")
            return root.playerSource.seekToPercentForBackend(backend, target, duration)
        if (typeof root.playerSource.seekToPercent !== "function")
            return false
        return root.playerSource.seekToPercent(target)
    }
    // MouseArea reports coordinates in its own local space. Convert the
    // pointer position immediately on press so a parent drag/flick handler
    // cannot cancel the seek while the button is being released.
    function seekDashboardMediaAtPointer(mouseX, trackWidth) {
        var x = Number(mouseX)
        var width = Number(trackWidth)
        if (!isFinite(x) || !isFinite(width) || width <= 0)
            return false
        var percent = Math.max(0, Math.min(100, (x / width) * 100))
        return root.seekDashboardMediaToPercent(percent)
    }
    // Keyboard and assistive-technology adjustments use the same validated
    // percentage seek route as pointer input. Five percentage points is a
    // practical step for a compact Dashboard control; Home/End remain exact.
    function seekDashboardMediaByStep(step) {
        var current = Number(root.mediaProgressPercent)
        var delta = Number(step)
        if (!root.mediaSeekSupported || !isFinite(current) || !isFinite(delta) || delta === 0)
            return false
        return root.seekDashboardMediaToPercent(current + delta)
    }
    // The shared Player payload stores a clamped 0..100 progress percentage
    // only when the backend supplied both a valid position and a positive
    // duration. Keep the Dashboard fail-closed for live streams and incomplete
    // metadata instead of drawing a misleading empty progress bar.
    readonly property int mediaProgressPercent: {
        var rawPosition = String(root.playerData.position === undefined || root.playerData.position === null
                                 ? "" : root.playerData.position).trim()
        var rawDuration = String(root.playerData.duration === undefined || root.playerData.duration === null
                                 ? "" : root.playerData.duration).trim()
        if (!/^\d{1,3}$/.test(rawPosition) || !/^\d+$/.test(rawDuration))
            return -1
        var position = Number(rawPosition)
        var duration = Number(rawDuration)
        if (!isFinite(position) || position < 0 || position > 100
                || !isFinite(duration) || duration <= 0)
            return -1
        return position
    }
    // Backends encode the remaining time as a negative clock string. Normalize
    // only known clock formats for the small visual label; unknown values are
    // omitted rather than announced as if they were a valid countdown.
    readonly property string mediaRemainingTime: DashboardCards.normalizeRemainingTime(root.playerData.timeleft)
    readonly property string mediaImageSource: Settings.player
        && PlayerImage.isCoverEnabled(root.playerData.player, Config.playerPriority)
        && !PlayerImage.isPlaceholderImage(root.playerData.image, Quickshell.shellDir)
        ? PlayerImage.imageSourceForPath(root.playerData.image, Quickshell.shellDir) : ""
    readonly property string weatherComfortTemperature: {
        var temperature = root.weatherData && root.weatherData.temperature
                          ? root.weatherData.temperature : null
        var comfort = DashboardCards.normalizeWeatherTemperature(
            temperature && temperature.comfort ? temperature.comfort.C : null)
        if (comfort === "") return ""
        var air = DashboardCards.normalizeWeatherTemperature(
            temperature && temperature.air ? temperature.air.C : null)
        if (air === "") return comfort + "°C"
        return Number(comfort.replace(",", ".")) !== Number(air.replace(",", "."))
                ? comfort + "°C" : ""
    }
    readonly property int weatherWindScale: {
        var wind = root.weatherData && root.weatherData.wind ? root.weatherData.wind : null
        var direction = wind && wind.direction ? wind.direction.scale_8 : null
        return DashboardCards.normalizeWeatherWindScale(direction)
    }
    readonly property string weatherWindDirection: {
        switch (root.weatherWindScale) {
        case 0: return "Штиль"
        case 1: return "С"
        case 2: return "СВ"
        case 3: return "В"
        case 4: return "ЮВ"
        case 5: return "Ю"
        case 6: return "ЮЗ"
        case 7: return "З"
        case 8: return "СЗ"
        default: return ""
        }
    }
    readonly property string weatherWindDirectionName: {
        switch (root.weatherWindScale) {
        case 0: return "штиль"
        case 1: return "северный"
        case 2: return "северо-восточный"
        case 3: return "восточный"
        case 4: return "юго-восточный"
        case 5: return "южный"
        case 6: return "юго-западный"
        case 7: return "западный"
        case 8: return "северо-западный"
        default: return ""
        }
    }
    readonly property string weatherWindSpeed: {
        var wind = root.weatherData && root.weatherData.wind ? root.weatherData.wind : null
        var speed = wind && wind.speed ? wind.speed.m_s : null
        var normalized = DashboardCards.normalizeWeatherWindSpeed(speed)
        return normalized !== "" ? normalized + " м/с" : ""
    }
    // Reuse the same Gismeteo sample as Weather Now. Both surfaces share strict
    // pressure normalization so malformed metadata cannot appear in only one.
    readonly property string weatherPressure: {
        var pressure = root.weatherData && root.weatherData.pressure
                       ? root.weatherData.pressure.mm_hg_atm : null
        return DashboardCards.normalizeWeatherPressure(pressure)
    }

    function isCardEnabled(cardId) {
        return DashboardCards.contains(Config.dashboardVisibleCards, cardId)
    }

    function toggleNotificationsDoNotDisturb() {
        if (!Settings.notifications)
            return
        Config.notificationsDoNotDisturb = !Config.notificationsDoNotDisturb
        notificationsDndButton.dndVisualActive = Config.notificationsDoNotDisturb
        Settings.save()
    }

    function toggleDashboardCardEditMode() {
        root.cardEditMode = !root.cardEditMode
        if (!root.cardEditMode) {
            root.draggingCardId = ""
            root.cardDropTargetId = ""
            root.keyboardReorderCardId = ""
        }
    }

    function toggleDashboardCardKeyboardReorder(cardId, focusTarget) {
        var wanted = String(cardId || "")
        if (!root.cardEditMode || wanted === "" || !root.dashboardHasOrderedCard(wanted))
            return false
        root.keyboardReorderCardId = root.keyboardReorderCardId === wanted ? "" : wanted
        root.keyboardNavigationActive = true
        if (focusTarget && typeof focusTarget.forceActiveFocus === "function")
            focusTarget.forceActiveFocus()
        return true
    }

    function moveDashboardCardByKeyboard(cardId, delta) {
        var wanted = String(cardId || "")
        var direction = Number(delta)
        if (!root.cardEditMode || root.keyboardReorderCardId !== wanted
                || wanted === "" || !isFinite(direction) || direction === 0)
            return false
        // Reorder against the visible card sequence, not the persisted full
        // order: disabled cards must not become invisible movement targets.
        if (!cards || !Array.isArray(cards.orderedCards))
            return false
        var visibleOrder = []
        for (var i = 0; i < cards.orderedCards.length; ++i)
            visibleOrder.push(String(cards.orderedCards[i] && cards.orderedCards[i].id || ""))
        var from = visibleOrder.indexOf(wanted)
        if (from < 0)
            return false
        var targetIndex = Math.max(0, Math.min(visibleOrder.length - 1, from + (direction < 0 ? -1 : 1)))
        if (targetIndex === from)
            return false
        var moved = root.moveDashboardCardByDrop(wanted, visibleOrder[targetIndex])
        if (moved) {
            root.keyboardNavigationActive = true
            Qt.callLater(function() {
                if (root.keyboardReorderCardId !== wanted)
                    return
                var targets = root.navigationTargets.slice()
                for (var i = 0; i < targets.length; ++i) {
                    var target = targets[i]
                    if (target && target.keyboardReorderHandle === true
                            && String(target.cardId || "") === wanted
                            && root.navigationTargetUsable(target)) {
                        root.focusNavigationTarget(target)
                        return
                    }
                }
            })
        }
        return moved
    }

    function setDashboardCardEnabled(cardId, enabled) {
        var key = String(cardId || "")
        var current = DashboardCards.normalize(Config.dashboardVisibleCards)
        var next = DashboardCards.setEnabled(current, key, enabled)
        if (JSON.stringify(next) === JSON.stringify(current))
            return
        if (root.pendingDashboardCardRemovalId !== "")
            return

        if (!enabled) {
            if (root.keyboardReorderCardId === key)
                root.keyboardReorderCardId = ""
            // Let the card fade and shrink before removing its delegate. Other
            // cards then settle into the freed space using their x/y Behaviors.
            root.pendingDashboardCardRemovalId = key
            dashboardCardRemovalTimer.start()
            return
        }

        root.pendingDashboardCardAppearanceId = key
        Config.dashboardVisibleCards = next
        Settings.save()
        root.scheduleDashboardLayoutSync()
    }

    function commitPendingDashboardCardRemoval() {
        var key = root.pendingDashboardCardRemovalId
        if (key === "")
            return
        root.pendingDashboardCardRemovalId = ""
        var current = DashboardCards.normalize(Config.dashboardVisibleCards)
        var next = DashboardCards.setEnabled(current, key, false)
        if (JSON.stringify(next) === JSON.stringify(current))
            return
        Config.dashboardVisibleCards = next
        Settings.save()
        root.scheduleDashboardLayoutSync()
    }

    function setDashboardCardSize(cardId, mode) {
        var next = DashboardCards.setCardSize(Config.dashboardCardSizes, cardId, mode)
        if (JSON.stringify(next) === JSON.stringify(DashboardCards.normalizeCardSizes(Config.dashboardCardSizes)))
            return
        Config.dashboardCardSizes = next
        Settings.save()
        root.scheduleDashboardLayoutSync()
    }

    function moveDashboardCardByDrop(sourceId, targetId) {
        var next = DashboardCards.moveByDrop(Config.dashboardCardOrder, sourceId, targetId)
        if (JSON.stringify(next) === JSON.stringify(DashboardCards.normalizeOrder(Config.dashboardCardOrder)))
            return false
        Config.dashboardCardOrder = next
        Settings.save()
        root.scheduleDashboardLayoutSync()
        return true
    }

    function beginDashboardCardDrag(cardId, sceneX, sceneY) {
        if (!root.cardEditMode)
            return
        root.draggingCardId = String(cardId || "")
        root.cardDropTargetId = ""
        root.dashboardDragScenePosition = Qt.point(Number(sceneX) || 0, Number(sceneY) || 0)
        root.updateDashboardCardDrag(cardId, sceneX, sceneY)
    }

    function updateDashboardCardDrag(cardId, sceneX, sceneY) {
        if (!root.cardEditMode || root.draggingCardId !== String(cardId || "") || !drawer)
            return
        // PointerHandler's scenePosition is independent of the tiny drag
        // handle's dimensions and remains correct while crossing columns.
        root.dashboardDragScenePosition = Qt.point(Number(sceneX) || 0, Number(sceneY) || 0)
        var point = drawer.mapFromItem(null, root.dashboardDragScenePosition.x, root.dashboardDragScenePosition.y)
        var targetId = ""
        var bestScore = Number.POSITIVE_INFINITY
        for (var i = 0; i < navigationTargets.length; ++i) {
            var candidate = navigationTargets[i]
            if (!candidate || !candidate.navigationCard || !root.navigationTargetUsable(candidate)
                    || String(candidate.cardId || "") === root.draggingCardId)
                continue

            var rect = root.navigationRect(candidate)
            // Any point inside a card is accepted. In the gaps, choose the
            // nearest real rectangle within a generous but bounded tolerance.
            var slopX = 88
            var slopY = 72
            var score = DashboardCards.cardDropTargetScore(point, rect, slopX, slopY)
            if (score < bestScore) {
                bestScore = score
                targetId = String(candidate.cardId || "")
            }
        }
        root.cardDropTargetId = targetId
    }

    function finishDashboardCardDrag(cardId) {
        if (!root.cardEditMode || root.draggingCardId !== String(cardId || "")) {
            root.draggingCardId = ""
            root.cardDropTargetId = ""
            root.dashboardDragScenePosition = Qt.point(0, 0)
            return
        }
        // HandlerPoint coordinates may reset on release; use the last scene
        // position captured while the gesture was active for the final hit test.
        root.updateDashboardCardDrag(cardId,
            root.dashboardDragScenePosition.x, root.dashboardDragScenePosition.y)
        var source = root.draggingCardId
        var target = root.cardDropTargetId
        root.draggingCardId = ""
        root.cardDropTargetId = ""
        root.dashboardDragScenePosition = Qt.point(0, 0)
        if (target !== "")
            root.moveDashboardCardByDrop(source, target)
    }

    function visibleCardCount() {
        return DashboardCards.normalize(Config.dashboardVisibleCards).length
    }

    function navigationTargetUsable(target) {
        return !!(target && target.enabled !== false && target.visible !== false
                  && target.width > 0 && target.height > 0)
    }

    function updateNavigationAnchor(target) {
        if (!target || !drawer || target.width <= 0 || target.height <= 0)
            return
        var point = target.mapToItem(drawer, target.width / 2, target.height / 2)
        navigationAnchor = Qt.point(point.x, point.y)
        hasNavigationAnchor = true
    }

    function setNavigationTargetFocused(target) {
        if (!target)
            return
        currentNavigationTarget = target
        lastNavigationTarget = target
        navigationStarted = true
        navigationCardId = target.navigationCard ? String(target.cardId || "") : ""
        updateNavigationAnchor(target)
    }

    function dashboardHasOrderedCard(cardId) {
        var wanted = String(cardId || "")
        if (wanted === "" || !cards || !Array.isArray(cards.orderedCards))
            return false
        for (var i = 0; i < cards.orderedCards.length; ++i) {
            if (String(cards.orderedCards[i].id || "") === wanted)
                return true
        }
        return false
    }

    function scheduleCardsScrollClamp() {
        if (cardsScrollClampScheduled)
            return
        cardsScrollClampScheduled = true
        Qt.callLater(function() {
            root.cardsScrollClampScheduled = false
            var boundedY = DashboardCards.clampScrollPosition(
                cardsFlickable.contentY, cardsFlickable.contentHeight, cardsFlickable.height
            )
            if (!isFinite(cardsFlickable.contentY)
                    || Math.abs(boundedY - cardsFlickable.contentY) > 0.5)
                cardsFlickable.contentY = boundedY
        })
    }

    function restoreNavigationCardFocus() {
        if (!root.open || !navigationStarted || navigationCardId === "")
            return

        var wanted = navigationCardId
        if (!dashboardHasOrderedCard(wanted)) {
            // The focused module was actually removed from the visible set.
            // Drop its identity and recover from the last drawer-relative point.
            navigationCardId = ""
            var replacement = nearestNavigationTarget(
                hasNavigationAnchor ? navigationAnchor : null, null
            )
            if (replacement)
                focusNavigationTarget(replacement)
            else if (drawer)
                drawer.forceActiveFocus()
            return
        }

        // Repeater delegates may be rebuilt asynchronously during a layout
        // transition. Keep the requested id pending until its new target has
        // registered instead of briefly moving focus to a neighbouring card.
        for (var i = 0; i < navigationTargets.length; ++i) {
            var target = navigationTargets[i]
            if (target && target.navigationCard
                    && String(target.cardId || "") === wanted
                    && navigationTargetUsable(target)) {
                focusNavigationTarget(target)
                return
            }
        }
    }

    function scheduleDashboardLayoutSync() {
        scheduleCardsScrollClamp()
        if (!navigationStarted || navigationCardId === "" || navigationLayoutRestoreScheduled)
            return
        navigationLayoutRestoreScheduled = true
        Qt.callLater(function() {
            root.navigationLayoutRestoreScheduled = false
            root.restoreNavigationCardFocus()
        })
    }

    function releaseNavigationTargetFocus(target) {
        if (!target)
            return
        updateNavigationAnchor(target)
        if (currentNavigationTarget === target)
            currentNavigationTarget = null
        // Keep lastNavigationTarget as a stable recovery reference when focus
        // temporarily leaves a card for a non-interactive part of the drawer.
    }

    function navigationRect(target) {
        if (!target || !drawer)
            return ({ left: 0, top: 0, right: 0, bottom: 0, centerX: 0, centerY: 0 })
        var topLeft = target.mapToItem(drawer, 0, 0)
        var left = topLeft.x
        var top = topLeft.y
        return ({
            left: left,
            top: top,
            right: left + target.width,
            bottom: top + target.height,
            centerX: left + target.width / 2,
            centerY: top + target.height / 2
        })
    }

    function navigationEntryCompare(a, b, key) {
        var ar = navigationRect(a)
        var br = navigationRect(b)
        var primaryDifference = 0
        var secondaryDifference = 0

        // Enter the target graph from the edge opposite the first arrow press.
        // Compare actual bounds rather than centres so a wide card and a small
        // close control are treated according to their visible edges.
        if (key === Qt.Key_Left) {
            primaryDifference = br.right - ar.right
            secondaryDifference = ar.centerY - br.centerY
        } else if (key === Qt.Key_Right) {
            primaryDifference = ar.left - br.left
            secondaryDifference = ar.centerY - br.centerY
        } else if (key === Qt.Key_Up) {
            primaryDifference = br.bottom - ar.bottom
            secondaryDifference = ar.centerX - br.centerX
        } else if (key === Qt.Key_Down) {
            primaryDifference = ar.top - br.top
            secondaryDifference = ar.centerX - br.centerX
        }

        if (Math.abs(primaryDifference) > 0.5)
            return primaryDifference
        return secondaryDifference
    }

    function directionalNavigationScore(currentRect, candidateRect, key) {
        var primaryGap = 0
        var secondaryGap = 0
        var secondaryCenterOffset = 0

        // A candidate must be fully in the requested direction. The score
        // measures the edge-to-edge gap on that axis, then penalizes separation
        // on the perpendicular axis. This favours targets on the same visual
        // row/column, even when their sizes differ.
        if (key === Qt.Key_Left) {
            if (candidateRect.right > currentRect.left + 1)
                return Number.POSITIVE_INFINITY
            primaryGap = currentRect.left - candidateRect.right
            secondaryGap = Math.max(0, Math.max(
                candidateRect.top - currentRect.bottom,
                currentRect.top - candidateRect.bottom
            ))
            secondaryCenterOffset = Math.abs(candidateRect.centerY - currentRect.centerY)
        } else if (key === Qt.Key_Right) {
            if (candidateRect.left < currentRect.right - 1)
                return Number.POSITIVE_INFINITY
            primaryGap = candidateRect.left - currentRect.right
            secondaryGap = Math.max(0, Math.max(
                candidateRect.top - currentRect.bottom,
                currentRect.top - candidateRect.bottom
            ))
            secondaryCenterOffset = Math.abs(candidateRect.centerY - currentRect.centerY)
        } else if (key === Qt.Key_Up) {
            if (candidateRect.bottom > currentRect.top + 1)
                return Number.POSITIVE_INFINITY
            primaryGap = currentRect.top - candidateRect.bottom
            secondaryGap = Math.max(0, Math.max(
                candidateRect.left - currentRect.right,
                currentRect.left - candidateRect.right
            ))
            secondaryCenterOffset = Math.abs(candidateRect.centerX - currentRect.centerX)
        } else if (key === Qt.Key_Down) {
            if (candidateRect.top < currentRect.bottom - 1)
                return Number.POSITIVE_INFINITY
            primaryGap = candidateRect.top - currentRect.bottom
            secondaryGap = Math.max(0, Math.max(
                candidateRect.left - currentRect.right,
                currentRect.left - candidateRect.right
            ))
            secondaryCenterOffset = Math.abs(candidateRect.centerX - currentRect.centerX)
        } else {
            return Number.POSITIVE_INFINITY
        }

        return primaryGap + secondaryGap * 2.25 + secondaryCenterOffset * 0.08
    }

    function wrappedNavigationTarget(current, candidates, key, preferredTargets) {
        if (!current || (key !== Qt.Key_Left && key !== Qt.Key_Right
                && key !== Qt.Key_Up && key !== Qt.Key_Down))
            return null

        var pool = Array.isArray(preferredTargets) && preferredTargets.length > 0
                   ? preferredTargets : candidates
        var currentRect = navigationRect(current)
        var aligned = []

        // Wrap within the same visual row/column whenever possible. This keeps
        // edge navigation local instead of jumping to an unrelated dashboard
        // section merely because it happens to be the global opposite edge.
        for (var i = 0; i < pool.length; ++i) {
            var candidate = pool[i]
            if (candidate === current || !navigationTargetUsable(candidate))
                continue

            var rect = navigationRect(candidate)
            var perpendicularOverlap = 0
            if (key === Qt.Key_Left || key === Qt.Key_Right) {
                perpendicularOverlap = Math.max(0,
                    Math.min(currentRect.bottom, rect.bottom)
                    - Math.max(currentRect.top, rect.top))
            } else {
                perpendicularOverlap = Math.max(0,
                    Math.min(currentRect.right, rect.right)
                    - Math.max(currentRect.left, rect.left))
            }

            if (perpendicularOverlap > 0.5)
                aligned.push(candidate)
        }

        if (aligned.length === 0 && pool !== candidates) {
            // A responsive layout may temporarily leave no card aligned with
            // this one. Fall back to the complete actionable set only then.
            pool = candidates
            for (var j = 0; j < pool.length; ++j) {
                var fallback = pool[j]
                if (fallback === current || !navigationTargetUsable(fallback))
                    continue
                aligned.push(fallback)
            }
        }

        aligned.sort(function(a, b) {
            return root.navigationEntryCompare(a, b, key)
        })
        return aligned.length > 0 ? aligned[0] : null
    }

    function nearestNavigationTarget(referencePoint, excludedTarget) {
        var candidates = navigationTargets.filter(function(target) {
            return target !== excludedTarget && root.navigationTargetUsable(target)
        })
        if (candidates.length === 0)
            return null

        var reference = referencePoint || Qt.point(drawer.width / 2, drawer.height / 2)
        var best = null
        var bestDistance = Number.POSITIVE_INFINITY
        for (var i = 0; i < candidates.length; ++i) {
            var candidate = candidates[i]
            var rect = navigationRect(candidate)
            var dx = rect.centerX - reference.x
            var dy = rect.centerY - reference.y
            var distance = dx * dx + dy * dy
            if (distance < bestDistance) {
                bestDistance = distance
                best = candidate
            }
        }
        return best
    }

    function recoverNavigationFocus(excludedTarget) {
        if (!root.open || !navigationStarted)
            return
        var replacement = nearestNavigationTarget(
            hasNavigationAnchor ? navigationAnchor : null,
            excludedTarget || null
        )
        if (replacement)
            focusNavigationTarget(replacement)
        else if (drawer)
            drawer.forceActiveFocus()
    }

    function invalidateNavigationTarget(target) {
        if (!target || (lastNavigationTarget !== target && currentNavigationTarget !== target))
            return
        updateNavigationAnchor(target)
        if (currentNavigationTarget === target)
            currentNavigationTarget = null
        if (lastNavigationTarget === target)
            lastNavigationTarget = null
        navigationCardId = ""
        recoverNavigationFocus(target)
    }

    function registerNavigationTarget(target) {
        if (!target || navigationTargets.indexOf(target) >= 0)
            return
        var updated = navigationTargets.slice()
        updated.push(target)
        navigationTargets = updated
        if (target.navigationCard && String(target.cardId || "") === navigationCardId)
            scheduleDashboardLayoutSync()
    }

    function unregisterNavigationTarget(target) {
        if (!target)
            return
        var wasLastTarget = lastNavigationTarget === target || currentNavigationTarget === target
        var cardId = target.navigationCard ? String(target.cardId || "") : ""
        if (wasLastTarget)
            updateNavigationAnchor(target)

        var updated = navigationTargets.slice()
        var index = updated.indexOf(target)
        if (index >= 0) {
            updated.splice(index, 1)
            navigationTargets = updated
        }
        if (currentNavigationTarget === target)
            currentNavigationTarget = null
        if (lastNavigationTarget === target)
            lastNavigationTarget = null

        if (wasLastTarget) {
            if (cardId !== "" && dashboardHasOrderedCard(cardId)) {
                // This is a layout-driven delegate rebuild, not a user removal.
                // Keep the card id so the replacement delegate can reclaim focus.
                navigationCardId = cardId
                scheduleDashboardLayoutSync()
            } else {
                navigationCardId = ""
                recoverNavigationFocus(target)
            }
        }
    }

    function clearNavigationFocus() {
        var targets = navigationTargets.slice()
        for (var i = 0; i < targets.length; ++i) {
            var target = targets[i]
            if (target && target.focus)
                target.focus = false
        }
        currentNavigationTarget = null
        lastNavigationTarget = null
        navigationCardId = ""
        hasNavigationAnchor = false
        navigationStarted = false
        navigationAnchor = Qt.point(0, 0)
    }

    function focusNavigationTarget(target) {
        if (!navigationTargetUsable(target))
            return
        target.forceActiveFocus()
        setNavigationTargetFocused(target)

        // Cards live inside the Flickable content item. Keep the newly focused
        // card visible when arrow navigation moves beyond the current viewport.
        if (target.navigationCard && cardsFlickable) {
            var position = target.mapToItem(cardsFlickable.contentItem, 0, 0)
            var top = position.y
            var bottom = top + target.height
            var visibleTop = cardsFlickable.contentY
            var visibleBottom = visibleTop + cardsFlickable.height
            if (top < visibleTop)
                cardsFlickable.contentY = Math.max(0, top)
            else if (bottom > visibleBottom)
                cardsFlickable.contentY = Math.max(0, bottom - cardsFlickable.height)
        }
    }

    function moveKeyboardFocus(key) {
        var candidates = navigationTargets.filter(function(target) {
            return root.navigationTargetUsable(target)
        })
        if (candidates.length === 0)
            return

        var current = currentNavigationTarget
        if (!current || candidates.indexOf(current) < 0) {
            // If focus briefly left the controls, resume from the last focused
            // target. If it disappeared, use its saved position to find the
            // nearest surviving control. Only the very first arrow press uses
            // the directional edge-entry rule.
            if (lastNavigationTarget && candidates.indexOf(lastNavigationTarget) >= 0) {
                current = lastNavigationTarget
            } else if (navigationStarted && hasNavigationAnchor) {
                current = nearestNavigationTarget(navigationAnchor, null)
            }

            if (!current) {
                candidates.sort(function(a, b) {
                    return root.navigationEntryCompare(a, b, key)
                })
                focusNavigationTarget(candidates[0])
                return
            }
        }

        var currentRect = navigationRect(current)
        var best = null
        var bestScore = Number.POSITIVE_INFINITY
        var candidatePool = candidates

        // In a two-column Dashboard, vertical movement should stay in the
        // current card stack whenever that stack has a target in the requested
        // direction. Only at the end of a stack do we fall back to the nearest
        // target in another column or in the header. Horizontal movement keeps
        // using the full spatial graph to reach the neighbouring stack.
        if (current.navigationCard && (key === Qt.Key_Up || key === Qt.Key_Down)) {
            var currentLeft = currentRect.left
            var currentRight = currentRect.right
            var sameColumnCandidates = []
            var sameColumnCards = []

            for (var columnIndex = 0; columnIndex < candidates.length; ++columnIndex) {
                var columnCandidate = candidates[columnIndex]
                if (columnCandidate === current || !columnCandidate.navigationCard)
                    continue

                var candidateRect = navigationRect(columnCandidate)
                var candidateRight = candidateRect.right
                var horizontalOverlap = Math.max(0,
                    Math.min(currentRight, candidateRight)
                    - Math.max(currentLeft, candidateRect.left))
                var minimumWidth = Math.min(current.width, columnCandidate.width)
                var sharesColumn = minimumWidth > 0
                        && horizontalOverlap >= minimumWidth * 0.5
                var isInRequestedDirection = key === Qt.Key_Up
                    ? candidateRect.bottom <= currentRect.top + 1
                    : candidateRect.top >= currentRect.bottom - 1

                // Half-width overlap is enough to tolerate small responsive
                // offsets while keeping the two independent card stacks apart.
                if (sharesColumn) {
                    sameColumnCards.push(columnCandidate)
                    if (isInRequestedDirection)
                        sameColumnCandidates.push(columnCandidate)
                }
            }

            if (sameColumnCandidates.length > 0)
                candidatePool = sameColumnCandidates
        }

        for (var i = 0; i < candidatePool.length; ++i) {
            var candidate = candidatePool[i]
            if (candidate === current)
                continue
            var candidateRect = navigationRect(candidate)
            var score = directionalNavigationScore(currentRect, candidateRect, key)
            if (score < bestScore) {
                bestScore = score
                best = candidate
            }
        }

        if (best) {
            focusNavigationTarget(best)
        } else {
            // At the end of a row or stack, wrap to its opposite edge. For
            // vertical card navigation, prefer the current column so a full
            // up/down cycle remains within the same card stack.
            var wrapPool = current.navigationCard
                    && (key === Qt.Key_Up || key === Qt.Key_Down)
                    ? sameColumnCards : null
            var wrapped = wrappedNavigationTarget(current, candidates, key, wrapPool)
            focusNavigationTarget(wrapped || current)
        }
    }

    function moveKeyboardPage(key) {
        if (!cardsFlickable || cardsFlickable.height <= 0)
            return

        var viewportHeight = cardsFlickable.height
        var maximumContentY = Math.max(0, cardsFlickable.contentHeight - viewportHeight)
        if (maximumContentY <= 1)
            return

        // Page navigation advances almost one viewport while retaining a small
        // overlap. That keeps the transition continuous instead of skipping a
        // card that straddles the old and new viewport boundaries.
        var overlap = Math.min(48, Math.max(24, viewportHeight * 0.12))
        var pageStep = Math.max(48, viewportHeight - overlap)
        var movingDown = key === Qt.Key_PageDown
        var requestedY = cardsFlickable.contentY + (movingDown ? pageStep : -pageStep)
        var nextY = Math.max(0, Math.min(maximumContentY, requestedY))
        if (Math.abs(nextY - cardsFlickable.contentY) <= 1)
            return

        cardsFlickable.contentY = nextY

        // Keep focus on a real card after paging. PageDown lands near the top
        // of the newly revealed area; PageUp lands near its bottom. A small
        // horizontal penalty preserves the current column when possible.
        // Use the drawer coordinate space for both the current target and
        // candidate cards. This avoids mixing Flickable content coordinates
        // with viewport coordinates when the list has already been scrolled.
        var currentRect = currentNavigationTarget
                ? navigationRect(currentNavigationTarget) : null
        var preferredX = currentRect ? currentRect.centerX : drawer.width / 2
        var viewportTop = cardsFlickable.mapToItem(drawer, 0, 0).y
        var viewportBottom = viewportTop + viewportHeight
        var edgeInset = Math.min(overlap, viewportHeight * 0.25)
        var anchorY = movingDown
                ? viewportTop + edgeInset
                : viewportBottom - edgeInset
        var bestCard = null
        var bestScore = Number.POSITIVE_INFINITY

        for (var i = 0; i < navigationTargets.length; ++i) {
            var candidate = navigationTargets[i]
            if (!navigationTargetUsable(candidate) || !candidate.navigationCard)
                continue

            var candidateRect = navigationRect(candidate)
            if (candidateRect.bottom <= viewportTop || candidateRect.top >= viewportBottom)
                continue

            var score = Math.abs(candidateRect.centerY - anchorY)
                    + Math.abs(candidateRect.centerX - preferredX) * 0.12
            if (score < bestScore) {
                bestScore = score
                bestCard = candidate
            }
        }

        if (bestCard)
            focusNavigationTarget(bestCard)
    }

    function moveKeyboardToEdge(key) {
        if (!cardsFlickable || !cards || (key !== Qt.Key_Home && key !== Qt.Key_End))
            return

        // Home/End follow the configured visible-card order, not the visual
        // column split. The same card therefore remains first/last when the
        // layout changes between one and two independently balanced columns.
        var orderedCards = Array.isArray(cards.orderedCards) ? cards.orderedCards : []
        if (orderedCards.length === 0)
            return

        var cardTargets = navigationTargets.filter(function(target) {
            return root.navigationTargetUsable(target) && target.navigationCard
        })
        if (cardTargets.length === 0)
            return

        var movingToEnd = key === Qt.Key_End
        var index = movingToEnd ? orderedCards.length - 1 : 0
        var step = movingToEnd ? -1 : 1
        var target = null

        for (; index >= 0 && index < orderedCards.length; index += step) {
            var cardId = String(orderedCards[index] && orderedCards[index].id || "")
            for (var i = 0; i < cardTargets.length; ++i) {
                if (String(cardTargets[i].cardId || "") === cardId) {
                    target = cardTargets[i]
                    break
                }
            }
            if (target)
                break
        }

        if (!target)
            return

        var maximumContentY = Math.max(0, cardsFlickable.contentHeight - cardsFlickable.height)
        cardsFlickable.contentY = movingToEnd ? maximumContentY : 0
        root.focusNavigationTarget(target)
    }

    function russianCountUnit(value, one, few, many) {
        var count = Math.max(0, Math.floor(Number(value) || 0))
        var lastTwo = count % 100
        if (lastTwo >= 11 && lastTwo <= 14)
            return count + " " + many
        switch (count % 10) {
        case 1: return count + " " + one
        case 2:
        case 3:
        case 4: return count + " " + few
        default: return count + " " + many
        }
    }

    function networkConnectionTypeLabel(connectionType) {
        switch (String(connectionType || "").trim()) {
        case "wifi":
        case "802-11-wireless": return "Wi-Fi"
        case "802-3-ethernet": return "Ethernet"
        case "vpn": return "VPN"
        case "wireguard": return "WireGuard"
        case "bluetooth": return "Bluetooth"
        case "gsm":
        case "cdma": return "Мобильная сеть"
        case "pppoe": return "PPPoE"
        case "infiniband": return "InfiniBand"
        }
        return ""
    }

    function networkFieldAvailable(fieldName) {
        if (!root.networkData || typeof root.networkData !== "object")
            return false
        var value = root.networkData[String(fieldName || "")]
        return value !== undefined && value !== null && String(value).trim() !== ""
    }

    function networkDisplayValue(fieldName) {
        return root.networkFieldAvailable(fieldName)
            ? String(root.networkData[String(fieldName)]).trim()
            : "—"
    }

    function cardPrimaryText(cardId) {
        switch (String(cardId || "")) {
        case "system": return root.cpuUsage >= 0 ? "CPU  " + root.cpuUsage + "%" : "CPU  —"
        case "network": return "↓  " + (root.networkSpeedReady ? root.networkDisplayValue("speed_down") : "—")
        case "weather": return Settings.weatherNow ? root.weatherTemperature : "Отключена"
        case "media": return Settings.player ? root.mediaTitle : "Плеер отключён"
        }
        return ""
    }

    function cardSecondaryText(cardId) {
        switch (String(cardId || "")) {
        case "system": return root.ramUsage >= 0 ? "RAM  " + root.ramUsage + "%" : "RAM  —"
        case "network": return "↑  " + (root.networkSpeedReady ? root.networkDisplayValue("speed_up") : "—")
        case "weather": return Settings.weatherNow ? root.weatherDescription : "Модуль погоды выключен"
        case "media": return Settings.player ? root.mediaSubtitle : ""
        }
        return ""
    }

    function weatherCardFooterText() {
        if (!Settings.weatherNow) return "Модуль погоды выключен"
        if (!root.weatherSource) return "Источник погоды недоступен"

        // Weather keeps the last successful payload when a later refresh
        // fails. Describe the state in user-facing language instead of
        // exposing the internal enum (idle/loading/ready/error), and make
        // it clear when the visible values are the previous good sample.
        var weatherStatus = String(root.weatherSource.nowStatus || "idle")
        var hasWeatherData = root.weatherData
                               && typeof root.weatherData === "object"
                               && Object.keys(root.weatherData).length > 0

        if (weatherStatus === "loading")
            return hasWeatherData
                ? "Обновление · показаны последние данные"
                : "Загрузка погоды…"
        if (weatherStatus === "ready") return "Данные погоды получены"
        if (weatherStatus === "error") {
            if (hasWeatherData)
                return "Ошибка обновления · показаны последние данные"
            return String(root.weatherSource.nowStatusMessage || "Не удалось получить погоду")
        }
        if (hasWeatherData) return "Ожидание следующего обновления"
        return String(root.weatherSource.nowStatusMessage || "Ожидание данных погоды")
    }

    function mediaBackendLabelFor(backendValue) {
        var backend = String(backendValue || "").trim().toLowerCase()
        switch (backend) {
        case "deadbeef": return "DeaDBeeF"
        case "mopidy": return "Mopidy"
        case "mpv": return "mpv"
        case "spotify": return "Spotify"
        case "plasma-browser-integration": return "Браузер"
        case "org.telegram.desktop": return "Telegram"
        default: return String(backendValue || "").trim()
        }
    }

    function mediaBackendLabel() {
        return root.mediaBackendLabelFor(root.playerData.player)
    }

    function mediaCardFooterText() {
        if (!Settings.player) return "Модуль Player выключен"
        var backend = root.mediaBackendLabel()
        if (backend === "") return "Нет активного воспроизведения"
        if (root.mediaPlaybackState === "playing") return "Воспроизводится · " + backend
        if (root.mediaPlaybackState === "paused") return "На паузе · " + backend
        // Some sources (currently MPV) expose track metadata without a
        // playback-state field. Do not infer Playing or Paused for them.
        return "Источник: " + backend
    }

    function cardFooterText(cardId) {
        switch (String(cardId || "")) {
        case "system":
            if (!Settings.cpu) return "Модуль CPU выключен"
            return root.systemUptime.text !== "" ? root.systemUptime.text : "Данные модуля CPU"
        case "network":
            if (!Settings.networkStat) return "Статистика сети выключена"
            if (!root.networkSampleReady) return "Ожидание первого снимка"
            if (!root.networkSpeedReady) return "Нужен ещё один снимок"
            return "Текущая скорость передачи"
        case "weather": return root.weatherCardFooterText()
        case "media": return root.mediaCardFooterText()
        case "today": return "Заметки календаря · текущий день"
        }
        return ""
    }

    visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.dashboardTargetScreen) && Settings.loaded && Settings.dashboard && (root.open || root.keepWindowDuringClose || root.layoutEditMode)
    onOpenChanged: {
        if (root.open) {
            closeWindowTimer.stop()
            root.keepWindowDuringClose = true
            if (!root.visibilityGeometryCacheIsCurrent()) {
                root.visibilityAnimationReady = false
                visibilityAnimationReadyTimer.restart()
            }
        } else {
            visibilityAnimationReadyTimer.stop()
            root.historyViewActive = false
            root.mediaSourcePickerExpanded = false
            root.cardEditMode = false
            root.draggingCardId = ""
            root.cardDropTargetId = ""
            root.clearNavigationFocus()
            if (root.keepWindowDuringClose && root.visibilityAnimationReady) {
                closeWindowTimer.restart()
            } else {
                closeWindowTimer.stop()
                root.keepWindowDuringClose = false
                root.visibilityAnimationReady = false
            }
        }
    }
    Component.onCompleted: {
        if (root.open && !root.visibilityGeometryCacheIsCurrent()) {
            root.keepWindowDuringClose = true
            visibilityAnimationReadyTimer.restart()
        }
    }
    color: Config.transparent
    focusable: root.open && !root.layoutEditMode
    WlrLayershell.keyboardFocus: root.open && !root.layoutEditMode ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.left: true
    anchors.right: true
    anchors.top: true
    anchors.bottom: true
    WlrLayershell.layer: root.layoutEditMode ? WlrLayer.Top : WlrLayer.Overlay
    mask: Region { item: root.layoutEditMode ? dashboardEditInputRegion : (root.open ? fullInputRegion : null) }

    Timer {
        id: visibilityAnimationReadyTimer
        interval: 16
        repeat: true
        onTriggered: {
            if (!root.open) {
                stop()
                return
            }
            if (!root.visible || !root.screen || !DashboardAnimation.geometryReady(
                        root.width, root.height, drawer.width, drawer.height,
                        root.screen.width, root.screen.height))
                return
            stop()
            root.visibilityReadyScreen = root.screen
            root.visibilityReadyWidth = root.width
            root.visibilityReadyHeight = root.height
            root.visibilityReadyScreenWidth = root.screen.width
            root.visibilityReadyScreenHeight = root.screen.height
            root.visibilityReadyDrawerWidth = drawer.width
            root.visibilityReadyDrawerHeight = drawer.height
            root.visibilityAnimationReady = true
        }
    }

    Timer {
        id: closeWindowTimer
        interval: DashboardAnimation.transitionDuration(drawer.visibilityStyle, Config.animationDashboardVisibilityDuration) + 24
        repeat: false
        onTriggered: {
            // Preserve the validated screen geometry across closed sessions.
            // A screen/size change explicitly invalidates this cache above.
            root.keepWindowDuringClose = false
        }
    }

    Item {
        id: fullInputRegion
        anchors.fill: parent
    }

    Timer {
        id: dashboardCardRemovalTimer
        interval: Config.animationDuration(180, "appearance")
        repeat: false
        onTriggered: root.commitPendingDashboardCardRemoval()
    }

    // Keep an invisible full-screen dismissal layer while Dashboard is open.
    // The previous translucent black rectangle dimmed every application behind
    // the overview; the click catcher remains, but it no longer paints a veil.
    Item {
        id: dashboardDismissLayer
        anchors.fill: parent
        visible: root.open && !root.layoutEditMode
        MouseArea {
            anchors.fill: parent
            onClicked: root.closeRequested()
        }
    }

    Rectangle {
        id: drawer
        readonly property var configuredGeometry: (Settings.geometry || {}).dashboard || [-999999, -999999, 560, 0]
        readonly property real targetWidth: Math.max(1, Math.min(Math.max(1, parent.width / root.drawerUiScale - 32),
            Number(configuredGeometry[2]) > 0 ? Number(configuredGeometry[2]) : DashboardCards.drawerWidthForScreenWidth(parent.width / root.drawerUiScale)))
        readonly property real targetHeight: Number(configuredGeometry[3]) > 0
            ? Math.max(280, Math.min(parent.height / root.drawerUiScale - 32, Number(configuredGeometry[3])))
            : Math.min(Math.max(1, parent.height / root.drawerUiScale - 32), Math.min(600, Math.max(420, cards.implicitHeight + 280)))
        readonly property real visualWidth: width * root.drawerUiScale
        readonly property real visualHeight: height * root.drawerUiScale
        readonly property real targetX: Number(configuredGeometry[0]) > -10000
            ? Math.max(0, Math.min(parent.width - visualWidth, Number(configuredGeometry[0])))
            : Math.max(16, parent.width - visualWidth - 16)
        readonly property real targetY: Number(configuredGeometry[1]) > -10000
            ? Math.max(0, Math.min(parent.height - visualHeight, Number(configuredGeometry[1])))
            : Math.max(16, (parent.height - visualHeight) / 2)
        readonly property string visibilityStyle: DashboardAnimation.resolveVisibilityStyle(
            Config.animationDashboardVisibilityStyle, targetX, visualWidth, parent.width)
        readonly property string visibilityProfile: Config.animationDashboardVisibilityProfile
        readonly property int visibilityDuration: DashboardAnimation.transitionDuration(visibilityStyle, Config.animationDashboardVisibilityDuration)
        readonly property real hiddenX: DashboardAnimation.hiddenX(visibilityStyle, targetX, visualWidth, parent.width, 16)
        readonly property real hiddenY: DashboardAnimation.hiddenY(visibilityStyle, targetY, visualHeight, parent.height, 16)
        width: targetWidth
        height: targetHeight
        scale: root.drawerUiScale
        transformOrigin: Item.TopLeft
        onWidthChanged: root.invalidateVisibilityGeometryCache()
        onHeightChanged: root.invalidateVisibilityGeometryCache()
        y: (root.layoutEditMode || (root.open && root.visibilityAnimationReady)) ? targetY : hiddenY
        x: (root.layoutEditMode || (root.open && root.visibilityAnimationReady)) ? targetX : hiddenX
        opacity: root.layoutDragHidden ? 0
            : (root.layoutEditMode ? 1
                : (root.open
                    ? (root.visibilityAnimationReady ? 1 : (DashboardAnimation.usesFade(visibilityStyle) ? 0 : 1))
                    : (DashboardAnimation.usesFade(visibilityStyle) ? 0 : 1)))
        radius: Config.scaledCornerRadius(Config.frameRadius + 9)
        color: root.dashboardBackgroundVisible ? Config.settingsBackground : Config.transparent
        border.color: Config.settingsBorder
        border.width: root.dashboardFrameVisible && Config.cardBordersEnabled ? Config.frameBorderWidth : 0
        clip: true
        HoverHandler {
            enabled: root.open
            onHoveredChanged: {
                if (hovered)
                    root.keyboardNavigationActive = false
            }
        }
        // The drawer is the invisible keyboard entry point. It has focus but
        // no visual selection; the first arrow press chooses a real target.
        focus: root.open
        activeFocusOnTab: false
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
                    || event.key === Qt.Key_Left || event.key === Qt.Key_Right
                    || event.key === Qt.Key_Up || event.key === Qt.Key_Down
                    || event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown
                    || event.key === Qt.Key_Home || event.key === Qt.Key_End)
                root.keyboardNavigationActive = true
            var focusedTarget = root.currentNavigationTarget
            var seekTargetOwnsKey = focusedTarget
                && focusedTarget.handlesSeekKeys === true
                && (event.key === Qt.Key_Left || event.key === Qt.Key_Right
                    || event.key === Qt.Key_Home || event.key === Qt.Key_End)
            var reorderTargetOwnsKey = focusedTarget
                && focusedTarget.keyboardReorderHandle === true
                && root.keyboardReorderCardId === String(focusedTarget.cardId || "")
                && (event.key === Qt.Key_Left || event.key === Qt.Key_Right
                    || event.key === Qt.Key_Up || event.key === Qt.Key_Down)
            if (seekTargetOwnsKey || reorderTargetOwnsKey) {
                // Let the focused value control or active keyboard-reorder
                // handle process its own arrow keys before spatial navigation.
                return
            }
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Right
                    || event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                event.accepted = true
                root.moveKeyboardFocus(event.key)
            } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                event.accepted = true
                root.moveKeyboardPage(event.key)
            } else if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                event.accepted = true
                root.moveKeyboardToEdge(event.key)
            }
        }
        Behavior on x {
            enabled: !root.layoutEditMode && root.visibilityAnimationReady && (root.open || root.keepWindowDuringClose)
            NumberAnimation {
                duration: drawer.visibilityDuration
                easing.type: Config.animationEasingType(drawer.visibilityProfile, "enter")
                easing.bezierCurve: Config.animationBezierCurve(drawer.visibilityProfile, "enter")
            }
        }
        Behavior on y {
            enabled: !root.layoutEditMode && root.visibilityAnimationReady && (root.open || root.keepWindowDuringClose)
            NumberAnimation {
                duration: drawer.visibilityDuration
                easing.type: Config.animationEasingType(drawer.visibilityProfile, "enter")
                easing.bezierCurve: Config.animationBezierCurve(drawer.visibilityProfile, "enter")
            }
        }
        Behavior on opacity {
            enabled: !root.layoutEditMode && root.visibilityAnimationReady && (root.open || root.keepWindowDuringClose)
            NumberAnimation {
                duration: drawer.visibilityStyle === "fade" ? drawer.visibilityDuration : 0
                easing.type: Config.animationEasingType(drawer.visibilityProfile, "enter")
                easing.bezierCurve: Config.animationBezierCurve(drawer.visibilityProfile, "enter")
            }
        }

        // Passive card surfaces must still absorb clicks inside the drawer so
        // they do not fall through to the desktop-dismiss backdrop underneath.
        MouseArea {
            anchors.fill: parent
            z: 0
            acceptedButtons: Qt.AllButtons
            onClicked: function(mouse) { mouse.accepted = true }
        }

        ColumnLayout {
            id: mainDashboardContent
            z: 1
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14
            visible: root.open || root.keepWindowDuringClose
            enabled: root.open && !root.historyViewActive
            opacity: root.historyViewActive ? 0 : 1
            transform: Translate {
                x: root.historyViewActive ? -28 : 0
                Behavior on x {
                    NumberAnimation { duration: Config.animationDuration(180, "appearance"); easing.type: Easing.OutCubic }
                }
            }
            Behavior on opacity {
                NumberAnimation { duration: Config.animationDuration(180, "appearance"); easing.type: Easing.OutCubic }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: dashboardHeaderActions.implicitWidth + 10
                spacing: 10
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Primitives.StyledText {
                       styleId: "dashboardHeaderFont"
                        text: "Обзор"
                        color: Config.dashboardHeaderColor.trim() !== "" ? Config.dashboardHeaderColor : Config.text
                        font.family: Config.dashboardHeaderFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardHeaderFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Config.dashboardHeaderFontSize)
                        font.bold: true
                        transform: Translate { x: Config.dashboardHeaderX; y: Config.dashboardHeaderY }
                    }
                }
                Rectangle {
                    id: notificationsDndButton
                    readonly property bool navigationCard: false
                    property bool dndVisualActive: Config.notificationsDoNotDisturb
                    Layout.preferredWidth: 64
                    Layout.preferredHeight: 32
                    Layout.alignment: Qt.AlignVCenter
                    radius: Config.scaledCornerRadius(8)
                    activeFocusOnTab: true
                    enabled: Settings.notifications
                    Accessible.role: Accessible.Button
                    Accessible.name: Config.notificationsDoNotDisturb ? "Выключить режим Не беспокоить" : "Включить режим Не беспокоить"
                    Accessible.description: Settings.notifications
                        ? "Переключает показ всплывающих уведомлений"
                        : "Сначала включите модуль Уведомления в настройках"
                    Accessible.onPressAction: root.toggleNotificationsDoNotDisturb()
                    SettingsPrimitives.SettingsToolTip {
                        parent: notificationsDndButton
                        visible: dndMouse.containsMouse
                        text: Settings.notifications
                            ? (Config.notificationsDoNotDisturb ? "Не беспокоить включён" : "Не беспокоить выключен")
                            : "Модуль уведомлений выключен"
                        delay: 400
                    }
                    Component.onCompleted: root.registerNavigationTarget(notificationsDndButton)
                    Component.onDestruction: root.unregisterNavigationTarget(notificationsDndButton)
                    onActiveFocusChanged: {
                        if (activeFocus)
                            root.setNavigationTargetFocused(notificationsDndButton)
                        else
                            root.releaseNavigationTargetFocus(notificationsDndButton)
                    }
                    color: !enabled ? "transparent"
                        : (dndMouse.pressed
                           ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.24)
                           : (dndVisualActive
                              ? Config.accent
                              : (dndMouse.containsMouse
                                 ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.08)
                                 : "transparent")))
                    border.width: activeFocus ? 2 : (Config.buttonBordersEnabled && (dndVisualActive || dndMouse.containsMouse) ? 1 : 0)
                    border.color: Config.accent
                    opacity: enabled ? 1 : 0.45
                    Text {
                        anchors.centerIn: parent
                        text: "DND"
                        color: notificationsDndButton.dndVisualActive
                            ? Config.black : (notificationsDndButton.activeFocus ? Config.accent : Config.textMuted)
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(10)
                        font.bold: notificationsDndButton.dndVisualActive
                    }
                    Connections {
                        target: Config
                        function onNotificationsDoNotDisturbChanged() {
                            notificationsDndButton.dndVisualActive = Config.notificationsDoNotDisturb
                        }
                    }
                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            event.accepted = true
                            root.toggleNotificationsDoNotDisturb()
                            notificationsDndButton.forceActiveFocus()
                        }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
                    }
                    MouseArea {
                        id: dndMouse
                        anchors.fill: parent
                        enabled: notificationsDndButton.enabled
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            notificationsDndButton.forceActiveFocus()
                            root.toggleNotificationsDoNotDisturb()
                        }
                    }
                }

                Rectangle {
                    id: notificationsHistoryButton
                    readonly property bool navigationCard: false
                    Layout.preferredWidth: 92
                    Layout.preferredHeight: 32
                    Layout.alignment: Qt.AlignVCenter
                    radius: Config.scaledCornerRadius(8)
                    activeFocusOnTab: true
                    visible: Settings.notifications && root.notificationHistoryModel.length > 0
                    enabled: Settings.notifications && root.notificationHistoryModel.length > 0
                    Accessible.role: Accessible.Button
                    Accessible.name: "Открыть историю уведомлений"
                    Accessible.description: "Показывает последние уведомления, сохранённые в памяти"
                    Accessible.onPressAction: root.historyRequested()
                    SettingsPrimitives.SettingsToolTip {
                        parent: notificationsHistoryButton
                        visible: historyButtonMouse.containsMouse
                        text: notificationsHistoryButton.enabled
                            ? ("Непрочитанных: " + root.notificationHistoryUnreadCount + " · Всего: " + root.notificationHistoryModel.length)
                            : "Модуль уведомлений выключен"
                        delay: 400
                    }
                    Component.onCompleted: root.registerNavigationTarget(notificationsHistoryButton)
                    Component.onDestruction: root.unregisterNavigationTarget(notificationsHistoryButton)
                    onActiveFocusChanged: {
                        if (activeFocus)
                            root.setNavigationTargetFocused(notificationsHistoryButton)
                        else
                            root.releaseNavigationTargetFocus(notificationsHistoryButton)
                    }
                    color: historyButtonMouse.pressed
                        ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.24)
                        : (activeFocus || historyButtonMouse.containsMouse
                            ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.12)
                            : "transparent")
                    border.width: activeFocus || (Config.buttonBordersEnabled && historyButtonMouse.containsMouse) ? 1 : 0
                    border.color: Config.accent
                    opacity: enabled ? 1 : 0.45
                    Text {
                        anchors.centerIn: parent
                        text: "История · " + String(root.notificationHistoryUnreadCount > 0
                            ? root.notificationHistoryUnreadCount : root.notificationHistoryModel.length)
                        color: notificationsHistoryButton.activeFocus || historyButtonMouse.containsMouse
                            ? Config.accent : Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(10)
                        font.bold: notificationsHistoryButton.activeFocus
                    }
                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            event.accepted = true
                            root.historyRequested()
                            notificationsHistoryButton.forceActiveFocus()
                        }
                    }
                    MouseArea {
                        id: historyButtonMouse
                        anchors.fill: parent
                        enabled: notificationsHistoryButton.enabled
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            notificationsHistoryButton.forceActiveFocus()
                            root.historyRequested()
                        }
                    }
                }

                Rectangle {
                    id: cardEditButton
                    readonly property bool navigationCard: false
                    Layout.preferredWidth: 82
                    Layout.preferredHeight: 32
                    Layout.alignment: Qt.AlignVCenter
                    radius: Config.scaledCornerRadius(8)
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: root.cardEditMode ? "Завершить редактирование карточек" : "Редактировать карточки Dashboard"
                    Accessible.description: "Включает перестановку карточек, изменение размера и управление видимостью прямо в панели."
                    Accessible.onPressAction: root.toggleDashboardCardEditMode()
                    Component.onCompleted: root.registerNavigationTarget(cardEditButton)
                    Component.onDestruction: root.unregisterNavigationTarget(cardEditButton)
                    onActiveFocusChanged: {
                        if (activeFocus)
                            root.setNavigationTargetFocused(cardEditButton)
                        else
                            root.releaseNavigationTargetFocus(cardEditButton)
                    }
                    color: cardEditMouse.pressed
                           ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.22)
                           : (root.cardEditMode || activeFocus
                              ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.15)
                              : (cardEditMouse.containsMouse
                                 ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.08)
                                 : "transparent"))
                    border.width: activeFocus || (Config.buttonBordersEnabled && (root.cardEditMode || cardEditMouse.containsMouse)) ? 1 : 0
                    border.color: Config.accent
                    Text {
                        anchors.centerIn: parent
                        text: root.cardEditMode ? "Готово" : "Изменить"
                        color: root.cardEditMode || cardEditButton.activeFocus ? Config.accent : Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(10)
                        font.bold: root.cardEditMode || cardEditButton.activeFocus
                    }
                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            event.accepted = true
                            root.toggleDashboardCardEditMode()
                            cardEditButton.forceActiveFocus()
                        }
                    }
                    MouseArea {
                        id: cardEditMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            cardEditButton.forceActiveFocus()
                            root.toggleDashboardCardEditMode()
                        }
                    }
                }


            }

            ColumnLayout {
                visible: root.cardEditMode
                Layout.fillWidth: true
                spacing: 4

                Text {
                    Layout.fillWidth: true
                    text: "Перетаскивай карточки за ⠿. Здесь же можно изменить размер или скрыть карточку."
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(9)
                    wrapMode: Text.WordWrap
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 5
                    Repeater {
                        model: DashboardCards.DEFINITIONS.filter(function(definition) {
                            return !root.isCardEnabled(definition.id)
                        })
                        delegate: CardEditAction {
                            required property var modelData
                            width: 92
                            height: 26
                            label: "+ " + modelData.label
                            accessibleName: "Добавить карточку " + modelData.label
                            onActivated: root.setDashboardCardEnabled(modelData.id, true)
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: DashboardCards.normalize(Config.dashboardVisibleCards).length === DashboardCards.DEFAULT_IDS.length
                    text: "Все карточки уже добавлены"
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(9)
                }
            }

            Flickable {
                id: cardsFlickable
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: cards.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                onContentHeightChanged: root.scheduleDashboardLayoutSync()
                onHeightChanged: root.scheduleDashboardLayoutSync()
                // Match the explicit mouse/touchpad scrolling used by other
                // long-running lists in the shell. Pixel deltas keep touchpad
                // motion precise; wheel notches use the same bounded path.
                WheelHandler {
                    target: null
                    enabled: cardsFlickable.contentHeight > cardsFlickable.height + 1
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: function(event) {
                        const nextContentY = DashboardCards.wheelScrollPosition(
                            cardsFlickable.contentY,
                            cardsFlickable.contentHeight,
                            cardsFlickable.height,
                            event.pixelDelta.y,
                            event.angleDelta.y
                        )
                        if (nextContentY === null)
                            return

                        cardsFlickable.contentY = nextContentY
                        event.accepted = true
                    }
                }

                Item {
                    id: cards
                    width: parent.width
                    property var orderedCards: DashboardCards.orderedVisible(Config.dashboardCardOrder, Config.dashboardVisibleCards)
                    onOrderedCardsChanged: root.scheduleDashboardLayoutSync()
                    // Recompute the full assignment whenever width, visibility,
                    // order or column mode changes. Vertical and horizontal
                    // Repeaters receive mutually exclusive arrays, so a card
                    // can never remain as a hidden duplicate focus target.
                    readonly property var layoutState: DashboardCards.resolveDashboardLayout(
                        orderedCards, Config.dashboardColumnsMode, width,
                        Config.dashboardCardSizes, DashboardCards.COLUMN_GAP
                    )
                    onLayoutStateChanged: root.scheduleDashboardLayoutSync()
                    onImplicitHeightChanged: root.scheduleCardsScrollClamp()
                    onWidthChanged: root.scheduleDashboardLayoutSync()
                    property bool useTwoColumns: layoutState.columns === 2
                    property bool useWideLeadHorizontalLayout: layoutState.kind === "wide-lead-horizontal"
                    property var horizontalLeadCards: layoutState.lead
                    property var horizontalPeerCards: layoutState.peers
                    readonly property real horizontalBentoRowHeight: useWideLeadHorizontalLayout
                        ? DashboardCards.threeCardHorizontalRowHeight(orderedCards, Config.dashboardCardSizes)
                        : 0
                    readonly property var horizontalPeerColumns: useWideLeadHorizontalLayout
                        ? DashboardCards.wideLeadPeerColumns(horizontalPeerCards, Config.dashboardCardSizes, DashboardCards.COLUMN_GAP)
                        : ({ left: [], right: [] })
                    readonly property real horizontalPeerRowHeight: useWideLeadHorizontalLayout
                        ? Math.max(
                            DashboardCards.stackHeight(horizontalPeerColumns.left, Config.dashboardCardSizes, DashboardCards.COLUMN_GAP),
                            DashboardCards.stackHeight(horizontalPeerColumns.right, Config.dashboardCardSizes, DashboardCards.COLUMN_GAP)
                        )
                        : 0
                    property var columnSplit: ({ left: layoutState.left, right: layoutState.right })
                    readonly property string spanningCardId: layoutState.kind === "three-vertical" && columnSplit.left.length > 0
                        ? String(columnSplit.left[0].id || "") : ""
                    readonly property real spanningCardHeight: layoutState.kind === "three-vertical"
                        ? DashboardCards.stackHeight(columnSplit.right, Config.dashboardCardSizes, DashboardCards.COLUMN_GAP)
                        : 0
                    implicitHeight: orderedCards.length === 0
                        ? 128
                        : (useWideLeadHorizontalLayout
                           ? DashboardCards.wideLeadHorizontalHeight(orderedCards, Config.dashboardCardSizes, DashboardCards.COLUMN_GAP)
                           : Math.max(leftColumn.implicitHeight, useTwoColumns ? rightColumn.implicitHeight : 0))
                    height: implicitHeight

                    // In wide two-column layouts, the first configured card spans
                    // the top row. Remaining cards form two balanced vertical stacks
                    // below it, preserving the original three-card side-by-side pair.
                    // Narrow three-card layouts keep the vertical spanning form;
                    // other narrow/two-column layouts use balanced independent stacks.
                    // One-column mode remains a simple ordered vertical list.
                    ColumnLayout {
                        id: horizontalBentoLayout
                        anchors.fill: parent
                        spacing: DashboardCards.COLUMN_GAP
                        visible: cards.useWideLeadHorizontalLayout

                        Repeater {
                            model: cards.horizontalLeadCards
                            delegate: Item {
                                id: horizontalLeadSlot
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: cards.horizontalBentoRowHeight

                                    // The top track matches the lead card's actual
                                    // selected height. Taller peer cards affect only
                                    // the lower row and cannot add blank space here.
                                    InfoCard {
                                        anchors.centerIn: parent
                                        width: parent.width
                                        height: DashboardCards.cardHeight(horizontalLeadSlot.modelData.id, Config.dashboardCardSizes)
                                        cardId: horizontalLeadSlot.modelData.id
                                        wideLead: true
                                        expanded: DashboardCards.cardSizeMode(Config.dashboardCardSizes, horizontalLeadSlot.modelData.id) === "expanded"
                                        title: horizontalLeadSlot.modelData.label
                                        symbol: horizontalLeadSlot.modelData.symbol
                                        primaryText: root.cardPrimaryText(horizontalLeadSlot.modelData.id)
                                        secondaryText: root.cardSecondaryText(horizontalLeadSlot.modelData.id)
                                        footerText: root.cardFooterText(horizontalLeadSlot.modelData.id)
                                        primaryValue: horizontalLeadSlot.modelData.id === "system" ? root.cpuUsage : -1
                                        secondaryValue: horizontalLeadSlot.modelData.id === "system" ? root.ramUsage : -1
                                        cpuCoreCount: horizontalLeadSlot.modelData.id === "system" ? root.cpuCoreStats.count : 0
                                        cpuCorePeak: horizontalLeadSlot.modelData.id === "system" ? root.cpuCoreStats.peak : -1
                                        cpuCorePeakId: horizontalLeadSlot.modelData.id === "system" ? root.cpuCoreStats.peakId : ""
                                        ramCapacityText: horizontalLeadSlot.modelData.id === "system" ? root.ramCapacity.compact : ""
                                        ramCapacityAccessibleText: horizontalLeadSlot.modelData.id === "system" ? root.ramCapacity.accessible : ""
                                        swapCapacityText: horizontalLeadSlot.modelData.id === "system" ? root.swapCapacity.compact : ""
                                        swapCapacityAccessibleText: horizontalLeadSlot.modelData.id === "system" ? root.swapCapacity.accessible : ""
                                        cpuLoadAverageText: horizontalLeadSlot.modelData.id === "system" ? root.cpuLoadAverage.text : ""
                                        cpuLoadAverageAccessibleText: horizontalLeadSlot.modelData.id === "system" ? root.cpuLoadAverage.accessible : ""
                                        topResourceAppText: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.text : ""
                                        topResourceAppLabel: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.label : ""
                                        topResourceAppName: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.name : ""
                                        topResourceAppProcessCount: horizontalLeadSlot.modelData.id === "system" ? String(root.dashboardTopResourceApp.processCount || "") : ""
                                        topResourceAppValue: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.value : ""
                                        topResourceAppAccessibleText: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.accessible : ""
                                        systemUptimeAccessibleText: horizontalLeadSlot.modelData.id === "system" ? root.systemUptime.accessible : ""
                                        detailPrimaryText: horizontalLeadSlot.modelData.id === "network" && root.networkSampleReady ? root.networkDisplayValue("down") : "—"
                                        detailSecondaryText: horizontalLeadSlot.modelData.id === "network" && root.networkSampleReady ? root.networkDisplayValue("up") : "—"
                                        networkConnectionText: horizontalLeadSlot.modelData.id === "network" ? root.networkConnectionText : ""
                                        networkConnectionAccessibleText: horizontalLeadSlot.modelData.id === "network" ? root.networkConnectionAccessibleText : ""
                                        tertiaryText: horizontalLeadSlot.modelData.id === "media" && Settings.player ? root.mediaDetail : ""
                                        mediaImageSource: horizontalLeadSlot.modelData.id === "media" ? root.mediaImageSource : ""
                                        mediaPlaybackState: horizontalLeadSlot.modelData.id === "media" && Settings.player ? root.mediaPlaybackState : "unknown"
                                        tertiaryLabel: horizontalLeadSlot.modelData.id === "media" && Settings.player && root.mediaDetail !== "" ? root.mediaDetailLabel : ""
                                        mediaProgressPercent: horizontalLeadSlot.modelData.id === "media" && Settings.player ? root.mediaProgressPercent : -1
                                        mediaRemainingTime: horizontalLeadSlot.modelData.id === "media" && Settings.player ? root.mediaRemainingTime : ""
                                        weatherIconCode: horizontalLeadSlot.modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.icon || "") : ""
                                        weatherIconDescription: horizontalLeadSlot.modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.description && root.weatherData.description.full || "") : ""
                                        weatherDataSource: horizontalLeadSlot.modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.source || "") : ""
                                        comfortText: horizontalLeadSlot.modelData.id === "weather" && Settings.weatherNow ? root.weatherComfortTemperature : ""
                                        windText: horizontalLeadSlot.modelData.id === "weather" && Settings.weatherNow ? root.weatherWindSpeed : ""
                                        windDirection: horizontalLeadSlot.modelData.id === "weather" && Settings.weatherNow ? root.weatherWindDirection : ""
                                        windDirectionName: horizontalLeadSlot.modelData.id === "weather" && Settings.weatherNow ? root.weatherWindDirectionName : ""
                                        pressureText: horizontalLeadSlot.modelData.id === "weather" && Settings.weatherNow ? root.weatherPressure : ""
                                    }
                                }
                            }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: cards.horizontalPeerRowHeight
                            spacing: DashboardCards.COLUMN_GAP

                            Repeater {
                                model: [cards.horizontalPeerColumns.left, cards.horizontalPeerColumns.right]
                                delegate: ColumnLayout {
                                    id: horizontalPeerColumnSlot
                                    required property var modelData
                                    Layout.fillWidth: true
                                    // Keep shorter compact stacks at the top of the
                                    // peer row instead of centring them beside a taller
                                    // stack and creating an artificial preceding gap.
                                    Layout.alignment: Qt.AlignTop
                                    spacing: DashboardCards.COLUMN_GAP

                                    Repeater {
                                        model: horizontalPeerColumnSlot.modelData
                                        delegate: InfoCard {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.alignment: Qt.AlignTop
                                            Layout.preferredHeight: DashboardCards.cardHeight(modelData.id, Config.dashboardCardSizes)
                                            cardId: modelData.id
                                            expanded: DashboardCards.cardSizeMode(Config.dashboardCardSizes, modelData.id) === "expanded"
                                            title: modelData.label
                                            symbol: modelData.symbol
                                            primaryText: root.cardPrimaryText(modelData.id)
                                            secondaryText: root.cardSecondaryText(modelData.id)
                                            footerText: root.cardFooterText(modelData.id)
                                            primaryValue: modelData.id === "system" ? root.cpuUsage : -1
                                            secondaryValue: modelData.id === "system" ? root.ramUsage : -1
                                            cpuCoreCount: modelData.id === "system" ? root.cpuCoreStats.count : 0
                                            cpuCorePeak: modelData.id === "system" ? root.cpuCoreStats.peak : -1
                                            cpuCorePeakId: modelData.id === "system" ? root.cpuCoreStats.peakId : ""
                                            ramCapacityText: modelData.id === "system" ? root.ramCapacity.compact : ""
                                            ramCapacityAccessibleText: modelData.id === "system" ? root.ramCapacity.accessible : ""
                                            swapCapacityText: modelData.id === "system" ? root.swapCapacity.compact : ""
                                            swapCapacityAccessibleText: modelData.id === "system" ? root.swapCapacity.accessible : ""
                                            cpuLoadAverageText: modelData.id === "system" ? root.cpuLoadAverage.text : ""
                                            cpuLoadAverageAccessibleText: modelData.id === "system" ? root.cpuLoadAverage.accessible : ""
                                            topResourceAppText: modelData.id === "system" ? root.dashboardTopResourceApp.text : ""
                                            topResourceAppLabel: modelData.id === "system" ? root.dashboardTopResourceApp.label : ""
                                            topResourceAppName: modelData.id === "system" ? root.dashboardTopResourceApp.name : ""
                                            topResourceAppProcessCount: modelData.id === "system" ? String(root.dashboardTopResourceApp.processCount || "") : ""
                                            topResourceAppValue: modelData.id === "system" ? root.dashboardTopResourceApp.value : ""
                                            topResourceAppAccessibleText: modelData.id === "system" ? root.dashboardTopResourceApp.accessible : ""
                                            systemUptimeAccessibleText: modelData.id === "system" ? root.systemUptime.accessible : ""
                                            detailPrimaryText: modelData.id === "network" && root.networkSampleReady ? root.networkDisplayValue("down") : "—"
                                            detailSecondaryText: modelData.id === "network" && root.networkSampleReady ? root.networkDisplayValue("up") : "—"
                                            networkConnectionText: modelData.id === "network" ? root.networkConnectionText : ""
                                            networkConnectionAccessibleText: modelData.id === "network" ? root.networkConnectionAccessibleText : ""
                                            tertiaryText: modelData.id === "media" && Settings.player ? root.mediaDetail : ""
                                            mediaImageSource: modelData.id === "media" ? root.mediaImageSource : ""
                                            mediaPlaybackState: modelData.id === "media" && Settings.player ? root.mediaPlaybackState : "unknown"
                                            tertiaryLabel: modelData.id === "media" && Settings.player && root.mediaDetail !== "" ? root.mediaDetailLabel : ""
                                            mediaProgressPercent: modelData.id === "media" && Settings.player ? root.mediaProgressPercent : -1
                                            mediaRemainingTime: modelData.id === "media" && Settings.player ? root.mediaRemainingTime : ""
                                            weatherIconCode: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.icon || "") : ""
                                            weatherIconDescription: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.description && root.weatherData.description.full || "") : ""
                                            weatherDataSource: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.source || "") : ""
                                            comfortText: modelData.id === "weather" && Settings.weatherNow ? root.weatherComfortTemperature : ""
                                            windText: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindSpeed : ""
                                            windDirection: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindDirection : ""
                                            windDirectionName: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindDirectionName : ""
                                            pressureText: modelData.id === "weather" && Settings.weatherNow ? root.weatherPressure : ""
                                        }
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        id: cardColumns
                        anchors.fill: parent
                        spacing: DashboardCards.COLUMN_GAP
                        visible: cards.orderedCards.length > 0 && !cards.useWideLeadHorizontalLayout

                        ColumnLayout {
                            id: leftColumn
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignTop
                            spacing: DashboardCards.COLUMN_GAP

                            Repeater {
                                model: cards.columnSplit.left
                                delegate: InfoCard {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.alignment: Qt.AlignTop
                                    Layout.preferredHeight: modelData.id === cards.spanningCardId
                                        ? cards.spanningCardHeight
                                        : DashboardCards.cardHeight(modelData.id, Config.dashboardCardSizes)
                                    cardId: modelData.id
                                    expanded: DashboardCards.cardSizeMode(Config.dashboardCardSizes, modelData.id) === "expanded"
                                    title: modelData.label
                                    symbol: modelData.symbol
                                    primaryText: root.cardPrimaryText(modelData.id)
                                    secondaryText: root.cardSecondaryText(modelData.id)
                                    footerText: root.cardFooterText(modelData.id)
                                    primaryValue: modelData.id === "system" ? root.cpuUsage : -1
                                    secondaryValue: modelData.id === "system" ? root.ramUsage : -1
                                    cpuCoreCount: modelData.id === "system" ? root.cpuCoreStats.count : 0
                                    cpuCorePeak: modelData.id === "system" ? root.cpuCoreStats.peak : -1
                                    cpuCorePeakId: modelData.id === "system" ? root.cpuCoreStats.peakId : ""
                                    ramCapacityText: modelData.id === "system" ? root.ramCapacity.compact : ""
                                    ramCapacityAccessibleText: modelData.id === "system" ? root.ramCapacity.accessible : ""
                                    swapCapacityText: modelData.id === "system" ? root.swapCapacity.compact : ""
                                    swapCapacityAccessibleText: modelData.id === "system" ? root.swapCapacity.accessible : ""
                                    cpuLoadAverageText: modelData.id === "system" ? root.cpuLoadAverage.text : ""
                                    cpuLoadAverageAccessibleText: modelData.id === "system" ? root.cpuLoadAverage.accessible : ""
                                    topResourceAppText: modelData.id === "system" ? root.dashboardTopResourceApp.text : ""
                                    topResourceAppLabel: modelData.id === "system" ? root.dashboardTopResourceApp.label : ""
                                    topResourceAppName: modelData.id === "system" ? root.dashboardTopResourceApp.name : ""
                                    topResourceAppProcessCount: modelData.id === "system" ? String(root.dashboardTopResourceApp.processCount || "") : ""
                                    topResourceAppValue: modelData.id === "system" ? root.dashboardTopResourceApp.value : ""
                                    topResourceAppAccessibleText: modelData.id === "system" ? root.dashboardTopResourceApp.accessible : ""
                                    systemUptimeAccessibleText: modelData.id === "system" ? root.systemUptime.accessible : ""
                                    detailPrimaryText: modelData.id === "network" && root.networkSampleReady ? root.networkDisplayValue("down") : "—"
                                    detailSecondaryText: modelData.id === "network" && root.networkSampleReady ? root.networkDisplayValue("up") : "—"
                                    networkConnectionText: modelData.id === "network" ? root.networkConnectionText : ""
                                    networkConnectionAccessibleText: modelData.id === "network" ? root.networkConnectionAccessibleText : ""
                                    tertiaryText: modelData.id === "media" && Settings.player ? root.mediaDetail : ""
                                    mediaImageSource: modelData.id === "media" ? root.mediaImageSource : ""
                                    mediaPlaybackState: modelData.id === "media" && Settings.player ? root.mediaPlaybackState : "unknown"
                                    tertiaryLabel: modelData.id === "media" && Settings.player && root.mediaDetail !== "" ? root.mediaDetailLabel : ""
                                    mediaProgressPercent: modelData.id === "media" && Settings.player ? root.mediaProgressPercent : -1
                                    mediaRemainingTime: modelData.id === "media" && Settings.player ? root.mediaRemainingTime : ""
                                    weatherIconCode: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.icon || "") : ""
                                    weatherIconDescription: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.description && root.weatherData.description.full || "") : ""
                                    weatherDataSource: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.source || "") : ""
                                    comfortText: modelData.id === "weather" && Settings.weatherNow ? root.weatherComfortTemperature : ""
                                    windText: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindSpeed : ""
                                    windDirection: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindDirection : ""
                                    windDirectionName: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindDirectionName : ""
                                    pressureText: modelData.id === "weather" && Settings.weatherNow ? root.weatherPressure : ""
                                }
                            }
                        }

                        ColumnLayout {
                            id: rightColumn
                            visible: cards.useTwoColumns && cards.columnSplit.right.length > 0
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignTop
                            spacing: DashboardCards.COLUMN_GAP

                            Repeater {
                                model: cards.columnSplit.right
                                delegate: InfoCard {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.alignment: Qt.AlignTop
                                    Layout.preferredHeight: modelData.id === cards.spanningCardId
                                        ? cards.spanningCardHeight
                                        : DashboardCards.cardHeight(modelData.id, Config.dashboardCardSizes)
                                    cardId: modelData.id
                                    expanded: DashboardCards.cardSizeMode(Config.dashboardCardSizes, modelData.id) === "expanded"
                                    title: modelData.label
                                    symbol: modelData.symbol
                                    primaryText: root.cardPrimaryText(modelData.id)
                                    secondaryText: root.cardSecondaryText(modelData.id)
                                    footerText: root.cardFooterText(modelData.id)
                                    primaryValue: modelData.id === "system" ? root.cpuUsage : -1
                                    secondaryValue: modelData.id === "system" ? root.ramUsage : -1
                                    cpuCoreCount: modelData.id === "system" ? root.cpuCoreStats.count : 0
                                    cpuCorePeak: modelData.id === "system" ? root.cpuCoreStats.peak : -1
                                    cpuCorePeakId: modelData.id === "system" ? root.cpuCoreStats.peakId : ""
                                    ramCapacityText: modelData.id === "system" ? root.ramCapacity.compact : ""
                                    ramCapacityAccessibleText: modelData.id === "system" ? root.ramCapacity.accessible : ""
                                    swapCapacityText: modelData.id === "system" ? root.swapCapacity.compact : ""
                                    swapCapacityAccessibleText: modelData.id === "system" ? root.swapCapacity.accessible : ""
                                    cpuLoadAverageText: modelData.id === "system" ? root.cpuLoadAverage.text : ""
                                    cpuLoadAverageAccessibleText: modelData.id === "system" ? root.cpuLoadAverage.accessible : ""
                                    topResourceAppText: modelData.id === "system" ? root.dashboardTopResourceApp.text : ""
                                    topResourceAppLabel: modelData.id === "system" ? root.dashboardTopResourceApp.label : ""
                                    topResourceAppName: modelData.id === "system" ? root.dashboardTopResourceApp.name : ""
                                    topResourceAppProcessCount: modelData.id === "system" ? String(root.dashboardTopResourceApp.processCount || "") : ""
                                    topResourceAppValue: modelData.id === "system" ? root.dashboardTopResourceApp.value : ""
                                    topResourceAppAccessibleText: modelData.id === "system" ? root.dashboardTopResourceApp.accessible : ""
                                    systemUptimeAccessibleText: modelData.id === "system" ? root.systemUptime.accessible : ""
                                    detailPrimaryText: modelData.id === "network" && root.networkSampleReady ? root.networkDisplayValue("down") : "—"
                                    detailSecondaryText: modelData.id === "network" && root.networkSampleReady ? root.networkDisplayValue("up") : "—"
                                    networkConnectionText: modelData.id === "network" ? root.networkConnectionText : ""
                                    networkConnectionAccessibleText: modelData.id === "network" ? root.networkConnectionAccessibleText : ""
                                    tertiaryText: modelData.id === "media" && Settings.player ? root.mediaDetail : ""
                                    mediaImageSource: modelData.id === "media" ? root.mediaImageSource : ""
                                    mediaPlaybackState: modelData.id === "media" && Settings.player ? root.mediaPlaybackState : "unknown"
                                    tertiaryLabel: modelData.id === "media" && Settings.player && root.mediaDetail !== "" ? root.mediaDetailLabel : ""
                                    mediaProgressPercent: modelData.id === "media" && Settings.player ? root.mediaProgressPercent : -1
                                    mediaRemainingTime: modelData.id === "media" && Settings.player ? root.mediaRemainingTime : ""
                                    weatherIconCode: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.icon || "") : ""
                                    weatherIconDescription: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.description && root.weatherData.description.full || "") : ""
                                    weatherDataSource: modelData.id === "weather" && Settings.weatherNow ? String(root.weatherData && root.weatherData.source || "") : ""
                                    comfortText: modelData.id === "weather" && Settings.weatherNow ? root.weatherComfortTemperature : ""
                                    windText: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindSpeed : ""
                                    windDirection: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindDirection : ""
                                    windDirectionName: modelData.id === "weather" && Settings.weatherNow ? root.weatherWindDirectionName : ""
                                    pressureText: modelData.id === "weather" && Settings.weatherNow ? root.weatherPressure : ""
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: Math.min(260, Math.max(1, parent.width - 32))
                        spacing: 10
                        visible: cards.orderedCards.length === 0

                        Text {
                            Layout.fillWidth: true
                            text: "Карточки не выбраны\nНажми «Изменить» в заголовке, чтобы добавить их в обзор"
                            color: Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(12)
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            wrapMode: Text.WordWrap
                        }

                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: {
                        var actionHint = "Выбрать"
                        if (root.currentNavigationTarget === closeButton)
                            actionHint = "Закрыть"
                        else if (root.currentNavigationTarget === settingsButton)
                            actionHint = "Настройки"
                        else if (root.currentNavigationTarget === cardEditButton)
                            actionHint = "Изменить"
                        else if (root.currentNavigationTarget && root.currentNavigationTarget.navigationCard)
                            actionHint = "Просмотр"
                        else if (root.currentNavigationTarget)
                            actionHint = "Открыть"

                        var navigationHint = drawer.width < 440
                            ? "←↑→ Навигация · PgUp/PgDn Листать · Home/End Края"
                            : "← ↑ → ↓ Навигация · PgUp/PgDn Листать · Home/End Начало/конец"
                        var actionHintText = root.currentNavigationTarget && root.currentNavigationTarget.navigationCard
                            ? ""
                            : " · Enter/Space " + actionHint
                        return navigationHint + actionHintText + " · Esc Закрыть"
                    }
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(drawer.width < 440 ? 8 : 9)
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }
    }

    ColumnLayout {
        id: dashboardHistoryContent
        z: 2
        anchors.fill: drawer
        anchors.margins: 18
        spacing: 12
        visible: root.open || root.keepWindowDuringClose
        enabled: root.open && root.historyViewActive
        opacity: root.historyViewActive ? 1 : 0
        transform: Translate {
            x: root.historyViewActive ? 0 : 28
            Behavior on x {
                NumberAnimation { duration: Config.animationDuration(180, "appearance"); easing.type: Easing.OutCubic }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: Config.animationDuration(180, "appearance"); easing.type: Easing.OutCubic }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: dashboardHeaderActions.implicitWidth + 10
            spacing: 10
            Text {
                Layout.fillWidth: true
                text: "История уведомлений"
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.uiFontSize(20)
                font.bold: true
            }
            Rectangle {
                visible: root.notificationHistoryModel.length > 0
                Layout.preferredWidth: root.historyClearConfirmationPending ? 112 : 76
                Layout.preferredHeight: 30
                radius: Config.scaledCornerRadius(7)
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: root.historyClearConfirmationPending ? "Подтвердить очистку истории" : "Очистить историю уведомлений"
                Accessible.description: root.historyClearConfirmationPending
                    ? "Повторная активация удалит всю историю уведомлений"
                    : "Включает подтверждение очистки истории уведомлений"
                Accessible.onPressAction: {
                    if (root.historyClearConfirmationPending) {
                        root.historyClearRequested()
                        root.historyClearConfirmationPending = false
                    } else {
                        root.historyGroupDeleteConfirmationPending = ""
                        root.historyClearConfirmationPending = true
                    }
                }
                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        event.accepted = true
                        if (root.historyClearConfirmationPending) {
                            root.historyClearRequested()
                            root.historyClearConfirmationPending = false
                        } else {
                            root.historyGroupDeleteConfirmationPending = ""
                            root.historyClearConfirmationPending = true
                        }
                    }
                    if (event.key === Qt.Key_Escape) root.historyClearConfirmationPending = false
                }
                color: historyClearMouse.containsMouse || activeFocus ? Config.accent : Config.settingsBackground
                border.color: root.historyClearConfirmationPending ? Config.accent : Config.settingsBorder
                border.width: activeFocus ? 2 : (Config.buttonBordersEnabled ? (root.historyClearConfirmationPending ? 2 : 1) : 0)
                Text {
                    anchors.centerIn: parent
                    text: root.historyClearConfirmationPending ? "Точно очистить?" : "Очистить"
                    color: historyClearMouse.containsMouse || activeFocus ? Config.black : Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(9)
                    font.bold: root.historyClearConfirmationPending
                }
                MouseArea {
                    id: historyClearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.historyClearConfirmationPending) {
                            root.historyClearRequested()
                            root.historyClearConfirmationPending = false
                        } else {
                            root.historyGroupDeleteConfirmationPending = ""
                            root.historyClearConfirmationPending = true
                        }
                    }
                }
            }
        }
        Text {
            Layout.fillWidth: true
            text: (root.notificationHistorySearchText.trim().length > 0 || root.notificationHistorySelectedApps.length > 0)
                ? root.filteredNotificationHistoryModel.length + " из " + root.notificationHistoryModel.length + " уведомлений найдено · " + root.notificationHistoryUnreadCount + " непрочитанных · фильтр приложений: " + root.notificationHistorySelectedApps.length + " · только в памяти"
                : root.notificationHistoryModel.length + " уведомлений · " + root.notificationHistoryUnreadCount + " непрочитанных · лимит " + root.notificationHistoryLimit + " · срок " + (root.notificationHistoryRetentionDays > 0 ? root.notificationHistoryRetentionDays + " дн." : "без ограничения") + " · только в памяти"
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.uiFontSize(9)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            TextField {
                id: historySearchField
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                text: root.notificationHistorySearchText
                placeholderText: "Поиск по приложению, заголовку или тексту уведомления…"
                placeholderTextColor: Config.textMuted
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                selectByMouse: true
                activeFocusOnTab: true
                Accessible.name: "Поиск по истории уведомлений"
                background: Rectangle {
                    color: Config.settingsBackground
                    border.color: historySearchField.activeFocus ? Config.accent : Config.baseColor
                    border.width: historySearchField.activeFocus ? 1 : (Config.inputBordersEnabled ? 1 : 0)
                    radius: Config.scaledCornerRadius(5)
                }
                onTextChanged: root.notificationHistorySearchText = text
            }
            Rectangle {
                id: historyAppFilterButton
                Layout.preferredWidth: root.notificationHistorySelectedApps.length > 0 ? 112 : 102
                Layout.preferredHeight: 32
                radius: Config.scaledCornerRadius(5)
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: root.notificationHistorySelectedApps.length > 0
                    ? "Фильтр приложений, выбрано: " + root.notificationHistorySelectedApps.length
                    : "Фильтр приложений, все приложения"
                Accessible.description: "Открыть список приложений для фильтрации истории"
                Accessible.onPressAction: {
                    if (historyAppFilterPopup.visible) historyAppFilterPopup.close()
                    else historyAppFilterPopup.open()
                }
                color: historyAppFilterMouse.containsMouse || activeFocus || historyAppFilterPopup.visible
                    ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.16)
                    : Config.settingsBackground
                border.color: historyAppFilterMouse.containsMouse || activeFocus || historyAppFilterPopup.visible
                    ? Config.accent : Config.settingsBorder
                border.width: activeFocus ? 1 : (Config.buttonBordersEnabled ? 1 : 0)
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 10
                    text: root.notificationHistorySelectedApps.length > 0
                        ? "Приложения · " + root.notificationHistorySelectedApps.length + " ▾"
                        : "Приложения ▾"
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(9)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: historyAppFilterMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: historyAppFilterPopup.open()
                }
                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        event.accepted = true
                        if (historyAppFilterPopup.visible) historyAppFilterPopup.close()
                        else historyAppFilterPopup.open()
                    }
                }
                SettingsPrimitives.SettingsToolTip {
                    parent: historyAppFilterButton
                    visible: historyAppFilterMouse.containsMouse || historyAppFilterButton.activeFocus
                    text: root.notificationHistorySelectedApps.length > 0
                        ? "История от выбранных приложений: " + root.notificationHistorySelectedApps.join(", ")
                        : "Показать историю выбранных приложений"
                }
            }
            Popup {
                id: historyAppFilterPopup
                parent: Overlay.overlay
                x: {
                    var popupScale = root.drawerUiScale
                    // Overlay.overlay is null briefly while Dashboard is being
                    // constructed or detached from its window. Popup geometry
                    // bindings must tolerate that initial lifecycle phase.
                    var overlayItem = Overlay.overlay
                    var anchorItem = historyAppFilterButton
                    if (!overlayItem || !anchorItem) return 8
                    // mapToItem returns overlay-space (rendered) coordinates. Map the
                    // anchor's right edge itself instead of adding its unscaled QML width.
                    var point = anchorItem.mapToItem(overlayItem, anchorItem.width, 0)
                    if (!point) return 8 * popupScale
                    return Math.max(8 * popupScale, Math.min(point.x - width, overlayItem.width - width - 8 * popupScale))
                }
                y: {
                    var popupScale = root.drawerUiScale
                    var overlayItem = Overlay.overlay
                    var anchorItem = historyAppFilterButton
                    if (!overlayItem || !anchorItem) return 8
                    var point = anchorItem.mapToItem(overlayItem, 0, anchorItem.height)
                    if (!point) return 8
                    return Math.max(8 * popupScale, Math.min(point.y, overlayItem.height - height - 8 * popupScale))
                }
                width: Math.min(300 * root.drawerUiScale, dashboardHistoryContent.width * root.drawerUiScale)
                height: Math.min(330 * root.drawerUiScale, Math.max(92 * root.drawerUiScale, historyAppFilterList.contentHeight + 64 * root.drawerUiScale))
                padding: Math.round(8 * root.drawerUiScale)
                modal: false
                focus: true
                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
                onOpened: Qt.callLater(function() {
                    if (!historyAppFilterPopup.visible) return
                    var firstOption = historyAppFilterList.itemAtIndex(0)
                    if (firstOption) firstOption.forceActiveFocus()
                    else historyAppFilterResetButton.forceActiveFocus()
                })
                background: Rectangle {
                    color: Config.settingsBackground
                    border.color: Config.settingsBorder
                    border.width: Config.popupBordersEnabled ? Math.max(1, Math.round(root.drawerUiScale)) : 0
                    radius: Math.round(Config.scaledCornerRadius(7) * root.drawerUiScale)
                }
                contentItem: ColumnLayout {
                    Accessible.role: Accessible.Dialog
                    Accessible.name: "Фильтр по приложениям истории уведомлений"
                    Accessible.description: "Отметьте приложения, уведомления которых нужно показывать в истории"
                    spacing: Math.round(6 * root.drawerUiScale)
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Фильтр по приложениям"
                            color: Config.text
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(11)
                            font.bold: true
                        }
                        Rectangle {
                            id: historyAppFilterResetButton
                            Layout.preferredWidth: Math.round(56 * root.drawerUiScale)
                            Layout.preferredHeight: Math.round(23 * root.drawerUiScale)
                            radius: Math.round(Config.scaledCornerRadius(4) * root.drawerUiScale)
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: "Сбросить фильтр приложений"
                            Accessible.onPressAction: root.clearHistoryAppFilters()
                            color: historyAppFilterResetMouse.containsMouse || activeFocus ? Config.accent : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "Сбросить"
                                color: historyAppFilterResetMouse.containsMouse || historyAppFilterResetButton.activeFocus ? Config.black : Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(9)
                            }
                            MouseArea {
                                id: historyAppFilterResetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.clearHistoryAppFilters()
                            }
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                                    event.accepted = true
                                    root.clearHistoryAppFilters()
                                }
                            }
                        }
                    }
                    Rectangle { Layout.fillWidth: true; height: Math.max(1, Math.round(root.drawerUiScale)); color: Config.settingsBorder }
                    ListView {
                        id: historyAppFilterList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: Math.max(1, Math.round(root.drawerUiScale))
                        model: historyAppFilterPopup.visible ? root.notificationHistoryAppOptions : []
                        delegate: CheckBox {
                            id: historyAppFilterCheckBox
                            required property string modelData
                            width: historyAppFilterList.width
                            height: Math.round(27 * root.drawerUiScale)
                            spacing: Math.round(6 * root.drawerUiScale)
                            text: modelData
                            checked: root.isHistoryAppSelected(modelData)
                            onToggled: root.setHistoryAppSelected(modelData, checked)
                            indicator: Rectangle {
                                implicitWidth: Math.round(15 * root.drawerUiScale)
                                implicitHeight: Math.round(15 * root.drawerUiScale)
                                x: historyAppFilterCheckBox.leftPadding
                                y: historyAppFilterCheckBox.height / 2 - height / 2
                                radius: Math.round(Config.scaledCornerRadius(3) * root.drawerUiScale)
                                color: historyAppFilterCheckBox.checked ? Config.accent : Config.baseColor
                                border.color: historyAppFilterCheckBox.checked || historyAppFilterCheckBox.activeFocus ? Config.accent : Config.settingsBorder
                                border.width: Config.inputBordersEnabled || historyAppFilterCheckBox.activeFocus ? 1 : 0
                                Text {
                                    anchors.centerIn: parent
                                    text: historyAppFilterCheckBox.checked ? "✓" : ""
                                    color: Config.black
                                    font.pixelSize: Config.uiFontSize(10)
                                    font.bold: true
                                }
                            }
                            contentItem: Text {
                                text: historyAppFilterCheckBox.text
                                color: historyAppFilterCheckBox.checked ? Config.text : Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(10)
                                verticalAlignment: Text.AlignVCenter
                                leftPadding: historyAppFilterCheckBox.indicator.width + historyAppFilterCheckBox.spacing
                                elide: Text.ElideRight
                            }
                        }
                    }
                    Text {
                        visible: root.notificationHistoryAppOptions.length === 0
                        Layout.fillWidth: true
                        text: "В истории пока нет приложений"
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(9)
                    }
                }
            }
        }
        ListView {
            id: dashboardHistoryList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            focus: root.historyViewActive
            activeFocusOnTab: true
            spacing: 0
            model: root.filteredNotificationHistoryModel
            section.property: "appGroup"
            section.criteria: ViewSection.FullString
            section.delegate: Rectangle {
                width: dashboardHistoryList.width
                height: 37
                color: "transparent"
                Rectangle {
                    id: historyGroupToggleButton
                    anchors.left: parent.left
                    anchors.right: historyGroupDeleteButton.left
                    anchors.rightMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    radius: Config.scaledCornerRadius(Config.radius)
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: root.isNotificationHistoryGroupCollapsed(String(section))
                        ? "Развернуть уведомления приложения " + String(section)
                        : "Свернуть уведомления приложения " + String(section)
                    Accessible.onPressAction: root.toggleNotificationHistoryGroup(String(section))
                    color: Config.transparent
                    border.color: activeFocus ? Config.textMuted : Config.baseColor
                    border.width: activeFocus || (Config.buttonBordersEnabled && historyGroupToggleMouse.containsMouse) ? 1 : 0
                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6
                        Text {
                            width: Math.max(0, parent.width - historyGroupChevron.width - parent.spacing)
                            height: parent.height
                            text: section + "  ·  " + String((dashboardHistoryList.model || []).filter(function(entry) { return entry.appGroup === section }).length)
                            color: root.isNotificationHistoryGroupCollapsed(String(section)) ? Config.textMuted : Config.accent
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(10)
                            font.bold: true
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }
                        Text {
                            id: historyGroupChevron
                            width: 18
                            height: parent.height
                            text: root.isNotificationHistoryGroupCollapsed(String(section)) ? "⌄" : "⌃"
                            color: Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(12)
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    MouseArea {
                        id: historyGroupToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleNotificationHistoryGroup(String(section))
                    }
                    Keys.onPressed: function(event) {
                        var collapsed = root.isNotificationHistoryGroupCollapsed(String(section))
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            event.accepted = true
                            root.toggleNotificationHistoryGroup(String(section))
                        } else if ((event.key === Qt.Key_Left && !collapsed)
                                || (event.key === Qt.Key_Right && collapsed)) {
                            event.accepted = true
                            root.toggleNotificationHistoryGroup(String(section))
                        }
                    }
                    SettingsPrimitives.SettingsToolTip {
                        parent: historyGroupToggleButton
                        visible: historyGroupToggleMouse.containsMouse || historyGroupToggleButton.activeFocus
                        text: root.isNotificationHistoryGroupCollapsed(String(section)) ? "Развернуть группу" : "Свернуть группу"
                    }
                }
                Rectangle {
                    id: historyGroupDeleteButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.historyGroupDeleteConfirmationPending === String(section) ? 58 : 26
                    height: 24
                    radius: Config.scaledCornerRadius(6)
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: root.historyGroupDeleteConfirmationPending === String(section)
                        ? "Подтвердить удаление истории приложения " + String(section)
                        : "Удалить всю историю приложения " + String(section)
                    Accessible.description: "Удаляет все записи истории этого приложения после повторного подтверждения"
                    Accessible.onPressAction: {
                        if (root.historyGroupDeleteConfirmationPending === String(section)) {
                            root.forgetNotificationHistoryGroupCollapse(String(section))
                            root.historyGroupDeleteRequested(String(section))
                            root.historyGroupDeleteConfirmationPending = ""
                        } else {
                            root.historyGroupDeleteConfirmationPending = String(section)
                            root.historyClearConfirmationPending = false
                        }
                    }
                    color: historyGroupDeleteMouse.containsMouse || activeFocus ? Config.accent : Config.settingsBackground
                    border.color: root.historyGroupDeleteConfirmationPending === String(section) ? Config.accent : Config.settingsBorder
                    border.width: activeFocus ? 2 : (Config.buttonBordersEnabled ? (root.historyGroupDeleteConfirmationPending === String(section) ? 2 : 1) : 0)
                    Text {
                        anchors.centerIn: parent
                        text: root.historyGroupDeleteConfirmationPending === String(section) ? "Точно?" : "×"
                        color: historyGroupDeleteMouse.containsMouse || historyGroupDeleteButton.activeFocus ? Config.black : Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(root.historyGroupDeleteConfirmationPending === String(section) ? 9 : 17)
                        font.bold: root.historyGroupDeleteConfirmationPending === String(section)
                    }
                    MouseArea {
                        id: historyGroupDeleteMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.historyGroupDeleteConfirmationPending === String(section)) {
                                root.forgetNotificationHistoryGroupCollapse(String(section))
                                root.historyGroupDeleteRequested(String(section))
                                root.historyGroupDeleteConfirmationPending = ""
                            } else {
                                root.historyGroupDeleteConfirmationPending = String(section)
                                root.historyClearConfirmationPending = false
                            }
                        }
                    }
                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            event.accepted = true
                            if (root.historyGroupDeleteConfirmationPending === String(section)) {
                                root.forgetNotificationHistoryGroupCollapse(String(section))
                                root.historyGroupDeleteRequested(String(section))
                                root.historyGroupDeleteConfirmationPending = ""
                            } else {
                                root.historyGroupDeleteConfirmationPending = String(section)
                                root.historyClearConfirmationPending = false
                            }
                        }
                        if (event.key === Qt.Key_Escape) root.historyGroupDeleteConfirmationPending = ""
                    }
                    SettingsPrimitives.SettingsToolTip {
                        parent: historyGroupDeleteButton
                        visible: historyGroupDeleteMouse.containsMouse || historyGroupDeleteButton.activeFocus
                        text: root.historyGroupDeleteConfirmationPending === String(section)
                            ? "Удалить всю историю этой группы? Нажмите ещё раз для подтверждения"
                            : (root.notificationHistorySearchText.trim().length > 0 || root.notificationHistorySelectedApps.length > 0
                                ? "Удалить всю историю приложения, включая записи вне текущих фильтров"
                                : "Удалить всю историю этого приложения")
                    }
                }
            }
            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    var nextContentY = DashboardCards.wheelScrollPosition(
                        dashboardHistoryList.contentY,
                        dashboardHistoryList.contentHeight,
                        dashboardHistoryList.height,
                        event.pixelDelta.y,
                        event.angleDelta.y
                    )
                    if (nextContentY === null) return
                    dashboardHistoryList.contentY = nextContentY
                    event.accepted = true
                }
            }
            delegate: Item {
                required property var modelData
                readonly property bool groupCollapsed: root.isNotificationHistoryGroupCollapsed(String(modelData.appGroup || ""))
                width: dashboardHistoryList.width
                height: groupCollapsed ? 0 : historyEntryCard.height + 7
                clip: true
                opacity: groupCollapsed ? 0 : 1
                Behavior on height {
                    NumberAnimation { duration: Config.animationDuration(160, "size"); easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    NumberAnimation { duration: Config.animationDuration(130, "appearance"); easing.type: Easing.OutCubic }
                }
                Rectangle {
                    id: historyEntryCard
                    width: parent.width
                    height: historyEntryText.implicitHeight + 20
                    radius: Config.scaledCornerRadius(8)
                    color: Config.settingsBackground
                    border.width: Config.cardBordersEnabled ? (modelData.unread === true ? 2 : 1) : 0
                    border.color: modelData.unread === true ? Config.accent : Config.settingsBorder
                    Column {
                    id: historyEntryText
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4
                    Row {
                        width: parent.width
                        spacing: 6
                        Text {
                            width: Math.max(0, parent.width - historyEntryTime.implicitWidth - historyEntryDeleteButton.width - 12)
                            text: String(modelData.appName || modelData.desktopEntry || "Приложение") + (modelData.unread === true ? "  ·  новое" : "")
                            color: Config.accent
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(10)
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            id: historyEntryTime
                            text: Qt.formatDateTime(new Date(Number(modelData.receivedAt) || 0), "dd.MM.yyyy HH:mm")
                            color: Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(9)
                        }
                        Rectangle {
                            id: historyEntryDeleteButton
                            width: 24
                            height: 24
                            radius: Config.scaledCornerRadius(6)
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: "Удалить уведомление: " + String(modelData.summary || "без заголовка")
                            Accessible.onPressAction: root.historyEntryDeleteRequested(String(modelData.id || ""))
                            color: historyEntryDeleteMouse.containsMouse || activeFocus ? Config.accent : "transparent"
                            border.color: historyEntryDeleteMouse.containsMouse || activeFocus ? Config.accent : Config.settingsBorder
                            border.width: historyEntryDeleteButton.activeFocus ? 2 : (Config.buttonBordersEnabled ? 1 : 0)
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: historyEntryDeleteMouse.containsMouse || historyEntryDeleteButton.activeFocus ? Config.black : Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(17)
                            }
                            MouseArea {
                                id: historyEntryDeleteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.historyEntryDeleteRequested(String(modelData.id || ""))
                            }
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                                    event.accepted = true
                                    root.historyEntryDeleteRequested(String(modelData.id || ""))
                                }
                            }
                            SettingsPrimitives.SettingsToolTip {
                                parent: historyEntryDeleteButton
                                visible: historyEntryDeleteMouse.containsMouse || historyEntryDeleteButton.activeFocus
                                text: "Удалить уведомление"
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        text: String(modelData.summary || "(без заголовка)")
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(12)
                        font.bold: true
                        wrapMode: Text.Wrap
                    }
                    Text {
                        visible: String(modelData.body || "").length > 0
                        width: parent.width
                        text: String(modelData.body || "")
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(10)
                        wrapMode: Text.Wrap
                        maximumLineCount: 5
                        elide: Text.ElideRight
                    }
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: root.filteredNotificationHistoryModel.length === 0
                text: root.notificationHistorySearchText.trim().length > 0
                    ? "Ничего не найдено"
                    : (root.notificationHistorySelectedApps.length > 0
                        ? "Нет уведомлений для выбранных приложений"
                        : "История пока пуста")
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.uiFontSize(12)
            }
        }
        Text {
            Layout.fillWidth: true
            text: "‹ Назад к обзору · Esc"
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.uiFontSize(9)
        }
    }


    // One shared action cluster is anchored to the drawer itself, not either
    // page's content RowLayout. This keeps the controls pinned to the same
    // top-right corner even when the overview header is crowded or narrow.
    RowLayout {
        id: dashboardHeaderActions
        z: 3
        anchors.top: drawer.top
        anchors.right: drawer.right
        anchors.topMargin: 18
        anchors.rightMargin: 18
        width: implicitWidth
        height: 36
        spacing: 4
        visible: root.open || root.keepWindowDuringClose
        enabled: root.open

        Rectangle {
            id: settingsButton
            readonly property bool navigationCard: false
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            Layout.alignment: Qt.AlignVCenter
            radius: Config.scaledCornerRadius(9)
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Открыть настройки"
            Accessible.description: "Открывает общие настройки Quickshell Widgets"
            Accessible.onPressAction: {
                root.closeRequested()
                root.settingsRequested()
            }
            SettingsPrimitives.SettingsToolTip {
                parent: settingsButton
                visible: settingsMouse.containsMouse
                text: "Настройки"
                delay: 400
            }
            Component.onCompleted: root.registerNavigationTarget(settingsButton)
            Component.onDestruction: root.unregisterNavigationTarget(settingsButton)
            onActiveFocusChanged: {
                if (activeFocus)
                    root.setNavigationTargetFocused(settingsButton)
                else
                    root.releaseNavigationTargetFocus(settingsButton)
            }
            color: settingsMouse.pressed
                   ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.16)
                   : (activeFocus ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.12) : "transparent")
            border.width: activeFocus ? 2 : 0
            border.color: Config.accent
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    event.accepted = true
                    root.closeRequested()
                    root.settingsRequested()
                }
            }
            Behavior on color {
                ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
            }
            Behavior on border.color {
                ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
            }
            Behavior on border.width {
                NumberAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance"); easing.type: Easing.OutCubic }
            }
            Text {
                anchors.centerIn: parent
                text: "󰒓"
                color: settingsButton.activeFocus || settingsMouse.containsMouse ? Config.accent : Config.textMuted
                font.family: "Symbols Nerd Font Mono"
                font.pixelSize: Config.uiFontSize(16)
            }
            MouseArea {
                id: settingsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.keyboardNavigationActive = false
                    root.closeRequested()
                    root.settingsRequested()
                }
            }
        }

        Rectangle {
            id: historyBackButton
            // The Back action is inserted between Settings and the permanent
            // Dashboard close action. Animate its layout slot so the X stays
            // anchored at the same top-right position in both views.
            property real animatedSlotWidth: root.historyViewActive ? 36 : 0
            visible: root.historyViewActive || animatedSlotWidth > 0.5
            enabled: root.historyViewActive
            clip: true
            readonly property bool navigationCard: false
            Layout.preferredWidth: animatedSlotWidth
            Layout.preferredHeight: 36
            Layout.alignment: Qt.AlignVCenter
            radius: Config.scaledCornerRadius(9)
            activeFocusOnTab: root.historyViewActive
            Accessible.role: Accessible.Button
            Accessible.name: "Назад к обзору Dashboard"
            Accessible.description: "Возвращает из истории уведомлений к обзору Dashboard"
            Accessible.onPressAction: {
                root.historyViewActive = false
                root.historyClearConfirmationPending = false
                root.historyGroupDeleteConfirmationPending = ""
            }
            SettingsPrimitives.SettingsToolTip {
                parent: historyBackButton
                visible: historyBackMouse.containsMouse
                text: "Назад"
                delay: 400
            }
            Component.onCompleted: root.registerNavigationTarget(historyBackButton)
            Component.onDestruction: root.unregisterNavigationTarget(historyBackButton)
            onActiveFocusChanged: {
                if (activeFocus)
                    root.setNavigationTargetFocused(historyBackButton)
                else
                    root.releaseNavigationTargetFocus(historyBackButton)
            }
            color: historyBackMouse.pressed
                   ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.16)
                   : (activeFocus ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.12) : "transparent")
            border.width: activeFocus ? 2 : 0
            border.color: Config.accent
            Behavior on animatedSlotWidth {
                NumberAnimation { duration: Config.animationDuration(180, "appearance"); easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: Config.animationDuration(150, "appearance"); easing.type: Easing.OutCubic }
            }
            opacity: root.historyViewActive ? 1 : 0
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    event.accepted = true
                    root.historyViewActive = false
                    root.historyClearConfirmationPending = false
                    root.historyGroupDeleteConfirmationPending = ""
                }
            }
            Behavior on color {
                ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
            }
            Behavior on border.color {
                ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
            }
            Behavior on border.width {
                NumberAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance"); easing.type: Easing.OutCubic }
            }
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -2
                text: "‹"
                color: historyBackButton.activeFocus || historyBackMouse.containsMouse ? Config.accent : Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.uiFontSize(24)
            }
            MouseArea {
                id: historyBackMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.historyViewActive = false
                    root.historyClearConfirmationPending = false
                    root.historyGroupDeleteConfirmationPending = ""
                }
            }
        }

        Rectangle {
            id: closeButton
            // A real 36 px target keeps the visible control, mouse hit area
            // and spatial-navigation bounds aligned with one another.
            // Keep the close control in the same spatial navigation graph as the header and cards.
            readonly property bool navigationCard: false
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            Layout.alignment: Qt.AlignVCenter
            radius: Config.scaledCornerRadius(9)
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Закрыть Dashboard"
            Accessible.description: "Закрывает панель Dashboard"
            Accessible.onPressAction: root.closeRequested()
            Component.onCompleted: root.registerNavigationTarget(closeButton)
            Component.onDestruction: root.unregisterNavigationTarget(closeButton)
            onActiveFocusChanged: {
                if (activeFocus)
                    root.setNavigationTargetFocused(closeButton)
                else
                    root.releaseNavigationTargetFocus(closeButton)
            }
            color: closeMouse.pressed
                   ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.16)
                   : (activeFocus ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.12) : "transparent")
            border.width: activeFocus ? 2 : 0
            border.color: Config.accent
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    event.accepted = true
                    root.closeRequested()
                }
            }
            Behavior on color {
                ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
            }
            Behavior on border.color {
                ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
            }
            Behavior on border.width {
                NumberAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance"); easing.type: Easing.OutCubic }
            }
            Text {
                anchors.centerIn: parent
                text: "×"
                color: closeButton.activeFocus || closeMouse.containsMouse ? Config.accent : Config.textMuted
                font.pixelSize: Config.uiFontSize(26)
                font.bold: closeButton.activeFocus
            }
            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    closeButton.forceActiveFocus()
                    root.closeRequested()
                }
            }
        }
    }

    component UsageMeter: ColumnLayout {
        id: usageMeter
        property string label: ""
        property int value: -1
        property bool dense: false
        spacing: dense ? 2 : 3

        RowLayout {
            Layout.fillWidth: true
            Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                text: usageMeter.label
                color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (usageMeter.dense ? 9 / 10 : 1))))
                transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
            }
            Item { Layout.fillWidth: true }
            Primitives.StyledText {
                       styleId: "dashboardCardMetricFont"
                text: usageMeter.value >= 0 ? usageMeter.value + "%" : "—"
                color: Config.dashboardCardMetricColor.trim() !== "" ? Config.dashboardCardMetricColor : Config.text
                font.family: Config.dashboardCardMetricFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMetricFont) : Config.settingsFontFamily
                font.pixelSize: Config.uiFontSize(Math.max(5, Math.min(48, Math.round(Config.dashboardCardMetricFontSize * (usageMeter.dense ? 9 / 17 : 10 / 17)))))
                transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }
                font.bold: true
            }
        }

        Rectangle {
            id: meterTrack
            Layout.fillWidth: true
            height: usageMeter.dense ? 5 : 6
            radius: 3
            color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.34)

            Rectangle {
                width: usageMeter.value >= 0
                       ? meterTrack.width * Math.max(0, Math.min(100, usageMeter.value)) / 100
                       : 0
                height: parent.height
                radius: parent.radius
                color: Config.accent
            }
        }
    }

    component CardEditAction: Rectangle {
        id: editAction
        property string label: ""
        property string accessibleName: ""
        property string accessibleDescription: ""
        signal activated()
        readonly property bool navigationCard: false
        visible: root.cardEditMode
        radius: Config.scaledCornerRadius(6)
        color: editActionMouse.pressed
               ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.24)
               : (activeFocus || editActionMouse.containsMouse
                  ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.14)
                  : "transparent")
        border.width: activeFocus || (Config.buttonBordersEnabled && editActionMouse.containsMouse) ? 1 : 0
        border.color: Config.accent
        activeFocusOnTab: visible && enabled
        Accessible.role: Accessible.Button
        Accessible.name: accessibleName !== "" ? accessibleName : label
        Accessible.description: accessibleDescription
        Accessible.onPressAction: editAction.activated()
        Component.onCompleted: root.registerNavigationTarget(editAction)
        Component.onDestruction: root.unregisterNavigationTarget(editAction)
        onActiveFocusChanged: {
            if (activeFocus)
                root.setNavigationTargetFocused(editAction)
            else
                root.releaseNavigationTargetFocus(editAction)
        }
        Text {
            id: labelText
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            text: editAction.label
            color: activeFocus || editActionMouse.containsMouse ? Config.accent : Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.uiFontSize(9)
            font.bold: activeFocus || editActionMouse.containsMouse
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                event.accepted = true
                editAction.activated()
            }
        }
        MouseArea {
            id: editActionMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.keyboardNavigationActive = false
                editAction.forceActiveFocus()
                editAction.activated()
            }
        }
    }

    component CardDragHandle: Rectangle {
        id: dragHandle
        property string cardId: ""
        property string cardLabel: ""
        readonly property bool navigationCard: false
        readonly property bool keyboardReorderHandle: true
        visible: root.cardEditMode
        width: 28
        height: 24
        radius: Config.scaledCornerRadius(6)
        color: dragHandleHover.hovered || dragHandler.active || root.keyboardReorderCardId === dragHandle.cardId
               ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.16)
               : "transparent"
        border.width: dragHandler.active || activeFocus || root.keyboardReorderCardId === dragHandle.cardId ? 1 : 0
        border.color: Config.accent
        activeFocusOnTab: visible && enabled
        Accessible.role: Accessible.Button
        Accessible.name: root.keyboardReorderCardId === dragHandle.cardId
            ? "Завершить перемещение карточки " + cardLabel
            : "Переместить карточку " + cardLabel
        Accessible.description: root.keyboardReorderCardId === dragHandle.cardId
            ? "Режим перемещения включён. Используйте стрелки влево и вверх, чтобы переместить карточку раньше, вправо и вниз — позже. Enter или Escape завершает режим."
            : "Нажмите Enter или активируйте элемент скринридером, затем перемещайте карточку стрелками."
        Accessible.onPressAction: root.toggleDashboardCardKeyboardReorder(dragHandle.cardId, dragHandle)
        Component.onCompleted: {
            root.registerNavigationTarget(dragHandle)
            if (root.keyboardReorderCardId === dragHandle.cardId) {
                Qt.callLater(function() {
                    if (root.keyboardReorderCardId === dragHandle.cardId && dragHandle.visible)
                        root.focusNavigationTarget(dragHandle)
                })
            }
        }
        Component.onDestruction: root.unregisterNavigationTarget(dragHandle)
        onActiveFocusChanged: {
            if (activeFocus)
                root.setNavigationTargetFocused(dragHandle)
            else
                root.releaseNavigationTargetFocus(dragHandle)
        }
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                event.accepted = true
                root.toggleDashboardCardKeyboardReorder(dragHandle.cardId, dragHandle)
            } else if (event.key === Qt.Key_Escape && root.keyboardReorderCardId === dragHandle.cardId) {
                event.accepted = true
                root.keyboardReorderCardId = ""
            } else if (root.keyboardReorderCardId === dragHandle.cardId
                    && (event.key === Qt.Key_Left || event.key === Qt.Key_Up
                        || event.key === Qt.Key_Right || event.key === Qt.Key_Down)) {
                event.accepted = true
                root.moveDashboardCardByKeyboard(dragHandle.cardId,
                    event.key === Qt.Key_Left || event.key === Qt.Key_Up ? -1 : 1)
            }
        }
        Text {
            anchors.centerIn: parent
            text: "⠿"
            color: dragHandle.activeFocus || dragHandler.active || dragHandleHover.hovered
                || root.keyboardReorderCardId === dragHandle.cardId ? Config.accent : Config.textMuted
            font.pixelSize: Config.uiFontSize(17)
        }
        HoverHandler { id: dragHandleHover; enabled: root.cardEditMode }
        DragHandler {
            id: dragHandler
            target: null
            enabled: root.cardEditMode && root.open
            onActiveChanged: {
                root.keyboardNavigationActive = false
                if (active) {
                    root.keyboardReorderCardId = ""
                    root.beginDashboardCardDrag(dragHandle.cardId, centroid.scenePosition.x, centroid.scenePosition.y)
                } else {
                    root.finishDashboardCardDrag(dragHandle.cardId)
                }
            }
            onCentroidChanged: {
                if (active)
                    root.updateDashboardCardDrag(dragHandle.cardId, centroid.scenePosition.x, centroid.scenePosition.y)
            }
            onActiveTranslationChanged: {
                if (active)
                    root.updateDashboardCardDrag(dragHandle.cardId, centroid.scenePosition.x, centroid.scenePosition.y)
            }
        }
    }

    component InfoCard: Rectangle {
        id: infoCard
        readonly property bool navigationCard: true
        property string cardId: ""
        onCardIdChanged: root.scheduleDashboardLayoutSync()
        property bool wideLead: false
        property bool expanded: false
        readonly property bool narrow: width < DashboardCards.NARROW_CARD_WIDTH
        property string title: ""
        property string symbol: ""
        property string primaryText: ""
        property string secondaryText: ""
        property string footerText: ""
        property int primaryValue: -1
        property int secondaryValue: -1
        property int cpuCoreCount: 0
        property int cpuCorePeak: -1
        property string cpuCorePeakId: ""
        property string ramCapacityText: ""
        property string ramCapacityAccessibleText: ""
        property string swapCapacityText: ""
        property string swapCapacityAccessibleText: ""
        property string cpuLoadAverageText: ""
        property string cpuLoadAverageAccessibleText: ""
        property string topResourceAppText: ""
        property string topResourceAppLabel: ""
        property string topResourceAppName: ""
        property string topResourceAppProcessCount: ""
        property string topResourceAppValue: ""
        property string topResourceAppAccessibleText: ""
        property string systemUptimeAccessibleText: ""
        property string detailPrimaryText: ""
        property string detailSecondaryText: ""
        property string networkConnectionText: ""
        readonly property string networkConnectionHeading: {
            var separator = networkConnectionText.indexOf(" · ")
            return separator >= 0 ? networkConnectionText.slice(0, separator) : networkConnectionText
        }
        readonly property string networkConnectionDetails: {
            var separator = networkConnectionText.indexOf(" · ")
            return separator >= 0 ? networkConnectionText.slice(separator + 3) : ""
        }
        property string networkConnectionAccessibleText: ""
        property string tertiaryText: ""
        property string tertiaryLabel: ""
        property string mediaImageSource: ""
        property string mediaPlaybackState: "unknown"
        property int mediaProgressPercent: -1
        property string mediaRemainingTime: ""
        property string weatherIconCode: ""
        property string weatherIconDescription: ""
        property string weatherDataSource: ""
        property string comfortText: ""
        property string windText: ""
        property string windDirection: ""
        property string windDirectionName: ""
        property string pressureText: ""
        readonly property string todayTimeText: root.clock ? root.clock.time : Qt.formatTime(new Date(), "HH:mm:ss")
        readonly property string todayDateText: root.clock
            ? root.clock.weekday + " · " + root.clock.dateText
            : Qt.formatDate(new Date(), "dddd · dd.MM.yyyy")
        readonly property string todayNoteText: CalendarNotes.loaded ? String(CalendarNotes.todayNote || "") : ""
        readonly property string tomorrowNoteText: CalendarNotes.loaded ? String(CalendarNotes.tomorrowNote || "") : ""
        readonly property bool hasTodayNote: todayNoteText.trim() !== ""
        readonly property bool hasTomorrowNote: tomorrowNoteText.trim() !== ""
        readonly property bool hasAnyCalendarNotes: hasTodayNote || hasTomorrowNote
        radius: Config.scaledCornerRadius(Config.frameRadius + 1)
        activeFocusOnTab: true
        Accessible.role: Accessible.Grouping
        Accessible.name: infoCard.title
        function accessibleDetails() {
            var details = []

            if (infoCard.cardId === "today") {
                details.push("Текущее время " + infoCard.todayTimeText)
                details.push("Дата " + infoCard.todayDateText)
                if (infoCard.todayNoteText.trim() !== "")
                    details.push("Заметка на сегодня: " + infoCard.todayNoteText.replace(/\s+/g, " ").trim())
                if (infoCard.tomorrowNoteText.trim() !== "")
                    details.push("Заметка на завтра: " + infoCard.tomorrowNoteText.replace(/\s+/g, " ").trim())
            } else if (infoCard.cardId === "system") {
                if (!Settings.cpu) {
                    details.push("Модуль CPU и RAM выключен")
                } else {
                    details.push(infoCard.primaryValue >= 0
                        ? "Загрузка процессора " + infoCard.primaryValue + " процентов"
                        : "Данные о загрузке процессора пока недоступны")
                    details.push(infoCard.secondaryValue >= 0
                        ? "Использование оперативной памяти " + infoCard.secondaryValue + " процентов"
                        : "Данные об использовании оперативной памяти пока недоступны")
                    if ((infoCard.expanded || infoCard.wideLead) && infoCard.ramCapacityAccessibleText !== "")
                        details.push(infoCard.ramCapacityAccessibleText)
                    if ((infoCard.expanded || infoCard.wideLead) && infoCard.cpuCoreCount > 0) {
                        details.push("Количество логических CPU " + infoCard.cpuCoreCount)
                        if (infoCard.cpuCorePeak >= 0)
                            details.push(infoCard.cpuCorePeakId !== ""
                                ? "Максимальная загрузка логического процессора " + infoCard.cpuCorePeakId + ": " + infoCard.cpuCorePeak + " процентов"
                                : "Максимальная загрузка наиболее загруженного логического процессора: " + infoCard.cpuCorePeak + " процентов")
                    }
                    if ((infoCard.expanded || infoCard.wideLead) && infoCard.swapCapacityAccessibleText !== "")
                        details.push(infoCard.swapCapacityAccessibleText)
                    if ((infoCard.expanded || infoCard.wideLead) && infoCard.cpuLoadAverageAccessibleText !== "")
                        details.push(infoCard.cpuLoadAverageAccessibleText)
                    if ((infoCard.expanded || infoCard.wideLead) && infoCard.topResourceAppAccessibleText !== "")
                        details.push(infoCard.topResourceAppAccessibleText)
                    if (infoCard.systemUptimeAccessibleText !== "")
                        details.push(infoCard.systemUptimeAccessibleText)
                }
            } else if (infoCard.cardId === "network") {
                if (!Settings.networkStat) {
                    details.push("Статистика сети выключена")
                } else {
                    var downloadRate = String(infoCard.primaryText || "").replace("↓", "").trim()
                    var uploadRate = String(infoCard.secondaryText || "").replace("↑", "").trim()
                    details.push(downloadRate !== "" && downloadRate !== "—"
                        ? "Скорость загрузки " + downloadRate
                        : "Скорость загрузки пока недоступна")
                    details.push(uploadRate !== "" && uploadRate !== "—"
                        ? "Скорость отдачи " + uploadRate
                        : "Скорость отдачи пока недоступна")
                    if (infoCard.expanded || infoCard.wideLead) {
                        if (infoCard.networkConnectionAccessibleText !== "")
                            details.push(infoCard.networkConnectionAccessibleText)
                        var downloadedTotal = String(infoCard.detailPrimaryText || "").trim()
                        var uploadedTotal = String(infoCard.detailSecondaryText || "").trim()
                        details.push(downloadedTotal !== "" && downloadedTotal !== "—"
                            ? "Загружено всего " + downloadedTotal
                            : "Общий объём загрузки пока недоступен")
                        details.push(uploadedTotal !== "" && uploadedTotal !== "—"
                            ? "Отправлено всего " + uploadedTotal
                            : "Общий объём отдачи пока недоступен")
                    }
                }
            } else if (infoCard.cardId === "weather") {
                if (!Settings.weatherNow) {
                    details.push("Модуль погоды выключен")
                } else {
                    var temperature = String(infoCard.primaryText || "").trim()
                    var conditions = String(infoCard.secondaryText || "").trim()
                    details.push(temperature !== "" && temperature !== "—"
                        ? "Температура " + temperature
                        : "Текущая температура пока недоступна")
                    if (conditions !== "" && conditions !== "—")
                        details.push("Погодные условия " + conditions)
                    else
                        details.push("Описание погодных условий пока недоступно")
                    if (infoCard.expanded || infoCard.wideLead) {
                        if (String(infoCard.comfortText || "").trim() !== "")
                            details.push("Ощущается " + infoCard.comfortText)
                        var windSpeed = String(infoCard.windText || "").trim()
                        var windDirectionName = String(infoCard.windDirectionName || "").trim()
                        if (windDirectionName === "штиль")
                            details.push(windSpeed !== "" ? "Штиль, " + windSpeed : "Штиль")
                        else if (windDirectionName !== "" && windSpeed !== "")
                            details.push("Ветер " + windDirectionName + ", " + windSpeed)
                        else if (windDirectionName !== "")
                            details.push("Направление ветра " + windDirectionName)
                        else if (windSpeed !== "")
                            details.push("Скорость ветра " + windSpeed)
                        var pressure = String(infoCard.pressureText || "").trim()
                        if (pressure !== "")
                            details.push("Атмосферное давление " + pressure + " миллиметров ртутного столба")
                    }
                }
            } else if (infoCard.cardId === "media") {
                if (!Settings.player) {
                    details.push("Модуль Player выключен")
                } else {
                    var trackTitle = String(infoCard.primaryText || "").trim()
                    var trackArtist = String(infoCard.secondaryText || "").trim()
                    var backendLabel = root.mediaBackendLabel()
                    if (trackTitle === "" || trackTitle === "Ничего не воспроизводится") {
                        details.push("Сейчас ничего не воспроизводится")
                    } else if (trackTitle === "Название недоступно") {
                        if (root.mediaPlaybackState === "paused")
                            details.push("Воспроизведение приостановлено, название трека недоступно")
                        else if (root.mediaPlaybackState === "playing")
                            details.push("Воспроизводится трек без доступного названия")
                        else {
                            details.push("Название текущего трека недоступно")
                            details.push("Источник не сообщает состояние воспроизведения")
                        }
                    } else if (root.mediaPlaybackState === "paused") {
                        details.push("На паузе " + trackTitle)
                    } else if (root.mediaPlaybackState === "playing") {
                        details.push("Сейчас воспроизводится " + trackTitle)
                    } else {
                        details.push("Текущий трек " + trackTitle)
                        details.push("Источник не сообщает состояние воспроизведения")
                    }
                    if (trackArtist !== "")
                        details.push("Исполнитель " + trackArtist)
                    if (backendLabel !== "")
                        details.push("Источник воспроизведения " + backendLabel)
                    if ((infoCard.expanded || infoCard.wideLead) && infoCard.mediaProgressPercent >= 0) {
                        details.push("Позиция воспроизведения " + infoCard.mediaProgressPercent + " процентов")
                        if (infoCard.mediaRemainingTime !== "")
                            details.push("Осталось " + infoCard.mediaRemainingTime)
                    }
                    if ((infoCard.expanded || infoCard.wideLead) && String(infoCard.tertiaryText || "").trim() !== "") {
                        var detailLabel = String(infoCard.tertiaryLabel || "Дополнительные данные").trim()
                        details.push(detailLabel + " " + String(infoCard.tertiaryText).trim())
                    }
                }
            }

            var footer = String(infoCard.footerText || "").replace(/<[^>]*>/g, "").trim()
            var announceFooter = (infoCard.cardId === "system" && Settings.cpu
                                  && infoCard.systemUptimeAccessibleText === "")
                || (infoCard.cardId === "network" && Settings.networkStat)
                || (infoCard.cardId === "weather" && Settings.weatherNow)
            if (announceFooter && footer !== "" && details.indexOf(footer) < 0)
                details.push(footer)
            details.push("Карточка предназначена для просмотра. Состав и размер карточек меняются в режиме «Изменить», остальные настройки доступны через общие Settings.")
            return details.join(". ")
        }
        Accessible.description: infoCard.accessibleDetails()
        Component.onCompleted: {
            root.registerNavigationTarget(infoCard)
            if (root.pendingDashboardCardAppearanceId === infoCard.cardId) {
                Qt.callLater(function() {
                    if (root.pendingDashboardCardAppearanceId === infoCard.cardId)
                        root.pendingDashboardCardAppearanceId = ""
                })
            }
        }
        Component.onDestruction: root.unregisterNavigationTarget(infoCard)
        onActiveFocusChanged: {
            if (activeFocus)
                root.setNavigationTargetFocused(infoCard)
            else
                root.releaseNavigationTargetFocus(infoCard)
        }
        onEnabledChanged: {
            if (!enabled)
                root.invalidateNavigationTarget(infoCard)
        }
        onVisibleChanged: {
            if (!visible)
                root.invalidateNavigationTarget(infoCard)
        }
        // Pointer focus is intentionally not shown as a persistent card
        // selection. The accent focus treatment is reserved for keyboard navigation.
        readonly property bool pendingRemoval: root.pendingDashboardCardRemovalId === infoCard.cardId
        readonly property bool pendingAppearance: root.pendingDashboardCardAppearanceId === infoCard.cardId
        opacity: infoCard.pendingRemoval ? 0
                 : (root.draggingCardId === infoCard.cardId ? 0.62 : (infoCard.pendingAppearance ? 0 : 1))
        scale: infoCard.pendingRemoval ? 0.96 : (infoCard.pendingAppearance ? 0.97 : 1)
        Behavior on scale {
            NumberAnimation { duration: Config.animationDuration(180, "appearance"); easing.type: Easing.OutCubic }
        }
        Behavior on x {
            enabled: root.cardEditMode
            NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic }
        }
        Behavior on y {
            enabled: root.cardEditMode
            NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: Config.animationDuration(140, "appearance"); easing.type: Easing.OutCubic }
        }
        color: root.keyboardNavigationActive && infoCard.activeFocus
               ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, DashboardCards.CARD_FOCUS_SURFACE_ALPHA)
               : (cardHover.hovered
                  ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, DashboardCards.CARD_HOVER_SURFACE_ALPHA)
                  : "transparent")
        border.color: root.cardDropTargetId === infoCard.cardId || (root.keyboardNavigationActive && infoCard.activeFocus)
                      ? Config.accent
                      : (cardHover.hovered
                         ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, DashboardCards.CARD_HOVER_BORDER_ALPHA)
                         : Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.52))
        border.width: root.cardDropTargetId === infoCard.cardId ? 3
                       : (root.keyboardNavigationActive && infoCard.activeFocus
                         ? Math.max(DashboardCards.CARD_FOCUS_BORDER_WIDTH, Config.frameBorderWidth + 1) : (Config.cardBordersEnabled ? 1 : 0))
        Behavior on color {
            ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
        }
        Behavior on border.color {
            ColorAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance") }
        }
        Behavior on border.width {
            NumberAnimation { duration: Config.animationDuration(DashboardCards.CARD_HOVER_DURATION, "appearance"); easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: infoCard.cardId === "today" && infoCard.wideLead
                ? 6
                : (infoCard.wideLead ? DashboardCards.WIDE_LEAD_CARD_PADDING : DashboardCards.CARD_PADDING)
            spacing: DashboardCards.CARD_SECTION_GAP

            // A consistent icon badge creates a clear first level in the card
            // hierarchy without assigning a different visual language per module.
            RowLayout {
                Layout.fillWidth: true
                spacing: DashboardCards.CARD_HEADER_GAP

                Rectangle {
                    Layout.preferredWidth: DashboardCards.CARD_BADGE_SIZE
                    Layout.preferredHeight: DashboardCards.CARD_BADGE_SIZE
                    radius: Config.scaledCornerRadius(8)
                    color: Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.13)
                    border.width: 1
                    border.color: Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.24)

                    Text {
                        anchors.centerIn: parent
                        text: infoCard.symbol
                        color: Config.accent
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(13)
                    }
                }

                Primitives.StyledText {
                       styleId: "dashboardCardTitleFont"
                    text: infoCard.title
                    color: Config.dashboardCardTitleColor.trim() !== "" ? Config.dashboardCardTitleColor : Config.text
                    font.family: Config.dashboardCardTitleFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardTitleFont) : Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(Config.dashboardCardTitleFontSize)
                    font.bold: true
                    transform: Translate { x: Config.dashboardCardTitleX; y: Config.dashboardCardTitleY }
                }

                Item { Layout.fillWidth: true }

                Primitives.HoverButtonSurface {
                    id: mediaSourceButton
                    readonly property bool navigationCard: false
                    visible: infoCard.cardId === "media" && root.mediaSourceSwitchSupported
                             && !root.cardEditMode
                    enabled: visible && root.open && !root.layoutEditMode
                    Layout.preferredWidth: root.mediaAlternativePlayerCount === 1
                        ? Math.max(58, Math.min(132, mediaSourceButtonLabel.implicitWidth + 16)) : 28
                    Layout.minimumWidth: root.mediaAlternativePlayerCount === 1 ? 58 : 28
                    Layout.maximumWidth: root.mediaAlternativePlayerCount === 1 ? 132 : 28
                    Layout.preferredHeight: 28
                    Layout.minimumHeight: 28
                    Layout.maximumHeight: 28
                    Layout.alignment: Qt.AlignVCenter
                    cornerRadius: 7
                    activeFocusOnTab: visible && enabled
                    interactionEnabled: enabled
                    cursorShape: Qt.PointingHandCursor
                    backgroundColor: activeFocus
                        ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.10)
                        : "transparent"
                    hoverBackgroundEnabled: true
                    hoverBackgroundColor: Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.08)
                    borderWidth: 0
                    hoverBorderEnabled: false
                    toolTipText: root.mediaSourceSwitchActionName
                    Accessible.role: Accessible.Button
                    Accessible.name: root.mediaSourceSwitchActionName
                    Accessible.description: root.mediaAlternativePlayerCount === 1
                        ? "Переключает на единственный другой активный плеер"
                        : "Показывает компактный список других активных плееров"
                    Accessible.onPressAction: root.activateDashboardMediaSourceControl()
                    toolTipDelay: 400
                    Component.onCompleted: root.registerNavigationTarget(mediaSourceButton)
                    Component.onDestruction: root.unregisterNavigationTarget(mediaSourceButton)
                    onActiveFocusChanged: {
                        if (activeFocus)
                            root.setNavigationTargetFocused(mediaSourceButton)
                        else
                            root.releaseNavigationTargetFocus(mediaSourceButton)
                    }
                    onVisibleChanged: {
                        if (!visible) {
                            root.invalidateNavigationTarget(mediaSourceButton)
                            root.mediaSourcePickerExpanded = false
                        }
                    }
                    onEnabledChanged: {
                        if (!enabled)
                            root.invalidateNavigationTarget(mediaSourceButton)
                    }
                    Text {
                        id: mediaSourceButtonLabel
                        anchors.fill: parent
                        anchors.leftMargin: 5
                        anchors.rightMargin: 5
                        text: root.mediaAlternativePlayerCount === 1
                            ? root.mediaBackendLabelFor(root.mediaAlternativePlayers[0].player) : "⇄"
                        color: mediaSourceButton.activeFocus || mediaSourceButton.hovered
                            ? Config.accent : Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(root.mediaAlternativePlayerCount === 1 ? 10 : 16)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                || event.key === Qt.Key_Space) {
                            event.accepted = true
                            root.activateDashboardMediaSourceControl()
                        }
                    }
                    onClicked: {
                        root.keyboardNavigationActive = false
                        root.activateDashboardMediaSourceControl()
                    }
                }

                Primitives.HoverButtonSurface {
                    id: mediaPlaybackButton
                    readonly property bool navigationCard: false
                    visible: infoCard.cardId === "media" && root.mediaPlaybackControlSupported
                             && !root.cardEditMode
                    enabled: visible && root.open && !root.layoutEditMode
                    Layout.preferredWidth: 28
                    Layout.minimumWidth: 28
                    Layout.maximumWidth: 28
                    Layout.preferredHeight: 28
                    Layout.minimumHeight: 28
                    Layout.maximumHeight: 28
                    Layout.alignment: Qt.AlignVCenter
                    cornerRadius: 7
                    activeFocusOnTab: visible && enabled
                    interactionEnabled: enabled
                    cursorShape: Qt.PointingHandCursor
                    backgroundColor: activeFocus
                        ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.10)
                        : "transparent"
                    hoverBackgroundEnabled: true
                    hoverBackgroundColor: Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.08)
                    borderWidth: 0
                    hoverBorderEnabled: false
                    toolTipText: root.mediaPlaybackActionName
                    Accessible.role: Accessible.Button
                    Accessible.name: root.mediaPlaybackActionName
                    Accessible.description: root.mediaPlaybackState === "unknown"
                        ? "Источник не сообщает состояние воспроизведения; кнопка переключает паузу"
                        : (root.mediaPlaybackState === "playing"
                           ? "Приостанавливает текущий трек"
                           : "Возобновляет текущий трек")
                    Accessible.onPressAction: root.toggleDashboardMediaPlayback()
                    toolTipDelay: 400
                    Component.onCompleted: root.registerNavigationTarget(mediaPlaybackButton)
                    Component.onDestruction: root.unregisterNavigationTarget(mediaPlaybackButton)
                    onActiveFocusChanged: {
                        if (activeFocus)
                            root.setNavigationTargetFocused(mediaPlaybackButton)
                        else
                            root.releaseNavigationTargetFocus(mediaPlaybackButton)
                    }
                    onVisibleChanged: {
                        if (!visible)
                            root.invalidateNavigationTarget(mediaPlaybackButton)
                    }
                    onEnabledChanged: {
                        if (!enabled)
                            root.invalidateNavigationTarget(mediaPlaybackButton)
                    }
                    Text {
                        anchors.centerIn: parent
                        text: root.mediaPlaybackActionIcon
                        color: mediaPlaybackButton.activeFocus || mediaPlaybackButton.hovered
                            ? Config.accent : Config.textMuted
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(15)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                || event.key === Qt.Key_Space) {
                            event.accepted = true
                            root.toggleDashboardMediaPlayback()
                        }
                    }
                    onClicked: {
                        root.keyboardNavigationActive = false
                        root.toggleDashboardMediaPlayback()
                    }
                }

                RowLayout {
                    visible: root.cardEditMode
                    spacing: 3

                    CardEditAction {
                        width: infoCard.expanded ? 38 : 42
                        height: 24
                        label: infoCard.expanded ? "Сжать" : "Расш."
                        accessibleName: (infoCard.expanded ? "Сделать компактной карточку " : "Расширить карточку ") + infoCard.title
                        onActivated: root.setDashboardCardSize(infoCard.cardId, infoCard.expanded ? "compact" : "expanded")
                    }

                    CardEditAction {
                        width: 24
                        height: 24
                        label: "×"
                        accessibleName: "Скрыть карточку " + infoCard.title
                        onActivated: root.setDashboardCardEnabled(infoCard.cardId, false)
                    }

                    CardDragHandle {
                        cardId: infoCard.cardId
                        cardLabel: infoCard.title
                    }
                }
            }

            Item {
                id: mediaSourceAlternativesClip
                readonly property bool targetExpanded: infoCard.cardId === "media"
                    && root.mediaSourcePickerExpanded
                    && root.mediaAlternativePlayerCount > 1
                    && !root.cardEditMode
                readonly property real targetHeight: targetExpanded
                    ? mediaSourceAlternativesFlow.implicitHeight : 0
                property real animatedHeight: targetHeight
                Layout.fillWidth: true
                Layout.preferredHeight: animatedHeight
                Layout.minimumHeight: 0
                clip: true
                visible: targetExpanded || animatedHeight > 0.5
                enabled: targetExpanded
                opacity: targetExpanded ? 1 : 0
                Behavior on animatedHeight {
                    NumberAnimation {
                        duration: Config.animationDuration(180, "size")
                        easing.type: Config.easingType()
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: Config.animationDuration(130, "appearance")
                        easing.type: Config.easingType()
                    }
                }

                Flow {
                    id: mediaSourceAlternativesFlow
                    x: 0
                    y: mediaSourceAlternativesClip.targetExpanded ? 0 : -3
                    width: parent.width
                    height: implicitHeight
                    spacing: 5
                    Behavior on y {
                        NumberAnimation {
                            duration: Config.animationDuration(180, "appearance")
                            easing.type: Easing.OutCubic
                        }
                    }
                    // Keep the delegate count stable across metadata refreshes.
                    // The previous JS-array model was replaced on every player poll,
                    // destroying/recreating hover surfaces and causing the pointer
                    // highlight to jump briefly between adjacent choices.
                    Repeater {
                        model: mediaSourceAlternativesClip.targetExpanded
                            || mediaSourceAlternativesClip.animatedHeight > 0.5
                            ? root.mediaAlternativePlayerCount : 0
                        delegate: Primitives.HoverButtonSurface {
                            id: mediaAlternativeButton
                            required property int index
                            readonly property var sourceData: root.mediaAlternativePlayers[index] || ({})
                            property string backendId: String(sourceData.player || "").trim().toLowerCase()
                            property string backendLabel: root.mediaBackendLabelFor(backendId)
                            width: Math.max(58, Math.min(126, mediaAlternativeLabel.implicitWidth + 18))
                            height: 23
                            cornerRadius: 6
                            backgroundColor: "transparent"
                            hoverBackgroundEnabled: true
                            hoverBackgroundColor: Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.10)
                            borderWidth: 1
                            borderColor: Qt.rgba(Config.settingsBorder.r, Config.settingsBorder.g, Config.settingsBorder.b, 0.65)
                            hoverBorderEnabled: true
                            hoverBorderColor: Config.accent
                            interactionEnabled: root.open && !root.layoutEditMode && !root.cardEditMode
                            activeFocusOnTab: true
                            toolTipText: backendLabel
                            Accessible.role: Accessible.Button
                            Accessible.name: "Переключить на " + backendLabel
                            Accessible.onPressAction: root.selectDashboardMediaSource(mediaAlternativeButton.backendId)
                            Text {
                                id: mediaAlternativeLabel
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                text: mediaAlternativeButton.backendLabel
                                color: mediaAlternativeButton.hovered || mediaAlternativeButton.activeFocus
                                    ? Config.accent : Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(10)
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                        || event.key === Qt.Key_Space) {
                                    event.accepted = true
                                    root.selectDashboardMediaSource(mediaAlternativeButton.backendId)
                                }
                            }
                            onClicked: {
                                root.keyboardNavigationActive = false
                                root.selectDashboardMediaSource(backendId)
                            }
                        }
                    }
                }
            }

            Connections {
                target: root.playerSource
                function onDashboardPlayersChanged() {
                    if (root.mediaAlternativePlayerCount <= 1)
                        root.mediaSourcePickerExpanded = false
                }
            }

            // Keep each card's content block on a shared vertical centreline.
            // Matching flexible space above and below the body makes cards with
            // different module-specific content feel aligned without stretching
            // text rows or moving the common header/footer anchors.
            Item {
                Layout.fillHeight: !(infoCard.cardId === "today" && infoCard.wideLead)
                Layout.minimumHeight: 0
                Layout.preferredHeight: 0
            }

            // Every wide-lead Today card uses the same horizontal information
            // hierarchy. Compact cards use a content-sized track: one or zero
            // note rows stay tight, while two notes get room for four text lines.
            // Expanded cards retain their larger track and typography.
            RowLayout {
                visible: infoCard.cardId === "today" && infoCard.wideLead
                Layout.fillWidth: true
                Layout.fillHeight: false
                // Compact Today needs a denser, taller content track than the
                // original 76 px slot: its small type scale left too much unused
                // vertical room inside the fixed 164 px card silhouette.
                Layout.preferredHeight: infoCard.expanded ? 112 : 92
                Layout.minimumHeight: infoCard.expanded ? 104 : 88
                Layout.maximumHeight: infoCard.expanded ? 120 : 96
                spacing: infoCard.expanded ? 12 : 6

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.horizontalStretchFactor: infoCard.hasAnyCalendarNotes ? 40 : 100
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: infoCard.expanded ? 8 : 5

                    Primitives.StyledText {
                       styleId: "dashboardTodayTimeFont"
                        Layout.fillWidth: true
                        text: infoCard.todayTimeText
                        color: Config.dashboardTodayTimeColor.trim() !== "" ? Config.dashboardTodayTimeColor : Config.text
                        font.family: Config.dashboardTodayTimeFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardTodayTimeFont) : Config.ledFont
                        font.pixelSize: Config.uiFontSize(Math.max(8, Math.round(Config.dashboardTodayTimeFontSize * (infoCard.expanded ? 40 / 34 : 1))))
                        font.bold: false
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        transform: Translate { x: Config.dashboardTodayTimeX; y: Config.dashboardTodayTimeY }
                    }
                    Primitives.StyledText {
                       styleId: "dashboardTodayDateFont"
                        Layout.fillWidth: true
                        text: infoCard.todayDateText
                        color: Config.dashboardTodayDateColor.trim() !== "" ? Config.dashboardTodayDateColor : Config.textMuted
                        font.family: Config.dashboardTodayDateFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardTodayDateFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardTodayDateFontSize * (infoCard.expanded ? 12 / 11 : 1))))
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        wrapMode: Text.WordWrap
                        transform: Translate { x: Config.dashboardTodayDateX; y: Config.dashboardTodayDateY }
                    }
                }

                Rectangle {
                    visible: infoCard.hasAnyCalendarNotes
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: infoCard.expanded ? 76 : 70
                    Layout.alignment: Qt.AlignVCenter
                    color: Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.30)
                }

                Rectangle {
                    visible: infoCard.hasAnyCalendarNotes
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.horizontalStretchFactor: 60
                    Layout.minimumWidth: 0
                    radius: Config.scaledCornerRadius(infoCard.expanded ? 10 : 8)
                    color: "transparent"
                    border.width: 0

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: infoCard.expanded ? 6 : 2
                        anchors.rightMargin: infoCard.expanded ? 6 : 2
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: infoCard.expanded ? 4 : 2

                        RowLayout {
                            visible: infoCard.hasTodayNote
                            Layout.fillWidth: true
                            Layout.minimumHeight: infoCard.expanded ? 34 : 30
                            Layout.preferredHeight: infoCard.expanded ? 34 : 30
                            Layout.maximumHeight: infoCard.expanded ? 34 : 30
                            spacing: 4

                            Text {
                                Layout.preferredWidth: infoCard.expanded ? 50 : 40
                                color: Config.textMuted
                                text: "СЕГОДНЯ"
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(infoCard.expanded ? 9 : 9)
                                font.bold: true
                                verticalAlignment: Text.AlignVCenter
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumWidth: 0
                                text: infoCard.todayNoteText
                                color: Config.text
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(infoCard.expanded ? 12 : 11)
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        Rectangle {
                            visible: infoCard.hasTodayNote && infoCard.hasTomorrowNote
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Qt.rgba(Config.textMuted.r, Config.textMuted.g, Config.textMuted.b, 0.24)
                        }

                        RowLayout {
                            visible: infoCard.hasTomorrowNote
                            Layout.fillWidth: true
                            Layout.minimumHeight: infoCard.expanded ? 34 : 30
                            Layout.preferredHeight: infoCard.expanded ? 34 : 30
                            Layout.maximumHeight: infoCard.expanded ? 34 : 30
                            spacing: 4

                            Text {
                                Layout.preferredWidth: infoCard.expanded ? 50 : 40
                                color: Config.textMuted
                                text: "ЗАВТРА"
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(infoCard.expanded ? 9 : 9)
                                font.bold: true
                                verticalAlignment: Text.AlignVCenter
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumWidth: 0
                                text: infoCard.tomorrowNoteText
                                color: Config.text
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(infoCard.expanded ? 12 : 11)
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }
            }

            // Non-wide Today cards retain the original vertical reading order.
            ColumnLayout {
                visible: infoCard.cardId === "today" && !infoCard.wideLead
                Layout.fillWidth: true
                spacing: infoCard.expanded ? 7 : 4

                Primitives.StyledText {
                       styleId: "dashboardTodayTimeFont"
                    Layout.fillWidth: true
                    text: infoCard.todayTimeText
                    color: Config.dashboardTodayTimeColor.trim() !== "" ? Config.dashboardTodayTimeColor : Config.text
                    font.family: Config.dashboardTodayTimeFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardTodayTimeFont) : Config.ledFont
                    font.pixelSize: Config.uiFontSize(Math.max(8, Math.round(Config.dashboardTodayTimeFontSize * (infoCard.expanded ? 29 / 34 : 25 / 34))))
                    font.bold: false
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    transform: Translate { x: Config.dashboardTodayTimeX; y: Config.dashboardTodayTimeY }
                }
                Primitives.StyledText {
                       styleId: "dashboardTodayDateFont"
                    Layout.fillWidth: true
                    text: infoCard.todayDateText
                    color: Config.dashboardTodayDateColor.trim() !== "" ? Config.dashboardTodayDateColor : Config.textMuted
                    font.family: Config.dashboardTodayDateFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardTodayDateFont) : Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardTodayDateFontSize * (infoCard.expanded ? 12 / 11 : 1))))
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    transform: Translate { x: Config.dashboardTodayDateX; y: Config.dashboardTodayDateY }
                }
                RowLayout {
                    visible: infoCard.todayNoteText.trim() !== ""
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: "Сегодня"
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(infoCard.expanded ? 10 : 9)
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: infoCard.todayNoteText
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(infoCard.expanded ? 11 : 10)
                        wrapMode: Text.WordWrap
                        maximumLineCount: infoCard.expanded ? 3 : 1
                        elide: Text.ElideRight
                    }
                }
                RowLayout {
                    visible: infoCard.tomorrowNoteText.trim() !== ""
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: "Завтра"
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(infoCard.expanded ? 10 : 9)
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: infoCard.tomorrowNoteText
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(infoCard.expanded ? 11 : 10)
                        wrapMode: Text.WordWrap
                        maximumLineCount: infoCard.expanded ? 3 : 1
                        elide: Text.ElideRight
                    }
                }
            }

            // Ordinary compact cards keep their original stacked summary.
            // Wide compact leads below use the spare horizontal canvas to show
            // the same live data in balanced module-specific groups.
            ColumnLayout {
                visible: !infoCard.expanded && !infoCard.wideLead && infoCard.cardId !== "today"
                Layout.fillWidth: true
                spacing: DashboardCards.CARD_BODY_GAP

                Primitives.StyledText {
                       styleId: "dashboardCardPrimaryFont"
                    Layout.fillWidth: true
                    text: infoCard.primaryText
                    color: Config.dashboardCardPrimaryColor.trim() !== "" ? Config.dashboardCardPrimaryColor : Config.text
                    font.family: Config.dashboardCardPrimaryFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardPrimaryFont) : Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardPrimaryFontSize * (infoCard.narrow ? 16 / 18 : 1))))
                    font.bold: true
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    transform: Translate { x: Config.dashboardCardPrimaryX; y: Config.dashboardCardPrimaryY }
                }
                Primitives.StyledText {
                       styleId: "dashboardCardSecondaryFont"
                    Layout.fillWidth: true
                    text: infoCard.secondaryText
                    color: Config.dashboardCardSecondaryColor.trim() !== "" ? Config.dashboardCardSecondaryColor : Config.textMuted
                    font.family: Config.dashboardCardSecondaryFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardSecondaryFont) : Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardSecondaryFontSize * (infoCard.narrow ? 11 / 12 : 1))))
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    transform: Translate { x: Config.dashboardCardSecondaryX; y: Config.dashboardCardSecondaryY }
                }
            }

            // Compact wide System: CPU and RAM occupy equal columns so both
            // primary resources remain visible without stacking one beneath
            // the other. Core/load and capacity/swap details reuse the same sample.
            GridLayout {
                visible: !infoCard.expanded && infoCard.wideLead && infoCard.cardId === "system"
                Layout.fillWidth: true
                columns: 2
                columnSpacing: DashboardCards.WIDE_LEAD_GROUP_GAP
                rowSpacing: 5

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 4

                    UsageMeter {
                        Layout.fillWidth: true
                        label: "CPU"
                        value: infoCard.primaryValue
                        dense: true
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.cpuCoreCount > 0
                        Layout.fillWidth: true
                        text: "Лог. CPU · " + infoCard.cpuCoreCount
                              + (infoCard.cpuCorePeak >= 0
                                 ? " · пик " + infoCard.cpuCorePeak + "%"
                                   + (infoCard.cpuCorePeakId !== "" ? " · " + infoCard.cpuCorePeakId : "")
                                 : "")
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.cpuLoadAverageText !== ""
                        Layout.fillWidth: true
                        text: infoCard.cpuLoadAverageText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 4

                    UsageMeter {
                        Layout.fillWidth: true
                        label: "RAM"
                        value: infoCard.secondaryValue
                        dense: true
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.ramCapacityText !== ""
                        Layout.fillWidth: true
                        text: "Память · " + infoCard.ramCapacityText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.swapCapacityText !== ""
                        Layout.fillWidth: true
                        text: "Подкачка · " + infoCard.swapCapacityText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                }

                RowLayout {
                    visible: infoCard.topResourceAppText !== ""
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.columnSpan: 2
                    spacing: 4

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: false
                        Layout.minimumWidth: implicitWidth
                        Layout.preferredWidth: implicitWidth
                        text: infoCard.topResourceAppLabel + " ·"
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: infoCard.topResourceAppName
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.topResourceAppProcessCount !== ""
                        Layout.fillWidth: false
                        Layout.minimumWidth: implicitWidth
                        Layout.preferredWidth: implicitWidth
                        text: infoCard.topResourceAppProcessCount
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.topResourceAppValue !== ""
                        Layout.fillWidth: false
                        Layout.minimumWidth: implicitWidth
                        Layout.preferredWidth: implicitWidth
                        text: infoCard.topResourceAppValue
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                }
            }

            // Compact wide Network: live download/upload rates and accumulated
            // totals are paired in two columns, with active connection context
            // sharing one final full-width line when available.
            GridLayout {
                visible: !infoCard.expanded && infoCard.wideLead && infoCard.cardId === "network"
                Layout.fillWidth: true
                columns: 2
                columnSpacing: DashboardCards.WIDE_LEAD_GROUP_GAP
                rowSpacing: 4

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2
                    Primitives.StyledText {
                       styleId: "dashboardCardMicroFont"
                        Layout.fillWidth: true
                        text: "ЗАГРУЗКА ↓"
                        color: Config.dashboardCardMicroColor.trim() !== "" ? Config.dashboardCardMicroColor : Config.textMuted
                        font.family: Config.dashboardCardMicroFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMicroFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(5, Math.round(Config.dashboardCardMicroFontSize * (infoCard.narrow ? 7 / 8 : 1))))
                        transform: Translate { x: Config.dashboardCardMicroX; y: Config.dashboardCardMicroY }
                        font.bold: true
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardMetricFont"
                        Layout.fillWidth: true
                        text: infoCard.primaryText.replace("↓", "").trim()
                        color: Config.dashboardCardMetricColor.trim() !== "" ? Config.dashboardCardMetricColor : Config.text
                        font.family: Config.dashboardCardMetricFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMetricFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Config.dashboardCardMetricFontSize)
                        transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }
                        font.bold: true
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: true
                        text: "Всего · " + infoCard.detailPrimaryText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2
                    Primitives.StyledText {
                       styleId: "dashboardCardMicroFont"
                        Layout.fillWidth: true
                        text: "ОТДАЧА ↑"
                        color: Config.dashboardCardMicroColor.trim() !== "" ? Config.dashboardCardMicroColor : Config.textMuted
                        font.family: Config.dashboardCardMicroFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMicroFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(5, Math.round(Config.dashboardCardMicroFontSize * (infoCard.narrow ? 7 / 8 : 1))))
                        transform: Translate { x: Config.dashboardCardMicroX; y: Config.dashboardCardMicroY }
                        font.bold: true
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardMetricFont"
                        Layout.fillWidth: true
                        text: infoCard.secondaryText.replace("↑", "").trim()
                        color: Config.dashboardCardMetricColor.trim() !== "" ? Config.dashboardCardMetricColor : Config.text
                        font.family: Config.dashboardCardMetricFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMetricFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Config.dashboardCardMetricFontSize)
                        transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }
                        font.bold: true
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: true
                        text: "Всего · " + infoCard.detailSecondaryText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    visible: infoCard.networkConnectionDetails !== ""
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.columnSpan: 2
                    spacing: 3

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        Layout.minimumHeight: 1
                        Layout.maximumHeight: 1
                        color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.38)
                    }

                    Primitives.StyledText {
                       styleId: "dashboardCardMicroFont"
                        Layout.fillWidth: true
                        text: infoCard.networkConnectionHeading.toUpperCase()
                        color: Config.dashboardCardMicroColor.trim() !== "" ? Config.dashboardCardMicroColor : Config.textMuted
                        font.family: Config.dashboardCardMicroFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMicroFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(5, Math.round(Config.dashboardCardMicroFontSize * (infoCard.narrow ? 7 / 8 : 1))))
                        transform: Translate { x: Config.dashboardCardMicroX; y: Config.dashboardCardMicroY }
                        font.bold: true
                        font.letterSpacing: 0.7
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: true
                        text: infoCard.networkConnectionDetails
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }

            // Compact wide Weather: temperature and conditions stay together
            // on the left; feels-like, wind and pressure use the right column.
            GridLayout {
                visible: !infoCard.expanded && infoCard.wideLead && infoCard.cardId === "weather"
                Layout.fillWidth: true
                columns: 2
                columnSpacing: DashboardCards.WIDE_LEAD_GROUP_GAP
                rowSpacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.horizontalStretchFactor: 42
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 8

                    Item {
                        visible: infoCard.weatherIconCode !== ""
                        Layout.preferredWidth: visible ? 38 : 0
                        Layout.minimumWidth: visible ? 38 : 0
                        Layout.maximumWidth: visible ? 38 : 0
                        Layout.preferredHeight: visible ? 38 : 0
                        Layout.minimumHeight: visible ? 38 : 0
                        Layout.maximumHeight: visible ? 38 : 0

                        WeatherIcon {
                            anchors.fill: parent
                            iconCode: infoCard.weatherIconCode
                            weatherDescription: infoCard.weatherIconDescription
                                }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 2
                        Primitives.StyledText {
                       styleId: "dashboardCardMetricFont"
                            Layout.fillWidth: true
                            text: infoCard.primaryText
                            color: Config.dashboardCardMetricColor.trim() !== "" ? Config.dashboardCardMetricColor : Config.text
                            font.family: Config.dashboardCardMetricFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMetricFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(5, Math.min(48, Math.round(Config.dashboardCardMetricFontSize * 21 / 17))))
                            transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }
                            font.bold: true
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            Layout.fillWidth: true
                            text: infoCard.secondaryText
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 2
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.horizontalStretchFactor: 58
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 4

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.comfortText !== ""
                        Layout.fillWidth: true
                        text: "Ощущается " + infoCard.comfortText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.windText !== "" || infoCard.windDirection !== ""
                        Layout.fillWidth: true
                        text: infoCard.windDirection === "Штиль"
                              ? (infoCard.windText !== "" ? "Штиль · " + infoCard.windText : "Штиль")
                              : (infoCard.windDirection !== ""
                                 ? (infoCard.windText !== "" ? "Ветер " + infoCard.windDirection + " · " + infoCard.windText : "Ветер " + infoCard.windDirection)
                                 : "Ветер " + infoCard.windText)
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.pressureText !== ""
                        Layout.fillWidth: true
                        text: "Давление " + infoCard.pressureText + " мм рт. ст."
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                }
            }

            // Compact wide Media: track identity uses the wider left column;
            // album metadata and the bounded progress indicator use the right.
            GridLayout {
                visible: !infoCard.expanded && infoCard.wideLead && infoCard.cardId === "media"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                columns: 2
                columnSpacing: DashboardCards.WIDE_LEAD_GROUP_GAP
                rowSpacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.horizontalStretchFactor: 56
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 9

                    Item {
                        Layout.preferredWidth: 58
                        Layout.minimumWidth: 58
                        Layout.maximumWidth: 58
                        Layout.preferredHeight: 58

                        Rectangle {
                            anchors.fill: parent
                            radius: Config.scaledCornerRadius(8)
                            color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.42)
                            border.width: 1
                            border.color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.48)
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: mediaArtwork.status !== Image.Ready
                            text: "♫"
                            color: Config.accent
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(25)
                            font.bold: true
                        }

                        Image {
                            id: mediaArtwork
                            anchors.fill: parent
                            anchors.margins: 1
                            source: infoCard.mediaImageSource
                            visible: source !== ""
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                            sourceSize.width: 160
                            sourceSize.height: 160
                            fillMode: Image.PreserveAspectCrop
                        }

                        Rectangle {
                            visible: infoCard.mediaPlaybackState === "playing"
                                     || infoCard.mediaPlaybackState === "paused"
                            width: 18
                            height: 18
                            radius: Config.scaledCornerRadius(9)
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: 3
                            anchors.bottomMargin: 3
                            color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.92)
                            border.width: 1
                            border.color: infoCard.mediaPlaybackState === "playing" ? Config.accent : Config.textMuted

                            Text {
                                anchors.centerIn: parent
                                text: infoCard.mediaPlaybackState === "playing" ? "▶" : "Ⅱ"
                                color: infoCard.mediaPlaybackState === "playing" ? Config.accent : Config.textMuted
                                font.pixelSize: Config.uiFontSize(8)
                                font.bold: true
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 3
                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: infoCard.primaryText
                            color: Config.text
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(15)
                            font.bold: true
                            maximumLineCount: 2
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            elide: Text.ElideRight
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: infoCard.secondaryText
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 2
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            elide: Text.ElideRight
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.horizontalStretchFactor: 44
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 5
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.tertiaryText.trim() !== ""
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: infoCard.tertiaryLabel !== ""
                              ? infoCard.tertiaryLabel + " · " + infoCard.tertiaryText
                              : infoCard.tertiaryText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 2
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        elide: Text.ElideRight
                    }
                    Item {
                        visible: infoCard.mediaProgressPercent >= 0
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 14
                        Layout.minimumHeight: 14
                        Layout.maximumHeight: 14
                        RowLayout {
                            anchors.fill: parent
                            spacing: 6
                            Item {
                                id: compactMediaSeekTrack
                                Layout.fillWidth: true
                                Layout.minimumWidth: 36
                                Layout.preferredHeight: 14
                                Layout.minimumHeight: 14
                                Layout.maximumHeight: 14
                                readonly property bool handlesSeekKeys: true
                                readonly property int value: infoCard.mediaProgressPercent
                                readonly property int minimumValue: 0
                                readonly property int maximumValue: 100
                                readonly property int stepSize: 5
                                enabled: root.mediaSeekSupported && root.open && !root.layoutEditMode && !root.cardEditMode
                                activeFocusOnTab: visible && enabled
                                Accessible.role: Accessible.Slider
                                Accessible.name: "Позиция воспроизведения"
                                Accessible.description: "Текущая позиция " + infoCard.mediaProgressPercent
                                    + " процентов. Стрелки влево и вправо перемещают на 5 процентов; Home и End — в начало и конец."
                                Accessible.focusable: enabled
                                Accessible.onIncreaseAction: root.seekDashboardMediaByStep(5)
                                Accessible.onDecreaseAction: root.seekDashboardMediaByStep(-5)
                                Component.onCompleted: root.registerNavigationTarget(compactMediaSeekTrack)
                                Component.onDestruction: root.unregisterNavigationTarget(compactMediaSeekTrack)
                                onActiveFocusChanged: {
                                    if (activeFocus)
                                        root.setNavigationTargetFocused(compactMediaSeekTrack)
                                    else
                                        root.releaseNavigationTargetFocus(compactMediaSeekTrack)
                                }
                                Keys.onPressed: function(event) {
                                    if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                                        event.accepted = true
                                        root.seekDashboardMediaByStep(event.key === Qt.Key_Left ? -5 : 5)
                                    } else if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                                        event.accepted = true
                                        root.seekDashboardMediaToPercent(event.key === Qt.Key_Home ? 0 : 100)
                                    }
                                }
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 4
                                    radius: 2
                                    color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.52)
                                }
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width * Math.max(0, Math.min(100, infoCard.mediaProgressPercent)) / 100
                                    height: 4
                                    radius: 2
                                    color: Config.accent
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    color: "transparent"
                                    radius: 4
                                    border.width: compactMediaSeekTrack.activeFocus ? 2 : 0
                                    border.color: Config.accent
                                }
                                MouseArea {
                                    id: compactMediaSeekMouseArea
                                    anchors.fill: parent
                                    enabled: root.mediaSeekSupported && root.open && !root.layoutEditMode && !root.cardEditMode
                                    acceptedButtons: Qt.LeftButton
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: function(mouse) {
                                        mouse.accepted = true
                                        root.seekDashboardMediaAtPointer(mouse.x, compactMediaSeekMouseArea.width)
                                    }
                                }
                            }
                            Text {
                                text: infoCard.mediaRemainingTime !== ""
                                      ? "−" + infoCard.mediaRemainingTime
                                      : infoCard.mediaProgressPercent + "%"
                                color: Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(8)
                                horizontalAlignment: Text.AlignRight
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }
            }

            // Wide System lead: balance the two primary resources first, then
            // attach CPU-specific and RAM-specific details to their own column.
            // The top application row spans both columns because its source may
            // be either the CPU or RAM ranking, depending on available data.
            GridLayout {
                visible: infoCard.expanded && infoCard.cardId === "system" && infoCard.wideLead
                Layout.fillWidth: true
                columns: 2
                columnSpacing: DashboardCards.WIDE_LEAD_GROUP_GAP
                rowSpacing: 6

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 6

                    UsageMeter {
                        Layout.fillWidth: true
                        label: "CPU"
                        value: infoCard.primaryValue
                    }

                    RowLayout {
                        visible: infoCard.cpuCoreCount > 0
                        Layout.fillWidth: true
                        spacing: 6

                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            Layout.fillWidth: false
                            Layout.preferredWidth: implicitWidth
                            text: "Лог. CPU: " + infoCard.cpuCoreCount
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            visible: infoCard.cpuCorePeak >= 0
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: "Пик CPU" + (infoCard.cpuCorePeakId !== "" ? " " + infoCard.cpuCorePeakId : "")
                                  + ": " + infoCard.cpuCorePeak + "%"
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                    }

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.cpuLoadAverageText !== ""
                        Layout.fillWidth: true
                        text: infoCard.cpuLoadAverageText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 2
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 6

                    UsageMeter {
                        Layout.fillWidth: true
                        label: "RAM"
                        value: infoCard.secondaryValue
                    }

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.ramCapacityText !== ""
                        Layout.fillWidth: true
                        text: "Память · " + infoCard.ramCapacityText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.swapCapacityText !== ""
                        Layout.fillWidth: true
                        text: "Подкачка · " + infoCard.swapCapacityText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 2
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                    }
                }

                RowLayout {
                    visible: infoCard.topResourceAppText !== ""
                    Layout.fillWidth: true
                    Layout.columnSpan: 2
                    spacing: 4

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: false
                        Layout.minimumWidth: implicitWidth
                        Layout.preferredWidth: implicitWidth
                        text: infoCard.topResourceAppLabel + " ·"
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: infoCard.topResourceAppName
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.topResourceAppProcessCount !== ""
                        Layout.fillWidth: false
                        Layout.minimumWidth: implicitWidth
                        Layout.preferredWidth: implicitWidth
                        text: infoCard.topResourceAppProcessCount
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: false
                        Layout.minimumWidth: implicitWidth
                        Layout.preferredWidth: implicitWidth
                        text: infoCard.topResourceAppValue
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                }
            }

            // Standard expanded System cards retain the established stacked
            // presentation. The wide Bento lead has a dedicated CPU/RAM layout
            // below so supporting metrics sit with the resource they describe.
            GridLayout {
                visible: infoCard.expanded && infoCard.cardId === "system" && !infoCard.wideLead
                Layout.fillWidth: true
                columns: 1
                columnSpacing: 0
                rowSpacing: 7

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 7

                    UsageMeter {
                        Layout.fillWidth: true
                        label: "CPU"
                        value: infoCard.primaryValue
                        dense: infoCard.narrow
                    }
                    UsageMeter {
                        Layout.fillWidth: true
                        label: infoCard.ramCapacityText !== ""
                               ? "RAM · " + infoCard.ramCapacityText : "RAM"
                        value: infoCard.secondaryValue
                        dense: infoCard.narrow
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 7

                    // Keep a short visual CPU-count label beside the hottest-core
                    // peak so both values remain readable in narrow cards. The
                    // Accessible description retains the full logical-CPU wording.
                    RowLayout {
                        visible: infoCard.cpuCoreCount > 0
                        Layout.fillWidth: true
                        spacing: 8
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            // The count label is short and should keep its natural
                            // width so the more informative peak value gets the
                            // remaining space instead of both labels truncating equally.
                            Layout.fillWidth: false
                            Layout.preferredWidth: implicitWidth
                            text: "Лог. CPU: " + infoCard.cpuCoreCount
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            visible: infoCard.cpuCorePeak >= 0
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: "Пик CPU" + (infoCard.cpuCorePeakId !== "" ? " " + infoCard.cpuCorePeakId : "")
                                  + ": " + infoCard.cpuCorePeak + "%"
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.swapCapacityText !== ""
                        Layout.fillWidth: true
                        text: "Подкачка · " + infoCard.swapCapacityText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.cpuLoadAverageText !== ""
                        Layout.fillWidth: true
                        text: infoCard.cpuLoadAverageText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                    RowLayout {
                        visible: infoCard.topResourceAppText !== ""
                        Layout.fillWidth: true
                        spacing: 4
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            Layout.fillWidth: false
                            Layout.minimumWidth: implicitWidth
                            Layout.preferredWidth: implicitWidth
                            text: infoCard.topResourceAppLabel + " ·"
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            textFormat: Text.PlainText
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: infoCard.topResourceAppName
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            visible: infoCard.topResourceAppProcessCount !== ""
                            Layout.fillWidth: false
                            Layout.minimumWidth: implicitWidth
                            Layout.preferredWidth: implicitWidth
                            text: infoCard.topResourceAppProcessCount
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            textFormat: Text.PlainText
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            Layout.fillWidth: false
                            Layout.minimumWidth: implicitWidth
                            Layout.preferredWidth: implicitWidth
                            text: infoCard.topResourceAppValue
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            textFormat: Text.PlainText
                        }
                    }
                }
            }

            // Network expansion shows both live rate and accumulated transfer totals.
            RowLayout {
                visible: infoCard.expanded && infoCard.cardId === "network"
                Layout.fillWidth: true
                spacing: infoCard.wideLead ? DashboardCards.WIDE_LEAD_GROUP_GAP : 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: infoCard.wideLead ? 6 : 4
                    Primitives.StyledText {
                       styleId: "dashboardCardMicroFont"
                        text: "ЗАГРУЗКА"
                        color: Config.dashboardCardMicroColor.trim() !== "" ? Config.dashboardCardMicroColor : Config.textMuted
                        font.family: Config.dashboardCardMicroFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMicroFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(5, Math.round(Config.dashboardCardMicroFontSize * (infoCard.narrow ? 7 / 8 : 1))))
                        transform: Translate { x: Config.dashboardCardMicroX; y: Config.dashboardCardMicroY }
                        font.bold: true
                        font.letterSpacing: 0.7
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardMetricFont"
                        Layout.fillWidth: true
                        text: infoCard.primaryText.replace("↓", "").trim()
                        color: Config.dashboardCardMetricColor.trim() !== "" ? Config.dashboardCardMetricColor : Config.text
                        font.family: Config.dashboardCardMetricFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMetricFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(5, Math.min(48, Math.round(Config.dashboardCardMetricFontSize * (infoCard.narrow ? 14 / 17 : 16 / 17)))))
                        transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: true
                        text: infoCard.wideLead ? "Всего · " + infoCard.detailPrimaryText : infoCard.detailPrimaryText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    Layout.fillHeight: true
                    width: 1
                    color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.48)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: infoCard.wideLead ? 6 : 4
                    Primitives.StyledText {
                       styleId: "dashboardCardMicroFont"
                        text: "ОТДАЧА"
                        color: Config.dashboardCardMicroColor.trim() !== "" ? Config.dashboardCardMicroColor : Config.textMuted
                        font.family: Config.dashboardCardMicroFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMicroFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(5, Math.round(Config.dashboardCardMicroFontSize * (infoCard.narrow ? 7 / 8 : 1))))
                        transform: Translate { x: Config.dashboardCardMicroX; y: Config.dashboardCardMicroY }
                        font.bold: true
                        font.letterSpacing: 0.7
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardMetricFont"
                        Layout.fillWidth: true
                        text: infoCard.secondaryText.replace("↑", "").trim()
                        color: Config.dashboardCardMetricColor.trim() !== "" ? Config.dashboardCardMetricColor : Config.text
                        font.family: Config.dashboardCardMetricFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMetricFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(5, Math.min(48, Math.round(Config.dashboardCardMetricFontSize * (infoCard.narrow ? 14 / 17 : 16 / 17)))))
                        transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        Layout.fillWidth: true
                        text: infoCard.wideLead ? "Всего · " + infoCard.detailSecondaryText : infoCard.detailSecondaryText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        elide: Text.ElideRight
                    }
                }
            }

            // The wide lead gives active connection details their own full-width
            // section below the paired transfer directions. This keeps long
            // profile/device names from visually merging with the rate values.
            ColumnLayout {
                visible: infoCard.expanded && infoCard.cardId === "network"
                         && infoCard.wideLead && infoCard.networkConnectionText !== ""
                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    Layout.minimumHeight: 1
                    Layout.maximumHeight: 1
                    color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.38)
                }

                Primitives.StyledText {
                       styleId: "dashboardCardMicroFont"
                    Layout.fillWidth: true
                    text: infoCard.networkConnectionHeading.toUpperCase()
                    color: Config.dashboardCardMicroColor.trim() !== "" ? Config.dashboardCardMicroColor : Config.textMuted
                    font.family: Config.dashboardCardMicroFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMicroFont) : Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(Math.max(5, Math.round(Config.dashboardCardMicroFontSize * (infoCard.narrow ? 7 / 8 : 1))))
                    transform: Translate { x: Config.dashboardCardMicroX; y: Config.dashboardCardMicroY }
                    font.bold: true
                    font.letterSpacing: 0.7
                    maximumLineCount: 1
                    elide: Text.ElideRight
                }

                Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                    Layout.fillWidth: true
                    text: infoCard.networkConnectionDetails
                    color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                    font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                    transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                    // Break long profile/device names before the two-line limit
                    // is elided, matching the regular Network card behaviour.
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                visible: infoCard.expanded && infoCard.cardId === "network"
                         && !infoCard.wideLead && infoCard.networkConnectionText !== ""
                Layout.fillWidth: true
                text: infoCard.networkConnectionText
                color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                // Active profile and device names often exceed a narrow card's
                // width. Wrap at spaces first, but also break unusually long
                // unbroken names before the two-line limit is elided.
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 2
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            // Weather keeps the current sample intact. A wide Bento lead separates
            // the primary conditions from supporting comfort/wind/pressure details.
            GridLayout {
                visible: infoCard.expanded && infoCard.cardId === "weather"
                Layout.fillWidth: true
                columns: infoCard.wideLead ? 2 : 1
                columnSpacing: infoCard.wideLead ? DashboardCards.WIDE_LEAD_GROUP_GAP : 0
                rowSpacing: 5

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.horizontalStretchFactor: infoCard.wideLead ? 42 : 1
                    Layout.alignment: infoCard.wideLead ? Qt.AlignVCenter : Qt.AlignTop
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 9
                        Item {
                            visible: infoCard.weatherIconCode !== ""
                            Layout.preferredWidth: visible ? (infoCard.narrow ? 36 : 42) : 0
                            Layout.preferredHeight: visible ? (infoCard.narrow ? 36 : 42) : 0

                            WeatherIcon {
                                anchors.fill: parent
                                iconCode: infoCard.weatherIconCode
                                weatherDescription: infoCard.weatherIconDescription
                                        }
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardMetricFont"
                            Layout.fillWidth: true
                            text: infoCard.primaryText
                            color: Config.dashboardCardMetricColor.trim() !== "" ? Config.dashboardCardMetricColor : Config.text
                            font.family: Config.dashboardCardMetricFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMetricFont) : Config.ledFont
                            font.pixelSize: Config.uiFontSize(Math.max(5, Math.min(48, Math.round(Config.dashboardCardMetricFontSize * (infoCard.narrow ? 24 / 17 : 27 / 17)))))
                            transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }
                            font.bold: true
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: infoCard.secondaryText
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(infoCard.narrow ? 10 : 11)
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.horizontalStretchFactor: infoCard.wideLead ? 58 : 1
                    Layout.alignment: infoCard.wideLead ? Qt.AlignVCenter : Qt.AlignTop
                    spacing: 5

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: infoCard.narrow ? 8 : 12
                        rowSpacing: 5
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            visible: infoCard.comfortText !== ""
                            Layout.fillWidth: true
                            text: "Ощущается " + infoCard.comfortText
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                        Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                            visible: infoCard.windText !== "" || infoCard.windDirection !== ""
                            Layout.fillWidth: true
                            text: infoCard.windDirection === "Штиль"
                                  ? (infoCard.windText !== "" ? "Штиль · " + infoCard.windText : "Штиль")
                                  : (infoCard.windDirection !== ""
                                     ? (infoCard.windText !== "" ? "Ветер " + infoCard.windDirection + " · " + infoCard.windText : "Ветер " + infoCard.windDirection)
                                     : "Ветер " + infoCard.windText)
                            color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                            font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                            transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }
                    }

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.pressureText !== ""
                        Layout.fillWidth: true
                        text: "Давление " + infoCard.pressureText + " мм рт. ст."
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                }
            }

            // Wide Media lead separates track identity from album and playback progress.
            GridLayout {
                visible: infoCard.expanded && infoCard.cardId === "media"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                columns: infoCard.wideLead ? 2 : 1
                columnSpacing: DashboardCards.WIDE_LEAD_GROUP_GAP
                rowSpacing: 5

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.horizontalStretchFactor: infoCard.wideLead ? 56 : 1
                    Layout.alignment: infoCard.wideLead ? Qt.AlignVCenter : Qt.AlignTop
                    spacing: 5

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: infoCard.primaryText
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(infoCard.narrow ? 15 : 16)
                        font.bold: true
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: infoCard.secondaryText
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(infoCard.narrow ? 10 : 11)
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        opacity: 0.9
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.horizontalStretchFactor: infoCard.wideLead ? 44 : 1
                    Layout.alignment: infoCard.wideLead ? Qt.AlignVCenter : Qt.AlignTop
                    spacing: 5

                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: infoCard.wideLead && infoCard.tertiaryText.trim() !== ""
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: infoCard.tertiaryLabel !== ""
                              ? infoCard.tertiaryLabel + " · " + infoCard.tertiaryText
                              : infoCard.tertiaryText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Item {
                        visible: infoCard.mediaProgressPercent >= 0
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 14
                        Layout.minimumHeight: 14
                        Layout.maximumHeight: 14

                        RowLayout {
                            anchors.fill: parent
                            spacing: 8

                            Item {
                                id: wideMediaSeekTrack
                                Layout.fillWidth: true
                                Layout.minimumWidth: 36
                                Layout.preferredHeight: 14
                                Layout.minimumHeight: 14
                                Layout.maximumHeight: 14
                                readonly property bool handlesSeekKeys: true
                                readonly property int value: infoCard.mediaProgressPercent
                                readonly property int minimumValue: 0
                                readonly property int maximumValue: 100
                                readonly property int stepSize: 5
                                enabled: root.mediaSeekSupported && root.open && !root.layoutEditMode && !root.cardEditMode
                                activeFocusOnTab: visible && enabled
                                Accessible.role: Accessible.Slider
                                Accessible.name: "Позиция воспроизведения"
                                Accessible.description: "Текущая позиция " + infoCard.mediaProgressPercent
                                    + " процентов. Стрелки влево и вправо перемещают на 5 процентов; Home и End — в начало и конец."
                                Accessible.focusable: enabled
                                Accessible.onIncreaseAction: root.seekDashboardMediaByStep(5)
                                Accessible.onDecreaseAction: root.seekDashboardMediaByStep(-5)
                                Component.onCompleted: root.registerNavigationTarget(wideMediaSeekTrack)
                                Component.onDestruction: root.unregisterNavigationTarget(wideMediaSeekTrack)
                                onActiveFocusChanged: {
                                    if (activeFocus)
                                        root.setNavigationTargetFocused(wideMediaSeekTrack)
                                    else
                                        root.releaseNavigationTargetFocus(wideMediaSeekTrack)
                                }
                                Keys.onPressed: function(event) {
                                    if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                                        event.accepted = true
                                        root.seekDashboardMediaByStep(event.key === Qt.Key_Left ? -5 : 5)
                                    } else if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                                        event.accepted = true
                                        root.seekDashboardMediaToPercent(event.key === Qt.Key_Home ? 0 : 100)
                                    }
                                }
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 4
                                    radius: 2
                                    color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.52)
                                }
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width * Math.max(0, Math.min(100, infoCard.mediaProgressPercent)) / 100
                                    height: 4
                                    radius: 2
                                    color: Config.accent
                                    Behavior on width {
                                        NumberAnimation {
                                            duration: Config.animationDuration(180, "appearance")
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    color: "transparent"
                                    radius: 4
                                    border.width: wideMediaSeekTrack.activeFocus ? 2 : 0
                                    border.color: Config.accent
                                }
                                MouseArea {
                                    id: wideMediaSeekMouseArea
                                    anchors.fill: parent
                                    enabled: root.mediaSeekSupported && root.open && !root.layoutEditMode && !root.cardEditMode
                                    acceptedButtons: Qt.LeftButton
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: function(mouse) {
                                        mouse.accepted = true
                                        root.seekDashboardMediaAtPointer(mouse.x, wideMediaSeekMouseArea.width)
                                    }
                                }
                            }
                            Text {
                                text: infoCard.mediaRemainingTime !== ""
                                      ? "−" + infoCard.mediaRemainingTime
                                      : infoCard.mediaProgressPercent + "%"
                                color: Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.uiFontSize(8)
                                horizontalAlignment: Text.AlignRight
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                    Primitives.StyledText {
                       styleId: "dashboardCardDetailFont"
                        visible: !infoCard.wideLead && infoCard.tertiaryText.trim() !== ""
                        Layout.fillWidth: true
                        text: infoCard.tertiaryLabel !== ""
                              ? infoCard.tertiaryLabel + " · " + infoCard.tertiaryText
                              : infoCard.tertiaryText
                        color: Config.dashboardCardDetailColor.trim() !== "" ? Config.dashboardCardDetailColor : Config.textMuted
                        font.family: Config.dashboardCardDetailFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardDetailFont) : Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1))))
                        transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
            }

            Item {
                Layout.fillHeight: !(infoCard.cardId === "today" && infoCard.wideLead)
                Layout.minimumHeight: 0
                Layout.preferredHeight: 0
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Qt.rgba(Config.baseColor.r, Config.baseColor.g, Config.baseColor.b, 0.30)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: infoCard.footerText
                    textFormat: Text.RichText
                    linkColor: Config.textMuted
                    onLinkActivated: function(link) { Qt.openUrlExternally(link) }
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(infoCard.narrow ? DashboardCards.CARD_FOOTER_TEXT_NARROW_SIZE : DashboardCards.CARD_FOOTER_TEXT_SIZE)
                    elide: Text.ElideRight
                }

                WeatherAttributionLink {
                    available: infoCard.cardId === "weather" && infoCard.weatherDataSource === "Open-Meteo"
                    Layout.preferredWidth: available ? 12 : 0
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 12
                }
            }
        }

        HoverHandler {
            id: cardHover
            enabled: !root.cardEditMode
            onHoveredChanged: {
                if (hovered)
                    root.keyboardNavigationActive = false
            }
        }
    }

    // In Smart Editing, the fullscreen Dashboard surface becomes click-through
    // everywhere except the drawer. The proxy editor can then move the real
    // drawer between monitors without intercepting the rest of the desktop.
    Item {
        id: dashboardEditInputRegion
        x: drawer.x
        y: drawer.y
        width: drawer.width * root.drawerUiScale
        height: drawer.height * root.drawerUiScale
    }

    Item {
        id: dashboardLayoutEditOverlay
        x: drawer.x
        y: drawer.y
        width: drawer.width * root.drawerUiScale
        height: drawer.height * root.drawerUiScale
        z: 10000
        visible: root.layoutEditMode

        Rectangle {
            anchors.fill: parent
            visible: !root.layoutDragHidden
            color: "transparent"
            border.color: Config.accent
            border.width: Math.max(2, Math.round((Config.frameBorderWidth + 1) * root.drawerUiScale))
            radius: Math.round((Config.frameRadius + 9) * root.drawerUiScale)
            antialiasing: true
        }

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Math.round(7 * root.drawerUiScale)
            visible: !root.layoutDragHidden
            width: dashboardEditLabel.implicitWidth + Math.round(16 * root.drawerUiScale)
            height: dashboardEditLabel.implicitHeight + Math.round(10 * root.drawerUiScale)
            radius: Math.round(5 * root.drawerUiScale)
            color: Config.accent

            Text {
                id: dashboardEditLabel
                anchors.centerIn: parent
                text: "Dashboard · перетащите для перемещения"
                color: Config.black
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                font.bold: true
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            hoverEnabled: true
            cursorShape: root.layoutDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: function(mouse) { root.beginDashboardLayoutDrag(mouse) }
            onPositionChanged: function(mouse) {
                if (pressed) root.updateDashboardLayoutDrag(mouse)
            }
            onReleased: function(mouse) { root.finishDashboardLayoutDrag(mouse.x, mouse.y) }
            onCanceled: root.cancelDashboardLayoutDrag()
        }
    }

    // Blur only the Dashboard drawer, not the full-screen click-catcher. The
    // full-size PanelWindow remains necessary for outside-click dismissal.
    BackgroundEffect.blurRegion: Region {
        item: root.dashboardBlurEnabled ? drawer : null
        radius: Math.max(0, Config.backgroundBlurRadius)
    }

}
