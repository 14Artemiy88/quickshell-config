pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Shared live view of timer-schedule.json. Calendar and Timer settings use the
// same persistent schedule records; this service only mirrors the existing
// timer-schedule CLI and never creates a second calendar-side timer store.
Item {
    id: root

    property var events: []
    property bool loaded: false
    property bool reloadPending: false
    property bool actionPending: false
    property string loadError: ""
    property string actionError: ""
    property string actionOperation: ""
    property string actionEventId: ""

    signal scheduleChanged()
    signal actionFinished(string operation, bool success, string eventId, string message)

    function eventsForDate(dateKey) {
        var key = String(dateKey || "")
        if (!/^\d{4}-\d{2}-\d{2}$/.test(key)) return []
        var result = (root.events || []).filter(function(event) {
            return event && event.kind === "once" && String(event.date || "") === key
        })
        result.sort(function(a, b) {
            return String(a.time || "").localeCompare(String(b.time || ""))
        })
        return result
    }

    function refresh() {
        if (listProcess.running) {
            root.reloadPending = true
            return false
        }
        root.loadError = ""
        listProcess.running = true
        return true
    }

    function runAction(command, operation, eventId) {
        if (root.actionPending || !Array.isArray(command) || command.length < 2)
            return false
        root.actionOperation = String(operation || "")
        root.actionEventId = String(eventId || "")
        root.actionError = ""
        root.actionPending = true
        actionProcess.command = command
        actionProcess.running = true
        return true
    }

    function addOnce(dateKey, clock, duration, message, colorMode, colorMin, colorMax) {
        return runAction([
            Quickshell.shellDir + "/scripts/timer-schedule", "add-once",
            String(dateKey), String(clock), String(duration), String(message || ""),
            String(colorMode || "full"), String(colorMin || "#000000"), String(colorMax || "#ffffff")
        ], "add-once", "")
    }

    function editOnce(eventId, dateKey, clock, duration, message, colorMode, colorMin, colorMax) {
        return runAction([
            Quickshell.shellDir + "/scripts/timer-schedule", "edit-once", String(eventId),
            String(dateKey), String(clock), String(duration), String(message || ""),
            String(colorMode || "full"), String(colorMin || "#000000"), String(colorMax || "#ffffff")
        ], "edit-once", eventId)
    }

    function toggle(eventId, enabled) {
        return runAction([
            Quickshell.shellDir + "/scripts/timer-schedule", "toggle",
            String(eventId), enabled ? "1" : "0"
        ], "toggle", eventId)
    }

    function remove(eventId) {
        return runAction([
            Quickshell.shellDir + "/scripts/timer-schedule", "delete", String(eventId)
        ], "delete", eventId)
    }

    Process {
        id: listProcess
        command: [Quickshell.shellDir + "/scripts/timer-schedule", "list"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(String(this.text || ""))
                    if (!parsed || !Array.isArray(parsed.events))
                        throw new Error("invalid schedule payload")
                    var previousSnapshot = JSON.stringify(root.events || [])
                    var nextSnapshot = JSON.stringify(parsed.events)
                    var changed = !root.loaded || previousSnapshot !== nextSnapshot
                    if (changed) {
                        root.events = parsed.events
                        root.scheduleChanged()
                    }
                    root.loaded = true
                    root.loadError = ""
                } catch (e) {
                    root.loadError = "Не удалось прочитать расписание таймеров."
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                var message = String(this.text || "").trim()
                if (message.length > 0) root.loadError = message.slice(0, 512)
            }
        }
        onExited: function(exitCode) {
            if (exitCode !== 0 && !root.loadError)
                root.loadError = "Ошибка чтения расписания таймеров (код " + String(exitCode) + ")."
            if (root.reloadPending) {
                root.reloadPending = false
                root.refresh()
            }
        }
    }

    Process {
        id: actionProcess
        command: []
        running: false
        stdout: StdioCollector { id: actionOutput }
        stderr: StdioCollector { id: actionErrorOutput }
        onExited: function(exitCode) {
            var parsed = {}
            try { parsed = JSON.parse(String(actionOutput.text || "")) } catch (e) {}
            var success = exitCode === 0 && parsed.ok === true
            var eventId = String(parsed.id || root.actionEventId || "")
            var message = success ? "" : String(actionErrorOutput.text || "").trim()
            if (!success && message.length === 0)
                message = exitCode === 2 ? "Проверь время, дату и длительность таймера." : "Не удалось изменить расписание таймеров."
            root.actionPending = false
            root.actionError = success ? "" : message
            if (success) root.refresh()
            root.actionFinished(root.actionOperation, success, eventId, message)
            root.actionOperation = ""
            root.actionEventId = ""
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    // A suspended desktop may have missed one or more polling intervals while
    // timer-schedule.tick continued to update the authoritative store. Refresh
    // immediately when the application resumes so Calendar and Timer settings
    // show the same completion/enabled state without waiting for the next poll.
    Connections {
        target: Qt.application
        function onStateChanged() { root.refresh() }
    }

    Component.onCompleted: root.refresh()
}
