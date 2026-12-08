import QtQuick
import Quickshell
import Quickshell.Io
import "../.."
import "../../js/hotkeys/HotkeyRegistry.js" as HotkeyRegistry
import "../../js/hotkeys/KdeSignalParser.js" as KdeSignalParser
import "../../js/hotkeys/KdeStatusParser.js" as KdeStatusParser

// Owns the shell-level action dispatcher. On KDE, KGlobalAccel provides true
// desktop-wide activation; Qt Shortcuts remain the fallback/local path.
Item {
    id: root

    property var shellHost: null
    property var settingsHost: null
    property var dashboardHost: null
    property var launcherHost: null
    readonly property string desktopEnvironment: String(
        Quickshell.env("XDG_CURRENT_DESKTOP") || Quickshell.env("XDG_SESSION_DESKTOP") || "")
    readonly property bool kdeSession: desktopEnvironment.toUpperCase().indexOf("KDE") >= 0
        || desktopEnvironment.toUpperCase().indexOf("PLASMA") >= 0
    property var kdeGlobalBindingsReady: ({})
    property var kdeGlobalBindingsStatus: ({})
    property string kdeLastBindingSignature: ""
    property string kdeObservedBindingSignature: ""
    property bool kdeInitialBindingsReady: false
    property string kdeBackendStatus: ""
    property string kdeBackendRegistrationStatus: ""
    property string kdeBackendRegistrationState: ""
    property string kdeSignalMonitorIssue: ""
    property string kdeSignalMonitorIssueState: ""
    property bool kdeBackendRestarting: false
    property bool kdeBindingsSuspended: false
    property bool kdeSyncReceivedProtocolOutput: false
    property int kdeSyncRequestId: 0
    property int kdeSyncTimeoutRequestId: 0
    property var kdeSyncTargetActionIds: []
    property var kdeRecoveryActionIds: []
    // Backend registration failures are shown in Settings only when the
    // request follows an explicit hotkey/profile binding change. Startup,
    // reconnect and recovery checks are maintenance, not user assignments.
    property bool kdePendingExplicitBindingChange: false
    property bool kdeReportFailuresUntilSuccess: false
    property bool kdeSyncReportFailures: false
    property bool kdeSyncPending: false
    property int kdeRecoveryAttempt: 0
    property int kdeSignalMonitorRecoveryAttempt: 0
    property bool kdeSignalMonitorRecoveryScheduled: false
    property bool kdeSignalMonitorWasStarted: false
    property bool kdeSignalMonitorStopping: false
    property bool kdeSignalMonitorReady: false
    property bool kdeSignalMonitorSyncPending: false
    property bool kdeSignalMonitorSyncScheduled: false
    property var kdeSignalState: KdeSignalParser.initialState()
    // A new token is created for each HotkeyManager lifetime. The backend
    // script uses it to prevent a delayed shutdown from an older Quickshell
    // instance from suspending shortcuts already claimed by a newer one.
    readonly property string kdeManagerInstanceToken: "qs-" + Date.now().toString(36)
        + "-" + Math.random().toString(36).slice(2)
    width: 0
    height: 0

    function sequenceFor(actionId) {
        return HotkeyRegistry.sequenceFor(Config.hotkeyBindings, actionId)
    }

    function localSequenceFor(actionId) {
        var sequence = root.sequenceFor(actionId)
        return HotkeyRegistry.isModifierOnlySequence(sequence) ? "" : sequence
    }

    function qtCombinedKeyCodeFor(actionId) {
        return HotkeyRegistry.qtCombinedKeyCode(sequenceFor(actionId))
    }

    function inShellContext() {
        // Shell-level surface shortcuts must remain active while another surface is open;
        // activation routes atomically between Settings, Dashboard and Launcher.
        return !!shellHost && !shellHost.settingsMoveMode && !shellHost.layoutEditMode
            && !(settingsHost && settingsHost.hotkeyCaptureActive)
    }

    function inSettingsContext() {
        // Settings stays mounted underneath Dashboard. While Dashboard owns the
        // visible surface, its Escape binding must win instead of closing the
        // hidden Settings window behind it.
        return !!shellHost && shellHost.settingsVisible && !shellHost.settingsMoveMode
            && !shellHost.dashboardVisible && !shellHost.powerWindowVisible
            && !(settingsHost && settingsHost.hotkeyCaptureActive)
    }

    function inSettingsCloseContext() {
        // Escape first belongs to the in-place search controller while a query
        // is active; only a second Escape (with an empty query) closes Settings.
        return inSettingsContext() && (!settingsHost || String(settingsHost.settingsSearchQuery || "").trim().length === 0)
    }

    function inPowerWindowContext() {
        return !!shellHost && shellHost.powerWindowVisible === true
            && !shellHost.settingsMoveMode && !shellHost.layoutEditMode
    }

    function inDashboardContext() {
        // Settings intentionally remains visible underneath Dashboard so it
        // can reappear when the overlay closes. Do not treat that retained
        // Settings state as ownership of keyboard input.
        if (!shellHost || !dashboardHost || !dashboardHost.open
                || shellHost.settingsMoveMode || shellHost.layoutEditMode
                || shellHost.powerWindowVisible || (settingsHost && settingsHost.hotkeyCaptureActive))
            return false
        return !dashboardHost.historyClearConfirmationPending
            && String(dashboardHost.historyGroupDeleteConfirmationPending || "").length === 0
            && String(dashboardHost.keyboardReorderCardId || "").length === 0
    }

    function inLauncherContext() {
        return !!shellHost && !!launcherHost && !!launcherHost.visible
            && !shellHost.settingsVisible && !shellHost.settingsMoveMode
            && !shellHost.dashboardVisible && !shellHost.powerWindowVisible && !shellHost.layoutEditMode
    }

    function inLauncherInputContext(expectedMode) {
        return root.inLauncherContext() && launcherHost.shortcutSearchFieldFocused === true
            && Number(launcherHost.mode) === Number(expectedMode)
    }

    function activateLauncherTab(index) {
        if (!root.inLauncherContext()) return
        var tabs = launcherHost.displayedModeTabs
        var tabIndex = Number(index)
        if (!Array.isArray(tabs) || !isFinite(tabIndex) || Math.floor(tabIndex) !== tabIndex
                || tabIndex < 0 || tabIndex >= tabs.length)
            return
        launcherHost.setMode(tabs[tabIndex].mode)
    }

    function activate(actionId) {
        var wantedId = String(actionId || "")
        if (wantedId.indexOf("launcher.tab.") === 0) {
            var digit = wantedId.substring("launcher.tab.".length)
            if (/^(?:[1-9]|0)$/.test(digit))
                root.activateLauncherTab(digit === "0" ? 9 : Number(digit) - 1)
            return
        }
        switch (wantedId) {
        case "shell.toggleLauncher":
            if (inShellContext() && Config.launcherEnabled) shellHost.toggleLauncher()
            return
        case "shell.openDashboard":
            if (inShellContext() && Settings.dashboard && shellHost.showDashboard) shellHost.showDashboard()
            return
        case "shell.openSettings":
            if (inShellContext() && shellHost.showSettings) shellHost.showSettings()
            return
        case "shell.toggleDnd":
            if (inShellContext() && Settings.notifications) {
                Config.notificationsDoNotDisturb = !Config.notificationsDoNotDisturb
                Settings.save()
            }
            return
        case "shell.togglePowerWindow":
            if (inShellContext() && shellHost.togglePowerWindow) shellHost.togglePowerWindow()
            return
        case "powerWindow.close":
            if (inPowerWindowContext()) shellHost.powerWindowVisible = false
            return
        case "launcher.showApps":
            if (inLauncherContext()) launcherHost.setMode(launcherHost.modeApps)
            return
        case "launcher.emoji.toggleFavorite":
            if (inLauncherInputContext(launcherHost.modeApps)) launcherHost.toggleCurrentLauncherEmojiFavorite()
            return
        case "launcher.nix.openAddCommand":
            if (inLauncherInputContext(launcherHost.modeNix)) launcherHost.openNixAddCommand()
            return
        case "settings.exitMoveMode":
            if (shellHost && shellHost.settingsMoveMode) {
                shellHost.settingsMoveMode = false
                shellHost.settingsVisible = true
            }
            return
        case "settings.close":
            if (inSettingsCloseContext()) shellHost.settingsVisible = false
            return
        case "settings.search.next":
            if (settingsHost && settingsHost.settingsSearchQuery.trim().length > 0)
                settingsHost.cycleSettingsSearchMatch(1)
            return
        case "settings.search.previous":
            if (settingsHost && settingsHost.settingsSearchQuery.trim().length > 0)
                settingsHost.cycleSettingsSearchMatch(-1)
            return
        case "dashboard.openNotificationHistory":
            if (!dashboardHost || !inDashboardContext() || dashboardHost.historyViewActive
                    || !Settings.notifications || !Array.isArray(dashboardHost.notificationHistoryModel)
                    || dashboardHost.notificationHistoryModel.length === 0) return
            dashboardHost.historyRequested()
            return
        case "dashboard.backOrClose":
            if (!dashboardHost || !inDashboardContext()) return
            if (dashboardHost.historyViewActive) dashboardHost.historyViewActive = false
            else shellHost.dashboardVisible = false
            return
        case "dashboard.toggleCardEditMode":
            if (!dashboardHost || !inDashboardContext() || dashboardHost.historyViewActive) return
            dashboardHost.toggleDashboardCardEditMode()
            return
        }
    }

    function activateKdeAction(uniqueId) {
        switch (String(uniqueId || "")) {
        case "toggle_launcher": activate("shell.toggleLauncher"); return
        case "open_dashboard": activate("shell.openDashboard"); return
        case "open_settings": activate("shell.openSettings"); return
        case "toggle_dnd": activate("shell.toggleDnd"); return
        case "toggle_power_window": activate("shell.togglePowerWindow"); return
        }
    }

    function refreshKdeBackendStatus() {
        kdeBackendStatus = kdeSignalMonitorIssue.length > 0
            ? kdeSignalMonitorIssue + " " + kdeBackendRegistrationStatus
            : kdeBackendRegistrationStatus
        var registrationTone = KdeStatusParser.presentationTone(kdeBackendRegistrationState)
        var monitorTone = KdeStatusParser.presentationTone(kdeSignalMonitorIssueState)
        var overallState = kdeBackendRegistrationState
        // A registration failure/conflict remains the dominant diagnosis;
        // otherwise a broken signal channel must not be rendered as healthy.
        if (registrationTone === "danger")
            overallState = kdeBackendRegistrationState
        else if (kdeSignalMonitorIssue.length > 0 && monitorTone !== "muted")
            overallState = kdeSignalMonitorIssueState
        if (settingsHost) {
            settingsHost.hotkeyBackendStatus = kdeBackendStatus
            settingsHost.hotkeyBackendStatusState = overallState
        }
    }

    function setKdeBackendStatus(message, state) {
        kdeBackendRegistrationStatus = String(message || "")
        kdeBackendRegistrationState = String(state || "unknown")
        refreshKdeBackendStatus()
    }

    function setKdeSignalMonitorIssue(message, state) {
        kdeSignalMonitorIssue = String(message || "")
        kdeSignalMonitorIssueState = kdeSignalMonitorIssue.length > 0
            ? String(state || "warning") : ""
        refreshKdeBackendStatus()
    }

    function currentGlobalBindingSequences() {
        return {
            "shell.toggleLauncher": sequenceFor("shell.toggleLauncher"),
            "shell.openDashboard": sequenceFor("shell.openDashboard"),
            "shell.openSettings": sequenceFor("shell.openSettings"),
            "shell.toggleDnd": sequenceFor("shell.toggleDnd"),
            "shell.togglePowerWindow": sequenceFor("shell.togglePowerWindow")
        }
    }

    function currentKdeBindingSignature() {
        return [
            qtCombinedKeyCodeFor("shell.toggleLauncher"),
            qtCombinedKeyCodeFor("shell.openDashboard"),
            qtCombinedKeyCodeFor("shell.openSettings"),
            qtCombinedKeyCodeFor("shell.toggleDnd"),
            qtCombinedKeyCodeFor("shell.togglePowerWindow")
        ].join("|")
    }

    function initializeKdeBindingsAfterSettingsLoad() {
        if (!Settings.loaded || kdeInitialBindingsReady)
            return false
        // Config.hotkeyBindings is populated while Settings loads from disk.
        // Capture the final persisted values before the first KDE registration;
        // those startup assignments are not user edits and must not enable red
        // assignment-error feedback in the Hotkeys page.
        kdeObservedBindingSignature = currentKdeBindingSignature()
        kdeInitialBindingsReady = true
        queueKdeGlobalBindingsSync()
        return true
    }

    function handleHotkeyBindingsChanged() {
        var nextSignature = currentKdeBindingSignature()
        if (!Settings.loaded || !kdeInitialBindingsReady)
            return false
        var previousSignature = kdeObservedBindingSignature
        kdeObservedBindingSignature = nextSignature
        if (!KdeStatusParser.hasExplicitBindingChange(previousSignature, nextSignature))
            return false
        // Only a real global binding signature change made after persisted
        // settings were loaded is an explicit user/profile assignment.
        return syncKdeGlobalBindings(false, true)
    }

    function changedKdeBindingActionIds(previousSignature, nextSignature) {
        var actionIds = [
            "shell.toggleLauncher", "shell.openDashboard", "shell.openSettings", "shell.toggleDnd", "shell.togglePowerWindow"
        ]
        var previousCodes = String(previousSignature || "").split("|")
        var nextCodes = String(nextSignature || "").split("|")
        if (previousCodes.length !== actionIds.length || nextCodes.length !== actionIds.length)
            return actionIds.slice()
        var changed = []
        for (var i = 0; i < actionIds.length; ++i) {
            if (previousCodes[i] !== nextCodes[i])
                changed.push(actionIds[i])
        }
        return changed
    }

    function setKdeActionBackendStatuses(statuses) {
        kdeGlobalBindingsStatus = statuses || ({})
        if (settingsHost) settingsHost.hotkeyActionBackendStates = kdeGlobalBindingsStatus
    }

    function cancelKdeRecovery(resetAttempts) {
        kdeRecoveryTimer.stop()
        if (resetAttempts !== false) {
            kdeRecoveryAttempt = 0
            kdeRecoveryActionIds = []
        }
    }

    function scheduleKdeRecovery() {
        if (!kdeSession || kdeBindingsSuspended || !inShellContext()
                || (settingsHost && settingsHost.hotkeyCaptureActive)
                || !Array.isArray(kdeRecoveryActionIds) || kdeRecoveryActionIds.length === 0)
            return false

        // Retry only transient backend failures, with a bounded delay so a
        // missing KGlobalAccel service cannot create a tight process loop.
        var delays = [1000, 2000, 4000, 8000, 15000, 30000]
        var index = Math.min(kdeRecoveryAttempt, delays.length - 1)
        var delay = delays[index]
        kdeRecoveryAttempt = Math.min(index + 1, delays.length - 1)
        kdeRecoveryTimer.interval = delay
        kdeRecoveryTimer.restart()
        if (kdeBackendRegistrationStatus.length > 0)
            setKdeBackendStatus(kdeBackendRegistrationStatus + " Повторная попытка через "
                + Math.ceil(delay / 1000) + " с.", kdeBackendRegistrationState)
        return true
    }

    // beginKdeSyncRequest() without an argument keeps the 25-second default
    // for any future internal caller which does not need an operation override.
    function beginKdeSyncRequest(timeoutMs) {
        kdeSyncRequestId += 1
        kdeSyncTimeoutRequestId = kdeSyncRequestId
        kdeSyncPending = true
        kdeSyncReceivedProtocolOutput = false
        kdeSyncTimeout.interval = Math.max(1000, Number(timeoutMs || 25000))
        kdeSyncTimeout.restart()
        return kdeSyncRequestId
    }

    function handleKdeSyncTimeout() {
        if (!kdeSyncPending || kdeSyncTimeoutRequestId !== kdeSyncRequestId)
            return false

        // Invalidate the timed-out generation before stopping the process:
        // StdioCollector may still deliver its final partial output afterward.
        var timedOutRequestId = kdeSyncRequestId
        kdeSyncRequestId += 1
        kdeSyncPending = false
        kdeSyncReceivedProtocolOutput = false
        if (kdeSyncProcess.running)
            kdeSyncProcess.running = false

        if (kdeBindingsSuspended) {
            var suspendDetail = "KGlobalAccel не завершил приостановку сочетаний за отведённое время. Зависший запрос остановлен."
            if (kdeSyncReportFailures) {
                setKdeActionBackendStatuses(KdeStatusParser.failureStatuses(
                    currentGlobalBindingSequences(), Settings.notifications, suspendDetail))
                setKdeBackendStatus(suspendDetail, "error")
            } else {
                setKdeActionBackendStatuses(KdeStatusParser.suspendedStatuses(
                    currentGlobalBindingSequences(), Settings.notifications))
                setKdeBackendStatus("", "")
            }
            kdeSyncReportFailures = false
            return true
        }

        kdeRecoveryActionIds = kdeSyncTargetActionIds.slice()
        setKdeBackendFailure("KDE не ответил на последнюю операцию регистрации за отведённое время (запрос "
            + timedOutRequestId + "). Зависший процесс остановлен; будет выполнена повторная попытка.")
        return true
    }

    function deferKdeGlobalBindingsSync(message) {
        // A binding can change while KGlobalAccel or the D-Bus signal monitor
        // is unavailable. Invalidate and stop any older registration so its
        // delayed output cannot publish stale readiness; the latest profile
        // bindings will be registered after the backend becomes reachable.
        kdeSyncRequestId += 1
        kdeSyncPending = false
        kdeSyncReceivedProtocolOutput = false
        kdeSyncTimeout.stop()
        if (kdeSyncProcess.running)
            kdeSyncProcess.running = false
        kdeSignalMonitorSyncPending = true
        // The service/owner may have changed while we were disconnected.
        // Force the next healthy monitor event to revalidate registrations.
        kdeLastBindingSignature = ""
        kdeGlobalBindingsReady = ({})
        setKdeActionBackendStatuses(KdeStatusParser.waitingStatuses(
            currentGlobalBindingSequences(), Settings.notifications))
        setKdeBackendStatus(String(message || "Ожидание доступности KGlobalAccel перед регистрацией сочетаний."), "connecting")
    }

    function setKdeBackendFailure(message) {
        kdeSyncPending = false
        kdeSyncTimeout.stop()
        var detail = String(message || "Не удалось подключить KGlobalAccel.")
        var failures = KdeStatusParser.failureStatuses(
            currentGlobalBindingSequences(), Settings.notifications, detail)
        var mergedStatuses = ({})
        var ready = ({})
        var globalActionIds = [
            "shell.toggleLauncher", "shell.openDashboard", "shell.openSettings", "shell.toggleDnd", "shell.togglePowerWindow"
        ]
        var targets = kdeSyncTargetActionIds.length > 0
            ? kdeSyncTargetActionIds : globalActionIds
        for (var i = 0; i < globalActionIds.length; ++i) {
            var actionId = globalActionIds[i]
            var targeted = targets.indexOf(actionId) >= 0
            var status = targeted ? failures[actionId] : kdeGlobalBindingsStatus[actionId]
            if (targeted && !kdeSyncReportFailures)
                status = KdeStatusParser.settingsPresentationStatus(status, false)
            if (status)
                mergedStatuses[actionId] = status
            ready[actionId] = !!status && status.state === "active"
        }
        kdeGlobalBindingsReady = ready
        setKdeActionBackendStatuses(mergedStatuses)
        if (kdeSyncReportFailures) {
            setKdeBackendStatus("Не удалось подключить глобальные сочетания KDE: " + detail
                + ". Локальный fallback доступен для сочетаний с основной клавишей.", "error")
        } else {
            // Do not turn a transient startup/reconnect probe into a persistent
            // red warning in the Hotkeys page. The backend will retry silently.
            setKdeBackendStatus("", "")
        }
        if (!Array.isArray(kdeRecoveryActionIds) || kdeRecoveryActionIds.length === 0)
            kdeRecoveryActionIds = targets.slice()
        kdeSyncReportFailures = false
        scheduleKdeRecovery()
    }

    function syncKdeGlobalBindings(isRecovery, explicitBindingChange) {
        if (explicitBindingChange === true)
            kdePendingExplicitBindingChange = true
        if (!isRecovery)
            cancelKdeRecovery(true)
        if (!kdeSession) {
            kdePendingExplicitBindingChange = false
            kdeReportFailuresUntilSuccess = false
            kdeSyncReportFailures = false
            cancelKdeRecovery(true)
            kdeGlobalBindingsReady = ({})
            setKdeActionBackendStatuses(KdeStatusParser.localFallbackStatuses(
                currentGlobalBindingSequences(), Settings.notifications))
            var hasModifierOnly = HotkeyRegistry.isModifierOnlySequence(root.sequenceFor("shell.toggleLauncher"))
                || HotkeyRegistry.isModifierOnlySequence(root.sequenceFor("shell.openDashboard"))
                || HotkeyRegistry.isModifierOnlySequence(root.sequenceFor("shell.openSettings"))
                || HotkeyRegistry.isModifierOnlySequence(root.sequenceFor("shell.toggleDnd"))
                || HotkeyRegistry.isModifierOnlySequence(root.sequenceFor("shell.togglePowerWindow"))
            setKdeBackendStatus(hasModifierOnly
                ? "Сочетания только из модификаторов требуют KDE KGlobalAccel; в этой среде они не могут быть зарегистрированы глобально."
                : "Глобальная регистрация доступна только в KDE; в других окружениях сочетания работают внутри Quickshell.",
                hasModifierOnly ? "unsupported" : "local")
            return
        }

        if (kdeBackendRestarting) {
            deferKdeGlobalBindingsSync(
                "KGlobalAccel перезапускается; ожидаю нового владельца D-Bus перед регистрацией.")
            return false
        }

        var script = Quickshell.shellDir + "/scripts/kde_global_hotkeys.sh"
        var captureActive = !!(settingsHost && settingsHost.hotkeyCaptureActive)
        var shellContextActive = inShellContext()
        if (captureActive || !shellContextActive) {
            cancelKdeRecovery(true)
            kdeGlobalBindingsReady = ({})
            setKdeActionBackendStatuses(KdeStatusParser.suspendedStatuses(
                currentGlobalBindingSequences(), Settings.notifications))
            if (!kdeBindingsSuspended) {
                kdeBindingsSuspended = true
                kdeLastBindingSignature = ""
                var suspendRequestId = beginKdeSyncRequest(12000)
                setKdeBackendStatus(captureActive
                    ? "Запись сочетания: глобальные действия оболочки временно приостановлены."
                    : "Глобальные сочетания оболочки приостановлены во время перемещения настроек или редактирования расположения.", "suspended")
                kdeSyncProcess.exec(["bash", script, "suspend", String(suspendRequestId),
                    kdeManagerInstanceToken])
            }
            return
        }

        if (!kdeSignalMonitorReady) {
            // Keep only the latest profile bindings pending until dbus-monitor
            // confirms its match rules. Invalidate any earlier registration
            // which could otherwise report readiness against an old chord.
            deferKdeGlobalBindingsSync(
                "Ожидание готовности сигнального канала KDE; регистрация сочетаний пока не запускается.")
            return false
        }

        kdeSignalMonitorSyncPending = false
        var requestedSignature = currentKdeBindingSignature()
        var allActionIds = [
            "shell.toggleLauncher", "shell.openDashboard", "shell.openSettings", "shell.toggleDnd", "shell.togglePowerWindow"
        ]
        var targetActionIds = allActionIds.slice()
        if (isRecovery && Array.isArray(kdeRecoveryActionIds) && kdeRecoveryActionIds.length > 0) {
            targetActionIds = allActionIds.filter(function(actionId) {
                return kdeRecoveryActionIds.indexOf(actionId) >= 0
            })
        } else if (!kdeBindingsSuspended && kdeLastBindingSignature.length > 0) {
            if (!kdeSyncPending && kdeLastBindingSignature === requestedSignature)
                return false
            targetActionIds = changedKdeBindingActionIds(kdeLastBindingSignature, requestedSignature)
        }
        if (targetActionIds.length === 0) {
            kdePendingExplicitBindingChange = false
            return false
        }
        // A fresh manager, a resumed shortcut set, or a new KGlobalAccel
        // owner must mark every stored action present. A profile edit only
        // touches the action whose key code actually changed.
        kdeBindingsSuspended = false
        kdeSyncTargetActionIds = targetActionIds.slice()
        if (kdePendingExplicitBindingChange)
            kdeReportFailuresUntilSuccess = true
        kdeSyncReportFailures = kdeReportFailuresUntilSuccess
        kdePendingExplicitBindingChange = false
        var registrationRequestId = beginKdeSyncRequest(25000)
        var registrationArgs = [
            "bash", script, "register", String(registrationRequestId), kdeManagerInstanceToken,
            String(qtCombinedKeyCodeFor("shell.toggleLauncher")),
            String(qtCombinedKeyCodeFor("shell.openDashboard")),
            String(qtCombinedKeyCodeFor("shell.openSettings")),
            String(qtCombinedKeyCodeFor("shell.toggleDnd")),
            String(qtCombinedKeyCodeFor("shell.togglePowerWindow"))
        ]
        if (targetActionIds.length < allActionIds.length) {
            var uniqueIds = {
                "shell.toggleLauncher": "toggle_launcher",
                "shell.openDashboard": "open_dashboard",
                "shell.openSettings": "open_settings",
                "shell.toggleDnd": "toggle_dnd",
                "shell.togglePowerWindow": "toggle_power_window"
            }
            var targetUniqueIds = targetActionIds.map(function(actionId) { return uniqueIds[actionId] })
            registrationArgs.push(targetUniqueIds.join(","))
        }
        kdeSyncProcess.exec(registrationArgs)
    }

    function acceptKdeSyncOutput(output) {
        var parsed = KdeStatusParser.parseOutput(
            output, currentGlobalBindingSequences(), Settings.notifications, kdeSyncTargetActionIds)
        // Process.exec() stops an older invocation before launching the new one,
        // but its stream-finished callback can still arrive later. Accept only
        // output stamped by the most recently requested synchronization.
        if (parsed.requestId !== String(kdeSyncRequestId) || !parsed.hasProtocolOutput)
            return false
        kdeSyncReceivedProtocolOutput = true
        kdeSyncPending = false
        kdeSyncTimeout.stop()
        kdeLastBindingSignature = parsed.suspended ? "" : currentKdeBindingSignature()
        var ready = ({})
        var mergedStatuses = ({})
        var globalActionIds = [
            "shell.toggleLauncher", "shell.openDashboard", "shell.openSettings", "shell.toggleDnd", "shell.togglePowerWindow"
        ]
        for (var i = 0; i < globalActionIds.length; ++i) {
            var actionId = globalActionIds[i]
            var status = kdeSyncTargetActionIds.indexOf(actionId) >= 0
                ? parsed.statuses[actionId] : kdeGlobalBindingsStatus[actionId]
            var backendState = status
            if (kdeSyncTargetActionIds.indexOf(actionId) >= 0 && !kdeSyncReportFailures)
                status = KdeStatusParser.settingsPresentationStatus(status, false)
            if (status)
                mergedStatuses[actionId] = status
            ready[actionId] = !!backendState && backendState.state === "active"
        }

        kdeGlobalBindingsReady = ready
        setKdeActionBackendStatuses(mergedStatuses)
        if (parsed.suspended) {
            cancelKdeRecovery(true)
            setKdeBackendStatus("Глобальные сочетания временно приостановлены во время перемещения настроек, редактирования расположения или записи сочетания.", "suspended")
        } else if (parsed.conflicts.length > 0) {
            if (kdeSyncReportFailures) {
                var conflictLabels = []
                for (var j = 0; j < parsed.conflicts.length; ++j) {
                    var conflictAction = HotkeyRegistry.actionById(parsed.conflicts[j])
                    if (conflictAction)
                        conflictLabels.push(conflictAction.label + " (" + sequenceFor(parsed.conflicts[j]) + ")")
                }
                setKdeBackendStatus("KDE не принял глобальные сочетания: " + conflictLabels.join(", ")
                    + ". Освободи их в Параметры системы → Клавиатура → Комбинации клавиш (например, KRunner/Plasma Search).", "conflict")
            } else {
                setKdeBackendStatus("", "")
            }
        } else if (parsed.errors.length > 0) {
            if (kdeSyncReportFailures) {
                setKdeBackendStatus("Не удалось подключить глобальные сочетания KDE: " + parsed.errors.join(", ")
                    + ". Локальные сочетания остаются доступны внутри Quickshell.", "error")
            } else {
                setKdeBackendStatus("", "")
            }
        } else {
            setKdeBackendStatus("Глобальные сочетания KDE активны и работают поверх других приложений. Настраивай их здесь, чтобы сохранять в активном профиле.", "active")
        }
        if (!parsed.suspended && parsed.conflicts.length === 0 && parsed.errors.length === 0)
            kdeReportFailuresUntilSuccess = false
        kdeSyncReportFailures = false
        if (parsed.retryable) {
            if (parsed.retryableActionIds && parsed.retryableActionIds.length > 0)
                kdeRecoveryActionIds = parsed.retryableActionIds.slice()
            scheduleKdeRecovery()
        } else {
            cancelKdeRecovery(true)
        }
        return true
    }

    function queueKdeGlobalBindingsSync() {
        if (kdeSignalMonitorSyncScheduled || kdeSignalMonitorStopping)
            return false
        kdeSignalMonitorSyncScheduled = true
        kdeSignalMonitorSyncQueueTimer.start()
        return true
    }

    function scheduleKdeSignalMonitorRecovery() {
        // Recovery is a single-flight operation. Process.runningChanged can
        // be followed by additional failure notifications for the same exit;
        // they must not restart the timer or consume several backoff steps.
        if (!kdeSession || kdeSignalMonitorStopping || kdeSignalMonitor.running
                || kdeSignalMonitorRecoveryScheduled)
            return false
        kdeSignalMonitorRecoveryScheduled = true

        // dbus-monitor can disappear independently from the registration
        // backend (for example after a D-Bus session restart). Keep the same
        // bounded backoff policy, but do not spin if the binary cannot start.
        var delays = [1000, 2000, 4000, 8000, 15000, 30000]
        var index = Math.min(kdeSignalMonitorRecoveryAttempt, delays.length - 1)
        var delay = delays[index]
        kdeSignalMonitorRecoveryAttempt = Math.min(index + 1, delays.length - 1)
        kdeSignalMonitorHealthyTimer.stop()
        kdeSignalMonitorRecoveryTimer.interval = delay
        kdeSignalMonitorRecoveryTimer.restart()
        setKdeSignalMonitorIssue("Канал глобальных сочетаний KDE прерван. Повторное подключение через "
            + Math.ceil(delay / 1000) + " с.", "warning")
        return true
    }

    function consumeKdeSignalLine(line) {
        if (KdeSignalParser.isMonitorReadySignal(line) && !kdeSignalMonitorReady) {
            kdeSignalMonitorReady = true
            kdeSignalMonitorStartupTimer.stop()
            kdeSignalMonitorHealthyTimer.restart()
            kdeSignalMonitorIssue = ""
            kdeSignalMonitorIssueState = ""
            refreshKdeBackendStatus()
            var shouldSyncAfterReady = kdeSignalMonitorSyncPending || kdeSignalMonitorWasStarted
            kdeSignalMonitorSyncPending = false
            if (shouldSyncAfterReady)
                queueKdeGlobalBindingsSync()
        }

        var previousSuppressedAction = String(kdeSignalState && kdeSignalState.suppressLegacyAction || "")
        var result = KdeSignalParser.consumeLine(kdeSignalState, line, "quickshell_widgets")
        kdeSignalState = result.state
        var suppressedAction = String(kdeSignalState && kdeSignalState.suppressLegacyAction || "")
        if (suppressedAction.length > 0 && suppressedAction !== previousSuppressedAction)
            kdeSignalLegacySuppressionTimer.restart()
        else if (suppressedAction.length === 0)
            kdeSignalLegacySuppressionTimer.stop()
        if (result.backendOwnerChanged) {
            // Invalidate any registration tied to the previous owner. A direct
            // owner replacement has both flags in this same event and continues
            // through recovery below, using the latest profile bindings.
            kdeBackendRestarting = true
            deferKdeGlobalBindingsSync(result.backendOwnerAcquired
                ? "KGlobalAccel сменил владельца; восстанавливаю глобальные сочетания."
                : "KGlobalAccel перезапускается; глобальные сочетания временно недоступны.")
        }
        if (result.backendOwnerAcquired && kdeBackendRestarting) {
            // This also handles a direct old-owner -> new-owner transition,
            // which does not emit an intermediate empty-owner event.
            kdeBackendRestarting = false
            kdeSignalMonitorSyncPending = true
            setKdeBackendStatus("Новый владелец KGlobalAccel обнаружен; восстанавливаю глобальные сочетания.", "connecting")
            queueKdeGlobalBindingsSync()
        }
        if (String(result.actionId || "").length > 0)
            activateKdeAction(result.actionId)
    }

    Timer {
        id: kdeRecoveryTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (!root.kdeSession || root.kdeBindingsSuspended || !root.inShellContext()
                    || (root.settingsHost && root.settingsHost.hotkeyCaptureActive))
                return
            root.syncKdeGlobalBindings(true)
        }
    }

    Timer {
        id: kdeSyncTimeout
        interval: 5000
        repeat: false
        onTriggered: root.handleKdeSyncTimeout()
    }

    Process {
        id: kdeSyncProcess
        stdout: StdioCollector {
            onStreamFinished: root.acceptKdeSyncOutput(this.text)
        }
        // Keep stderr attached so the process stream is drained, but do not
        // let an uncorrelated stderr/exit callback overwrite a newer request.
        stderr: StdioCollector {}
    }

    Timer {
        id: kdeSignalMonitorSyncQueueTimer
        interval: 0
        repeat: false
        onTriggered: {
            root.kdeSignalMonitorSyncScheduled = false
            if (!root.kdeSignalMonitorStopping)
                root.syncKdeGlobalBindings()
        }
    }

    Timer {
        id: kdeSignalMonitorRecoveryTimer
        interval: 1000
        repeat: false
        onTriggered: {
            root.kdeSignalMonitorRecoveryScheduled = false
            if (!root.kdeSession || root.kdeSignalMonitorStopping || kdeSignalMonitor.running)
                return
            root.kdeSignalState = KdeSignalParser.initialState()
            // Process.running is intentionally restarted only after the
            // bounded timer; assigning true here follows Quickshell's Process
            // restart contract without creating an immediate crash loop.
            kdeSignalMonitor.running = true
        }
    }

    Timer {
        id: kdeSignalMonitorStartupTimer
        interval: 4000
        repeat: false
        onTriggered: {
            if (!root.kdeSession || root.kdeSignalMonitorStopping
                    || root.kdeSignalMonitorReady || !kdeSignalMonitor.running)
                return
            root.kdeSignalMonitorSyncPending = true
            root.setKdeSignalMonitorIssue("dbus-monitor запущен, но не подтвердил подключение к D-Bus за 4 секунды; перезапускаю канал.", "warning")
            kdeSignalMonitor.running = false
        }
    }

    Timer {
        id: kdeSignalMonitorHealthyTimer
        interval: 60000
        repeat: false
        onTriggered: root.kdeSignalMonitorRecoveryAttempt = 0
    }

    Timer {
        id: kdeSignalLegacySuppressionTimer
        interval: 300
        repeat: false
        onTriggered: root.kdeSignalState = KdeSignalParser.expireLegacySuppression(root.kdeSignalState)
    }

    Process {
        id: kdeSignalMonitor
        command: ["dbus-monitor", "--session",
            "type='signal',path='/component/quickshell_widgets',interface='org.kde.kglobalaccel.Component'",
            "type='signal',sender='org.freedesktop.DBus',path='/org/freedesktop/DBus',interface='org.freedesktop.DBus',member='NameAcquired'",
            "type='signal',sender='org.freedesktop.DBus',path='/org/freedesktop/DBus',interface='org.freedesktop.DBus',member='NameOwnerChanged'"]
        running: root.kdeSession
        onStarted: {
            // An external start can win the race against a pending recovery
            // timeout. Cancel the queued retry before arming the startup guard.
            kdeSignalMonitorRecoveryTimer.stop()
            root.kdeSignalMonitorRecoveryScheduled = false
            var isReconnect = root.kdeSignalMonitorWasStarted
            root.kdeSignalMonitorWasStarted = true
            root.kdeSignalMonitorReady = false
            root.kdeSignalMonitorSyncPending = true
            root.kdeSignalState = KdeSignalParser.initialState()
            kdeSignalLegacySuppressionTimer.stop()
            kdeSignalMonitorStartupTimer.restart()
            if (isReconnect)
                root.setKdeSignalMonitorIssue("Канал мониторинга KDE перезапущен; ожидаю подтверждения D-Bus перед повторной регистрацией.", "warning")
        }
        onRunningChanged: {
            if (!running && root.kdeSession && !root.kdeSignalMonitorStopping) {
                root.kdeSignalMonitorReady = false
                root.deferKdeGlobalBindingsSync(
                    "Сигнальный канал KDE недоступен; ожидаю восстановления перед регистрацией сочетаний.")
                kdeSignalMonitorStartupTimer.stop()
                root.scheduleKdeSignalMonitorRecovery()
            }
        }
        stdout: SplitParser {
            onRead: data => root.consumeKdeSignalLine(data)
        }
        // dbus-monitor may write diagnostic/non-protocol text to stderr while
        // remaining connected. Process exit and the startup handshake are the
        // authoritative failure signals; stderr text alone is not a hotkey error.
        stderr: StdioCollector {}
    }

    Connections {
        target: Config
        function onHotkeyBindingsChanged() { root.handleHotkeyBindingsChanged() }
    }

    Connections {
        target: Settings
        function onLoadedChanged() {
            if (Settings.loaded)
                root.initializeKdeBindingsAfterSettingsLoad()
        }
    }

    Connections {
        target: root.settingsHost
        ignoreUnknownSignals: true
        function onHotkeyCaptureActiveChanged() { root.syncKdeGlobalBindings() }
    }

    Connections {
        target: root.shellHost
        ignoreUnknownSignals: true
        // Only transitions which require global shortcuts to be paused affect
        // KGlobalAccel. Ordinary Settings/Dashboard visibility is irrelevant
        // to the stored bindings and must not trigger another registration.
        function onSettingsMoveModeChanged() { root.syncKdeGlobalBindings() }
        function onLayoutEditModeChanged() { root.syncKdeGlobalBindings() }
    }

    Component.onCompleted: {
        // SettingsWidget can outlive a manager reload. Clear any presentation
        // snapshot left by the previous manager before the next background
        // validation starts; persisted shortcuts themselves are untouched.
        root.setKdeActionBackendStatuses(({}))
        root.setKdeBackendStatus("", "")
        // Settings loads asynchronously from disk. Do not register the empty
        // QML defaults and then immediately overwrite them with the profile;
        // wait for the single authoritative persisted binding set.
        root.initializeKdeBindingsAfterSettingsLoad()
    }
    Component.onDestruction: {
        // Stop deferred work before terminating the helper processes. This
        // prevents queued recovery/sync callbacks from restarting KDE work
        // while the manager's QObject tree is being torn down.
        kdeSignalMonitorStopping = true
        kdeSignalMonitorSyncScheduled = false
        kdeSignalMonitorSyncQueueTimer.stop()
        kdeRecoveryTimer.stop()
        kdeSyncTimeout.stop()
        kdeSignalMonitorRecoveryTimer.stop()
        kdeSignalMonitorRecoveryScheduled = false
        kdeSignalMonitorStartupTimer.stop()
        kdeSignalMonitorHealthyTimer.stop()
        kdeSignalLegacySuppressionTimer.stop()
        if (kdeSyncProcess.running)
            kdeSyncProcess.running = false
        if (kdeSignalMonitor.running)
            kdeSignalMonitor.running = false
        if (kdeSession)
            Quickshell.execDetached(["bash", Quickshell.shellDir + "/scripts/kde_global_hotkeys.sh",
                "suspend", String(kdeSyncRequestId + 1), kdeManagerInstanceToken])
    }

    Shortcut {
        sequence: root.localSequenceFor("shell.toggleLauncher")
        context: Qt.ApplicationShortcut
        enabled: root.localSequenceFor("shell.toggleLauncher").length > 0 && root.inShellContext()
            && (!root.kdeSession || !root.kdeGlobalBindingsReady["shell.toggleLauncher"])
        onActivated: root.activate("shell.toggleLauncher")
    }
    Shortcut {
        sequence: root.localSequenceFor("shell.openDashboard")
        context: Qt.ApplicationShortcut
        enabled: root.localSequenceFor("shell.openDashboard").length > 0 && root.inShellContext()
            && (!root.kdeSession || !root.kdeGlobalBindingsReady["shell.openDashboard"])
        onActivated: root.activate("shell.openDashboard")
    }
    Shortcut {
        sequence: root.localSequenceFor("shell.openSettings")
        context: Qt.ApplicationShortcut
        enabled: root.localSequenceFor("shell.openSettings").length > 0 && root.inShellContext()
            && (!root.kdeSession || !root.kdeGlobalBindingsReady["shell.openSettings"])
        onActivated: root.activate("shell.openSettings")
    }
    Shortcut {
        sequence: root.localSequenceFor("shell.toggleDnd")
        context: Qt.ApplicationShortcut
        enabled: root.localSequenceFor("shell.toggleDnd").length > 0 && root.inShellContext()
            && Settings.notifications
            && (!root.kdeSession || !root.kdeGlobalBindingsReady["shell.toggleDnd"])
        onActivated: root.activate("shell.toggleDnd")
    }
    Shortcut {
        sequence: root.localSequenceFor("shell.togglePowerWindow")
        context: Qt.ApplicationShortcut
        enabled: root.localSequenceFor("shell.togglePowerWindow").length > 0 && root.inShellContext()
            && (!root.kdeSession || !root.kdeGlobalBindingsReady["shell.togglePowerWindow"])
        onActivated: root.activate("shell.togglePowerWindow")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.1")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.1").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.1")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.2")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.2").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.2")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.3")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.3").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.3")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.4")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.4").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.4")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.5")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.5").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.5")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.6")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.6").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.6")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.7")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.7").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.7")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.8")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.8").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.8")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.9")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.9").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.9")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.tab.0")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.tab.0").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.tab.0")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.showApps")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.showApps").length > 0 && root.inLauncherContext()
        onActivated: root.activate("launcher.showApps")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.emoji.toggleFavorite")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.emoji.toggleFavorite").length > 0
            && root.inLauncherInputContext(launcherHost ? launcherHost.modeApps : -1)
        onActivated: root.activate("launcher.emoji.toggleFavorite")
    }
    Shortcut {
        sequence: root.sequenceFor("launcher.nix.openAddCommand")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("launcher.nix.openAddCommand").length > 0
            && root.inLauncherInputContext(launcherHost ? launcherHost.modeNix : -1)
        onActivated: root.activate("launcher.nix.openAddCommand")
    }
    Shortcut {
        sequence: root.sequenceFor("settings.exitMoveMode")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("settings.exitMoveMode").length > 0 && root.shellHost && root.shellHost.settingsMoveMode
        onActivated: root.activate("settings.exitMoveMode")
    }
    Shortcut {
        sequence: root.sequenceFor("settings.search.next")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("settings.search.next").length > 0 && root.inSettingsContext()
            && root.settingsHost && root.settingsHost.settingsSearchQuery.trim().length > 0
        onActivated: root.activate("settings.search.next")
    }
    Shortcut {
        sequence: root.sequenceFor("settings.search.previous")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("settings.search.previous").length > 0 && root.inSettingsContext()
            && root.settingsHost && root.settingsHost.settingsSearchQuery.trim().length > 0
        onActivated: root.activate("settings.search.previous")
    }
    Shortcut {
        sequence: root.sequenceFor("dashboard.openNotificationHistory")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("dashboard.openNotificationHistory").length > 0
            && root.inDashboardContext() && !dashboardHost.historyViewActive
            && Settings.notifications && Array.isArray(dashboardHost.notificationHistoryModel)
            && dashboardHost.notificationHistoryModel.length > 0
        onActivated: root.activate("dashboard.openNotificationHistory")
    }
    Shortcut {
        sequence: root.sequenceFor("dashboard.backOrClose")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("dashboard.backOrClose").length > 0 && root.inDashboardContext()
        onActivated: root.activate("dashboard.backOrClose")
    }
    Shortcut {
        sequence: root.sequenceFor("dashboard.toggleCardEditMode")
        context: Qt.ApplicationShortcut
        enabled: root.sequenceFor("dashboard.toggleCardEditMode").length > 0
            && root.inDashboardContext() && !dashboardHost.historyViewActive
        onActivated: root.activate("dashboard.toggleCardEditMode")
    }
}
