import Quickshell
import Quickshell.Io
import QtQml
import "../lib/TestAssertions.js" as Test
import "../../../js/calendar/CalendarTimerEvents.js" as CalendarTimerEvents

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var sample = [
            { id: "b", kind: "once", date: "2027-01-14", time: "18:30", enabled: true, completed: false },
            { id: "weekly", kind: "weekly", weekdays: [4], time: "08:00", enabled: true },
            { id: "a", kind: "once", date: "2027-01-14", time: "09:15", enabled: false, completed: false },
            { id: "other", kind: "once", date: "2027-01-15", time: "10:00", enabled: true, completed: false },
            { id: "done", kind: "once", date: "2027-01-14", time: "12:00", enabled: false, completed: true }
        ]

        Test.runCase("Calendar projects only one-time timers for the exact clicked date", function() {
            var events = CalendarTimerEvents.onceEventsForDate(sample, "2027-01-14")
            Test.same(events.length, 3, "only the three one-time timers on the selected date are shown")
            Test.same(events[0].id, "a", "events are sorted by local clock time")
            Test.same(events[1].id, "done", "the completed noon event remains in chronological date history")
            Test.same(events[2].id, "b", "the later evening event follows the completed noon event")
            Test.same(CalendarTimerEvents.onceEventsForDate(sample, "2027-01-15").length, 1,
                      "a different date receives only its own events")
            Test.same(CalendarTimerEvents.onceEventsForDate(sample, "").length, 0,
                      "an empty date cannot accidentally match schedule records")
        })

        Test.runCase("Existing event marker also covers disabled and completed one-time timers", function() {
            Test.same(CalendarTimerEvents.hasOnceEventsForDate(sample, "2027-01-14"), true,
                      "the existing calendar marker remains when a timer is paused or completed")
            Test.same(CalendarTimerEvents.hasOnceEventsForDate(sample, "2027-01-16"), false,
                      "days without one-time timers do not receive a marker")
            Test.same(CalendarTimerEvents.hasOnceEventsForDate(sample, "2027-01-15"), true,
                      "one-time timers created in Timer settings map into Calendar")
        })

        Test.runCase("Timer state labels preserve enabled, paused, completed and missed states", function() {
            Test.same(CalendarTimerEvents.eventStatus(sample[0]), "Включён", "enabled timer status")
            Test.same(CalendarTimerEvents.eventStatus(sample[2]), "Отключён", "paused timer status")
            Test.same(CalendarTimerEvents.eventStatus(sample[4]), "Завершён", "completed timer status")
            Test.same(CalendarTimerEvents.eventStatus({ missed: true, completed: true }), "Пропущен",
                      "missed status takes precedence over completed")
        })

        Test.runCase("Only future incomplete one-time timers can be edited", function() {
            Test.same(CalendarTimerEvents.canEditOnceEvent({ kind: "once", nextRun: 2000 }, 1000), true,
                      "future timer can be edited")
            Test.same(CalendarTimerEvents.canEditOnceEvent({ kind: "once", nextRun: 900 }, 1000), false,
                      "past timer cannot be edited through add-once schedule validation")
            Test.same(CalendarTimerEvents.canEditOnceEvent({ kind: "once", nextRun: 2000, completed: true }, 1000), false,
                      "completed timer cannot be edited")
            Test.same(CalendarTimerEvents.canEditOnceEvent({ kind: "weekly", nextRun: 2000 }, 1000), false,
                      "weekly schedule is not reinterpreted as a calendar one-time entry")
        })

        Test.runCase("Calendar rejects invalid local dates and wall-clock values", function() {
            var now = new Date(2027, 0, 1, 0, 0, 0, 0).getTime()
            Test.same(CalendarTimerEvents.isFutureLocalDateTime("2027-01-02", "09:30", now), true,
                      "a valid future local minute is accepted")
            Test.same(CalendarTimerEvents.isFutureLocalDateTime("2027-02-31", "09:30", now), false,
                      "an impossible calendar date is rejected")
            Test.same(CalendarTimerEvents.isFutureLocalDateTime("2027-01-02", "24:00", now), false,
                      "an invalid hour is rejected")
            Test.same(CalendarTimerEvents.isFutureLocalDateTime("2027-01-02", "09:60", now), false,
                      "an invalid minute is rejected")
            Test.same(CalendarTimerEvents.isFutureLocalDateTime("2027-01-01", "00:00", now), false,
                      "the selected local time must be strictly in the future")
        })

        Test.finish("calendar-timer-events", 5)
    }
}
