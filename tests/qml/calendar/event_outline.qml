import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/calendar/CalendarDatePresentation.js" as DatePresentation
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: calendarSource; path: Qt.resolvedUrl("../../../components/CalendarWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCalendarSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistenceSource; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        var config = {
            accent: "#00cccc", calendarWeekendColor: "#d98282",
            calendarAdjacentDaysColor: "#555555", calendarPastDaysColorEnabled: true,
            calendarPastDaysColor: "#777777", calendarDayColor: "", text: "#dddddd"
        }
        var marked = ({ "2026-11-14": true, "2026-11-15": true })
        var calendar = {
            daysInMonth: function() { return 30 },
            currentDateKey: function() { return "2026-11-14" },
            isCalendarDateMarked: function(key) { return marked[String(key)] === true },
            isWeekendDateKey: function(key) { return String(key) === "2026-11-22" },
            isPastDateKey: function(key) { return String(key) === "2026-11-10" }
        }

        Test.runCase("only today's marked event receives the subtle outline", function() {
            Test.same(DatePresentation.isCurrentMarkedDate(calendar, "2026-11-14"), true, "today with an event receives the outline")
            Test.same(DatePresentation.isCurrentMarkedDate(calendar, "2026-11-15"), false, "another marked date does not receive today's outline")
            Test.same(DatePresentation.isCurrentMarkedDate(calendar, "2026-11-13"), false, "unmarked today does not receive the outline")
            Test.same(DatePresentation.isCurrentMarkedDate(calendar, ""), false, "empty date does not receive the outline")
            Test.same(DatePresentation.isCurrentMarkedDate(calendar, null), false, "null date does not receive the outline")
        })

        Test.runCase("calendar day colors preserve active, event, weekend and past priorities", function() {
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-00", 0), config.calendarAdjacentDaysColor, "adjacent days use adjacent-day color")
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-14", 14), config.accent, "today keeps accent even when marked")
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-15", 15), config.calendarWeekendColor, "other marked dates use event color")
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-22", 22), config.calendarWeekendColor, "weekend dates use weekend color")
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-10", 10), config.calendarPastDaysColor, "past dates use past color when enabled")
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-12", 12), config.text, "ordinary dates follow theme text when no override exists")
            config.calendarDayColor = "#abcdef"
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-12", 12), "#abcdef", "ordinary dates use the configured text color")
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-14", 14), config.accent, "custom text color does not override today's accent")
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-15", 15), config.calendarWeekendColor, "custom text color does not override event colors")
            Test.same(DatePresentation.calendarDayColor(config, calendar, "2026-11-00", 0), config.calendarAdjacentDaysColor, "custom text color does not override adjacent-day colors")
        })

        Test.runCase("text color preserves today's active color and ordinary hover behavior", function() {
            Test.same(DatePresentation.calendarDayTextColor(config, calendar, "2026-11-14", 14, false), config.accent, "today keeps accent without hover")
            Test.same(DatePresentation.calendarDayTextColor(config, calendar, "2026-11-14", 14, true), config.accent, "today keeps accent while hovered")
            Test.same(DatePresentation.calendarDayTextColor(config, calendar, "2026-11-12", 12, true), config.accent, "ordinary hover still uses accent")
            Test.same(DatePresentation.calendarDayTextColor(config, calendar, "2026-11-12", 12, false), "#abcdef", "ordinary unhovered date uses the configured text color")
        })

        Test.runCase("CalendarWidget renders the four-direction event-color glyph halo", function() {
            var source = calendarSource.text()
            Test.check(source.indexOf('import "../js/calendar/CalendarDatePresentation.js" as CalendarDatePresentation') >= 0, "CalendarWidget imports the production presentation helper")
            Test.check(source.indexOf("return CalendarDatePresentation.calendarDayColor(Config, root, key, day)") >= 0, "day color delegates to the production helper")
            Test.check(source.indexOf("return CalendarDatePresentation.calendarDayTextColor(Config, root, key, day, hovered)") >= 0, "text color delegates to the production helper")
            Test.check(source.indexOf("return CalendarDatePresentation.isCurrentMarkedDate(root, key)") >= 0, "event outline predicate delegates to the production helper")
            var offsets = ["{ dx: -0.45, dy: 0 }", "{ dx: 0.45, dy: 0 }", "{ dx: 0, dy: -0.45 }", "{ dx: 0, dy: 0.45 }"]
            for (var i = 0; i < offsets.length; ++i) Test.check(source.indexOf(offsets[i]) >= 0, "glyph halo keeps offset " + offsets[i])
            Test.check(source.indexOf("opacity: 0.9") >= 0, "event-color halo remains restrained")
            Test.check(source.indexOf("color: Config.calendarWeekendColor") >= 0, "outline uses the event color")
            Test.check(source.indexOf("color: root.calendarDayTextColor(parent.dateKey, parent.day, dayMouse.containsMouse)") >= 0, "day number uses the shared text-color helper")
            Test.check(source.indexOf("Text.Outline") < 0, "built-in thick text outline remains unused")
            Test.check(settingsSource.text().indexOf("Цвет обводки активной даты с событием") >= 0, "Settings exposes the event outline color")
            Test.check(settingsSource.text().indexOf("Цвет событий") >= 0, "Settings exposes event colors")
            var calendarNoteScope = SettingsSubTabScopes.changeSpec("calendar", 2)
            Test.deepSame(calendarNoteScope.prefixes, ["calendarNote"],
                          "calendar note metadata remains in its own subtab selector")
            Test.deepSame(calendarNoteScope.keys,
                          ["calendarNoteMarkerPosition", "calendarNoteMarkerStyle", "calendarNoteFrameColor"],
                          "calendar note selector retains its explicit marker keys")
            Test.check(configSource.text().indexOf("calendarSelectedEventFrameColorMode") < 0, "obsolete color-mode setting is absent from Config")
            Test.check(defaultsSource.text().indexOf("calendarSelectedEventFrameColorMode") < 0, "obsolete color-mode setting is absent from defaults")
            Test.check(persistenceSource.text().indexOf("calendarSelectedEventFrameColorMode") < 0, "obsolete color-mode setting is absent from persistence")
            Test.check(resetsSource.text().indexOf("calendarSelectedEventFrameColorMode") < 0, "obsolete color-mode setting is absent from reset metadata")
        })

        Test.finish("calendar-event-outline", 4)
    }
}
