import Quickshell
import Quickshell.Io
import QtQml
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: serviceSource
        path: Qt.resolvedUrl("../../../services/CalendarNotes.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: generalSource
        path: Qt.resolvedUrl("../../../components/settings/sections/SettingsGeneralSection.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()
        var service = serviceSource.text()
        var general = generalSource.text()

        Test.runCase("CalendarNotes startup and explicit reload share one process path", function() {
            Test.check(service.indexOf("function reload()") >= 0, "singleton exposes reload")
            Test.check(service.indexOf("Component.onCompleted: {\n        root.refreshNow()\n        root.reload()") >= 0,
                        "initial read uses the shared reload path")
            Test.check(service.indexOf("running: false") >= 0, "read process is not independently auto-started")
        })

        Test.runCase("reload requests do not interrupt an active read or discard existing entries", function() {
            Test.check(service.indexOf("if (notesRead.running)") >= 0, "active read is detected")
            Test.check(service.indexOf("root.reloadPending = true") >= 0, "newest path requests a follow-up read")
            Test.check(service.indexOf("if (root.reloadPending)") >= 0, "process exit drains pending reload")
            Test.check(service.indexOf("root.entries = ({})") < 0, "last successful snapshot remains visible during reload")
        })

        Test.runCase("successful calendar-notes path relocation refreshes the singleton", function() {
            Test.check(general.indexOf('if (completedId === "calendarNotes")') >= 0,
                        "only calendar-notes moves request a reload")
            Test.check(general.indexOf("CalendarNotes.reload()") >= 0,
                        "the updated storage registry is read after relocation")
        })

        Test.finish("calendar-notes-reload", 3)
    }
}
