import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Item {
    id: root

    property var now: ({})
    property var day: []
    property var week: []
    property int manualPending: 0
    property int manualCooldownRemaining: 0
    // Settings.applyObject() can update module flags one after another while
    // the previous profile is still live. Defer feed reconciliation until the
    // whole snapshot has been applied so no request uses an intermediate state.
    property bool pendingApplySyncAll: false
    property bool pendingApplyTokenSync: false
    property bool pendingApplyNowSync: false
    property bool pendingApplyHourlySync: false
    property bool pendingApplyDailySync: false
    readonly property bool manualRefreshCoolingDown: manualCooldownRemaining > 0

    property string nowStatus: "idle"
    property string hourlyStatus: "idle"
    property string dailyStatus: "idle"

    readonly property string nowStatusMessage: statusMessage(nowStatus)
    readonly property string hourlyStatusMessage: statusMessage(hourlyStatus)
    readonly property string dailyStatusMessage: statusMessage(dailyStatus)

    function hasValidObject(value) {
        return value && typeof value === "object" && !Array.isArray(value) && Object.keys(value).length > 0
    }

    function hasValidArray(value) {
        return Array.isArray(value) && value.length > 0
    }

    function statusMessage(status) {
        if (!String(Settings.weatherToken || "").trim())
            return "Нет токена Gismeteo"
        if (status === "loading")
            return "Загрузка погоды…"
        if (status === "error")
            return "Не удалось получить погоду"
        return "Погода недоступна"
    }

    function retryIntervalMs() {
        const minutes = Math.max(1, Number(Config.weatherRetryDelayMinutes) || 10)
        return minutes * 60000
    }

    function refreshNow(forceApi) {
        if (Settings.loaded && !Settings.applying && Settings.weatherNow && String(Settings.weatherToken || "").trim() && String(Settings.persistedWeatherToken || "").trim() === String(Settings.weatherToken || "").trim()) {
            nowRetryTimer.stop()
            if (nowProc.running) {
                if (forceApi) nowProc.forceNext = true
            } else {
                nowProc.force = !!forceApi
                nowProc.tokenAtStart = String(Settings.weatherToken || "").trim()
                nowStatus = "loading"
                nowProc.running = true
            }
        }
    }

    function refreshHourly(forceApi) {
        if (Settings.loaded && !Settings.applying && Settings.weatherHourly && String(Settings.weatherToken || "").trim() && String(Settings.persistedWeatherToken || "").trim() === String(Settings.weatherToken || "").trim()) {
            hourlyRetryTimer.stop()
            if (dayProc.running) {
                if (forceApi) dayProc.forceNext = true
            } else {
                dayProc.force = !!forceApi
                dayProc.tokenAtStart = String(Settings.weatherToken || "").trim()
                hourlyStatus = "loading"
                dayProc.running = true
            }
        }
    }

    function refreshDaily(forceApi) {
        if (Settings.loaded && !Settings.applying && Settings.weatherDaily && String(Settings.weatherToken || "").trim() && String(Settings.persistedWeatherToken || "").trim() === String(Settings.weatherToken || "").trim()) {
            dailyRetryTimer.stop()
            if (weekProc.running) {
                if (forceApi) weekProc.forceNext = true
            } else {
                weekProc.force = !!forceApi
                weekProc.tokenAtStart = String(Settings.weatherToken || "").trim()
                dailyStatus = "loading"
                weekProc.running = true
            }
        }
    }

    function finishFeed(feed, proc, text) {
        const wasForced = proc.force
        const feedEnabled = feed === "now" ? Settings.weatherNow
            : feed === "hourly" ? Settings.weatherHourly : Settings.weatherDaily
        const currentToken = String(Settings.weatherToken || "").trim()
        const persistedToken = String(Settings.persistedWeatherToken || "").trim()
        const requestToken = String(proc.tokenAtStart || "").trim()
        if (!feedEnabled || requestToken !== currentToken || persistedToken !== currentToken) {
            // A request can finish after its feed/token changed. Never publish
            // data fetched with an old token or schedule retries for a disabled
            // feed. A fresh request starts only after the new token is committed.
            const timer = feed === "now" ? nowTimer : feed === "hourly" ? dayTimer : weekTimer
            const retry = feed === "now" ? nowRetryTimer : feed === "hourly" ? hourlyRetryTimer : dailyRetryTimer
            proc.running = false
            proc.force = false
            proc.forceNext = false
            timer.stop()
            retry.stop()
            if (feed === "now") nowStatus = feedEnabled && currentToken ? "idle" : (feedEnabled ? "error" : "idle")
            else if (feed === "hourly") hourlyStatus = feedEnabled && currentToken ? "idle" : (feedEnabled ? "error" : "idle")
            else dailyStatus = feedEnabled && currentToken ? "idle" : (feedEnabled ? "error" : "idle")
            if (wasForced) manualPending = Math.max(0, manualPending - 1)
            if (Settings.applying && currentToken !== requestToken)
                pendingApplyTokenSync = true
            else if (feedEnabled && currentToken && persistedToken === currentToken && !Settings.applying)
                syncWeatherFeed(feed, true)
            return
        }

        let parsed = null
        let success = false

        try {
            parsed = JSON.parse(text)
            if (feed === "now") success = hasValidObject(parsed)
            else success = hasValidArray(parsed)
        } catch (e) {
            success = false
        }

        if (feed === "now") {
            if (success) {
                now = parsed
                nowStatus = "ready"
                nowRetryTimer.stop()
                nowTimer.restart()
            } else {
                nowStatus = "error"
                nowTimer.stop()
                nowRetryTimer.interval = retryIntervalMs()
                nowRetryTimer.restart()
            }
        } else if (feed === "hourly") {
            if (success) {
                day = parsed
                hourlyStatus = "ready"
                hourlyRetryTimer.stop()
                dayTimer.restart()
            } else {
                hourlyStatus = "error"
                dayTimer.stop()
                hourlyRetryTimer.interval = retryIntervalMs()
                hourlyRetryTimer.restart()
            }
        } else if (feed === "daily") {
            if (success) {
                week = parsed
                dailyStatus = "ready"
                dailyRetryTimer.stop()
                weekTimer.restart()
            } else {
                dailyStatus = "error"
                weekTimer.stop()
                dailyRetryTimer.interval = retryIntervalMs()
                dailyRetryTimer.restart()
            }
        }

        proc.running = false

        if (proc.forceNext) {
            proc.forceNext = false
            if (feed === "now") nowRetryTimer.stop()
            else if (feed === "hourly") hourlyRetryTimer.stop()
            else dailyRetryTimer.stop()
            proc.force = true
            if (feed === "now") {
                nowStatus = "loading"
            } else if (feed === "hourly") {
                hourlyStatus = "loading"
            } else {
                dailyStatus = "loading"
            }
            proc.running = true
            return
        }

        proc.force = false
        if (wasForced) {
            manualPending = Math.max(0, manualPending - 1)
        }
    }

    function syncWeatherFeed(feed, forceApi) {
        if (!Settings.loaded || Settings.applying)
            return

        const enabled = feed === "now" ? Settings.weatherNow
            : feed === "hourly" ? Settings.weatherHourly : Settings.weatherDaily
        const proc = feed === "now" ? nowProc : feed === "hourly" ? dayProc : weekProc
        const timer = feed === "now" ? nowTimer : feed === "hourly" ? dayTimer : weekTimer
        const retry = feed === "now" ? nowRetryTimer : feed === "hourly" ? hourlyRetryTimer : dailyRetryTimer

        if (!enabled) {
            proc.forceNext = false
            proc.running = false
            timer.stop()
            retry.stop()
            if (feed === "now") nowStatus = "idle"
            else if (feed === "hourly") hourlyStatus = "idle"
            else dailyStatus = "idle"
            return
        }

        const currentToken = String(Settings.weatherToken || "").trim()
        if (String(Settings.persistedWeatherToken || "").trim() !== currentToken)
            return

        if (!currentToken) {
            proc.forceNext = false
            proc.running = false
            timer.stop()
            retry.stop()
            if (feed === "now") nowStatus = "error"
            else if (feed === "hourly") hourlyStatus = "error"
            else dailyStatus = "error"
            return
        }

        if (feed === "now") refreshNow(!!forceApi)
        else if (feed === "hourly") refreshHourly(!!forceApi)
        else refreshDaily(!!forceApi)
    }

    function finishSettingsApply() {
        if (Settings.applying)
            return

        const syncAll = pendingApplySyncAll
        const tokenChanged = pendingApplyTokenSync
        const syncNow = syncAll || tokenChanged || pendingApplyNowSync
        const syncHourly = syncAll || tokenChanged || pendingApplyHourlySync
        const syncDaily = syncAll || tokenChanged || pendingApplyDailySync

        pendingApplySyncAll = false
        pendingApplyTokenSync = false
        pendingApplyNowSync = false
        pendingApplyHourlySync = false
        pendingApplyDailySync = false

        if (syncNow) syncWeatherFeed("now", tokenChanged)
        if (syncHourly) syncWeatherFeed("hourly", tokenChanged)
        if (syncDaily) syncWeatherFeed("daily", tokenChanged)
    }

    function startCooldown() {
        manualCooldownRemaining = Math.max(1, Math.round(Number(Config.weatherManualRefreshCooldownSeconds) || 30))
        manualCooldownTimer.restart()
    }

    // Force-refresh every enabled weather feed while rate-limiting repeated clicks.
    // Successful requests reset their normal update timer; failed requests use the
    // retry delay instead, so a broken API/network cannot be hammered.
    function manualRefresh() {
        if (!Settings.loaded || Settings.applying || manualRefreshCoolingDown)
            return
        if (!String(Settings.weatherToken || "").trim()) {
            nowStatus = "error"
            hourlyStatus = "error"
            dailyStatus = "error"
            return
        }
        if (String(Settings.persistedWeatherToken || "").trim() !== String(Settings.weatherToken || "").trim())
            return

        manualPending = 0
        if (Settings.weatherNow) manualPending++
        if (Settings.weatherHourly) manualPending++
        if (Settings.weatherDaily) manualPending++
        if (manualPending === 0) return

        startCooldown()
        refreshNow(true)
        refreshHourly(true)
        refreshDaily(true)
    }

    Process {
        id: nowProc
        property bool force: false
        property string tokenAtStart: ""
        property bool forceNext: false
        command: force
                 ? [Quickshell.shellDir + "/scripts/weather", "now", "--force"]
                 : [Quickshell.shellDir + "/scripts/weather", "now"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.finishFeed("now", nowProc, this.text)
        }
    }

    Timer {
        id: nowTimer
        interval: Config.weatherNowIntervalMinutes * 60000
        running: Settings.loaded && !Settings.applying && Settings.weatherNow && root.nowStatus === "ready"
        repeat: true
        onTriggered: root.refreshNow(false)
    }

    Timer {
        id: nowRetryTimer
        interval: root.retryIntervalMs()
        repeat: false
        onTriggered: {
            if (Settings.applying) pendingApplyNowSync = true
            else root.refreshNow(false)
        }
    }

    Process {
        id: dayProc
        property bool force: false
        property string tokenAtStart: ""
        property bool forceNext: false
        command: force
                 ? [Quickshell.shellDir + "/scripts/weather", "day", "--force"]
                 : [Quickshell.shellDir + "/scripts/weather", "day"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.finishFeed("hourly", dayProc, this.text)
        }
    }

    Timer {
        id: dayTimer
        interval: Config.weatherHourlyIntervalMinutes * 60000
        running: Settings.loaded && !Settings.applying && Settings.weatherHourly && root.hourlyStatus === "ready"
        repeat: true
        onTriggered: root.refreshHourly(false)
    }

    Timer {
        id: hourlyRetryTimer
        interval: root.retryIntervalMs()
        repeat: false
        onTriggered: {
            if (Settings.applying) pendingApplyHourlySync = true
            else root.refreshHourly(false)
        }
    }

    Process {
        id: weekProc
        property bool force: false
        property string tokenAtStart: ""
        property bool forceNext: false
        command: force
                 ? [Quickshell.shellDir + "/scripts/weather", "week", "--force"]
                 : [Quickshell.shellDir + "/scripts/weather", "week"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.finishFeed("daily", weekProc, this.text)
        }
    }

    Timer {
        id: weekTimer
        interval: Config.weatherDailyIntervalMinutes * 60000
        running: Settings.loaded && !Settings.applying && Settings.weatherDaily && root.dailyStatus === "ready"
        repeat: true
        onTriggered: root.refreshDaily(false)
    }

    Timer {
        id: dailyRetryTimer
        interval: root.retryIntervalMs()
        repeat: false
        onTriggered: {
            if (Settings.applying) pendingApplyDailySync = true
            else root.refreshDaily(false)
        }
    }

    Timer {
        id: manualCooldownTimer
        interval: 1000
        repeat: true
        running: false
        onTriggered: {
            manualCooldownRemaining = Math.max(0, manualCooldownRemaining - 1)
            if (manualCooldownRemaining === 0)
                stop()
        }
    }

    Connections {
        target: Settings

        function onWeatherNowChanged() {
            if (Settings.applying) {
                pendingApplyNowSync = true
                return
            }
            root.syncWeatherFeed("now", false)
        }

        function onWeatherHourlyChanged() {
            if (Settings.applying) {
                pendingApplyHourlySync = true
                return
            }
            root.syncWeatherFeed("hourly", false)
        }

        function onWeatherDailyChanged() {
            if (Settings.applying) {
                pendingApplyDailySync = true
                return
            }
            root.syncWeatherFeed("daily", false)
        }

        function onWeatherTokenChanged() {
            if (Settings.applying) {
                pendingApplyTokenSync = true
                return
            }
            root.syncWeatherFeed("now", true)
            root.syncWeatherFeed("hourly", true)
            root.syncWeatherFeed("daily", true)
        }

        function onPersistedWeatherTokenChanged() {
            if (Settings.applying) {
                pendingApplyTokenSync = true
                return
            }
            root.syncWeatherFeed("now", true)
            root.syncWeatherFeed("hourly", true)
            root.syncWeatherFeed("daily", true)
        }

        function onApplyingChanged() {
            if (!Settings.applying)
                root.finishSettingsApply()
        }
    }

    Component.onCompleted: {
        if (Settings.applying) {
            // The Loader may activate as the first enabled feed is applied.
            // Wait for the transaction boundary before starting any request.
            pendingApplySyncAll = true
            return
        }
        syncWeatherFeed("now", false)
        syncWeatherFeed("hourly", false)
        syncWeatherFeed("daily", false)
    }
}
