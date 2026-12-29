pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../js/bar/CustomBarOutput.js" as CustomBarOutput

// One shared, sequential collector for every Bar surface/monitor. User scripts
// are launched directly (no shell expansion); the last valid result survives
// transient failures and timeouts.
Item {
    id: root

    property var widgets: []
    property int nextIndex: 0
    property int activeIndex: -1
    property int generation: 0
    property int definitionsRevision: 0
    property int activeDefinitionsRevision: -1
    property var activeDefinition: null
    property var pendingValidationDefinition: null
    property bool timedOut: false
    property string lastError: ""
    property string stdoutBuffer: ""
    property int stdoutBytes: 0
    property string outputFailure: ""
    property var results: ({})

    function normalizedDefinitions() {
        var source = Settings.barSettings && Array.isArray(Settings.barSettings.customWidgets)
            ? Settings.barSettings.customWidgets : []
        var output = []
        for (var i = 0; i < source.length && output.length < 8; ++i) {
            var item = source[i]
            if (!item || typeof item !== "object" || Array.isArray(item)) continue
            var id = String(item.id || ("custom-" + i)).trim().replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 24)
            var command = String(item.command || "").trim().slice(0, 512)
            if (!id || !command) continue
            var args = Array.isArray(item.arguments) ? item.arguments.slice(0, 24).map(function(arg) {
                return String(arg === undefined || arg === null ? "" : arg).slice(0, 512)
            }) : []
            var interval = Number(item.refreshInterval)
            var timeout = Number(item.timeoutMs)
            output.push({
                id: id, name: String(item.name || id).slice(0, 40), enabled: item.enabled !== false,
                command: command, arguments: args,
                refreshInterval: Math.max(5, Math.min(3600, Number.isFinite(interval) ? Math.round(interval) : 30)),
                timeoutMs: Math.max(500, Math.min(15000, Number.isFinite(timeout) ? Math.round(timeout) : 3000)),
                icon: String(item.icon || "").slice(0, 16), label: String(item.label || "").slice(0, 64),
                color: root.normalizeColor(item.color), tooltip: String(item.tooltip || "").slice(0, 256),
                leftAction: Array.isArray(item.leftAction) ? item.leftAction.slice(0, 25) : [],
                middleAction: Array.isArray(item.middleAction) ? item.middleAction.slice(0, 25) : [],
                rightAction: Array.isArray(item.rightAction) ? item.rightAction.slice(0, 25) : [],
                maxOutputBytes: Math.max(256, Math.min(8192, Math.round(Number(item.maxOutputBytes) || 2048)))
            })
        }
        return output
    }

    function syncDefinitions() {
        var definitions = normalizedDefinitions()
        var old = root.results || ({})
        var next = {}
        definitions.forEach(function(definition) {
            if (old[definition.id]) next[definition.id] = old[definition.id]
            else next[definition.id] = ({
                icon: definition.icon, text: "", color: definition.color,
                tooltip: definition.tooltip, valid: false, error: "", updatedAt: 0, startedAt: 0
            })
        })
        root.widgets = definitions
        root.definitionsRevision++
        root.results = next
        if (root.nextIndex >= definitions.length) root.nextIndex = 0
    }

    function normalizeColor(value) {
        var color = String(value || "").trim()
        if (!color) return ""
        return /^(#[0-9a-fA-F]{3}|#[0-9a-fA-F]{6}|#[0-9a-fA-F]{8}|[a-zA-Z]{1,24})$/.test(color) ? color : ""
    }

    function acceptOutput(definition, raw) {
        if (!definition) return
        var source = String(raw || "")
        var encodedLength = 0
        try { encodedLength = encodeURIComponent(source).replace(/%[0-9A-F]{2}/g, "x").length }
        catch (encodingError) { root.setError(definition.id, "invalid_unicode"); return }
        if (encodedLength > definition.maxOutputBytes) {
            root.setError(definition.id, "output_limit")
            return
        }
        var parsed
        try { parsed = JSON.parse(source) } catch (error) {
            root.setError(definition.id, "invalid_json")
            return
        }
        if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
            root.setError(definition.id, "invalid_payload")
            return
        }
        var next = Object.assign({}, root.results || ({}))
        next[definition.id] = {
            // Script output is the live data source. Icon, label, color and
            // tooltip are presentation metadata owned by the profile JSON.
            icon: definition.icon,
            text: String(parsed.text === undefined ? (parsed.value || "") : parsed.text)
                .replace(/[\r\n\t]/g, " ").slice(0, 128),
            color: definition.color,
            tooltip: definition.tooltip,
            valid: true, error: "", updatedAt: Date.now(), startedAt: Number((root.results[definition.id] || {}).startedAt) || Date.now()
        }
        root.results = next
        root.lastError = ""
    }

    function setError(id, message) {
        var next = Object.assign({}, root.results || ({}))
        var previous = next[id] || ({ icon: "", text: "", color: "", tooltip: "", valid: false, updatedAt: 0 })
        next[id] = Object.assign({}, previous, { error: String(message || "error") })
        root.results = next
        root.lastError = String(id) + ": " + String(message)
    }

    function startNext() {
        if (!Settings.loaded || !Settings.bar || Settings.barSettings.showCustomWidgets === false
                || proc.running || root.activeIndex >= 0 || root.widgets.length === 0) return
        var count = root.widgets.length
        for (var offset = 0; offset < count; ++offset) {
            var index = (root.nextIndex + offset) % count
            var definition = root.widgets[index]
            if (!definition || !definition.enabled) continue
            var previous = root.results[definition.id]
            var lastRun = previous && Number(previous.startedAt) || 0
            if (Date.now() - lastRun < definition.refreshInterval * 1000) continue
            root.activeIndex = index
            root.activeDefinition = definition
            root.activeDefinitionsRevision = root.definitionsRevision
            root.pendingValidationDefinition = definition
            root.nextIndex = (index + 1) % count
            var next = Object.assign({}, root.results || ({}))
            next[definition.id] = Object.assign({}, previous || ({}), { startedAt: Date.now() })
            root.results = next
            root.generation++
            root.timedOut = false
            // Check the executable before asking QProcess to launch it. This
            // avoids noisy FailedToStart warnings for paths to ordinary files
            // (for example, a .txt file accidentally entered as a command).
            validator.command = ["/bin/sh", "-c",
                'case "$1" in */*) [ -f "$1" ] && [ -x "$1" ] ;; *) resolved=$(command -v "$1" 2>/dev/null) && [ -f "$resolved" ] && [ -x "$resolved" ] ;; esac',
                "custom-bar-widget-validator", definition.command]
            validator.running = true
            return
        }
    }

    function finishCurrent(raw, success, errorText) {
        var index = root.activeIndex
        if (index < 0) return
        timeoutTimer.stop()
        var definition = root.activeDefinition
        var stillCurrent = definition && root.activeDefinitionsRevision === root.definitionsRevision
            && root.widgets.some(function(item) { return item.id === definition.id && item.command === definition.command })
        if (stillCurrent) {
            if (root.outputFailure) root.setError(definition.id, root.outputFailure)
            else if (success) root.acceptOutput(definition, raw)
            else root.setError(definition.id, errorText || (root.timedOut ? "timeout" : "process_error"))
        }
        root.stdoutBuffer = ""
        root.stdoutBytes = 0
        root.outputFailure = ""
        root.activeIndex = -1
        root.activeDefinition = null
        root.activeDefinitionsRevision = -1
        root.timedOut = false
        Qt.callLater(root.startNext)
    }

    function launchValidatedProcess(exitCode) {
        var definition = root.pendingValidationDefinition
        root.pendingValidationDefinition = null
        if (!definition || root.activeIndex < 0) return
        if (root.activeDefinitionsRevision !== root.definitionsRevision) {
            root.activeIndex = -1
            root.activeDefinition = null
            root.activeDefinitionsRevision = -1
            Qt.callLater(root.startNext)
            return
        }
        if (exitCode !== 0) {
            var message = "Команда не найдена или файл не является исполняемым: " + definition.command
            root.setError(definition.id, message)
            console.warn("Custom Bar Widget '" + definition.name
                + "': " + message)
            root.activeIndex = -1
            root.activeDefinition = null
            root.activeDefinitionsRevision = -1
            Qt.callLater(root.startNext)
            return
        }
        root.stdoutBuffer = ""
        root.stdoutBytes = 0
        root.outputFailure = ""
        proc.command = [definition.command].concat(definition.arguments)
        proc.running = true
        timeoutTimer.interval = definition.timeoutMs
        timeoutTimer.restart()
    }

    function appendStdoutChunk(chunk) {
        if (root.activeIndex < 0 || root.outputFailure) return
        var definition = root.activeDefinition
        if (!definition) return
        var next = CustomBarOutput.appendChunk(
            root.stdoutBuffer, chunk, root.stdoutBytes, definition.maxOutputBytes)
        if (!next.accepted) {
            root.outputFailure = next.error
            root.stdoutBuffer = ""
            root.stdoutBytes = 0
            // SIGKILL (9) prevents a noisy custom command from continuing to
            // consume CPU after its bounded output budget has been exceeded.
            if (proc.running) proc.signal(9)
            return
        }
        root.stdoutBuffer = next.text
        root.stdoutBytes = next.bytes
    }

    function runAction(action) {
        if (!Array.isArray(action) || action.length === 0 || !String(action[0] || "").trim()) return
        try { Quickshell.execDetached(action.map(function(part) { return String(part) })) }
        catch (error) { console.warn("Custom Bar Widget action failed: " + error) }
    }

    Process {
        id: validator
        command: []
        running: false
        onExited: function(exitCode) { root.launchValidatedProcess(exitCode) }
    }

    Process {
        id: proc
        command: []
        running: false
        // An empty split marker emits arbitrary read chunks instead of
        // buffering an entire line or the full process output in memory.
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => root.appendStdoutChunk(chunk)
        }
        // Stderr is intentionally drained and discarded; it is not part of
        // the widget's JSON payload and must not accumulate in a collector.
        stderr: SplitParser {
            splitMarker: ""
            onRead: chunk => { }
        }
        onRunningChanged: {
            if (!running && root.activeIndex >= 0 && root.timedOut)
                root.finishCurrent("", false, "timeout")
        }
        onExited: function(exitCode) {
            Qt.callLater(function() {
                root.finishCurrent(root.stdoutBuffer,
                    !root.timedOut && !root.outputFailure && exitCode === 0,
                    root.outputFailure || "exit_" + exitCode)
            })
        }
    }

    Timer {
        id: timeoutTimer
        repeat: false
        onTriggered: {
            if (!proc.running || root.activeIndex < 0) return
            root.timedOut = true
            proc.running = false
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: Settings.loaded && Settings.bar && Settings.barSettings.showCustomWidgets !== false
        triggeredOnStart: true
        onTriggered: root.startNext()
    }

    Connections {
        target: Settings
        function onBarSettingsChanged() { root.syncDefinitions() }
        function onLoadedChanged() { if (Settings.loaded) root.syncDefinitions() }
    }

    Component.onCompleted: root.syncDefinitions()
}
