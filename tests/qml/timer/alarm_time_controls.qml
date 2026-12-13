import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/timer/AlarmTime.js" as AlarmTime
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: timerWidget
        path: Qt.resolvedUrl("../../../components/TimerWidget.qml")
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: alarmButton
        path: Qt.resolvedUrl("../../../components/TimerAlarmTimeButton.qml")
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: scheduleSection
        path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimerScheduleSection.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("ordinary wheel adjustment changes one hour or minute", function() {
            var base = new Date(2026, 11, 15, 12, 25, 44)
            var hour = AlarmTime.adjustTarget(base, "hours", 1, false)
            var minute = AlarmTime.adjustTarget(base, "minutes", -1, false)
            Test.same(hour.getHours(), 13, "ordinary hour wheel adds one hour")
            Test.same(hour.getMinutes(), 25, "hour adjustment preserves minutes")
            Test.same(minute.getHours(), 12, "ordinary minute wheel preserves hour")
            Test.same(minute.getMinutes(), 24, "ordinary minute wheel subtracts one minute")
            Test.same(hour.getSeconds(), 0, "alarm target remains minute-precision")
            Test.same(base.getSeconds(), 44, "adjustment does not mutate the original Date")
        })

        Test.runCase("Shift-wheel adjusts the selected alarm field by ten", function() {
            var base = new Date(2026, 11, 15, 20, 50, 30)
            var hour = AlarmTime.adjustTarget(base, "hours", 1, true)
            var minute = AlarmTime.adjustTarget(base, "minutes", 1, true)
            var down = AlarmTime.adjustTarget(base, "minutes", -1, true)
            Test.same(hour.getDate(), 16, "ten-hour adjustment crosses midnight naturally")
            Test.same(hour.getHours(), 6, "Shift-wheel adds ten hours")
            Test.same(hour.getMinutes(), 50, "ten-hour adjustment preserves minutes")
            Test.same(minute.getHours(), 21, "ten-minute adjustment carries into the next hour")
            Test.same(minute.getMinutes(), 0, "Shift-wheel adds ten minutes")
            Test.same(down.getHours(), 20, "subtracting ten minutes carries into the prior hour")
            Test.same(down.getMinutes(), 40, "Shift-wheel subtracts ten minutes")
        })

        Test.runCase("middle-click hour action copies only the current hour", function() {
            var target = new Date(2026, 11, 15, 8, 37, 51)
            var now = new Date(2026, 11, 4, 19, 55, 12)
            var next = AlarmTime.setHourToCurrent(target, now)
            Test.same(next.getFullYear(), 2026, "target year remains selected")
            Test.same(next.getMonth(), 11, "target month remains selected")
            Test.same(next.getDate(), 15, "target day remains selected")
            Test.same(next.getHours(), 19, "hour becomes the current local hour")
            Test.same(next.getMinutes(), 37, "selected minutes remain unchanged")
            Test.same(next.getSeconds(), 0, "alarm target seconds are cleared")
            Test.same(target.getHours(), 8, "original target is not mutated")
        })

        Test.runCase("schedule wheel adjusts hours and minutes with one-unit steps", function() {
            var hour = AlarmTime.adjustClockParts(9, 30, "hours", 1, false)
            var minute = AlarmTime.adjustClockParts(9, 30, "minutes", -1, false)
            var carry = AlarmTime.adjustClockParts(9, 59, "minutes", 1, false)
            var wrap = AlarmTime.adjustClockParts(0, 0, "minutes", -1, false)
            Test.same(hour.hours, 10, "hour wheel increments hour")
            Test.same(hour.minutes, 30, "hour wheel preserves minute")
            Test.same(minute.hours, 9, "minute wheel preserves hour")
            Test.same(minute.minutes, 29, "minute wheel decrements minute")
            Test.same(carry.hours, 10, "minute increment carries into hour")
            Test.same(carry.minutes, 0, "minute increment rolls to zero")
            Test.same(wrap.hours, 23, "minute decrement wraps across midnight")
            Test.same(wrap.minutes, 59, "minute decrement wraps to 59")
        })

        Test.runCase("schedule Shift-wheel and middle-click match alarm behavior", function() {
            var shiftHour = AlarmTime.adjustClockParts(20, 50, "hours", 1, true)
            var shiftMinute = AlarmTime.adjustClockParts(9, 55, "minutes", 1, true)
            var currentHour = AlarmTime.setClockHourToCurrent(8, 37, new Date(2026, 11, 4, 19, 55))
            Test.same(shiftHour.hours, 6, "Shift-wheel advances hours by ten with 24-hour wrap")
            Test.same(shiftHour.minutes, 50, "Shift-hour adjustment preserves minutes")
            Test.same(shiftMinute.hours, 10, "Shift-minute adjustment carries into hour")
            Test.same(shiftMinute.minutes, 5, "Shift-wheel advances minutes by ten")
            Test.same(currentHour.hours, 19, "middle-click hour copies current local hour")
            Test.same(currentHour.minutes, 37, "middle-click hour preserves selected minutes")
            Test.same(AlarmTime.adjustClockParts(24, 0, "hours", 1, false), null,
                      "invalid schedule clock values are rejected")
        })

        Test.runCase("schedule editor wires two text fields to alarm-style pointer actions", function() {
            var source = scheduleSection.text()
            Test.check(source.indexOf('id: hourField') >= 0, "schedule has an hours text field")
            Test.check(source.indexOf('id: minuteField') >= 0, "schedule has a minutes text field")
            Test.check(source.indexOf('validationFailed: root.hourValidationFailed') >= 0,
                       "invalid hour highlights only the hours field")
            Test.check(source.indexOf('validationFailed: root.minuteValidationFailed') >= 0,
                       "invalid minute highlights only the minutes field")
            Test.check(source.indexOf('AlarmTime.adjustClockParts(') >= 0, "schedule reuses alarm time arithmetic")
            Test.check(source.indexOf('(wheelEvent.modifiers & Qt.ShiftModifier) !== 0') >= 0,
                       "Shift-wheel requests the alarm-style ten-unit step")
            Test.check(source.indexOf('acceptedButtons: Qt.MiddleButton') >= 0,
                       "middle-click is intercepted independently from text entry")
            Test.check(source.indexOf('z: 10') >= 0, "pointer surface sits above the text-field contents")
            Test.check(source.indexOf('onWheel: wheel => root.adjustScheduleClock(\"hours\", wheel)') >= 0,
                       "hours respond to wheel scrolling")
            Test.check(source.indexOf('onWheel: wheel => root.adjustScheduleClock(\"minutes\", wheel)') >= 0,
                       "minutes respond to wheel scrolling")
            Test.check(source.indexOf('root.setScheduleHourToCurrent()') >= 0,
                       "hours middle-click sets the current hour")
            Test.check(source.indexOf('root.resetScheduleMinutes()') >= 0,
                       "minutes middle-click resets to zero")
        })

        Test.runCase("duration wheel adjusts by one or ten minutes and clamps", function() {
            Test.same(AlarmTime.adjustDuration(30, 1, false), 31, "ordinary wheel adds one minute")
            Test.same(AlarmTime.adjustDuration(30, -1, false), 29, "ordinary wheel subtracts one minute")
            Test.same(AlarmTime.adjustDuration(30, 1, true), 40, "Shift-wheel adds ten minutes")
            Test.same(AlarmTime.adjustDuration(30, -1, true), 20, "Shift-wheel subtracts ten minutes")
            Test.same(AlarmTime.adjustDuration(1, -1, false), 1, "duration does not fall below one minute")
            Test.same(AlarmTime.adjustDuration(10080, 1, true), 10080, "duration does not exceed one week")
            Test.same(AlarmTime.adjustDuration(0, 1, false), null, "invalid current duration is rejected")
            Test.same(AlarmTime.defaultDuration(), 30, "middle-click reset value is thirty minutes")
        })

        Test.runCase("schedule duration field wires wheel and middle-click actions", function() {
            var source = scheduleSection.text()
            Test.check(source.indexOf('function adjustScheduleDuration(wheelEvent)') >= 0,
                       "duration wheel handler exists")
            Test.check(source.indexOf('AlarmTime.adjustDuration(') >= 0,
                       "duration wheel uses shared testable arithmetic")
            Test.check(source.indexOf('onWheel: wheel => root.adjustScheduleDuration(wheel)') >= 0,
                       "duration field receives wheel events")
            Test.check(source.indexOf('root.resetScheduleDuration()') >= 0,
                       "duration middle-click resets the value")
            Test.check(source.indexOf('acceptedButtons: Qt.MiddleButton') >= 0,
                       "duration pointer surface intercepts only middle-click")
            Test.check(source.indexOf('maximumLength: 5') >= 0,
                       "duration field accepts the full five-digit range")
        })

        Test.runCase("TimerWidget routes middle-click and Shift-wheel to alarm helpers", function() {
            var source = timerWidget.text()
            var button = alarmButton.text()
            Test.check(source.indexOf('import "../js/timer/AlarmTime.js" as AlarmTime') >= 0,
                       "TimerWidget imports shared alarm time arithmetic")
            Test.check(source.indexOf('acceptedButtons: Qt.LeftButton | Qt.MiddleButton') >= 0,
                       "hour control accepts middle-click")
            Test.check(source.indexOf('root.resetAlarmTargetHoursToCurrent()') >= 0,
                       "middle-click delegates to current-hour reset")
            Test.check(source.indexOf('(wheelEvent.modifiers & Qt.ShiftModifier) !== 0') >= 0,
                       "Shift modifier requests ten-unit adjustment")
            Test.check(source.indexOf('AlarmTime.adjustTarget(') >= 0,
                       "both wheel directions use the shared date helper")
            Test.check(source.indexOf('if (button === Qt.MiddleButton) {\n                            root.resetAlarmTargetMinutes()') >= 0,
                       "minute middle-click retains its existing reset-to-zero behavior")
            Test.check(button.indexOf('acceptedButtons: root.acceptedButtons') >= 0,
                       "shared alarm button forwards accepted pointer buttons")
        })

        Test.finish("timer-alarm-time-controls", 9)
    }
}
