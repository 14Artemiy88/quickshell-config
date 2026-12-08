import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/calendar/CalendarDateClock.js" as CalendarDateClock
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: serviceSource
        path: Qt.resolvedUrl("../../../services/CalendarNotes.qml")
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: calendarSource
        path: Qt.resolvedUrl("../../../components/CalendarWidget.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("local date keys use the same local calendar representation as notes", function() {
            var value = new Date(2026, 11, 4, 9, 59, 30)
            Test.same(CalendarDateClock.localDateKey(value), "2026-12-04", "date keys are zero-padded local dates")
        })

        Test.runCase("calendar refresh ignores time-only changes but detects midnight", function() {
            Test.same(CalendarDateClock.shouldRefreshDate(new Date(2026, 11, 4, 1), new Date(2026, 11, 4, 23)), false,
                      "same local day does not refresh calendar day state")
            Test.same(CalendarDateClock.shouldRefreshDate(new Date(2026, 11, 4, 23, 59), new Date(2026, 11, 5, 0, 0)), true,
                      "new local day refreshes immediately")
        })

        Test.runCase("month, year and leap-day boundaries are detected", function() {
            Test.same(CalendarDateClock.shouldRefreshDate(new Date(2026, 0, 31, 23, 59), new Date(2026, 1, 1, 0, 0)), true,
                      "month rollover is detected")
            Test.same(CalendarDateClock.shouldRefreshDate(new Date(2026, 11, 31, 23, 59), new Date(2027, 0, 1, 0, 0)), true,
                      "year rollover is detected")
            Test.same(CalendarDateClock.shouldRefreshDate(new Date(2028, 1, 28, 23, 59), new Date(2028, 1, 29, 0, 0)), true,
                      "leap day is detected")
        })

        Test.runCase("CalendarNotes refreshes on application-state changes and keeps a fallback", function() {
            var service = serviceSource.text()
            var calendar = calendarSource.text()
            Test.check(service.indexOf('target: Qt.application') >= 0, "CalendarNotes observes application state")
            Test.check(service.indexOf('function onStateChanged() { root.refreshNow() }') >= 0,
                       "resuming/activating the shell refreshes current date immediately")
            Test.check(service.indexOf('onTriggered: root.refreshNow()') >= 0,
                       "periodic safety check uses the same refresh implementation")
            Test.check(service.indexOf('CalendarDateClock.shouldRefreshDate(root.now, current)') >= 0,
                       "the shared service only updates on local calendar-day changes")
            Test.check(calendar.indexOf('property date date: CalendarNotes.now') >= 0,
                       "CalendarWidget consumes the refreshed singleton date")
        })

        Test.finish("calendar-date-refresh", 4)
    }
}
