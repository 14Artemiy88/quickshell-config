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

        Test.finish("timer-alarm-time-controls", 4)
    }
}
