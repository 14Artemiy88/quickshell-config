pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../js/calendar/CalendarDateClock.js" as CalendarDateClock

// One in-memory view of the existing calendar-notes.json source. Calendar and
// Dashboard consume the same object so edits are immediately visible without
// introducing another file or starting a second reader process per widget.
Item {
    id: root

    property var entries: ({})
    property bool loaded: false
    property string loadError: ""
    property bool reloadPending: false
    property date now: new Date()

    function refreshNow() {
        const current = new Date()
        // Qt Quick timers are synchronized with the animation timer and can be
        // delayed while the application is inactive or its event loop is not
        // being serviced. Recheck immediately on application-state changes;
        // only publish a new date when the local calendar day actually changed.
        if (CalendarDateClock.shouldRefreshDate(root.now, current))
            root.now = current
    }

    function dateKeyForOffset(dayOffset) {
        const target = new Date(now.getFullYear(), now.getMonth(), now.getDate() + Number(dayOffset || 0))
        return String(target.getFullYear()) + "-"
            + String(target.getMonth() + 1).padStart(2, "0") + "-"
            + String(target.getDate()).padStart(2, "0")
    }

    readonly property string todayKey: dateKeyForOffset(0)
    readonly property string tomorrowKey: dateKeyForOffset(1)
    readonly property string todayNote: String(entries && entries[todayKey] !== undefined
        ? entries[todayKey] : "")
    readonly property string tomorrowNote: String(entries && entries[tomorrowKey] !== undefined
        ? entries[tomorrowKey] : "")

    function setFromJson(raw) {
        const source = raw === undefined || raw === null ? "" : String(raw).trim()
        if (source.length === 0) {
            root.loadError = "calendar_notes returned empty output"
            return false
        }
        try {
            const parsed = JSON.parse(source)
            if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
                root.loadError = "calendar_notes output is not a JSON object"
                return false
            }
            root.entries = parsed
            root.loadError = ""
            root.loaded = true
            return true
        } catch (e) {
            root.loadError = "calendar_notes returned invalid JSON"
            return false
        }
    }

    // Reload the authoritative file after a storage-path move. Keep the last
    // successfully loaded entries visible while the new read is in flight.
    // If a read is already running, coalesce requests and read once more after
    // it exits so the final snapshot always comes from the latest registry.
    function reload() {
        if (notesRead.running) {
            root.reloadPending = true
            return false
        }
        root.loadError = ""
        notesRead.running = true
        return true
    }

    function setNote(key, text) {
        const dateKey = String(key || "")
        if (!/^\d{4}-\d{2}-\d{2}$/.test(dateKey)) return false

        const value = text === undefined || text === null ? "" : String(text)
        const next = Object.assign({}, root.entries || ({}))
        if (value.trim().length > 0)
            next[dateKey] = value
        else
            delete next[dateKey]
        root.entries = next

        Quickshell.execDetached([
            Quickshell.shellDir + "/scripts/calendar_notes",
            "set",
            dateKey,
            value.trim().length > 0 ? value : ""
        ])
        return true
    }

    Process {
        id: notesRead
        command: [Quickshell.shellDir + "/scripts/calendar_notes", "get"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.setFromJson(this.text)
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(this.text || "").trim()
                if (!root.loaded && message.length > 0)
                    root.loadError = message.slice(0, 512)
            }
        }
        onExited: function(exitCode) {
            if (root.reloadPending) {
                root.reloadPending = false
                root.reload()
                return
            }
            if (!root.loaded && !root.loadError) {
                root.loadError = exitCode === 0
                    ? "calendar_notes returned no valid JSON"
                    : "calendar_notes exited with status " + String(exitCode)
            }
        }
    }

    // Keep the local calendar date current while the shell remains open. This
    // lets consumers switch to the new day's note at midnight without polling
    // the storage script or creating another notes data source.
    Connections {
        target: Qt.application
        function onStateChanged() { root.refreshNow() }
    }

    Component.onCompleted: {
        root.refreshNow()
        root.reload()
    }

    // Keep a low-cost fallback for manual system-clock/time-zone changes while
    // the shell stays active. The application-state signal handles resume
    // immediately instead of waiting for this polling interval.
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.refreshNow()
    }
}
