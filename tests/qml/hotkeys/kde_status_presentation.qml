import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/hotkeys/KdeStatusParser.js" as KdeStatusParser
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: managerSource; path: Qt.resolvedUrl("../../../components/hotkeys/HotkeyManager.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsHotkeysSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: rowsSource; path: Qt.resolvedUrl("../../../components/settings/sections/HotkeyActionRows.qml"); blockLoading: true; printErrors: false }

    property var sequences: ({
        "shell.toggleLauncher": "Ctrl+Alt+L",
        "shell.openDashboard": "Ctrl+Alt+D",
        "shell.openSettings": "Ctrl+Alt+S",
        "shell.toggleDnd": "Meta+Alt"
    })
    property var allActions: ["shell.toggleLauncher", "shell.openDashboard", "shell.openSettings", "shell.toggleDnd"]

    Component.onCompleted: {
        Test.begin()

        Test.runCase("KDE status tones distinguish healthy, failed, warning and neutral states", function() {
            var success = ["active", "local"]
            var danger = ["conflict", "error"]
            var warning = ["unknown", "warning"]
            var muted = ["connecting", "suspended", "inactive", "unsupported", "unassigned", "other"]
            for (var i = 0; i < success.length; ++i) Test.same(KdeStatusParser.presentationTone(success[i]), "success", success[i] + " tone")
            for (var j = 0; j < danger.length; ++j) Test.same(KdeStatusParser.presentationTone(danger[j]), "danger", danger[j] + " tone")
            for (var k = 0; k < warning.length; ++k) Test.same(KdeStatusParser.presentationTone(warning[k]), "warning", warning[k] + " tone")
            for (var n = 0; n < muted.length; ++n) Test.same(KdeStatusParser.presentationTone(muted[n]), "muted", muted[n] + " tone")
        })

        Test.runCase("startup waiting and suspended states preserve unassigned and disabled actions", function() {
            var waiting = KdeStatusParser.waitingStatuses(sequences, true)
            Test.same(waiting["shell.toggleLauncher"].state, "connecting", "assigned Launcher waits for monitor readiness")
            Test.same(waiting["shell.openDashboard"].state, "connecting", "assigned Dashboard waits for monitor readiness")
            Test.same(waiting["shell.toggleDnd"].state, "connecting", "enabled DND action waits for monitor readiness")
            var disabledWaiting = KdeStatusParser.waitingStatuses(sequences, false)
            Test.same(disabledWaiting["shell.toggleDnd"].state, "inactive", "DND is inactive when Notifications are disabled")
            var suspended = KdeStatusParser.suspendedStatuses(sequences, true)
            Test.same(suspended["shell.openSettings"].state, "suspended", "active action is suspended while global registration is paused")
            Test.same(suspended["shell.toggleDnd"].state, "suspended", "DND shares suspension behavior")
            Test.same(KdeStatusParser.waitingStatuses({}, true)["shell.openSettings"].state, "unassigned", "empty binding remains unassigned")
        })

        Test.runCase("local fallback and failure statuses explain modifier-only limitations", function() {
            var local = KdeStatusParser.localFallbackStatuses(sequences, true)
            Test.same(local["shell.toggleLauncher"].state, "local", "ordinary shortcut has local fallback")
            Test.same(local["shell.toggleDnd"].state, "unsupported", "modifier-only chord requires KGlobalAccel")
            Test.same(KdeStatusParser.localFallbackStatuses(sequences, false)["shell.toggleDnd"].state, "inactive",
                      "disabled Notifications take precedence over fallback")
            var failed = KdeStatusParser.failureStatuses(sequences, true, "service unavailable")
            Test.same(failed["shell.toggleLauncher"].state, "error", "backend failure is visible")
            Test.check(failed["shell.toggleLauncher"].message.indexOf("Локальный fallback остаётся доступен") >= 0,
                       "ordinary shortcuts retain local fallback explanation")
            Test.check(failed["shell.toggleDnd"].message.indexOf("недоступен") >= 0,
                       "modifier-only failure explains unsupported local fallback")
        })

        Test.runCase("mixed registration results retain independent action statuses", function() {
            var output = [
                "REQUEST|17",
                "RESULT|toggle_launcher|OK|268435532",
                "RESULT|open_dashboard|ERROR|register-failed",
                "RESULT|open_settings|CONFLICT|268435531",
                "RESULT|toggle_dnd|DISABLED|268435530"
            ].join("\n")
            var parsed = KdeStatusParser.parseOutput(output, sequences, true, allActions)
            Test.same(parsed.requestId, "17", "response request ID is preserved")
            Test.same(parsed.hasProtocolOutput, true, "recognized protocol output is recorded")
            Test.same(parsed.statuses["shell.toggleLauncher"].state, "active", "successful action remains active")
            Test.same(parsed.statuses["shell.openDashboard"].state, "error", "failed action remains isolated")
            Test.same(parsed.statuses["shell.openSettings"].state, "conflict", "conflict remains distinct from failure")
            Test.same(parsed.statuses["shell.toggleDnd"].state, "error", "unexpected disabled state becomes error")
            Test.same(parsed.retryable, true, "registration failure is retryable")
        })

        Test.runCase("retry policy includes transport failures but excludes user conflicts", function() {
            var retryable = KdeStatusParser.parseOutput([
                "REQUEST|71", "RESULT|toggle_launcher|ERROR|register-failed",
                "RESULT|open_dashboard|ERROR|clear-failed", "RESULT|open_settings|CONFLICT|268435531"
            ].join("\n"), sequences, true)
            Test.same(retryable.retryable, true, "registration transport errors schedule recovery")
            Test.deepSame(retryable.retryableActionIds, ["shell.toggleLauncher", "shell.openDashboard"],
                          "only retryable actions are returned")
            var conflict = KdeStatusParser.parseOutput("REQUEST|74\nRESULT|toggle_launcher|CONFLICT|268435488", sequences, true)
            Test.same(conflict.retryable, false, "user-resolvable conflict does not retry")
            var invalid = KdeStatusParser.parseOutput("REQUEST|73\nRESULT|toggle_launcher|ERROR|invalid-key-code", sequences, true)
            Test.same(invalid.retryable, false, "invalid local key input does not retry")
            var ok = KdeStatusParser.parseOutput("REQUEST|75\nRESULT|toggle_launcher|OK|268435488", sequences, true)
            Test.same(ok.retryable, false, "successful registration cancels recovery")
        })

        Test.runCase("targeted retries preserve request identity and ignore unrelated actions", function() {
            var targeted = KdeStatusParser.parseOutput([
                "REQUEST|52", "RESULT|open_dashboard|OK|268435531", "RESULT|toggle_launcher|ERROR|register-failed"
            ].join("\n"), sequences, true, ["shell.openDashboard"])
            Test.same(targeted.requestId, "52", "latest request ID is retained")
            Test.same(targeted.statuses["shell.openDashboard"].state, "active", "targeted success is parsed")
            Test.same(targeted.statuses["shell.toggleLauncher"], undefined, "non-target action is ignored")
            Test.same(targeted.retryable, false, "an error outside target set cannot schedule retry")
            var backend = KdeStatusParser.parseOutput("REQUEST|71\nBACKEND|ERROR|busctl unavailable", sequences, true)
            Test.same(backend.requestId, "71", "backend error preserves request ID")
            Test.same(backend.retryable, true, "backend transport failure is retryable")
            Test.same(backend.statuses["shell.toggleLauncher"].state, "error", "backend error fills missing action status")
        })

        Test.runCase("suspension protocol overrides individual backend rows and UI exposes per-action state", function() {
            var suspended = KdeStatusParser.parseOutput("REQUEST|90\nRESULT|toggle_launcher|OK|1\nSTATUS|SUSPENDED", sequences, true)
            Test.same(suspended.suspended, true, "suspension marker is preserved")
            Test.same(suspended.statuses["shell.toggleLauncher"].state, "suspended", "suspension overrides an earlier row")
            Test.check(managerSource.text().indexOf("KdeStatusParser.presentationTone") >= 0, "manager uses shared status tones")
            Test.check(settingsSource.text().indexOf("backendStatusForAction") >= 0, "Settings expose per-action backend status")
            Test.check(rowsSource.text().indexOf("backendStatusColor") >= 0, "hotkey rows use per-action state colors")
        })

        Test.finish("hotkeys-kde-status-presentation", 7)
    }
}
