import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import Quickshell.Io
import "../.."
import "../../js/NotificationsGeometry.js" as NotificationsGeometry
import "../../js/notifications/NotificationAnimation.js" as NotificationAnimation
import "../../js/notifications/NotificationMarkup.js" as NotificationMarkup
import "../../js/notifications/NotificationTimeout.js" as NotificationTimeout
import "../../js/notifications/NotificationDnd.js" as NotificationDnd
import "../../js/notifications/NotificationLifecycle.js" as NotificationLifecycle
import "../../js/notifications/NotificationHistory.js" as NotificationHistory
import "../../js/notifications/NotificationAppCatalog.js" as NotificationAppCatalog
import "../../js/notifications/NotificationActivation.js" as NotificationActivation
import "../primitives" as Primitives

Item {
    id: root

    readonly property color timeoutIndicatorResolvedColor: String(Config.notificationsTimeoutIndicatorColor || "").trim().length > 0 ? Config.notificationsTimeoutIndicatorColor : Config.accent

    property bool layoutEditMode: false
    property var layoutEditor: null
    property bool layoutDragging: false
    property real dragBaseGlobalX: 0
    property real dragBaseGlobalY: 0
    property real dragPressX: 0
    property real dragPressY: 0
    // Keep the notification surface alive while a removed delegate completes its
    // explicit exit animation. ListView.delayRemove keeps the delegate in layout.
    property int activeNotificationExitCount: 0
    // Only cards that are visible, unhovered and still expiring are registered
    // with the shared countdown clock. This replaces one repeating Timer per card.
    property var activeNotificationTimeoutCards: []
    // Bulk dismissal happens when the module is disabled. Those cards are no
    // longer meant to be presented, so do not launch hundreds of exit animations.
    property bool bulkDismissInProgress: false
    property var bulkDismissNotificationIds: ({})
    property bool bulkDismissPruneScheduled: false
    property real notificationListLastContentHeight: 0
    // Window activation requests are serialized because each one uses a short-lived
    // KWin script. Telegram is raised before its notification action so the app's
    // subsequent chat switch is less likely to restore focus to its search field.
    property var pendingNotificationWindowActivationRequests: []
    property var activeNotificationWindowActivationRequest: null
    property int pendingTelegramComposerFocusRequests: 0
    // DND keeps received notifications tracked but removes them from the toast model.
    // The DND-specific buffer keeps bounded snapshots for expiry bookkeeping;
    // the separate History model below is also memory-only and never persisted.
    property var dndSuppressedNotificationIds: ({})
    property var dndSuppressedRecords: []
    property var dndMemoryHistory: []
    onDndSuppressedRecordsChanged: root.scheduleSuppressedExpiration()
    property var notificationHistory: []
    onNotificationHistoryChanged: root.scheduleNotificationHistoryPrune()
    // Snapshot writes are coalesced into one immutable history-model update per
    // 16 ms window. Pending IDs are deduplicated and bounded like the history.
    property var pendingNotificationHistoryEntries: []
    property bool notificationHistoryFlushScheduled: false
    property int notificationHistoryFlushGeneration: -1
    readonly property int dndMemoryHistoryLimit: 200
    readonly property var notificationHistoryGrouped: NotificationHistory.groupedEntries(root.notificationHistory)
    readonly property int notificationHistoryUnreadCount: NotificationHistory.unreadCount(root.notificationHistory)
    readonly property int notificationHistoryLimit: Math.max(1, Math.min(200, Number(Config.notificationsHistoryLimit) || 30))
    readonly property int notificationHistoryRetentionDays: Math.max(0, Math.min(365, Number(Config.notificationsHistoryRetentionDays) || 0))
    readonly property int dndSuppressedCount: dndMemoryHistory.length
    readonly property bool notificationsModuleEnabled: Settings.notifications === true
    readonly property int visibleNotificationCount: visibleNotificationModel.values.length
    // Notify(replacesId) updates an existing Notification object without emitting
    // NotificationServer.notification again. Coalesce its property-change signals
    // so history, sender metadata and DND are refreshed once per update batch.
    property var pendingNotificationRefreshIds: ({})
    // Invalidate Qt.callLater replacement refreshes across every module toggle.
    // A fast off/on cycle must not resurrect work queued by the previous state.
    property int notificationModuleGeneration: 0
    // Notification surfaces normally do not take keyboard focus. Enable it only
    // while a user is interacting with selectable notification text, so Ctrl+C
    // reaches TextEdit without making passive toasts steal focus.
    property var notificationTextFocusCard: null
    // Avoid immediately re-requesting focus after the user switches to another
    // window while the pointer is still over a toast. Re-arm only after leaving
    // the text area and entering it again.
    property var notificationTextFocusDeniedCard: null
    // Keep the layer-surface mapped for the lifetime of the Notifications module.
    // Mapping/unmapping PanelWindow for every toast triggers the compositor's
    // own window open/close fade, which is independent of the selected card style.
    // When idle the surface is reduced to 1x1 and its content is hidden.
    readonly property bool notificationSurfaceActive: notificationsModuleEnabled
        && (visibleNotificationCount > 0 || activeNotificationExitCount > 0 || layoutEditMode)
    // The tracked notification model, not retained ListView exit delegates,
    // owns the blur lifetime. delayRemove may keep an invisible delegate and
    // the PanelWindow alive for its exit motion, but must not keep the blur alive.
    readonly property bool notificationBlurRegionActive: notificationsModuleEnabled && visibleNotificationCount > 0
    readonly property int layoutPreviewHeight: 104

    onNotificationsModuleEnabledChanged: {
        // Pause every registered countdown immediately when the module is
        // disabled, even if a D-Bus close signal is delivered asynchronously.
        var cards = Array.isArray(activeNotificationTimeoutCards)
            ? activeNotificationTimeoutCards.slice() : []
        for (var i = 0; i < cards.length; ++i) {
            var card = cards[i]
            if (card && typeof card.updateTimeoutClockRegistration === "function")
                card.updateTimeoutClockRegistration()
        }
    }

    function notificationTargetScreen() {
        return ScreenTopology.resolveScreen(
            (Settings.moduleMonitors || {}).notifications || Config.monitorName,
            Config.monitorName
        )
    }

    // Keep the chosen output in a root-owned binding. Reading popupWindow.screen
    // from the PanelWindow's own visible binding can form a cycle because the
    // layer surface's effective screen/visibility are resolved together.
    readonly property var notificationPopupScreen: notificationTargetScreen()

    Connections {
        target: ScreenTopology
        function onSurfacesReadyChanged() {
            if (!ScreenTopology.surfacesReady)
                root.cancelLayoutDrag()
        }
    }

    function notificationCoordinate(index) {
        var values = Settings.geometryForLayout
            ? Settings.geometryForLayout("notifications")
            : ((Settings.geometry || {}).notifications || [-999999, 16, Config.notificationsCardWidth, 0])
        var target = notificationTargetScreen()
        return NotificationsGeometry.resolvedCoordinate(values, index, target ? target.width : 1920, root.notificationCardWidth, 16)
    }

    function notificationTopCoordinate(targetScreen, panelHeight) {
        var screen = targetScreen || root.notificationTargetScreen()
        var verticalOffset = root.notificationCoordinate(1)
        return NotificationsGeometry.resolvedTopCoordinate(
            Config.notificationsVerticalAnchor, verticalOffset,
            Number(screen && screen.height || 1080), Number(panelHeight) || 0
        )
    }

    function finishNotificationCardExit() {
        activeNotificationExitCount = Math.max(0, activeNotificationExitCount - 1)
        if (activeNotificationExitCount === 0)
            notificationListLastContentHeight = Math.max(0, Number(notificationList.contentHeight) || 0)
    }

    function registerNotificationTimeoutCard(card) {
        if (!card) return
        var current = Array.isArray(activeNotificationTimeoutCards) ? activeNotificationTimeoutCards : []
        if (current.indexOf(card) >= 0) return
        var next = current.slice()
        next.push(card)
        activeNotificationTimeoutCards = next
    }

    function unregisterNotificationTimeoutCard(card) {
        if (!card) return
        var current = Array.isArray(activeNotificationTimeoutCards) ? activeNotificationTimeoutCards : []
        var index = current.indexOf(card)
        if (index < 0) return
        var next = current.slice()
        next.splice(index, 1)
        activeNotificationTimeoutCards = next
    }

    function advanceNotificationTimeoutCards(now) {
        // Iterate a snapshot because a card can unregister itself when it expires.
        var cards = Array.isArray(activeNotificationTimeoutCards)
            ? activeNotificationTimeoutCards.slice() : []
        for (var i = 0; i < cards.length; ++i) {
            var card = cards[i]
            if (card && card.timeoutClockRegistered && typeof card.advanceVisibleTimeout === "function")
                card.advanceVisibleTimeout(now)
        }
    }

    function isBulkDismissNotification(notification) {
        if (bulkDismissInProgress) return true
        var id = NotificationDnd.notificationId(notification)
        return id !== "" && bulkDismissNotificationIds && bulkDismissNotificationIds[id] === true
    }

    function pruneBulkDismissNotificationIds() {
        var pending = bulkDismissNotificationIds || ({})
        var keys = Object.keys(pending)
        if (keys.length === 0) return
        var tracked = NotificationDnd.arrayLikeValues(notificationServer.trackedNotifications.values)
        var active = ({})
        for (var i = 0; i < tracked.length; ++i) {
            var id = NotificationDnd.notificationId(tracked[i])
            if (id !== "" && pending[id] === true) active[id] = true
        }
        if (Object.keys(active).length !== keys.length)
            bulkDismissNotificationIds = active
    }

    function scheduleBulkDismissPrune() {
        if (bulkDismissPruneScheduled) return
        bulkDismissPruneScheduled = true
        Qt.callLater(function() {
            root.bulkDismissPruneScheduled = false
            root.pruneBulkDismissNotificationIds()
        })
    }

    function screenStorageName(screen) {
        if (!screen) return ""
        if (screen.name && String(screen.name).trim() !== "") return String(screen.name)
        if (screen.model && String(screen.model).trim() !== "") return String(screen.model)
        return ""
    }

    function findScreenForGlobalPoint(globalX, globalY) {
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
        return nearest || root.notificationTargetScreen() || ScreenTopology.firstScreen()
    }

    function finishLayoutDrag(mouseX, mouseY) {
        if (!root.layoutDragging) return

        var globalX = root.dragBaseGlobalX + Number(mouseX) - root.dragPressX
        var globalY = root.dragBaseGlobalY + Number(mouseY) - root.dragPressY
        var targetScreen = root.findScreenForGlobalPoint(
            globalX + popupWindow.width / 2,
            globalY + popupWindow.height / 2
        )
        if (!targetScreen || !ScreenTopology.isCurrentScreen(targetScreen)) {
            root.cancelLayoutDrag()
            return
        }
        var localX = globalX - Number(targetScreen.x || 0)
        var localTopY = globalY - Number(targetScreen.y || 0)
        var localY = NotificationsGeometry.storedVerticalOffset(
            Config.notificationsVerticalAnchor, localTopY,
            Number(targetScreen && targetScreen.height || 1080), popupWindow.height
        )

        if (root.layoutEditor) root.layoutEditor.endProxyDrag()
        Settings.endGeometryDrag("notifications", root.screenStorageName(targetScreen), localX, localY)
        root.layoutDragging = false
        notificationContent.opacity = 1
    }

    function cancelLayoutDrag() {
        if (!root.layoutDragging) return
        if (root.layoutEditor) root.layoutEditor.endProxyDrag()
        Settings.cancelGeometryDrag("notifications")
        root.layoutDragging = false
        notificationContent.opacity = 1
    }

    function migrateLegacyNotificationCoordinates() {
        var legacyPosition = String(Config.notificationsLegacyPosition || "")
        if (!legacyPosition) return
        var geometry = Object.assign({}, Settings.geometry || {})
        var current = NotificationsGeometry.normalizeGeometry(geometry.notifications || [-999999, 16, Config.notificationsCardWidth, 0], Config.notificationsCardWidth)
        if (Number(current[0]) < -10000 || !isFinite(Number(current[0]))) {
            var target = notificationTargetScreen()
            current = NotificationsGeometry.migrateLegacyPlacement(
                legacyPosition, Config.notificationsLegacyOffsetX, Config.notificationsLegacyOffsetY,
                target ? target.width : 1920, target ? target.height : 1080,
                root.notificationCardBaseWidth, Math.round(popupWindow.implicitHeight / root.notificationUiScale)
            )
            // Keep only vertical edge anchoring from the former four-corner mode.
            // The X coordinate remains absolute from the left; Y is now an inset
            // from the selected top or bottom edge.
            Config.notificationsVerticalAnchor = legacyPosition.indexOf("bottom-") === 0 ? "bottom" : "top"
            current[1] = Math.max(0, Math.min(500, Math.round(Number(Config.notificationsLegacyOffsetY) || 16)))
            geometry.notifications = current
            Settings.geometry = geometry
        }
        Config.notificationsLegacyPosition = ""
        Config.notificationsLegacyOffsetX = 16
        Config.notificationsLegacyOffsetY = 16
        Settings.save()
    }

    Component.onCompleted: Qt.callLater(function() {
        root.migrateLegacyNotificationCoordinates()
        if (Config.notificationsDoNotDisturb)
            root.suppressTrackedNotifications()
    })

    Connections {
        target: Settings
        function onNotificationsChanged() {
            root.notificationModuleGeneration += 1
            if (!Settings.notifications)
                root.dismissTrackedNotifications()
        }
    }

    function isNotificationSuppressed(notification) {
        return NotificationDnd.isSuppressed(notification, root.dndSuppressedNotificationIds)
    }

    function recordNotificationSender(notification) {
        var currentSenders = Config.notificationsSeenSenders || []
        var senders = NotificationAppCatalog.upsertSender(
            currentSenders,
            notification,
            function(desktopEntryId) { return DesktopEntries.byId(desktopEntryId) }
        )
        // Repeated notifications from an unchanged sender are the common path.
        // Do not invalidate Config bindings or run the more expensive legacy
        // alias migrations unless its observable catalog snapshot really changed.
        if (NotificationAppCatalog.sameSenderCatalog(currentSenders, senders)) return
        Config.notificationsSeenSenders = senders

        // Upgrade old appName-based rules to the stable desktop ID as soon as
        // the sender is observed and its name resolves to exactly one identity.
        var allowed = NotificationAppCatalog.migrateUniqueLegacyRules(
            senders, Config.notificationsDndAllowedApps)
        var blocked = NotificationAppCatalog.migrateUniqueLegacyRules(
            senders, Config.notificationsDndBlockedApps)
        var historyIgnored = NotificationAppCatalog.migrateUniqueLegacyRules(
            senders, Config.notificationsHistoryIgnoredApps)
        var nextAllowed = allowed.join(";")
        var nextBlocked = blocked.join(";")
        var nextHistoryIgnored = historyIgnored.join(";")
        var rulesChanged = nextAllowed !== String(Config.notificationsDndAllowedApps || "")
            || nextBlocked !== String(Config.notificationsDndBlockedApps || "")
            || nextHistoryIgnored !== String(Config.notificationsHistoryIgnoredApps || "")
        if (nextAllowed !== String(Config.notificationsDndAllowedApps || ""))
            Config.notificationsDndAllowedApps = nextAllowed
        if (nextBlocked !== String(Config.notificationsDndBlockedApps || ""))
            Config.notificationsDndBlockedApps = nextBlocked
        if (nextHistoryIgnored !== String(Config.notificationsHistoryIgnoredApps || ""))
            Config.notificationsHistoryIgnoredApps = nextHistoryIgnored
        if (rulesChanged) Settings.save()
    }

    function queueNotificationHistorySnapshot(snapshot) {
        if (!snapshot) return
        var id = snapshot.id === undefined || snapshot.id === null ? "" : String(snapshot.id)
        if (id === "") return
        var pending = Array.isArray(root.pendingNotificationHistoryEntries)
            ? root.pendingNotificationHistoryEntries.slice() : []
        // Notify(replacesId) can refresh one object several times inside a batch.
        // Keep only its latest snapshot and move it to the position of that update.
        for (var i = pending.length - 1; i >= 0; --i) {
            if (pending[i] && String(pending[i].id) === id)
                pending.splice(i, 1)
        }
        pending.push(snapshot)
        if (pending.length > root.notificationHistoryLimit)
            pending.splice(0, pending.length - root.notificationHistoryLimit)
        root.pendingNotificationHistoryEntries = pending
        if (root.notificationHistoryFlushScheduled) return

        var scheduledGeneration = root.notificationModuleGeneration
        root.notificationHistoryFlushGeneration = scheduledGeneration
        root.notificationHistoryFlushScheduled = true
        notificationHistoryFlushTimer.start()
    }

    function flushNotificationHistoryBatch() {
        if (!root.notificationHistoryFlushScheduled) return
        var scheduledGeneration = root.notificationHistoryFlushGeneration
        root.notificationHistoryFlushScheduled = false
        root.notificationHistoryFlushGeneration = -1
        var batch = Array.isArray(root.pendingNotificationHistoryEntries)
            ? root.pendingNotificationHistoryEntries : []
        root.pendingNotificationHistoryEntries = []
        if (!NotificationLifecycle.canProcessDeferredRefresh(
                    scheduledGeneration, root.notificationModuleGeneration,
                    root.notificationsModuleEnabled)) return
        if (batch.length === 0) return
        root.notificationHistory = NotificationHistory.upsertEntries(
            root.notificationHistory, batch, root.notificationHistoryLimit
        )
    }

    function recordNotificationHistory(notification, receivedAt) {
        // This third per-app rule affects history only. It never changes popup
        // visibility or either DND suppression mode; already stored entries are
        // retained, while new/replaced events are queued for a coalesced model write.
        if (NotificationDnd.isHistoryIgnored(
                    notification, Config.notificationsHistoryIgnoredApps, Config.notificationsSeenSenders))
            return false
        var snapshot = NotificationDnd.snapshot(notification, receivedAt || Date.now())
        if (!snapshot) return false
        snapshot.unread = true
        var hints = notification.hints || ({})
        var timerRemainingNotification = String(hints["x-qsw-timer-remaining"] || "") === "1"
        if (timerRemainingNotification) {
            // These persistent notifications are replaced every timer tick.
            // Refresh their progress text without turning a read item unread or
            // moving its original receipt time forward on every update.
            snapshot = NotificationHistory.preserveReplacementState(
                root.notificationHistory, root.pendingNotificationHistoryEntries, snapshot
            )
        }
        root.queueNotificationHistorySnapshot(snapshot)
        return true
    }

    function findTrackedNotification(notificationId) {
        var targetId = String(notificationId === undefined || notificationId === null ? "" : notificationId)
        if (targetId === "") return null
        var tracked = NotificationDnd.arrayLikeValues(notificationServer.trackedNotifications.values)
        for (var i = 0; i < tracked.length; ++i) {
            if (NotificationDnd.notificationId(tracked[i]) === targetId)
                return tracked[i]
        }
        return null
    }

    function scheduleTrackedNotificationRefresh(notification) {
        if (!root.notificationsModuleEnabled || !notification) return
        var scheduledGeneration = root.notificationModuleGeneration
        var id = NotificationDnd.notificationId(notification)
        if (id === "") return
        var pending = Object.assign({}, root.pendingNotificationRefreshIds || ({}))
        if (Number(pending[id]) === scheduledGeneration) return
        pending[id] = scheduledGeneration
        root.pendingNotificationRefreshIds = pending

        Qt.callLater(function() {
            root.pendingNotificationRefreshIds = NotificationLifecycle.clearPendingRefreshForGeneration(
                root.pendingNotificationRefreshIds, id, scheduledGeneration)
            if (!NotificationLifecycle.canProcessDeferredRefresh(
                        scheduledGeneration, root.notificationModuleGeneration,
                        root.notificationsModuleEnabled)) return

            var current = root.findTrackedNotification(id)
            if (!current || current.tracked !== true) return
            root.recordNotificationSender(current)
            root.recordNotificationHistory(current, Date.now())
            root.reconcileDndNotifications(id)
        })
    }

    function acceptNotification(notification) {
        if (!root.notificationsModuleEnabled || !notification) return false
        // lastGeneration notifications are intentionally adopted again after a
        // Quickshell reload: this rebuilds the runtime sender catalog and the
        // memory-only history from notifications that are still tracked. The
        // history upsert is ID-based, so the same object never duplicates an entry.
        root.recordNotificationSender(notification)
        root.recordNotificationHistory(notification, Date.now())
        if (NotificationDnd.shouldSuppress(
                    notification, Config.notificationsDoNotDisturb,
                    Config.notificationsDndAllowedApps, Config.notificationsDndBlockedApps,
                    Config.notificationsSeenSenders))
            root.suppressNotification(notification)
        notification.tracked = true
        return true
    }

    function dismissTrackedNotifications() {
        var tracked = NotificationDnd.arrayLikeValues(notificationServer.trackedNotifications.values)
        root.pendingNotificationRefreshIds = ({})
        root.pendingNotificationHistoryEntries = []
        notificationHistoryFlushTimer.stop()
        root.notificationHistoryFlushScheduled = false
        root.notificationHistoryFlushGeneration = -1
        root.dndSuppressedNotificationIds = ({})
        root.dndSuppressedRecords = []
        root.dndMemoryHistory = []
        var bulkIds = ({})
        for (var trackedIndex = 0; trackedIndex < tracked.length; ++trackedIndex) {
            var trackedNotification = tracked[trackedIndex]
            if (!trackedNotification || !trackedNotification.tracked) continue
            var trackedId = NotificationDnd.notificationId(trackedNotification)
            if (trackedId !== "") bulkIds[trackedId] = true
        }
        root.bulkDismissNotificationIds = bulkIds
        root.bulkDismissInProgress = true
        try {
            for (var i = 0; i < tracked.length; ++i) {
                var notification = tracked[i]
                if (notification && notification.tracked)
                    notification.dismiss()
            }
        } finally {
            root.bulkDismissInProgress = false
            root.scheduleBulkDismissPrune()
        }
    }

    function clearNotificationHistory() {
        root.notificationHistory = []
    }

    function removeNotificationHistoryEntry(entryId) {
        var current = root.notificationHistory || []
        var nextHistory = NotificationHistory.removeEntryById(current, entryId)
        if (nextHistory.length !== current.length)
            root.notificationHistory = nextHistory
    }

    function removeNotificationHistoryGroup(appGroup) {
        var current = root.notificationHistory || []
        var nextHistory = NotificationHistory.removeGroupByApp(current, appGroup)
        if (nextHistory.length !== current.length)
            root.notificationHistory = nextHistory
    }

    function scheduleNotificationHistoryPrune() {
        var nextExpiry = NotificationHistory.nextExpiryAt(
            root.notificationHistory, root.notificationHistoryRetentionDays
        )
        if (!(nextExpiry > 0)) {
            notificationHistoryPruneTimer.stop()
            return
        }

        // QTimer intervals are bounded to signed 32-bit milliseconds. For
        // longer retention windows, wake at the safe maximum and recompute.
        var remaining = Math.max(1, Math.ceil(nextExpiry - Date.now()))
        notificationHistoryPruneTimer.interval = Math.min(2147483647, remaining)
        notificationHistoryPruneTimer.restart()
    }

    function pruneNotificationHistory() {
        var current = root.notificationHistory || []
        var retained = NotificationHistory.pruneEntries(
            current, Date.now(), root.notificationHistoryRetentionDays, root.notificationHistoryLimit
        )
        if (retained.length !== current.length)
            root.notificationHistory = retained
        root.scheduleNotificationHistoryPrune()
    }

    function markNotificationHistoryRead() {
        root.notificationHistory = NotificationHistory.markAllRead(root.notificationHistory)
        // Include snapshots waiting for the next coalesced flush. Otherwise an
        // already received timer tick could be committed as unread immediately
        // after the user opened the history view.
        var pending = Array.isArray(root.pendingNotificationHistoryEntries)
            ? root.pendingNotificationHistoryEntries : []
        root.pendingNotificationHistoryEntries = pending.map(function(entry) {
            if (!entry || entry.unread !== true) return entry
            var copy = Object.assign({}, entry)
            copy.unread = false
            return copy
        })
    }

    function trimNotificationHistory() {
        root.pruneNotificationHistory()
    }

    function suppressNotification(notification, resetDeadline) {
        var id = NotificationDnd.notificationId(notification)
        if (id === "") return

        var now = Date.now()
        var nextIds = Object.assign({}, root.dndSuppressedNotificationIds || ({}))
        nextIds[id] = true
        root.dndSuppressedNotificationIds = nextIds

        var timeout = root.notificationTimeout(notification)
        var nextRecords = NotificationLifecycle.upsertSuppressedRecord(
            root.dndSuppressedRecords, notification, now, timeout, resetDeadline === true
        )

        var overflowRecords = []
        if (nextRecords.length > root.dndMemoryHistoryLimit) {
            overflowRecords = nextRecords.splice(0, nextRecords.length - root.dndMemoryHistoryLimit)
        }
        root.dndSuppressedRecords = nextRecords

        var snapshot = NotificationDnd.snapshot(notification, now)
        if (snapshot) {
            var hints = notification.hints || ({})
            if (String(hints["x-qsw-timer-remaining"] || "") === "1") {
                // The same persistent timer notification can become visible
                // when DND is disabled and suppressed again later. Keep its
                // original event time from History instead of moving it to the
                // moment DND was re-enabled.
                snapshot.receivedAt = NotificationHistory.preservedReceiptTime(
                    root.notificationHistory, root.pendingNotificationHistoryEntries, snapshot
                )
                root.dndMemoryHistory = NotificationDnd.upsertTimerRemainingSnapshot(
                    root.dndMemoryHistory, snapshot, root.dndMemoryHistoryLimit
                )
            } else {
                var nextHistory = (root.dndMemoryHistory || []).filter(function(entry) { return String(entry.id) !== id })
                nextHistory.push(snapshot)
                if (nextHistory.length > root.dndMemoryHistoryLimit)
                    nextHistory = nextHistory.slice(nextHistory.length - root.dndMemoryHistoryLimit)
                root.dndMemoryHistory = nextHistory
            }
        }

        // A bounded queue prevents never-expiring notifications from accumulating
        // unlimited retained server objects while DND is active.
        for (var i = 0; i < overflowRecords.length; ++i) {
            var dropped = overflowRecords[i] && overflowRecords[i].notification
            if (dropped && dropped.tracked)
                dropped.expire()
        }
    }

    function suppressTrackedNotifications() {
        root.reconcileDndNotifications()
    }

    function reconcileDndNotifications(resetDeadlineForId) {
        var resetId = resetDeadlineForId === undefined || resetDeadlineForId === null ? "" : String(resetDeadlineForId)
        var tracked = notificationServer && notificationServer.trackedNotifications
            ? notificationServer.trackedNotifications.values : []
        var visibleIds = ({})
        for (var i = 0; i < tracked.length; ++i) {
            var notification = tracked[i]
            var id = NotificationDnd.notificationId(notification)
            if (id === "") continue
            if (NotificationDnd.shouldSuppress(
                        notification, Config.notificationsDoNotDisturb,
                        Config.notificationsDndAllowedApps, Config.notificationsDndBlockedApps,
                        Config.notificationsSeenSenders)) {
                root.suppressNotification(notification, resetId !== "" && resetId === id)
            } else {
                visibleIds[id] = true
            }
        }

        var nextIds = Object.assign({}, root.dndSuppressedNotificationIds || ({}))
        for (var visibleId in visibleIds) delete nextIds[visibleId]
        root.dndSuppressedNotificationIds = nextIds
        root.dndSuppressedRecords = (root.dndSuppressedRecords || []).filter(function(record) {
            return record && visibleIds[String(record.id)] !== true
        })
        root.dndMemoryHistory = (root.dndMemoryHistory || []).filter(function(entry) {
            return entry && visibleIds[String(entry.id)] !== true
        })
    }

    function pruneSuppressedNotifications() {
        var tracked = notificationServer && notificationServer.trackedNotifications
            ? notificationServer.trackedNotifications.values : []
        root.dndSuppressedNotificationIds = NotificationDnd.pruneSuppressedIds(
            root.dndSuppressedNotificationIds, tracked)
        root.dndSuppressedRecords = NotificationDnd.pruneRecords(root.dndSuppressedRecords, tracked)
        // A notification may disappear while DND is active (for example, a
        // timer finishes or is deleted). Its retained DND snapshot must be
        // removed with its suppression ID and expiry record.
        root.dndMemoryHistory = NotificationDnd.pruneRecords(root.dndMemoryHistory, tracked)
    }

    function nextSuppressedExpirationAt() {
        var records = Array.isArray(root.dndSuppressedRecords) ? root.dndSuppressedRecords : []
        var next = 0
        for (var i = 0; i < records.length; ++i) {
            var expiresAt = Number(records[i] && records[i].expiresAt || 0)
            if (expiresAt > 0 && (next === 0 || expiresAt < next)) next = expiresAt
        }
        return next
    }

    function scheduleSuppressedExpiration() {
        var next = root.nextSuppressedExpirationAt()
        if (next <= 0) {
            dndSuppressedExpirationTimer.stop()
            return
        }
        dndSuppressedExpirationTimer.interval = Math.max(1, Math.ceil(next - Date.now()))
        dndSuppressedExpirationTimer.restart()
    }

    function expireSuppressedNotifications() {
        var now = Date.now()
        var tracked = notificationServer && notificationServer.trackedNotifications
            ? notificationServer.trackedNotifications.values : []
        var trackedIds = NotificationDnd.trackedIdSet(tracked)
        var keep = []
        var due = []
        var records = root.dndSuppressedRecords || []
        for (var i = 0; i < records.length; ++i) {
            var record = records[i]
            if (!record || trackedIds[String(record.id)] !== true)
                continue
            if (Number(record.expiresAt) > 0 && now >= Number(record.expiresAt))
                due.push(record)
            else
                keep.push(record)
        }
        root.dndSuppressedRecords = keep
        for (var j = 0; j < due.length; ++j) {
            var notification = due[j].notification
            if (notification && notification.tracked)
                notification.expire()
        }
    }

    onLayoutEditModeChanged: {
        if (!root.layoutEditMode)
            root.cancelLayoutDrag()
    }

    function escapeNotificationText(value) {
        // Notification bodies can contain both markup and ordinary text. Escape
        // literal HTML metacharacters in text nodes so comparisons such as
        // "5 < 10 and 10 > 5" remain visible when rendered as RichText. Keep
        // already-formed character references intact.
        return String(value || "")
            .replace(/&(?!(?:#\d+|#x[\da-f]+|[a-z][a-z0-9]+);)/gi, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
    }

    function escapeNotificationAttribute(value) {
        return escapeNotificationText(value).split(String.fromCharCode(34)).join("&quot;")
    }

    function safeNotificationColor(value) {
        // Pango's span foreground/background attributes are values, not arbitrary
        // HTML/CSS. Accept common CSS color names, hexadecimal colors, and numeric
        // rgb()/rgba() forms; reject values that could inject extra CSS properties.
        const color = String(value || "").trim()
        if (/^[a-z]{1,24}$/i.test(color)) return color.toLowerCase()
        if (/^#(?:[0-9a-f]{3}|[0-9a-f]{4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(color)) return color
        if (/^rgba?\(\s*[0-9.]+%?(?:\s*,\s*[0-9.]+%?){2}(?:\s*,\s*[0-9.]+%?)?\s*\)$/i.test(color)) return color
        return ""
    }

    function formatNotificationTag(tag, linkStyle) {
        return NotificationMarkup.formatTag(root, tag, linkStyle)
    }

    function formatNotificationBody(body) {
        // Preserve explicit line breaks as supported markup, but escape every
        // intervening text node. Only the small notification-markup subset is
        // passed through as actual rich text; literal <, > and & are displayed.
        const normalized = String(body || "").replace(/\r\n|\r|\n/g, "<br>")
        const linkStyle = "color: " + String(Config.accent) + "; text-decoration: underline;"
        const markupPattern = /<\/?(?:b|strong|i|em|u|a|br|html|tt|span)(?=\s|\/?>)[^<>]*>/gi
        let output = ""
        let lastIndex = 0
        let match

        while ((match = markupPattern.exec(normalized)) !== null) {
            output += escapeNotificationText(normalized.slice(lastIndex, match.index))
            output += root.formatNotificationTag(match[0], linkStyle)
            lastIndex = markupPattern.lastIndex
        }

        output += escapeNotificationText(normalized.slice(lastIndex))
        return output
    }

    function notificationIconSource(notification) {
        const icon = notification ? String(notification.appIcon || "").trim() : ""

        // Notifications may provide either an icon-theme name or an absolute/URL path.
        // Keep explicit paths as-is; for theme names, verify that the icon actually
        // exists before accepting it. An unknown name must not block the desktop-entry
        // fallback (Quickshell's appIcon contains the explicit name when one was sent).
        if (icon.startsWith("/") || /^(file|qrc|image|https?):/i.test(icon))
            return icon

        if (icon) {
            const resolvedExplicitIcon = Quickshell.iconPath(icon, true)
            if (String(resolvedExplicitIcon || "").length > 0)
                return resolvedExplicitIcon
        }

        // Quickshell normally resolves a desktop entry when appIcon is empty. If an
        // application supplies an invalid non-empty appIcon, resolve the associated
        // entry explicitly before falling back to the generic information icon.
        const desktopEntryId = notification ? String(notification.desktopEntry || "").trim() : ""
        if (desktopEntryId) {
            const desktopEntry = DesktopEntries.byId(desktopEntryId)
            const desktopIcon = desktopEntry && desktopEntry.icon
                ? Quickshell.iconPath(String(desktopEntry.icon), true)
                : ""
            if (String(desktopIcon || "").length > 0)
                return desktopIcon
        }

        return Quickshell.iconPath("dialog-information")
    }

    function notificationDefaultAction(notification) {
        if (!notification || !notification.actions) return null
        const actions = notification.actions
        for (let index = 0; index < actions.length; index++) {
            const action = actions[index]
            if (action && String(action.identifier || "") === "default")
                return action
        }
        return null
    }

    // Prefer the notification's protocol-defined default action: messaging apps
    // use it to open the exact conversation, tab, or item that generated the toast.
    // If no default action is supplied, activate a uniquely identified installed
    // desktop entry. Never guess from an ambiguous display/app name.
    function notificationSenderDesktopEntry(notification) {
        if (!notification) return null
        const senderEntries = Config.notificationsSeenSenders || []
        const installedEntries = DesktopEntries.applications.values || []
        const candidates = NotificationActivation.desktopEntryCandidates(
            notification, senderEntries, installedEntries
        )
        for (let index = 0; index < candidates.length; ++index) {
            const desktopEntryId = String(candidates[index] || "").trim()
            if (!desktopEntryId) continue
            try {
                const entry = DesktopEntries.byId(desktopEntryId)
                if (entry && typeof entry.execute === "function") return entry
            } catch (error) {
                // Continue to the next identity only when this ID cannot resolve.
            }
        }
        return null
    }

    function startNextNotificationWindowActivation() {
        if (notificationWindowActivationProcess.running)
            return

        const queue = Array.isArray(root.pendingNotificationWindowActivationRequests)
            ? root.pendingNotificationWindowActivationRequests.slice() : []
        if (queue.length === 0)
            return

        const request = queue.shift()
        root.pendingNotificationWindowActivationRequests = queue
        root.activeNotificationWindowActivationRequest = request
        notificationWindowActivationProcess.command = [
            Quickshell.shellDir + "/scripts/activate-notification-window"
        ].concat(request.identifiers)
        notificationWindowActivationProcess.running = true
    }

    function enqueueNotificationWindowActivationRequest(request) {
        if (!request || !Array.isArray(request.identifiers) || request.identifiers.length === 0)
            return false

        const queue = Array.isArray(root.pendingNotificationWindowActivationRequests)
            ? root.pendingNotificationWindowActivationRequests.slice() : []
        // Never silently discard a queued Telegram action: the caller can safely
        // fall back to the ordinary action-first path when the small queue is full.
        if (queue.length >= 4)
            return false

        queue.push(request)
        root.pendingNotificationWindowActivationRequests = queue
        root.startNextNotificationWindowActivation()
        return true
    }

    function requestNotificationWindowActivation(notification, desktopEntry) {
        const identifiers = NotificationActivation.windowActivationIdentifiers(notification, desktopEntry)
        return root.enqueueNotificationWindowActivationRequest({
            identifiers: identifiers,
            activateDefaultActionAfterRaise: false
        })
    }

    function requestTelegramWindowActivationBeforeDefaultAction(notification, defaultAction, desktopEntry) {
        const identifiers = NotificationActivation.windowActivationIdentifiers(notification, desktopEntry)
        return root.enqueueNotificationWindowActivationRequest({
            identifiers: identifiers,
            activateDefaultActionAfterRaise: true,
            notification: notification,
            defaultAction: defaultAction,
            desktopEntry: desktopEntry
        })
    }

    function requestTelegramComposerFocus() {
        root.pendingTelegramComposerFocusRequests = Math.min(
            4, root.pendingTelegramComposerFocusRequests + 1
        )
        root.startNextTelegramComposerFocusRequest()
    }

    function startNextTelegramComposerFocusRequest() {
        if (telegramComposerFocusProcess.running
                || root.pendingTelegramComposerFocusRequests <= 0)
            return

        root.pendingTelegramComposerFocusRequests -= 1
        telegramComposerFocusProcess.command = [
            Quickshell.shellDir + "/scripts/focus-telegram-composer"
        ]
        telegramComposerFocusProcess.running = true
    }

    function finishNotificationActivation(notification, defaultAction, desktopEntry, raiseAfterAction, focusTelegramComposer) {
        const activation = NotificationActivation.activate(
            defaultAction,
            desktopEntry,
            function() { return root.notificationSenderDesktopEntry(notification) }
        )
        if (activation.defaultError)
            console.warn("Notifications: default action failed:", activation.defaultError)
        if (activation.resolutionError)
            console.warn("Notifications: sender resolution failed:", activation.resolutionError)
        if (activation.error)
            console.warn("Notifications: application activation failed:", activation.error)
        if (!activation.success) return false

        if (focusTelegramComposer === true && activation.source === "default")
            root.requestTelegramComposerFocus()

        if (raiseAfterAction) {
            // The protocol default action opens the exact conversation. For apps
            // other than Telegram, preserve the established post-action KWin raise.
            const windowEntry = desktopEntry || root.notificationSenderDesktopEntry(notification)
            root.requestNotificationWindowActivation(notification, windowEntry)
        }

        // Generic app launch has no protocol ActionInvoked lifecycle, so dismiss
        // the tracked card after DesktopEntry execution. A successful default
        // action remains responsible for its own notification lifecycle.
        if (activation.source === "desktopEntry"
                && notification && notification.tracked
                && typeof notification.dismiss === "function")
            notification.dismiss()
        return true
    }

    function handleNotificationWindowActivationFinished() {
        const request = root.activeNotificationWindowActivationRequest
        root.activeNotificationWindowActivationRequest = null

        if (request && request.activateDefaultActionAfterRaise === true) {
            // KWin has now completed its normal activation path. Invoke Telegram's
            // conversation-specific action afterwards so it can establish its own
            // final internal focus instead of being refocused by a later window raise.
            root.finishNotificationActivation(
                request.notification,
                request.defaultAction,
                request.desktopEntry,
                false,
                true
            )
        }

        root.startNextNotificationWindowActivation()
    }

    function activateNotification(notification, defaultAction, desktopEntry) {
        const windowEntry = desktopEntry || root.notificationSenderDesktopEntry(notification)
        if (defaultAction && typeof defaultAction.invoke === "function"
                && NotificationActivation.isTelegramNotification(notification, windowEntry)) {
            if (root.requestTelegramWindowActivationBeforeDefaultAction(
                        notification, defaultAction, windowEntry))
                return true
        }

        return root.finishNotificationActivation(notification, defaultAction, desktopEntry, true)
    }

    Process {
        id: notificationWindowActivationProcess
        command: []
        running: false
        onExited: root.handleNotificationWindowActivationFinished()
    }

    Process {
        id: telegramComposerFocusProcess
        command: []
        running: false
        onExited: root.startNextTelegramComposerFocusRequest()
    }

    function notificationBodyImageSource(notification) {
        if (!notification) return ""

        // Notification.image is normalized by Quickshell through its icon image
        // provider. That provider can return a black/magenta missing texture for
        // unknown paths, so prefer the raw image-path hint when available.
        // Local filesystem paths are validated asynchronously before being assigned
        // to Image.source, avoiding both the missing texture and Qt's Cannot open
        // warning for nonexistent files.
        const hints = notification.hints || ({})
        const rawPath = String(hints["image-path"] || hints["image_path"] || "").trim()
        if (rawPath.length > 0) {
            if (/^file:/i.test(rawPath) || /^(?:https?|qrc|image):/i.test(rawPath))
                return rawPath

            if (rawPath.startsWith("/"))
                return "file://" + rawPath

            const checkedIconSource = Quickshell.iconPath(rawPath, true)
            return String(checkedIconSource || "")
        }

        // image-data is consumed by Quickshell and exposed through Notification.image.
        return String(notification.image || "").trim()
    }

    function notificationHasImagePath(notification) {
        if (!notification) return false
        const hints = notification.hints || ({})
        return String(hints["image-path"] || hints["image_path"] || "").trim().length > 0
    }

    function notificationImageLooksLikeLeadingIcon(width, height) {
        const w = Number(width) || 0
        const h = Number(height) || 0
        const larger = Math.max(w, h)
        const smaller = Math.min(w, h)
        // image-data is also used for real attachments. Promote only compact,
        // almost-square images (for example GitLab project/sender logos) to the
        // leading visual; landscape screenshots remain below the message body.
        return smaller >= 24 && larger <= 256 && smaller / Math.max(1, larger) >= 0.85
    }

    function notificationLocalImagePath(notification) {
        if (!notification) return ""
        const hints = notification.hints || ({})
        const rawPath = String(hints["image-path"] || hints["image_path"] || "").trim()
        if (!rawPath) return ""

        if (rawPath.startsWith("/")) return rawPath

        // Accept local file URIs with an empty or localhost authority. Remote file
        // authorities are not treated as local filesystem paths.
        let match = /^file:\/\/(?:localhost)?(\/[^?#]*)$/i.exec(rawPath)
        if (!match) match = /^file:(\/[^?#]*)$/i.exec(rawPath)
        if (!match) return ""

        try {
            return decodeURIComponent(match[1])
        } catch (error) {
            return match[1]
        }
    }

    function notificationIsMessenger(notification) {
        if (!notification) return false

        // Messaging clients commonly send the sender's avatar through image-data
        // or image-path. Treat that image as a portrait beside the message instead
        // of as a wide attachment preview below the text. Keep this deliberately
        // limited to recognizable messaging clients so media notifications from
        // other applications retain their existing preview behavior.
        const identity = [notification.appName, notification.desktopEntry]
            .map(function(value) { return String(value || "").toLowerCase() })
            .join(" ")
        return /telegram|discord|signal|whatsapp|element|matrix|slack|mattermost|teams|skype|thunderbird|wechat|wire| zulip /.test(" " + identity.replace(/[^a-z0-9]+/g, " ") + " ")
    }

    function notificationHasBody(notification) {
        return notification !== null && String(notification.body || "").trim().length > 0
    }

    function notificationHasSummary(notification) {
        return notification !== null && String(notification.summary || "").trim().length > 0
    }

    function notificationProgressValue(notification) {
        // int:value is a widely used notification hint for a percentage bar.
        // Quickshell exposes the incoming hint dictionary as a JavaScript object.
        // Only show determinate values in the 0..100 range; ignore absent or
        // malformed hints so ordinary notifications keep their compact layout.
        if (notification === null || notification.hints === null || notification.hints === undefined)
            return -1

        const hints = notification.hints
        const rawValue = hints["value"]
        if (rawValue === null || rawValue === undefined || String(rawValue).trim() === "")
            return -1

        const value = Number(rawValue)
        if (!isFinite(value) || Math.floor(value) !== value || value < 0 || value > 100)
            return -1
        return value
    }

    // The freedesktop notification protocol uses -1 to ask the server to pick
    // a timeout. Use the independently configured defaults for normal and
    // critical urgency; a timeout of 0 always means no automatic expiry.
    readonly property int defaultNotificationTimeout: Math.max(0, Math.round(Number(Config.notificationsDefaultTimeout) || 0))
    readonly property int defaultCriticalNotificationTimeout: Math.max(0, Math.round(Number(Config.notificationsCriticalTimeout) || 0))

    function notificationTimeout(notification) {
        if (notification === null || notification === undefined)
            return 0

        const rawTimeout = notification.expireTimeout
        if (rawTimeout === null || rawTimeout === undefined || String(rawTimeout).trim() === "")
            return notification.urgency === NotificationUrgency.Critical
                ? root.defaultCriticalNotificationTimeout : root.defaultNotificationTimeout

        const timeout = Number(rawTimeout)
        if (!isFinite(timeout))
            return notification.urgency === NotificationUrgency.Critical
                ? root.defaultCriticalNotificationTimeout : root.defaultNotificationTimeout
        if (timeout === 0) return 0
        if (timeout > 0) return timeout

        // The spec recommends that critical notifications not auto-expire by
        // default. Their fallback timeout is independently configurable; zero
        // retains the persistent behavior.
        if (notification.urgency === NotificationUrgency.Critical)
            return root.defaultCriticalNotificationTimeout
        return root.defaultNotificationTimeout
    }

    readonly property real notificationUiScale: Config.moduleUiScale()
    readonly property int notificationCardBaseWidth: Math.max(280, Math.min(600,
        Number(Settings.geometry && Settings.geometry.notifications && Settings.geometry.notifications[2])
            || Number(Config.notificationsCardWidth) || 380))
    readonly property int notificationCardWidth: Math.round(notificationCardBaseWidth * notificationUiScale)
    readonly property int notificationMaxHeight: Math.round(Math.max(0, Math.min(10000,
        Number(Settings.geometry && Settings.geometry.notifications && Settings.geometry.notifications[3]) || 0)) * notificationUiScale)
    readonly property int notificationImageHeight: Math.round(Math.max(0, Math.min(320, Number(Config.notificationsImageHeight) || 0)) * notificationUiScale)
    readonly property int notificationLeadingVisualSize: Math.round(Math.max(24, Math.min(72, Number(Config.notificationsLeadingVisualSize) || 48)) * notificationUiScale)
    readonly property int notificationLeadingVisualRadius: Math.max(0, Math.min(notificationLeadingVisualSize / 2, Math.round(Number(Config.notificationsLeadingVisualRadius) * notificationUiScale)))
    readonly property int notificationCardPadding: Math.round(Math.max(0, Math.min(32, Number(Config.notificationsCardPadding))) * notificationUiScale)
    readonly property int notificationCardSpacing: Math.max(0, Math.round(Number(Config.notificationsCardSpacing) * notificationUiScale))
    readonly property int notificationFrameRadius: Math.max(0, Math.round(Config.scaledCornerRadius(Config.frameRadius) * notificationUiScale))
    readonly property int notificationFrameBorderWidth: Settings.moduleFrames.notifications !== false && Config.cardBordersEnabled
        ? Math.max(1, Math.round(Config.frameBorderWidth * notificationUiScale)) : 0
    readonly property int notificationScrollbarWidth: Math.max(4, Math.round(6 * notificationUiScale))
    readonly property int notificationTimeoutIndicatorHeight: Math.max(1, Math.round(3 * notificationUiScale))
    readonly property int notificationSummaryFontSize: Math.max(8, Math.min(32, Number(Config.notificationsSummaryFontSize) || 14))
    readonly property int notificationAppNameFontSize: Math.max(8, Math.min(24, Number(Config.notificationsAppNameFontSize) || 11))
    readonly property int notificationBodyFontSize: Math.max(8, Math.min(32, Number(Config.notificationsBodyFontSize) || 12))
    readonly property int notificationTransitionDuration: Config.animationDurationForProfile(
        true, Config.animationNotificationsMorphProfile, Config.animationNotificationsMorphDuration, "appearance")
    // Card entrance/exit direction is independent from queue reflow. A disabled
    // shared profile always wins and makes both transitions immediate.
    readonly property string notificationCardAnimationStyle: NotificationAnimation.effectiveStyle(
        Config.animationNotificationsVisibilityProfile, Config.animationNotificationsVisibilityStyle)
    readonly property int notificationCardVisibilityDuration: NotificationAnimation.visibilityDuration(
        notificationCardAnimationStyle, Config.animationDuration(Config.animationNotificationsMorphDuration, "appearance"))

    readonly property int notificationImageGap: Math.round(8 * root.notificationUiScale)
    readonly property int progressBarHeight: Math.max(1, Math.round(5 * root.notificationUiScale))
    readonly property int progressBarGap: Math.round(8 * root.notificationUiScale)

    function notificationCardHeight(summaryHeight, bodyHeight, hasBody, hasProgress, hasImage, hasLeadingVisual, paddingOverride, leadingVisualSizeOverride, appNameFontSizeOverride, progressHeightOverride, progressGapOverride) {
        // Summary/body text and the optional image preview are measured or capped
        // independently from the delegate geometry, avoiding height-binding loops.
        const measuredSummaryHeight = Math.max(0, Number(summaryHeight) || 0)
        const cardPadding = isFinite(Number(paddingOverride)) ? Math.max(0, Number(paddingOverride)) : root.notificationCardPadding
        const leadingVisualSize = isFinite(Number(leadingVisualSizeOverride)) ? Math.max(0, Number(leadingVisualSizeOverride)) : root.notificationLeadingVisualSize
        const appNameFontSize = isFinite(Number(appNameFontSizeOverride)) ? Math.max(8, Number(appNameFontSizeOverride)) : root.notificationAppNameFontSize
        const effectiveProgressHeight = isFinite(Number(progressHeightOverride)) ? Math.max(1, Number(progressHeightOverride)) : progressBarHeight
        const effectiveProgressGap = isFinite(Number(progressGapOverride)) ? Math.max(0, Number(progressGapOverride)) : progressBarGap
        const hasAppName = Config.notificationsShowAppName !== false
        const appNameBottomOffset = hasAppName
            ? cardPadding + appNameFontSize + Math.round(2 * root.notificationUiScale)
            : cardPadding
        const summaryTopOffset = hasAppName
            ? appNameBottomOffset + Math.round(3 * root.notificationUiScale)
            : cardPadding
        const progressSpace = hasProgress ? effectiveProgressGap + effectiveProgressHeight : 0
        const imageSpace = hasImage ? notificationImageGap + notificationImageHeight : 0

        if (!hasBody && !hasImage) {
            // Summary-only cards retain a consistent minimum and bottom inset.
            const summaryBottomSpace = cardPadding
            const leadingVisualMinimum = hasLeadingVisual ? leadingVisualSize + cardPadding * 2 : 0
            return Math.max(leadingVisualMinimum, Math.round(52 * root.notificationUiScale), Math.ceil(summaryTopOffset + measuredSummaryHeight + summaryBottomSpace + progressSpace))
        }

        const measuredBodyHeight = Math.max(0, Number(bodyHeight) || 0)
        // An empty summary contributes no row or extra gap: start the body
        // directly below the app/source label instead of reserving phantom space.
        const bodyTopOffset = summaryTopOffset + measuredSummaryHeight + (measuredSummaryHeight > 0 ? Math.round(3 * root.notificationUiScale) : 0)
        const contentBottomOffset = hasBody
            ? bodyTopOffset + measuredBodyHeight
            : (measuredSummaryHeight > 0 ? summaryTopOffset + measuredSummaryHeight : appNameBottomOffset)
        const bottomSpace = cardPadding
        // Reserve image height only when an image hint is present and successfully
        // loadable. Long bodies still grow according to their independent Text measure.
        const minimumCardHeight = hasLeadingVisual
            ? leadingVisualSize + cardPadding * 2
            : (measuredSummaryHeight > 0 ? summaryTopOffset + measuredSummaryHeight + cardPadding : appNameBottomOffset + cardPadding)
        return Math.max(minimumCardHeight, Math.ceil(contentBottomOffset + imageSpace + bottomSpace + progressSpace))
    }

    // Quickshell acquires org.freedesktop.Notifications when this process-wide
    // bridge initializes; stop Dunst before launching Quickshell to avoid a
    // D-Bus name ownership conflict. The module toggle does not release it.
    NotificationServer {
        id: notificationServer
        // Quickshell re-emits live tracked notifications after a shell reload and
        // sets lastGeneration=true; acceptNotification deliberately re-adopts them.
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: function(notification) {
            // When the module is disabled, leave the item untracked. Quickshell
            // closes/discards it; no sender, history or popup state is created.
            root.acceptNotification(notification)
        }
    }

    // A freedesktop Notify call with replacesId updates the existing C++ object
    // in-place. Quickshell emits property-change signals but not a second
    // NotificationServer.notification signal for that update, so watch every
    // tracked object (including DND-hidden notifications) independently of UI rows.
    Instantiator {
        model: notificationServer.trackedNotifications
        delegate: Connections {
            target: modelData
            ignoreUnknownSignals: true
            function onAppNameChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onDesktopEntryChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onAppIconChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onSummaryChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onBodyChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onUrgencyChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onExpireTimeoutChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onImageChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onActionsChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onHasActionIconsChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onResidentChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onTransientChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onHasInlineReplyChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onInlineReplyPlaceholderChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
            function onHintsChanged() { root.scheduleTrackedNotificationRefresh(modelData) }
        }
    }

    Connections {
        target: Config
        function onNotificationsDoNotDisturbChanged() { root.reconcileDndNotifications() }
        function onNotificationsDndAllowedAppsChanged() { root.reconcileDndNotifications() }
        function onNotificationsDndBlockedAppsChanged() { root.reconcileDndNotifications() }
    }

    Connections {
        target: notificationServer
        function onTrackedNotificationsChanged() {
            root.pruneSuppressedNotifications()
            root.scheduleBulkDismissPrune()
        }
    }

    ScriptModel {
        id: visibleNotificationModel
        comparisonMode: ObjectComparison.Identity
        values: NotificationDnd.visibleNotifications(
            notificationServer.trackedNotifications.values,
            root.dndSuppressedNotificationIds)
    }

    // Wake once at the nearest DND retention deadline rather than polling
    // every 250 ms while suppressed notifications are waiting to expire.
    Timer {
        id: dndSuppressedExpirationTimer
        interval: 1
        repeat: false
        onTriggered: root.expireSuppressedNotifications()
    }

    // One shared clock replaces a repeating expiry Timer in every delegate.
    // Cards pause by unregistering while hovered, off-screen, removed or persistent.
    Timer {
        id: notificationTimeoutScheduler
        interval: Config.notificationsShowTimeoutIndicator ? 16 : 100
        repeat: true
        running: root.notificationsModuleEnabled && root.activeNotificationTimeoutCards.length > 0
        onTriggered: root.advanceNotificationTimeoutCards(Date.now())
    }

    Timer {
        id: notificationHistoryFlushTimer
        // A single frame-sized window coalesces notification bursts without
        // making the Dashboard history visibly lag behind incoming events.
        interval: 16
        repeat: false
        onTriggered: root.flushNotificationHistoryBatch()
    }

    // History age pruning sleeps until the oldest retained entry expires.
    // With age retention disabled or an empty history, this timer stays stopped.
    Timer {
        id: notificationHistoryPruneTimer
        interval: 1
        repeat: false
        onTriggered: root.pruneNotificationHistory()
    }

    PanelWindow {
        id: popupWindow
        screen: root.notificationPopupScreen
        // Do not map/unmap this layer surface for individual notifications.
        // KWin applies its window-level fade on map/unmap, which is visible even
        // when a card uses "none" or a pure directional slide animation.
        // Keep a tiny transparent surface mapped while the queue is idle.
        visible: ScreenTopology.surfacesReady && root.notificationPopupScreen !== null
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        // X remains absolute from the selected monitor's left edge. Y is an
        // inset from the configured top or bottom edge, so content can grow
        // upward when the notification stack is bottom-anchored.
        anchors.top: String(Config.notificationsVerticalAnchor || "top") !== "bottom"
        anchors.bottom: String(Config.notificationsVerticalAnchor || "top") === "bottom"
        anchors.left: true
        margins.top: String(Config.notificationsVerticalAnchor || "top") !== "bottom" ? root.notificationCoordinate(1) : 0
        margins.bottom: String(Config.notificationsVerticalAnchor || "top") === "bottom" ? root.notificationCoordinate(1) : 0
        margins.left: root.notificationCoordinate(0)
        onHeightChanged: Settings.notificationsWindowHeight = root.notificationSurfaceActive ? height : 0
        Component.onCompleted: Settings.notificationsWindowHeight = root.notificationSurfaceActive ? height : 0
        implicitWidth: root.notificationSurfaceActive ? root.notificationCardWidth : 1
        implicitHeight: {
            // Keep the mapped idle layer surface at 1x1. This avoids triggering
            // compositor open/close effects when the first/last toast arrives.
            if (!root.notificationSurfaceActive)
                return 1
            // Keep an editable preview available even when the notification queue is empty.
            if (root.layoutEditMode && root.visibleNotificationCount === 0)
                return root.layoutPreviewHeight
            // Zero preserves the natural content-driven height. A positive value
            // limits the notification queue and lets ListView scroll the overflow.
            const measuredContentHeight = Math.max(0, Number(notificationList.contentHeight) || 0)
            const contentHeight = root.activeNotificationExitCount > 0
                ? Math.max(measuredContentHeight, root.notificationListLastContentHeight)
                : measuredContentHeight
            const availableHeight = screen
                ? Math.max(52, screen.height - root.notificationCoordinate(1) - 16)
                : contentHeight
            const screenLimit = screen ? Math.max(180, availableHeight) : contentHeight
            const configuredLimit = root.notificationMaxHeight > 0
                ? Math.min(availableHeight, root.notificationMaxHeight) : screenLimit
            return Math.min(contentHeight, configuredLimit)
        }
        WlrLayershell.layer: WlrLayer.Overlay
        // PanelWindow is intentionally non-focusable for ordinary toasts. A text
        // hover/selection temporarily enables OnDemand focus through this property.
        // QsWindow in Quickshell 0.3.1 does not expose Window.active/activeChanged;
        // focus loss is tracked on the actual TextEdit focus targets below.
        focusable: root.notificationTextFocusCard !== null

        // Apply the shared per-module blur only behind the notification queue.
        // The transparent PanelWindow surface lets the compositor blur the area
        // behind the cards without changing their own text or imagery.
        BackgroundEffect.blurRegion: Region {
            // Never leave an inactive preview as the blur target. The preview
            // item is invisible outside layout-edit mode, but Region can still
            // retain its geometry; use null when the queue and editor are idle.
            item: Settings.moduleBlurEnabled.notifications === true
                ? (root.notificationBlurRegionActive
                    ? notificationList
                    : (root.layoutEditMode ? layoutEditPreview : null))
                : null
            radius: Math.max(0, Config.backgroundBlurRadius)
        }

        Item {
            id: notificationContent
            anchors.fill: parent
            visible: root.notificationSurfaceActive
            opacity: root.layoutDragging ? 0 : 1

            ListView {
                id: notificationList
                anchors.fill: parent
                visible: root.visibleNotificationCount > 0 || root.activeNotificationExitCount > 0
                onContentHeightChanged: {
                    const currentHeight = Math.max(0, Number(contentHeight) || 0)
                    if (currentHeight > 0) {
                        root.notificationListLastContentHeight = root.activeNotificationExitCount > 0
                            ? Math.max(root.notificationListLastContentHeight, currentHeight)
                            : currentHeight
                    }
                }
                spacing: root.notificationCardSpacing
                clip: true
                interactive: true
                boundsBehavior: Flickable.StopAtBounds
                model: visibleNotificationModel

                // The card owns its entrance animation. ListView's add/populate
                // transitions only animate view-managed x/y and were not reliably
                // applied to every ObjectModel insertion/reload path. The delegate
                // now initializes its own opacity/translation on completion and on
                // the attached add signal, guarded against double starts.
                displaced: Transition {
                    NumberAnimation {
                        property: "y"
                        // Queue reflow is part of notification visibility motion.
                        // Use the effective card duration so selecting the per-card
                        // "none" style also disables this otherwise independent slide.
                        duration: root.notificationCardVisibilityDuration
                        easing.type: Config.animationEasingType(Config.animationNotificationsMorphProfile, "enter")
                    }
                }

                // Make overflow discoverable and easy to browse with either a mouse
                // wheel or a touchpad. The scrollbar is shown only when the queue is
                // taller than the usable screen area.
                ScrollBar.vertical: ScrollBar {
                    policy: notificationList.contentHeight > notificationList.height
                        ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                    width: root.notificationScrollbarWidth
                    background: Rectangle {
                        color: Config.baseColor
                        radius: width / 2
                        opacity: 0.45
                    }
                    contentItem: Rectangle {
                        radius: width / 2
                        color: Config.accent
                        opacity: 0.95
                    }
                }

                WheelHandler {
                    target: null
                    enabled: notificationList.contentHeight > notificationList.height
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: function(event) {
                        const maxContentY = Math.max(0, notificationList.contentHeight - notificationList.height)
                        const pixelDelta = Number(event.pixelDelta.y) || 0
                        const angleDelta = Number(event.angleDelta.y) || 0
                        const delta = pixelDelta !== 0 ? pixelDelta : angleDelta / 120 * 64
                        if (delta === 0) return

                        notificationList.contentY = Math.max(0, Math.min(
                            maxContentY,
                            notificationList.contentY - delta
                        ))
                        event.accepted = true
                    }
                }
                delegate: Rectangle {
                    id: card
                    required property var modelData
                    property var notification: modelData || null
                    // Notification is Quickshell.Retainable. The server emits
                    // Notification.closed before removing it from trackedNotifications,
                    // then destroys it after signal handlers return. Keep it alive
                    // for the full lifetime of this delegate so ListView can process
                    // removal and finish a delayed exit transition safely.
                    RetainableLock {
                        object: card.notification
                        locked: card.notification !== null
                    }
                    // A single normalized transition drives opacity and translation.
                    // Style/profile/duration are snapshotted per transition so editing
                    // settings cannot mutate a card while it is already animating.
                    property string activeTransitionStyle: "none"
                    property string activeTransitionProfile: Config.animationNotificationsVisibilityProfile
                    property string activeTransitionPhase: "enter"
                    property int activeTransitionDuration: 0
                    property real transitionProgress: 1
                    readonly property real animatedOpacity: NotificationAnimation.opacityForProgress(
                        activeTransitionStyle, activeTransitionPhase, transitionProgress)
                    readonly property real motionOffsetX: NotificationAnimation.motionOffsetXForProgress(
                        activeTransitionStyle, width, activeTransitionPhase, transitionProgress)
                    readonly property real motionOffsetY: NotificationAnimation.motionOffsetYForProgress(
                        activeTransitionStyle, height, activeTransitionPhase, transitionProgress)
                    property bool entryAnimationStarted: false
                    property bool exitKeepsWindowAlive: false
                    property var defaultAction: root.notificationDefaultAction(notification)
                    property var senderDesktopEntry: defaultAction && typeof defaultAction.invoke === "function"
                        ? null : root.notificationSenderDesktopEntry(notification)
                    property bool summaryTextHovered: false
                    property bool bodyTextHovered: false
                    property bool notificationTextFocusSessionHadFocus: false
                    property string formattedBody: notification ? root.formatNotificationBody(notification.body) : ""
                    // Keep imageSource empty until a local path is confirmed readable.
                    // Assigning a missing file directly would make QQuickImage emit a
                    // Cannot open warning before its Image.Error handler can hide it.
                    property string imageSource: ""
                    property string pendingImageSource: ""
                    property string pendingImagePath: ""
                    property int imageValidationRevision: 0
                    property int activeImageValidationRevision: 0
                    property bool imageSourceInitialized: false
                    // Preserve reactivity when Notify replaces a notification in place:
                    // the notification object can stay the same while its hint map/image
                    // payload changes, so source resolution must follow this snapshot.
                    property string imageHintsSnapshot: {
                        if (!notification) return ""
                        const hints = notification.hints || ({})
                        return String(hints["image-path"] || hints["image_path"] || "")
                            + "\u001f" + String(notification.image || "")
                    }
                    property bool imageLoadFailed: false

                    function notificationTextKeyboardFocusIsActive() {
                        return summaryText.activeFocus || bodyText.activeFocus
                    }

                    function handleNotificationTextKeyboardFocusChanged() {
                        if (notificationTextKeyboardFocusIsActive()) {
                            notificationTextFocusLossTimer.stop()
                            notificationTextFocusSessionHadFocus = true
                            root.notificationTextFocusCard = card
                        } else if (notificationTextFocusSessionHadFocus) {
                            // Allow focus to move between the summary and body editors
                            // before deciding the notification has lost keyboard focus.
                            notificationTextFocusLossTimer.restart()
                        } else {
                            updateNotificationTextKeyboardFocus()
                        }
                    }

                    function updateNotificationTextKeyboardFocus() {
                        const pointerInsideText = summaryTextHovered || bodyTextHovered
                        if (root.notificationTextFocusDeniedCard === card) {
                            if (!pointerInsideText)
                                root.notificationTextFocusDeniedCard = null
                            else {
                                if (root.notificationTextFocusCard === card)
                                    root.notificationTextFocusCard = null
                                return
                            }
                        }

                        // A focus-loss timer is pending. Do not reacquire focus just
                        // because the pointer is still over the text; wait for the
                        // deferred check to distinguish a focus handoff from a blur.
                        if (notificationTextFocusSessionHadFocus && !notificationTextKeyboardFocusIsActive()) {
                            if (!pointerInsideText) {
                                notificationTextFocusLossTimer.stop()
                                notificationTextFocusSessionHadFocus = false
                                if (root.notificationTextFocusCard === card)
                                    root.notificationTextFocusCard = null
                            }
                            return
                        }

                        const wantsKeyboard = pointerInsideText || notificationTextKeyboardFocusIsActive()
                        if (wantsKeyboard) {
                            root.notificationTextFocusCard = card
                        } else if (root.notificationTextFocusCard === card) {
                            root.notificationTextFocusCard = null
                        }
                    }

                    Timer {
                        id: notificationTextFocusLossTimer
                        interval: 100
                        repeat: false
                        onTriggered: {
                            if (!card.notificationTextFocusSessionHadFocus
                                    || card.notificationTextKeyboardFocusIsActive())
                                return

                            card.notificationTextFocusSessionHadFocus = false
                            // Deny immediate focus reacquisition only if the pointer
                            // is still over this card's text when focus is actually lost.
                            if (card.summaryTextHovered || card.bodyTextHovered)
                                root.notificationTextFocusDeniedCard = card
                            else if (root.notificationTextFocusDeniedCard === card)
                                root.notificationTextFocusDeniedCard = null

                            if (root.notificationTextFocusCard === card)
                                root.notificationTextFocusCard = null
                        }
                    }

                    // React to intrinsic image dimensions so compact square image-data
                    // (for example a GitLab project logo emitted by a browser) can be
                    // displayed beside the message instead of after the body text.
                    // Large/landscape image-data remains an attachment preview.
                    readonly property bool imageDataLooksLikeLeadingIcon: imageSource.length > 0
                        && !imageLoadFailed
                        && !root.notificationHasImagePath(notification)
                        && !root.notificationIsMessenger(notification)
                        && notificationImageProbe.status === Image.Ready
                        && root.notificationImageLooksLikeLeadingIcon(
                            notificationImageProbe.implicitWidth, notificationImageProbe.implicitHeight)
                    readonly property bool hasLeadingImage: imageSource.length > 0
                        && !imageLoadFailed
                        && (root.notificationHasImagePath(notification)
                            || root.notificationIsMessenger(notification)
                            || imageDataLooksLikeLeadingIcon)
                    readonly property string appIconSource: notification ? root.notificationIconSource(notification) : ""
                    readonly property bool hasAppIcon: Config.notificationsShowAppIcon
                        && appIconSource.length > 0 && !hasLeadingImage
                    readonly property bool hasLeadingVisual: hasLeadingImage || hasAppIcon
                    readonly property bool hasNotificationImage: Config.notificationsShowBodyImages
                        && root.notificationImageHeight > 0 && imageSource.length > 0
                        && !imageLoadFailed && !hasLeadingImage

                    function updateTimeoutClockRegistration() {
                        const shouldRun = NotificationTimeout.shouldTrackVisibleTimeout(
                            notification !== null,
                            root.notificationsModuleEnabled,
                            removalPending,
                            timeoutExpirationRequested,
                            inViewport,
                            pointerHovered,
                            effectiveTimeout
                        )
                        if (shouldRun === timeoutClockRegistered) return
                        timeoutClockRegistered = shouldRun
                        if (shouldRun) {
                            visibleTimeoutLastTick = Date.now()
                            root.registerNotificationTimeoutCard(card)
                        } else {
                            visibleTimeoutLastTick = 0
                            root.unregisterNotificationTimeoutCard(card)
                        }
                    }

                    function advanceVisibleTimeout(now) {
                        if (!timeoutClockRegistered || notification === null) {
                            updateTimeoutClockRegistration()
                            return
                        }
                        const timeout = Number(effectiveTimeout)
                        const tickNow = Number(now)
                        if (!isFinite(timeout) || timeout <= 0 || !isFinite(tickNow) || tickNow <= 0) {
                            updateTimeoutClockRegistration()
                            return
                        }
                        const tickElapsed = NotificationTimeout.elapsedDelta(visibleTimeoutLastTick, tickNow)
                        visibleTimeoutLastTick = tickNow
                        if (tickElapsed <= 0) return

                        const previousElapsed = Math.max(0, Number(visibleTimeoutElapsed) || 0)
                        const nextElapsed = Math.min(timeout, previousElapsed + tickElapsed)
                        if (nextElapsed <= previousElapsed) return
                        visibleTimeoutElapsed = nextElapsed

                        const nextFraction = NotificationTimeout.remainingFraction(nextElapsed, timeout)
                        if (NotificationTimeout.shouldUpdateIndicator(
                                    remainingTimeoutFraction, nextFraction, 0.001, nextElapsed >= timeout))
                            timeoutIndicatorElapsed = nextElapsed

                        if (nextElapsed >= timeout && !timeoutExpirationRequested) {
                            timeoutExpirationRequested = true
                            updateTimeoutClockRegistration()
                            if (notification) notification.expire()
                        }
                    }

                    function startNotificationEntry() {
                        if (entryAnimationStarted || removalPending || notification === null || root.isNotificationSuppressed(notification))
                            return

                        entryAnimationStarted = true
                        activeTransitionStyle = root.notificationCardAnimationStyle
                        activeTransitionProfile = Config.normalizeAnimationProfile(Config.animationNotificationsVisibilityProfile) || "ease-out"
                        activeTransitionDuration = root.notificationCardVisibilityDuration
                        activeTransitionPhase = "enter"
                        // Starting from zero lets a single progress animation drive
                        // slide position and fade opacity without independent fallbacks.
                        transitionProgress = 0

                        if (!NotificationAnimation.shouldAnimate(activeTransitionStyle, activeTransitionDuration)) {
                            transitionProgress = 1
                            return
                        }
                        entryAnimation.start()
                    }

                    function startNotificationExit(trigger) {
                        if (removalPending) {
                            return
                        }
                        removalPending = true
                        entryAnimation.stop()
                        exitAnimation.stop()
                        if (root.isBulkDismissNotification(notification) || root.isNotificationSuppressed(notification)) {
                            transitionProgress = 1
                            exitKeepsWindowAlive = false
                            ListView.delayRemove = false
                            return
                        }

                        activeTransitionStyle = root.notificationCardAnimationStyle
                        activeTransitionProfile = Config.normalizeAnimationProfile(Config.animationNotificationsVisibilityProfile) || "ease-out"
                        activeTransitionDuration = root.notificationCardVisibilityDuration
                        activeTransitionPhase = "exit"
                        transitionProgress = 0
                        if (!NotificationAnimation.shouldAnimate(activeTransitionStyle, activeTransitionDuration)) {
                            transitionProgress = 1
                            return
                        }

                        // Defer destruction until the explicit exit animation finishes.
                        // The parent window remains visible through activeExitCount.
                        ListView.delayRemove = true
                        exitKeepsWindowAlive = true
                        root.activeNotificationExitCount += 1
                        exitAnimation.start()
                    }

                    function finishNotificationExit() {
                        if (exitKeepsWindowAlive) {
                            exitKeepsWindowAlive = false
                            root.finishNotificationCardExit()
                        }
                        ListView.delayRemove = false
                    }

                    function resolveNotificationImageSource() {
                        imageSourceInitialized = true
                        imageValidationRevision += 1
                        if (imagePathValidationProcess.running)
                            imagePathValidationProcess.running = false

                        pendingImageSource = ""
                        pendingImagePath = ""
                        imageSource = ""
                        imageLoadFailed = false

                        if (!notification) return
                        const candidateSource = root.notificationBodyImageSource(notification)
                        if (!candidateSource) return

                        const localPath = root.notificationLocalImagePath(notification)
                        if (!localPath) {
                            imageSource = candidateSource
                            return
                        }

                        pendingImageSource = candidateSource
                        pendingImagePath = localPath
                        activeImageValidationRevision = imageValidationRevision
                        imagePathValidationProcess.running = true
                    }

                    Process {
                        id: imagePathValidationProcess
                        running: false
                        // Pass the path as an argv item, not interpolated shell text.
                        // Only assign it to Image.source after this check succeeds.
                        command: ["bash", "-c", "test -f \"$1\" && test -r \"$1\"", "notification-image-path-check", card.pendingImagePath]
                        onExited: function(exitCode) {
                            if (card.activeImageValidationRevision !== card.imageValidationRevision)
                                return

                            const candidateSource = card.pendingImageSource
                            card.pendingImageSource = ""
                            card.pendingImagePath = ""
                            if (exitCode === 0 && candidateSource.length > 0) {
                                card.imageSource = candidateSource
                            } else {
                                card.imageSource = ""
                                card.imageLoadFailed = true
                            }
                        }
                    }
                    Image {
                        id: notificationImageProbe
                        visible: false
                        source: card.imageSource
                        asynchronous: true
                        cache: true
                        onStatusChanged: {
                            if (status === Image.Error)
                                card.imageLoadFailed = true
                        }
                    }

                    property int progressValue: root.notificationProgressValue(notification)
                    // Timer remaining-time notifications carry private hints so
                    // their long-duration progress is independent from the card's
                    // auto-dismiss countdown indicator and generic progress toggle.
                    readonly property bool timerRemainingNotification: notification !== null
                        && String((notification.hints || ({}))["x-qsw-timer-remaining"] || "") === "1"
                    readonly property string timerRemainingStyle: timerRemainingNotification
                        ? String((notification.hints || ({}))["x-qsw-timer-style"] || "bar") : "bar"
                    readonly property string timerRemainingDirection: timerRemainingNotification
                        ? String((notification.hints || ({}))["x-qsw-timer-direction"] || "clockwise") : "clockwise"
                    readonly property string timerRemainingBackgroundMode: timerRemainingNotification
                        ? String((notification.hints || ({}))["x-qsw-timer-background-mode"] || "shrink") : "shrink"
                    readonly property string timerRemainingBackgroundDirection: timerRemainingNotification
                        ? String((notification.hints || ({}))["x-qsw-timer-background-direction"] || "left-to-right") : "left-to-right"
                    readonly property bool timerRemainingCompact: timerRemainingNotification
                        && (Config.timerRemainingNotificationCompact === true
                            || String((notification.hints || ({}))["x-qsw-timer-compact"] || "0") === "1")
                    readonly property int effectiveCardPadding: timerRemainingCompact
                        ? Math.max(0, Math.round(root.notificationCardPadding * 0.65)) : root.notificationCardPadding
                    readonly property int effectiveLeadingVisualSize: timerRemainingCompact
                        ? Math.max(16, Math.round(root.notificationLeadingVisualSize * 0.7)) : root.notificationLeadingVisualSize
                    readonly property int effectiveLeadingVisualRadius: Math.min(effectiveLeadingVisualSize / 2,
                        Math.round(root.notificationLeadingVisualRadius * (timerRemainingCompact ? 0.75 : 1)))
                    readonly property int effectiveAppNameFontSize: timerRemainingCompact
                        ? Math.max(8, Math.round(root.notificationAppNameFontSize * 0.9)) : root.notificationAppNameFontSize
                    readonly property int effectiveSummaryFontSize: timerRemainingCompact
                        ? Math.max(8, Math.round(root.notificationSummaryFontSize * 0.9)) : root.notificationSummaryFontSize
                    readonly property int effectiveBodyFontSize: timerRemainingCompact
                        ? Math.max(8, Math.round(root.notificationBodyFontSize * 0.9)) : root.notificationBodyFontSize
                    readonly property int effectiveProgressBarHeight: timerRemainingCompact
                        ? Math.max(1, Math.round(root.progressBarHeight * 0.8)) : root.progressBarHeight
                    readonly property int effectiveProgressBarGap: timerRemainingCompact
                        ? Math.max(0, Math.round(root.progressBarGap * 0.7)) : root.progressBarGap
                    readonly property color timerRemainingColor: {
                        var rawColor = timerRemainingNotification
                            ? String((notification.hints || ({}))["x-qsw-timer-color"] || "").trim() : ""
                        return /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(rawColor) ? rawColor : Config.accent
                    }
                    readonly property real timerRemainingFraction: progressValue >= 0
                        ? Math.max(0, Math.min(1, progressValue / 100)) : 0
                    readonly property bool showsProgressTrack: timerRemainingNotification
                        ? timerRemainingStyle === "bar" : Config.notificationsShowProgress && progressValue >= 0
                    readonly property bool summaryOnly: root.notificationHasSummary(notification)
                        && !root.notificationHasBody(notification) && !hasNotificationImage && !showsProgressTrack
                    visible: notification !== null
                    opacity: animatedOpacity
                    // Start a timeout only while the notification is actually in the
                    // visible viewport. Off-screen queue entries must not expire unseen.
                    property bool inViewport: {
                        if (notification === null || notificationList.height <= 0 || card.height <= 0)
                            return false

                        // Read both properties explicitly so this binding is reevaluated when
                        // the list scrolls or relays out its delegates. mapToItem() returns
                        // the card's actual position in viewport coordinates, avoiding the
                        // parent/contentItem coordinate ambiguity of comparing card.y to
                        // contentY manually.
                        const scrollPosition = notificationList.contentY
                        const delegatePosition = card.y
                        const viewportPosition = card.mapToItem(notificationList, 0, 0)
                        return viewportPosition.y + card.height > 0 && viewportPosition.y < notificationList.height
                    }
                    property real visibleTimeoutElapsed: 0
                    // The display accumulator is quantized independently from exact
                    // expiry time, avoiding unnecessary progress/Canvas updates.
                    property real timeoutIndicatorElapsed: 0
                    property real visibleTimeoutLastTick: 0
                    property bool timeoutClockRegistered: false
                    property bool removalPending: false
                    property bool timeoutExpirationRequested: false
                    property real effectiveTimeout: root.notificationTimeout(notification)
                    readonly property real remainingTimeoutFraction: NotificationTimeout.remainingFraction(timeoutIndicatorElapsed, effectiveTimeout)
                    readonly property bool pointerHovered: cardHoverHandler.hovered
                    property real measuredSummaryHeight: root.notificationHasSummary(notification) ? summaryMeasure.implicitHeight : 0
                    readonly property int textColumnLeftMargin: hasLeadingVisual
                        ? effectiveLeadingVisualSize + effectiveCardPadding * 2
                        : effectiveCardPadding
                    readonly property int textColumnWidth: Math.max(0, root.notificationCardWidth
                        - (hasLeadingVisual ? effectiveLeadingVisualSize + effectiveCardPadding * 3 : effectiveCardPadding * 2))
                    onNotificationChanged: {
                        if (root.notificationTextFocusCard === card)
                            root.notificationTextFocusCard = null
                        if (root.notificationTextFocusDeniedCard === card)
                            root.notificationTextFocusDeniedCard = null
                        notificationTextFocusLossTimer.stop()
                        notificationTextFocusSessionHadFocus = false
                        summaryTextHovered = false
                        bodyTextHovered = false
                        visibleTimeoutElapsed = 0
                        timeoutIndicatorElapsed = 0
                        visibleTimeoutLastTick = 0
                        removalPending = false
                        timeoutExpirationRequested = false
                        updateTimeoutClockRegistration()
                    }
                    onEffectiveTimeoutChanged: updateTimeoutClockRegistration()
                    onInViewportChanged: updateTimeoutClockRegistration()
                    onPointerHoveredChanged: updateTimeoutClockRegistration()
                    onRemovalPendingChanged: updateTimeoutClockRegistration()
                    onTimeoutExpirationRequestedChanged: updateTimeoutClockRegistration()
                    ListView.onAdd: card.startNotificationEntry()
                    // Quickshell emits Notification.closed(reason) before removing
                    // the object from NotificationServer.trackedNotifications.
                    // Start the exit while this delegate is still in the model so
                    // delayRemove is already true when ListView processes removal.
                    Connections {
                        target: card.notification
                        ignoreUnknownSignals: true
                        function onClosed(reason) {
                            card.startNotificationExit("notification-closed")
                        }
                    }
                    ListView.onRemove: card.startNotificationExit("listview-remove")
                    onImageHintsSnapshotChanged: resolveNotificationImageSource()
                    Component.onDestruction: {
                        root.unregisterNotificationTimeoutCard(card)
                        timeoutClockRegistered = false
                        if (root.notificationTextFocusCard === card)
                            root.notificationTextFocusCard = null
                        if (root.notificationTextFocusDeniedCard === card)
                            root.notificationTextFocusDeniedCard = null
                    }
                    Component.onCompleted: {
                        // Existing tracked notifications can be created by the
                        // ListView populate path instead of its add signal.
                        card.startNotificationEntry()
                        card.updateTimeoutClockRegistration()
                        // Initial bound values can be set either side of completion;
                        // avoid restarting an existing check if the snapshot handler
                        // already began resolving this notification.
                        if (!imageSourceInitialized)
                            resolveNotificationImageSource()
                    }
                    onImageSourceChanged: imageLoadFailed = false
                    width: notificationList.width
                    // Measure body text in a separate, unconstrained Text item. Measuring
                    // bodyText itself while the card height is derived from that measurement
                    // can form a QML height-binding cycle with RichText layout.
                    height: notification !== null ? root.notificationCardHeight(card.measuredSummaryHeight, bodyMeasure.implicitHeight, root.notificationHasBody(notification), card.showsProgressTrack, card.hasNotificationImage, card.hasLeadingVisual, card.effectiveCardPadding, card.effectiveLeadingVisualSize, card.effectiveAppNameFontSize, card.effectiveProgressBarHeight, card.effectiveProgressBarGap) : 0
                    radius: root.notificationFrameRadius
                    color: Settings.moduleBackgrounds.notifications !== false ? Config.notificationsBackgroundColor : Config.transparent
                    border.width: root.notificationFrameBorderWidth
                    border.color: card.notification && card.notification.urgency === NotificationUrgency.Critical ? "#e05b64" : Config.baseColor
                    // Full-card Background indicator supports both shrinking fill
                    // and the soft Fade style, matching the timer and OSD controls.
                    Item {
                        id: timeoutIndicatorBackground
                        anchors.fill: parent
                        anchors.margins: parent.border.width
                        z: 0
                        clip: true
                        visible: Config.notificationsShowTimeoutIndicator
                            && String(Config.notificationsTimeoutIndicatorStyle || "bar") === "background"
                            && card.notification !== null && !card.removalPending && card.effectiveTimeout > 0

                        Rectangle {
                            readonly property var geometry: NotificationTimeout.backgroundIndicatorGeometry(
                                parent.width, parent.height, card.remainingTimeoutFraction,
                                Config.notificationsTimeoutBackgroundMode, Config.notificationsTimeoutBackgroundDirection)
                            x: geometry.x
                            y: geometry.y
                            width: geometry.width
                            height: geometry.height
                            radius: Math.max(0, card.radius - card.border.width)
                            color: root.timeoutIndicatorResolvedColor
                            opacity: geometry.opacity
                        }
                    }
                    Item {
                        id: timerRemainingBackgroundIndicator
                        anchors.fill: parent
                        anchors.margins: parent.border.width
                        z: 0
                        clip: true
                        visible: card.timerRemainingNotification && card.timerRemainingStyle === "background"
                            && card.notification !== null && !card.removalPending

                        Rectangle {
                            id: timerRemainingBackgroundFill
                            readonly property bool fadeMode: card.timerRemainingBackgroundMode === "fade"
                            readonly property bool horizontalDirection: card.timerRemainingBackgroundDirection === "left-to-right"
                                || card.timerRemainingBackgroundDirection === "right-to-left"
                            x: !fadeMode && horizontalDirection && card.timerRemainingBackgroundDirection === "right-to-left"
                                ? parent.width - width : 0
                            y: !fadeMode && !horizontalDirection && card.timerRemainingBackgroundDirection === "bottom-to-top"
                                ? parent.height - height : 0
                            width: fadeMode || !horizontalDirection ? parent.width : parent.width * card.timerRemainingFraction
                            height: fadeMode || horizontalDirection ? parent.height : parent.height * card.timerRemainingFraction
                            radius: Math.max(0, card.radius - card.border.width)
                            color: card.timerRemainingColor
                            opacity: fadeMode ? 0.46 * card.timerRemainingFraction : 1
                        }
                    }
                    Canvas {
                        id: timerRemainingFrameIndicator
                        anchors.fill: parent
                        z: 101
                        visible: card.timerRemainingNotification && card.timerRemainingStyle === "border"
                            && card.notification !== null && !card.removalPending
                        property real countdownProgress: card.timerRemainingFraction
                        property string progressDirection: card.timerRemainingDirection
                        property color progressColor: card.timerRemainingColor
                        property color trackColor: Config.baseColor
                        onCountdownProgressChanged: requestPaint()
                        onProgressDirectionChanged: requestPaint()
                        onProgressColorChanged: requestPaint()
                        onTrackColorChanged: requestPaint()
                        onVisibleChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.lineWidth = Math.max(1, 2 * root.notificationUiScale)
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            var radius = Math.max(0, Number(card.radius) - 1)
                            var trackPoints = NotificationTimeout.roundedPerimeterPoints(width, height, radius, 1, 1, progressDirection)
                            if (trackPoints.length > 1) {
                                ctx.beginPath()
                                ctx.moveTo(trackPoints[0].x, trackPoints[0].y)
                                for (var i = 1; i < trackPoints.length; ++i)
                                    ctx.lineTo(trackPoints[i].x, trackPoints[i].y)
                                ctx.strokeStyle = String(trackColor)
                                ctx.globalAlpha = 0.24
                                ctx.stroke()
                            }
                            var activePoints = NotificationTimeout.roundedPerimeterPoints(width, height, radius, countdownProgress, 1, progressDirection)
                            if (activePoints.length > 1) {
                                ctx.beginPath()
                                ctx.moveTo(activePoints[0].x, activePoints[0].y)
                                for (var j = 1; j < activePoints.length; ++j)
                                    ctx.lineTo(activePoints[j].x, activePoints[j].y)
                                ctx.strokeStyle = String(progressColor)
                                ctx.globalAlpha = 1
                                ctx.stroke()
                            }
                        }
                    }
                    transform: Translate {
                        x: card.motionOffsetX
                        y: card.motionOffsetY
                    }
                    NumberAnimation {
                        id: entryAnimation
                        target: card
                        property: "transitionProgress"
                        to: 1
                        duration: card.activeTransitionDuration
                        easing.type: Config.animationEasingType(card.activeTransitionProfile, "enter")
                        easing.bezierCurve: Config.animationBezierCurve(card.activeTransitionProfile, "enter")
                    }
                    NumberAnimation {
                        id: exitAnimation
                        target: card
                        property: "transitionProgress"
                        to: 1
                        duration: card.activeTransitionDuration
                        easing.type: Config.animationEasingType(card.activeTransitionProfile, "exit")
                        easing.bezierCurve: Config.animationBezierCurve(card.activeTransitionProfile, "exit")
                        onFinished: card.finishNotificationExit()
                    }

                    // The freedesktop "default" action is activated by clicking the
                    // notification body. Keep this MouseArea behind the content so
                    // links, the close control, and explicit action buttons retain
                    // their own click behavior.
                    // Hovering anywhere over the card pauses visible-time accumulation.
                    // The elapsed value is kept, so the countdown resumes from the same point.
                    HoverHandler {
                        id: cardHoverHandler
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    }

                    MouseArea {
                        id: cardBodyMouseArea
                        anchors.fill: parent
                        enabled: !card.removalPending
                            && (card.defaultAction !== null || card.senderDesktopEntry !== null)
                        acceptedButtons: Qt.LeftButton
                        onClicked: root.activateNotification(
                            card.notification, card.defaultAction, card.senderDesktopEntry
                        )
                    }

                    // A secondary click dismisses only this notification. Keep the
                    // handler separate from the freedesktop default action so a
                    // right-click never invokes an application action. It sits
                    // behind card content and explicit controls, which continue to
                    // own their normal left-click behavior.
                    MouseArea {
                        id: cardContextMouseArea
                        anchors.fill: parent
                        enabled: !root.layoutEditMode && card.notification !== null && !card.removalPending
                        acceptedButtons: Qt.RightButton
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton && card.notification && !card.removalPending)
                                card.notification.dismiss()
                        }
                    }

                    // Expiry is advanced by the single Notifications-level scheduler.
                    // This delegate has no repeating Timer of its own.

                    // Optional countdown strip. It follows the same visible-time
                    // accumulator as expiration, so it pauses exactly when the card
                    // is hovered or scrolled outside the ListView viewport.
                    Item {
                        id: timeoutIndicatorTrack
                        anchors.left: parent.left
                        anchors.leftMargin: card.effectiveCardPadding
                        anchors.right: parent.right
                        anchors.rightMargin: card.effectiveCardPadding
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: root.notificationTimeoutIndicatorHeight
                        height: root.notificationTimeoutIndicatorHeight
                        visible: Config.notificationsShowTimeoutIndicator
                            && String(Config.notificationsTimeoutIndicatorStyle || "bar") === "bar"
                            && card.notification !== null && !card.removalPending && card.effectiveTimeout > 0

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: Config.baseColor
                            opacity: 0.35
                        }
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * card.remainingTimeoutFraction
                            radius: height / 2
                            color: root.timeoutIndicatorResolvedColor
                        }
                    }

                    Canvas {
                        id: timeoutFrameIndicator
                        anchors.fill: parent
                        z: 100
                        visible: Config.notificationsShowTimeoutIndicator
                            && String(Config.notificationsTimeoutIndicatorStyle || "bar") === "border"
                            && card.notification !== null && !card.removalPending && card.effectiveTimeout > 0
                        property real countdownProgress: card.remainingTimeoutFraction
                        property string progressDirection: Config.notificationsTimeoutIndicatorDirection || "clockwise"
                        property color progressColor: root.timeoutIndicatorResolvedColor
                        property color trackColor: Config.baseColor
                        onCountdownProgressChanged: requestPaint()
                        onProgressDirectionChanged: requestPaint()
                        onProgressColorChanged: requestPaint()
                        onTrackColorChanged: requestPaint()
                        onVisibleChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.lineWidth = Math.max(1, 2 * root.notificationUiScale)
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            var radius = Math.max(0, Number(card.radius) - 1)
                            var trackPoints = NotificationTimeout.roundedPerimeterPoints(width, height, radius, 1, 1, progressDirection)
                            if (trackPoints.length > 1) {
                                ctx.beginPath()
                                ctx.moveTo(trackPoints[0].x, trackPoints[0].y)
                                for (var i = 1; i < trackPoints.length; ++i)
                                    ctx.lineTo(trackPoints[i].x, trackPoints[i].y)
                                ctx.strokeStyle = String(trackColor)
                                ctx.globalAlpha = 0.28
                                ctx.stroke()
                            }
                            var activePoints = NotificationTimeout.roundedPerimeterPoints(width, height, radius, countdownProgress, 1, progressDirection)
                            if (activePoints.length > 1) {
                                ctx.beginPath()
                                ctx.moveTo(activePoints[0].x, activePoints[0].y)
                                for (var j = 1; j < activePoints.length; ++j)
                                    ctx.lineTo(activePoints[j].x, activePoints[j].y)
                                ctx.strokeStyle = String(progressColor)
                                ctx.globalAlpha = 1
                                ctx.stroke()
                            }
                        }
                    }

                    Rectangle {
                        id: notificationVisualFrame
                        anchors.left: parent.left
                        anchors.leftMargin: card.effectiveCardPadding
                        anchors.top: parent.top
                        anchors.topMargin: card.effectiveCardPadding
                        width: card.effectiveLeadingVisualSize
                        height: card.effectiveLeadingVisualSize
                        radius: card.effectiveLeadingVisualRadius
                        color: card.hasAppIcon && !Config.notificationsShowAppIconBackground
                            ? "transparent" : Config.baseColor
                        clip: true
                        visible: card.hasLeadingVisual

                        // Keep both app icons and notification avatars inside a dedicated
                        // viewport. Some SVG/icon sources contain content extending beyond
                        // their nominal bounds; clipping at both the frame and viewport
                        // prevents that content from escaping the allocated visual area.
                        Item {
                            id: notificationVisualViewport
                            anchors.fill: parent
                            clip: true

                            Image {
                                id: notificationVisualImage
                                anchors.centerIn: parent
                                width: card.hasLeadingImage ? parent.width : Math.max(1, Math.round(Math.min(parent.width, parent.height) * 7 / 12))
                                height: card.hasLeadingImage ? parent.height : Math.max(1, Math.round(Math.min(parent.width, parent.height) * 7 / 12))
                                source: card.hasLeadingImage ? card.imageSource : card.appIconSource
                                sourceSize: Qt.size(Math.max(1, Math.round(width * 2)), Math.max(1, Math.round(height * 2)))
                                fillMode: card.hasLeadingImage && root.notificationIsMessenger(card.notification)
                                    ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                                clip: true
                                smooth: true
                                asynchronous: false
                                onStatusChanged: {
                                    if (card.hasLeadingImage && status === Image.Error)
                                        card.imageLoadFailed = true
                                }
                            }
                        }
                    }

                    Primitives.StyledText {
                       styleId: "notificationsAppNameFont"
                        id: appLabel
                        anchors.left: parent.left
                        anchors.leftMargin: card.textColumnLeftMargin
                        anchors.top: parent.top
                        anchors.topMargin: card.effectiveCardPadding
                        anchors.right: closeButton.left
                        text: card.notification ? String(card.notification.appName || "Уведомление") : ""
                        visible: Config.notificationsShowAppName !== false
                        color: Config.notificationsAppNameColor || Config.text
                        font.family: Config.resolveFontFamily(Config.notificationsAppNameFont)
                        font.pixelSize: Config.uiFontSize(card.effectiveAppNameFontSize)
                        font.bold: Config.notificationsAppNameBold
                        transform: Translate { x: Config.notificationsAppNameX; y: Config.notificationsAppNameY }
                        elide: Text.ElideRight
                    }

                    Item {
                        id: closeButton
                        anchors.right: parent.right
                        anchors.rightMargin: card.effectiveCardPadding
                        anchors.top: parent.top
                        anchors.topMargin: Math.max(0, card.effectiveCardPadding - Math.round(7 * root.notificationUiScale))
                        width: Config.notificationsCloseIconEnabled ? Math.round(24 * root.notificationUiScale) : 0
                        height: Math.round(24 * root.notificationUiScale)

                        Text {
                            anchors.fill: parent
                            visible: Config.notificationsCloseIconEnabled
                            text: Config.notificationsCloseIcon
                            color: Config.notificationsCloseIconColor || Config.text
                            font.pixelSize: Config.uiFontSize(Config.notificationsCloseIconSize)
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            transform: Translate {
                                x: Config.notificationsCloseIconX
                                y: Config.notificationsCloseIconY
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: Config.notificationsCloseIconEnabled && !card.removalPending
                            onClicked: {
                                if (card.notification && !card.removalPending) card.notification.dismiss()
                            }
                        }
                    }

                    Primitives.StyledText {
                       styleId: "notificationsSummaryFont"
                        id: summaryMeasure
                        visible: false
                        // Use the same width, font and plain-text semantics as the
                        // displayed summary, independently of card/delegate geometry.
                        width: card.textColumnWidth
                        text: card.notification ? String(card.notification.summary || "") : ""
                        font.family: Config.resolveFontFamily(Config.notificationsSummaryFont)
                        font.pixelSize: Config.uiFontSize(card.effectiveSummaryFontSize)
                        font.bold: true
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }

                    Primitives.StyledText {
                        id: summaryTextOutline
                        styleId: "notificationsSummaryFont"
                        anchors.left: summaryText.left
                        anchors.right: summaryText.right
                        anchors.top: summaryText.top
                        height: card.summaryOnly ? summaryText.height : summaryText.contentHeight
                        horizontalAlignment: card.summaryOnly ? Text.AlignHCenter : Text.AlignLeft
                        verticalAlignment: card.summaryOnly ? Text.AlignVCenter : Text.AlignTop
                        z: 0
                        visible: !!((Config.textStyleOutlineSettings || ({})).notificationsSummaryFont
                            && (Config.textStyleOutlineSettings || ({})).notificationsSummaryFont.enabled === true)
                        text: summaryText.text
                        font: summaryText.font
                        color: Config.notificationsSummaryColor || Config.text
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        outlineOnly: true
                    }

                    TextEdit {
                        id: summaryText
                        anchors.left: parent.left
                        anchors.leftMargin: card.textColumnLeftMargin
                        anchors.right: parent.right
                        anchors.rightMargin: card.effectiveCardPadding
                        anchors.top: Config.notificationsShowAppName !== false ? appLabel.bottom : parent.top
                        anchors.topMargin: Config.notificationsShowAppName !== false
                            ? Math.round(3 * root.notificationUiScale) : card.effectiveCardPadding
                        anchors.bottom: card.summaryOnly ? parent.bottom : undefined
                        anchors.bottomMargin: card.summaryOnly ? card.effectiveCardPadding : 0
                        text: card.notification ? String(card.notification.summary || "") : ""
                        visible: root.notificationHasSummary(card.notification)
                        horizontalAlignment: card.summaryOnly ? TextEdit.AlignHCenter : TextEdit.AlignLeft
                        verticalAlignment: card.summaryOnly ? TextEdit.AlignVCenter : TextEdit.AlignTop
                        z: 1
                        color: Config.notificationsSummaryColor || Config.text
                        font.family: Config.resolveFontFamily(Config.notificationsSummaryFont)
                        font.pixelSize: Config.uiFontSize(card.effectiveSummaryFontSize)
                        font.bold: true
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        readOnly: true
                        selectByMouse: true
                        selectByKeyboard: true
                        persistentSelection: true
                        activeFocusOnPress: true
                        padding: 0
                        transform: Translate { x: Config.notificationsSummaryX; y: Config.notificationsSummaryY }
                        onActiveFocusChanged: card.handleNotificationTextKeyboardFocusChanged()
                        Keys.priority: Keys.BeforeItem
                        Keys.onPressed: function(event) {
                            const copyShortcut = (event.modifiers & Qt.ControlModifier) !== 0
                                && (event.key === Qt.Key_C || event.key === Qt.Key_Insert)
                            if (!copyShortcut) return
                            if (String(selectedText || "").length > 0) copy()
                            event.accepted = true
                        }
                        HoverHandler {
                            id: summaryTextHoverHandler
                            onHoveredChanged: {
                                card.summaryTextHovered = hovered
                                card.updateNotificationTextKeyboardFocus()
                            }
                        }
                    }

                    Primitives.StyledText {
                       styleId: "notificationsBodyFont"
                        id: bodyMeasure
                        visible: false
                        // Match the card's text column without referencing delegate
                        // geometry, so implicitHeight cannot form a card-height loop.
                        width: card.textColumnWidth
                        text: card.formattedBody
                        color: Config.notificationsBodyColor || Config.text
                        font.family: Config.resolveFontFamily(Config.notificationsBodyFont)
                        font.pixelSize: Config.uiFontSize(card.effectiveBodyFontSize)
                        wrapMode: Text.Wrap
                        textFormat: Text.RichText
                    }

                    Primitives.StyledText {
                        id: bodyTextOutline
                        styleId: "notificationsBodyFont"
                        anchors.left: bodyText.left
                        anchors.right: bodyText.right
                        anchors.top: bodyText.top
                        height: bodyText.contentHeight
                        z: 0
                        visible: !!((Config.textStyleOutlineSettings || ({})).notificationsBodyFont
                            && (Config.textStyleOutlineSettings || ({})).notificationsBodyFont.enabled === true)
                        text: bodyText.text
                        font: bodyText.font
                        color: Config.notificationsBodyColor || Config.text
                        horizontalAlignment: Text.AlignLeft
                        verticalAlignment: Text.AlignTop
                        wrapMode: Text.Wrap
                        textFormat: Text.RichText
                        outlineOnly: true
                    }

                    TextEdit {
                        id: bodyText
                        anchors.left: parent.left
                        anchors.leftMargin: card.textColumnLeftMargin
                        anchors.right: parent.right
                        anchors.rightMargin: card.effectiveCardPadding
                        anchors.top: root.notificationHasSummary(card.notification)
                            ? summaryText.bottom
                            : (Config.notificationsShowAppName !== false ? appLabel.bottom : parent.top)
                        anchors.topMargin: root.notificationHasSummary(card.notification)
                            || Config.notificationsShowAppName !== false
                            ? Math.round(3 * root.notificationUiScale) : card.effectiveCardPadding
                        text: card.formattedBody
                        visible: root.notificationHasBody(card.notification)
                        z: 1
                        color: Config.notificationsBodyColor || Config.text
                        font.family: Config.resolveFontFamily(Config.notificationsBodyFont)
                        font.pixelSize: Config.uiFontSize(card.effectiveBodyFontSize)
                        transform: Translate { x: Config.notificationsBodyX; y: Config.notificationsBodyY }
                        wrapMode: TextEdit.Wrap
                        // Read-only TextEdit keeps rich links interactive while allowing
                        // normal mouse/keyboard selection and Ctrl+C without editing.
                        textFormat: TextEdit.RichText
                        readOnly: true
                        selectByMouse: true
                        selectByKeyboard: true
                        persistentSelection: true
                        activeFocusOnPress: true
                        padding: 0
                        onActiveFocusChanged: card.handleNotificationTextKeyboardFocusChanged()
                        Keys.priority: Keys.BeforeItem
                        Keys.onPressed: function(event) {
                            const copyShortcut = (event.modifiers & Qt.ControlModifier) !== 0
                                && (event.key === Qt.Key_C || event.key === Qt.Key_Insert)
                            if (!copyShortcut) return
                            if (String(selectedText || "").length > 0) copy()
                            event.accepted = true
                        }
                        onLinkActivated: function(link) {
                            const url = String(link || "")
                            if (/^(https?:|mailto:)/i.test(url))
                                Qt.openUrlExternally(url)
                        }
                        HoverHandler {
                            id: bodyTextHoverHandler
                            onHoveredChanged: {
                                card.bodyTextHovered = hovered
                                card.updateNotificationTextKeyboardFocus()
                            }
                        }
                    }

                    Image {
                        id: bodyImage
                        anchors.left: parent.left
                        anchors.leftMargin: card.effectiveCardPadding
                        anchors.right: parent.right
                        anchors.rightMargin: card.effectiveCardPadding
                        anchors.top: root.notificationHasBody(card.notification)
                            ? bodyText.bottom
                            : (root.notificationHasSummary(card.notification)
                                ? summaryText.bottom
                                : (Config.notificationsShowAppName !== false ? appLabel.bottom : parent.top))
                        anchors.topMargin: root.notificationHasBody(card.notification) || root.notificationHasSummary(card.notification)
                            ? root.notificationImageGap : card.effectiveCardPadding
                        height: root.notificationImageHeight
                        source: card.imageSource
                        sourceSize: Qt.size(
                            Math.max(1, root.notificationCardWidth - card.effectiveCardPadding * 2),
                            root.notificationImageHeight)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        asynchronous: false
                        visible: card.hasNotificationImage && status === Image.Ready
                        onStatusChanged: {
                            if (status === Image.Error)
                                card.imageLoadFailed = true
                        }
                    }

                    Rectangle {
                        id: progressTrack
                        anchors.left: parent.left
                        anchors.leftMargin: card.effectiveCardPadding
                        anchors.right: parent.right
                        anchors.rightMargin: card.effectiveCardPadding
                        anchors.top: card.hasNotificationImage
                            ? bodyImage.bottom
                            : (root.notificationHasBody(card.notification)
                                ? bodyText.bottom
                                : (root.notificationHasSummary(card.notification)
                                    ? summaryText.bottom
                                    : (Config.notificationsShowAppName !== false ? appLabel.bottom : parent.top)))
                        anchors.topMargin: card.effectiveProgressBarGap
                        height: card.effectiveProgressBarHeight
                        radius: height / 2
                        color: Config.baseColor
                        visible: card.showsProgressTrack
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * (card.timerRemainingNotification
                                ? card.timerRemainingFraction
                                : Math.max(0, Math.min(1, card.progressValue / 100)))
                            radius: parent.radius
                            color: card.timerRemainingNotification ? card.timerRemainingColor : Config.accent
                        }
                    }

                }
            }

            Rectangle {
                id: layoutEditPreview
                anchors.fill: parent
                visible: root.layoutEditMode && root.visibleNotificationCount === 0
                radius: root.notificationFrameRadius
                color: Settings.moduleBackgrounds.notifications !== false ? Config.background : Config.transparent
                border.width: root.notificationFrameBorderWidth
                border.color: Config.baseColor

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Math.round(12 * root.notificationUiScale)
                    spacing: Math.round(5 * root.notificationUiScale)

                    Text {
                        width: parent.width
                        text: "Предварительный просмотр уведомления"
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(12)
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: "Здесь будут отображаться входящие уведомления"
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }

        Item {
            id: layoutEditOverlay
            anchors.fill: parent
            visible: root.layoutEditMode
            z: 10000

            Rectangle {
                anchors.fill: parent
                visible: !root.layoutDragging
                color: "transparent"
                border.color: Config.accent
                border.width: Math.max(2, Math.round((Config.frameBorderWidth + 1) * root.notificationUiScale))
                radius: root.notificationFrameRadius
                antialiasing: true
            }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: Math.round(5 * root.notificationUiScale)
                visible: !root.layoutDragging
                width: layoutEditLabel.implicitWidth + Math.round(14 * root.notificationUiScale)
                height: layoutEditLabel.implicitHeight + Math.round(8 * root.notificationUiScale)
                radius: Math.round(4 * root.notificationUiScale)
                color: Config.accent
                border.color: Config.accent
                border.width: Math.max(1, Math.round(root.notificationUiScale))

                Text {
                    id: layoutEditLabel
                    anchors.centerIn: parent
                    text: "notifications"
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
                cursorShape: Qt.OpenHandCursor

                onPressed: function(mouse) {
                    if (!root.layoutEditMode || root.layoutDragging || !root.layoutEditor)
                        return

                    root.dragPressX = Number(mouse.x)
                    root.dragPressY = Number(mouse.y)
                    root.dragBaseGlobalX = Number(popupWindow.screen && popupWindow.screen.x || 0) + root.notificationCoordinate(0)
                    root.dragBaseGlobalY = Number(popupWindow.screen && popupWindow.screen.y || 0)
                        + root.notificationTopCoordinate(popupWindow.screen, popupWindow.height)
                    root.layoutDragging = true
                    Settings.beginGeometryDrag("notifications")
                    root.layoutEditor.beginProxyDrag(
                        "notifications",
                        root.dragBaseGlobalX,
                        root.dragBaseGlobalY,
                        popupWindow.width,
                        popupWindow.height
                    )

                    notificationContent.grabToImage(function(result) {
                        if (!root.layoutDragging) return
                        notificationContent.opacity = 0
                        if (root.layoutEditor) root.layoutEditor.setProxySource(result.url)
                    }, Qt.size(Math.max(1, Math.round(popupWindow.width)), Math.max(1, Math.round(popupWindow.height))))
                }

                onPositionChanged: function(mouse) {
                    if (!pressed || !root.layoutDragging || !root.layoutEditor)
                        return
                    var globalX = root.dragBaseGlobalX + Number(mouse.x) - root.dragPressX
                    var globalY = root.dragBaseGlobalY + Number(mouse.y) - root.dragPressY
                    root.layoutEditor.updateProxyDrag(globalX, globalY, popupWindow.width, popupWindow.height)
                }

                onReleased: function(mouse) { root.finishLayoutDrag(mouse.x, mouse.y) }
                onCanceled: root.cancelLayoutDrag()
            }
        }
    }




    Connections {
        target: Config
        function onNotificationsHistoryLimitChanged() { root.trimNotificationHistory() }
        function onNotificationsHistoryRetentionDaysChanged() { root.pruneNotificationHistory() }
    }

}
