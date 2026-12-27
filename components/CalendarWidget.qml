import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../js/calendar/CalendarDatePresentation.js" as CalendarDatePresentation
import "../js/calendar/CalendarTimerEvents.js" as CalendarTimerEvents
import "../js/timer/AlarmTime.js" as AlarmTime
import "primitives" as Primitives
import ".."

Primitives.ModuleFrame {
    id: root
    moduleName: "calendar"
    moduleBackgroundColor: Config.calendarBackground
    width: 315
    height: 285
    property date date: CalendarNotes.now
    property int year: date.getFullYear()
    property int month: date.getMonth()
    property bool open: true
    // The note overlay belongs to the calendar surface. Hiding or disabling the
    // calendar must also release its editor/viewer and keyboard-focus state.
    onOpenChanged: {
        if (!root.open)
            root.closeNoteOverlay()
    }
    property var names: ["Пн","Вт","Ср","Чт","Пт","Сб","Вс"]
    readonly property var calendarNotes: CalendarNotes.entries
    readonly property bool notesLoaded: CalendarNotes.loaded
    readonly property var scheduleEvents: TimerSchedule.events
    property var calendarMarkedDates: ({})
    property bool markedDatesLoaded: false
    property string noteOverlayMode: "" // "edit", "view", or empty
    // Fade independently from the eased scale morph so cubic-bezier overshoot
    // remains visible all the way through both opening and closing.
    property real noteOverlayOpacityProgress: noteOverlayMode !== "" ? 1 : 0
    property string noteDialogDate: ""
    property string noteDraft: ""
    property string timerCommentDraft: ""
    property string timerEditingEventId: ""
    property bool timerFormVisible: false
    property bool timerValidationAttempted: false
    property bool timerActionSubmitted: false
    property string timerStatusText: ""
    property bool timerStatusError: false
    clip: true

    // Keep the established regular composition untouched; only tighten the
    // seven-column grid when the host gives the calendar a narrow surface.
    readonly property real calendarPresentationScale: root.compactPresentation
        ? Math.max(0.88, Math.min(1, Number(root.width) / 315))
        : root.widePresentation ? 1.04 : 1
    readonly property int effectiveCalendarOuterMargin: root.compactPresentation ? 4 : 5
    readonly property int effectiveCalendarTitleHeight: root.compactPresentation ? 23 : 25
    readonly property int effectiveCalendarWeekdayHeight: root.compactPresentation ? 22 : 25
    readonly property int effectiveCalendarDayHeight: root.compactPresentation ? 27
        : root.widePresentation ? 32 : 30
    readonly property int effectiveCalendarGridSpacing: root.compactPresentation ? 2
        : root.widePresentation ? 4 : 3
    readonly property int effectiveCalendarTitleFontSize: Math.max(1, Math.round(Config.calendarTitleFontSize * root.calendarPresentationScale))
    readonly property int effectiveCalendarWeekdayFontSize: Math.max(1, Math.round(Config.calendarWeekdayFontSize * root.calendarPresentationScale))
    readonly property int effectiveCalendarDayFontSize: Math.max(1, Math.round(Config.calendarDayFontSize * root.calendarPresentationScale))
    readonly property int effectiveCalendarDayY: Math.round(Config.calendarDayY * root.calendarPresentationScale)
    readonly property int effectiveCalendarWeekdayY: Math.round(Config.calendarWeekdayY * root.calendarPresentationScale)
    readonly property int effectiveCalendarTitleX: Math.round(Config.calendarTitleX * root.calendarPresentationScale)
    readonly property int effectiveCalendarWeekdayX: Math.round(Config.calendarWeekdayX * root.calendarPresentationScale)
    readonly property int effectiveCalendarDayX: Math.round(Config.calendarDayX * root.calendarPresentationScale)
    readonly property int effectiveCalendarTitleY: Math.round(Config.calendarTitleY * root.calendarPresentationScale)

    Behavior on noteOverlayOpacityProgress {
        enabled: Config.animationDurationForProfile(true, Config.animationCalendarMorphProfile, Config.animationCalendarMorphDuration, "appearance") > 0
        NumberAnimation {
            duration: Config.animationDurationForProfile(true, Config.animationCalendarMorphProfile, Config.animationCalendarMorphDuration, "appearance")
            easing.type: Easing.Linear
        }
    }

    function dateKeyForDay(day) {
        if (day < 1 || day > root.daysInMonth()) return ""
        const mm = String(root.month + 1).padStart(2, "0")
        const dd = String(day).padStart(2, "0")
        return String(root.year) + "-" + mm + "-" + dd
    }

    // Show complete weeks only. Cells before day 1 and after the month's final day
    // are represented by offsets that JavaScript Date normalizes into adjacent months.
    function gridCellCount() {
        return Math.ceil((root.firstDay() + root.daysInMonth()) / 7) * 7
    }

    function calendarGridDayNumber(day) {
        return new Date(root.year, root.month, day).getDate()
    }

    function hasNoteForDate(key) {
        return !!key && !!root.calendarNotes && String(root.calendarNotes[key] || "").trim().length > 0
    }

    function timerEventsForDate(key) {
        return CalendarTimerEvents.onceEventsForDate(root.scheduleEvents, key)
    }

    function hasTimerForDate(key) {
        return CalendarTimerEvents.hasOnceEventsForDate(root.scheduleEvents, key)
    }

    function hasCalendarEventForDate(key) {
        return root.hasNoteForDate(key) || root.hasTimerForDate(key)
    }

    function timerClockText() {
        var hours = String(timerHourField.text || "").trim()
        var minutes = String(timerMinuteField.text || "").trim()
        if (!/^\d{1,2}$/.test(hours) || !/^\d{1,2}$/.test(minutes)) return ""
        var h = Number(hours)
        var m = Number(minutes)
        if (!Number.isInteger(h) || h < 0 || h > 23 || !Number.isInteger(m) || m < 0 || m > 59)
            return ""
        return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0")
    }

    function timerClockParts() {
        return {
            hours: Number(String(timerHourField.text || "").trim()),
            minutes: Number(String(timerMinuteField.text || "").trim())
        }
    }

    function setTimerClockParts(parts) {
        if (!parts) return
        timerHourField.text = String(parts.hours).padStart(2, "0")
        timerMinuteField.text = String(parts.minutes).padStart(2, "0")
    }

    function normalizeTimerClockField(field, maximum) {
        var raw = String(field.text || "").trim()
        if (/^[0-9]{1,2}$/.test(raw) && Number(raw) <= maximum)
            field.text = raw.padStart(2, "0")
    }

    // Match Timer → Schedules: wheel adjusts the hovered unit, Shift
    // accelerates, middle-click on hours chooses the current hour, and
    // middle-click on minutes resets them to :00.
    function adjustTimerClock(unit, wheelEvent) {
        var parts = root.timerClockParts()
        if (!Number.isInteger(parts.hours) || parts.hours < 0 || parts.hours > 23) parts.hours = 0
        if (!Number.isInteger(parts.minutes) || parts.minutes < 0 || parts.minutes > 59) parts.minutes = 0
        var delta = Number(wheelEvent.angleDelta.y)
        var direction = delta > 0 ? 1 : delta < 0 ? -1 : 0
        if (direction !== 0) {
            root.setTimerClockParts(AlarmTime.adjustClockParts(
                parts.hours, parts.minutes, unit, direction,
                (wheelEvent.modifiers & Qt.ShiftModifier) !== 0
            ))
        }
        wheelEvent.accepted = true
    }

    function setTimerHourToCurrent() {
        var parts = root.timerClockParts()
        if (!Number.isInteger(parts.minutes) || parts.minutes < 0 || parts.minutes > 59)
            parts.minutes = 0
        root.setTimerClockParts(AlarmTime.setClockHourToCurrent(
            Number.isInteger(parts.hours) && parts.hours >= 0 && parts.hours <= 23 ? parts.hours : 0,
            parts.minutes, new Date()
        ))
    }

    function resetTimerMinutes() {
        timerMinuteField.text = "00"
    }

    function adjustTimerDuration(wheelEvent) {
        var raw = String(timerDurationField.text || "").trim()
        var current = /^[0-9]{1,5}$/.test(raw) ? Number(raw) : AlarmTime.defaultDuration()
        if (!Number.isInteger(current) || current < 1 || current > 10080)
            current = AlarmTime.defaultDuration()
        var delta = Number(wheelEvent.angleDelta.y)
        var direction = delta > 0 ? 1 : delta < 0 ? -1 : 0
        var adjusted = AlarmTime.adjustDuration(
            current, direction, (wheelEvent.modifiers & Qt.ShiftModifier) !== 0
        )
        if (adjusted !== null)
            timerDurationField.text = String(adjusted)
        wheelEvent.accepted = true
    }

    function resetTimerDuration() {
        timerDurationField.text = String(AlarmTime.defaultDuration())
    }

    function validCalendarTimerForm() {
        var clock = root.timerClockText()
        var durationText = String(timerDurationField.text || "").trim()
        var duration = Number(durationText)
        var message = String(root.timerCommentDraft || "")
        if (!clock || !/^[0-9]{1,5}$/.test(durationText) || !Number.isInteger(duration)
                || duration < 1 || duration > 10080 || message.length > 160 || /[\r\n]/.test(message))
            return false
        return CalendarTimerEvents.isFutureLocalDateTime(root.noteDialogDate, clock, Date.now())
    }

    function resetCalendarTimerForm() {
        root.timerEditingEventId = ""
        root.timerCommentDraft = ""
        if (timerCommentField) timerCommentField.text = ""
        root.timerFormVisible = false
        root.timerValidationAttempted = false
        timerHourField.text = "09"
        timerMinuteField.text = "30"
        timerDurationField.text = String(AlarmTime.defaultDuration())
    }

    function openCalendarTimerForm() {
        if (root.noteOverlayMode !== "edit" || root.timerActionSubmitted || TimerSchedule.actionPending)
            return
        root.timerEditingEventId = ""
        root.timerCommentDraft = ""
        if (timerCommentField) timerCommentField.text = ""
        root.timerValidationAttempted = false
        timerHourField.text = "09"
        timerMinuteField.text = "30"
        timerDurationField.text = String(AlarmTime.defaultDuration())
        root.timerStatusText = ""
        root.timerStatusError = false
        root.timerFormVisible = true
    }

    // The compact trash action removes the persisted timer being edited. For a
    // new, unsaved timer it simply discards the draft; the date note is untouched.
    function removeCalendarTimerForm() {
        if (TimerSchedule.actionPending || root.timerActionSubmitted) return
        if (root.timerEditingEventId.length > 0) {
            root.runCalendarTimerAction("delete", { id: root.timerEditingEventId })
            return
        }
        root.resetCalendarTimerForm()
        root.timerStatusText = "Черновик таймера удалён."
        root.timerStatusError = false
    }

    function beginCalendarTimerEdit(event) {
        if (!event || root.timerActionSubmitted || TimerSchedule.actionPending
                || !CalendarTimerEvents.canEditOnceEvent(event, Math.floor(Date.now() / 1000)))
            return
        root.timerEditingEventId = String(event.id || "")
        root.timerFormVisible = true
        var parts = String(event.time || "09:30").split(":")
        timerHourField.text = String(parts[0] || "09").padStart(2, "0")
        timerMinuteField.text = String(parts[1] || "30").padStart(2, "0")
        timerDurationField.text = String(event.duration || AlarmTime.defaultDuration())
        root.timerCommentDraft = String(event.message || "")
        timerCommentField.text = root.timerCommentDraft
        root.timerValidationAttempted = false
        root.timerStatusText = ""
        root.timerStatusError = false
    }

    function submitCalendarTimer() {
        if (TimerSchedule.actionPending || root.timerActionSubmitted) return
        root.timerValidationAttempted = true
        if (!root.validCalendarTimerForm()) {
            root.timerStatusText = "Проверь время, длительность и комментарий таймера. Время должно быть в будущем."
            root.timerStatusError = true
            return
        }
        root.timerActionSubmitted = true
        var args = [root.noteDialogDate, root.timerClockText(), String(timerDurationField.text).trim(),
            String(root.timerCommentDraft || "").trim(), String(Config.timerRandomColorMode || "full"),
            String(Config.timerRandomColorMin || "#000000"), String(Config.timerRandomColorMax || "#ffffff")]
        var started = false
        if (root.timerEditingEventId.length > 0) {
            started = TimerSchedule.editOnce(root.timerEditingEventId, args[0], args[1], args[2], args[3], args[4], args[5], args[6])
        } else {
            started = TimerSchedule.addOnce(args[0], args[1], args[2], args[3], args[4], args[5], args[6])
        }
        if (!started) {
            root.timerActionSubmitted = false
            root.timerStatusText = "Не удалось запустить операцию с таймером."
            root.timerStatusError = true
        }
    }

    function runCalendarTimerAction(kind, event) {
        if (!event || TimerSchedule.actionPending || root.timerActionSubmitted) return
        root.timerActionSubmitted = true
        var started = kind === "delete"
            ? TimerSchedule.remove(String(event.id || ""))
            : TimerSchedule.toggle(String(event.id || ""), !event.enabled)
        if (!started) {
            root.timerActionSubmitted = false
            root.timerStatusText = "Не удалось запустить операцию с таймером."
            root.timerStatusError = true
        }
    }

    function canEditCalendarTimer(event) {
        return CalendarTimerEvents.canEditOnceEvent(event, Math.floor(Date.now() / 1000))
    }

    function isCalendarDateMarked(key) {
        return !!key && !!root.calendarMarkedDates && root.calendarMarkedDates[key] === true
    }

    function isWeekendDateKey(key) {
        const value = String(key || "")
        if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false
        const parts = value.split("-")
        const d = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]))
        if (d.getFullYear() !== Number(parts[0]) || d.getMonth() !== Number(parts[1]) - 1 || d.getDate() !== Number(parts[2])) return false
        return d.getDay() === 0 || d.getDay() === 6
    }

    function setCalendarDateMarked(key, marked) {
        const value = String(key || "")
        if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return
        const next = Object.assign({}, root.calendarMarkedDates || ({}))
        if (marked) next[value] = true
        else delete next[value]
        root.calendarMarkedDates = next
        Quickshell.execDetached([
            Quickshell.shellDir + "/scripts/calendar_marks",
            "set",
            value,
            marked ? "true" : "false"
        ])
    }

    function setCalendarMarksFromJson(raw) {
        try {
            const parsed = JSON.parse(String(raw || "{}").trim() || "{}")
            root.calendarMarkedDates = parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : ({})
        } catch (e) {
            root.calendarMarkedDates = ({})
        }
        root.markedDatesLoaded = true
    }

    function currentDateKey() {
        // Derive the current day from the reactive host clock. A bare new Date()
        // call inside this helper is invisible to QML binding dependency tracking,
        // so day-sensitive colors and note markers could remain stale until another
        // unrelated binding changed.
        const today = root.date
        return String(today.getFullYear()) + "-" + String(today.getMonth() + 1).padStart(2, "0") + "-" + String(today.getDate()).padStart(2, "0")
    }

    function isPastDateKey(key) {
        const value = String(key || "")
        return /^\d{4}-\d{2}-\d{2}$/.test(value) && value < root.currentDateKey()
    }

    function calendarDayColor(key, day) {
        return CalendarDatePresentation.calendarDayColor(Config, root, key, day)
    }

    function calendarDayTextColor(key, day, hovered) {
        return CalendarDatePresentation.calendarDayTextColor(Config, root, key, day, hovered)
    }

    // The outline marks only today when it has an event.
    function isCurrentMarkedDate(key) {
        return CalendarDatePresentation.isCurrentMarkedDate(root, key)
    }

    function noteMarkerColor(key, fallbackColor) {
        if (Config.calendarPastDaysColorEnabled && root.isPastDateKey(key))
            return Config.calendarPastDaysColor
        return fallbackColor
    }

    function openNoteEditor(key) {
        if (!key) return
        root.noteDialogDate = key
        root.noteDraft = String(root.calendarNotes[key] || "")
        root.timerCommentDraft = ""
        if (timerCommentField) timerCommentField.text = ""
        root.resetCalendarTimerForm()
        root.timerStatusText = ""
        root.timerStatusError = false
        root.noteOverlayMode = "edit"
        // Let the owning PanelWindow enable keyboard focus first, then focus the editor.
        Qt.callLater(function() {
            Qt.callLater(function() {
                if (root.noteOverlayMode !== "edit") return
                noteArea.text = root.noteDraft
                noteArea.forceActiveFocus(Qt.OtherFocusReason)
                noteArea.cursorPosition = noteArea.length
            })
        })
    }

    function openNoteViewer(key) {
        if (!root.hasCalendarEventForDate(key)) return
        root.noteDialogDate = key
        root.noteDraft = String(root.calendarNotes[key] || "")
        root.timerCommentDraft = ""
        if (timerCommentField) timerCommentField.text = ""
        root.noteOverlayMode = "view"
        Qt.callLater(function() { noteArea.text = root.noteDraft })
    }

    onNoteOverlayModeChanged: {
        if (root.noteOverlayMode === "edit") {
            Qt.callLater(function() {
                Qt.callLater(function() {
                    if (root.noteOverlayMode === "edit")
                        noteArea.forceActiveFocus(Qt.OtherFocusReason)
                })
            })
        }
    }

    function closeNoteOverlay() {
        root.noteOverlayMode = ""
        root.noteDialogDate = ""
        root.noteDraft = ""
        root.timerCommentDraft = ""
        if (timerCommentField) timerCommentField.text = ""
        root.timerEditingEventId = ""
        root.timerFormVisible = false
        root.timerValidationAttempted = false
        root.timerActionSubmitted = false
        root.timerStatusText = ""
        if (noteArea)
            noteArea.text = ""
    }

    Connections {
        target: TimerSchedule
        function onActionFinished(operation, success, eventId, message) {
            if (!root.timerActionSubmitted) return
            root.timerActionSubmitted = false
            if (success) {
                root.timerStatusError = false
                if (operation === "add-once") {
                    root.timerStatusText = "Таймер добавлен."
                    root.resetCalendarTimerForm()
                } else if (operation === "edit-once") {
                    root.timerStatusText = "Таймер обновлён."
                    root.resetCalendarTimerForm()
                } else if (operation === "toggle") {
                    root.timerStatusText = "Состояние таймера изменено."
                } else if (operation === "delete") {
                    root.timerStatusText = "Таймер удалён."
                    if (root.timerEditingEventId === eventId)
                        root.resetCalendarTimerForm()
                }
            } else {
                root.timerStatusText = String(message || "Не удалось изменить таймер.")
                root.timerStatusError = true
            }
        }
    }

    function saveCalendarNote() {
        const key = root.noteDialogDate
        if (!key) return
        const text = String(root.noteDraft || "")
        CalendarNotes.setNote(key, text)
        if (root.timerFormVisible) {
            root.timerStatusText = "Заметка сохранена."
            root.timerStatusError = false
        } else {
            root.closeNoteOverlay()
        }
    }

    Process {
        id: calendarMarksRead
        command: [Quickshell.shellDir + "/scripts/calendar_marks", "get"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.setCalendarMarksFromJson(this.text)
        }
        onExited: function(exitCode) {
            if (exitCode !== 0 && !root.markedDatesLoaded)
                root.setCalendarMarksFromJson("{}")
        }
    }

    Item {
        id: reveal
        anchors.fill: parent
        anchors.margins: root.effectiveCalendarOuterMargin
        transformOrigin: Item.Bottom

        Column {
            anchors.fill: parent
            Row {
                width: parent.width
                height: root.effectiveCalendarTitleHeight
                spacing: root.compactPresentation ? 3 : 4

                Primitives.HoverIconButton {
                    width: 28
                    height: parent.height
                    iconText: Config.calendarPreviousIcon
                    accessibleName: "Предыдущий месяц"
                    iconSize: Config.calendarPreviousSize
                    iconX: Config.calendarPreviousX
                    iconY: Config.calendarPreviousY
                    baseColor: String(Config.calendarPreviousColor || "").trim().length > 0 ? Config.calendarPreviousColor : Config.text
                    visible: Config.calendarPreviousEnabled
                    iconFontFamily: Config.font
                    hoverMode: "text"
                    hoverColor: Config.accent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.shiftMonth(-1)
                }

                Primitives.StyledText {
                       styleId: "calendarTitleFont"
                    width: parent.width - 64
                    height: parent.height
                    y: root.effectiveCalendarTitleY
                    transform: Translate { x: root.effectiveCalendarTitleX }
                    text: root.monthName(root.month) + " " + root.year
                    color: String(Config.calendarTitleColor).trim().length > 0 ? Config.calendarTitleColor : Config.text
                    font.family: Config.calendarTitleFont
                    font.pixelSize: Config.uiFontSize(root.effectiveCalendarTitleFontSize)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                Primitives.HoverIconButton {
                    width: 28
                    height: parent.height
                    iconText: Config.calendarNextIcon
                    accessibleName: "Следующий месяц"
                    iconSize: Config.calendarNextSize
                    iconX: Config.calendarNextX
                    iconY: Config.calendarNextY
                    baseColor: String(Config.calendarNextColor || "").trim().length > 0 ? Config.calendarNextColor : Config.text
                    visible: Config.calendarNextEnabled
                    iconFontFamily: Config.font
                    hoverMode: "text"
                    hoverColor: Config.accent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.shiftMonth(1)
                }
            }
            Row {
                width: parent.width
                height: root.effectiveCalendarWeekdayHeight
                Repeater {
                    model: root.names
                    delegate: Primitives.StyledText {
                       styleId: "calendarWeekdayFont"
                        x: 0
                        width: parent.width / 7
                        height: parent.height
                        y: root.effectiveCalendarWeekdayY
                        transform: Translate { x: root.effectiveCalendarWeekdayX }
                        text: modelData
                        color: String(Config.calendarWeekdayColor).trim().length > 0 ? Config.calendarWeekdayColor : Config.textDim
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.bold: true
                        font.pixelSize: Config.uiFontSize(root.effectiveCalendarWeekdayFontSize)
                        font.family: Config.calendarWeekdayFont
                    }
                }
            }
            Grid {
                width: parent.width
                columns: 7
                rowSpacing: root.effectiveCalendarGridSpacing
                Repeater {
                    model: root.gridCellCount()
                    delegate: Rectangle {
                        id: dayCell
                        width: parent.width / 7
                        height: root.effectiveCalendarDayHeight
                        color: dayMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : Config.transparent
                        property int day: index - root.firstDay() + 1
                        property string dateKey: root.dateKeyForDay(day)
                        property bool hasEvent: root.hasCalendarEventForDate(dateKey)
                        // Use a restrained four-direction glyph halo instead of a
                        // full eight-point expansion. The shorter offsets keep the
                        // event-color contour close to the glyph and avoid the heavy,
                        // jagged appearance of a thick outline at small calendar sizes.
                        Repeater {
                            model: root.isCurrentMarkedDate(dayCell.dateKey) ? [
                                { dx: -0.45, dy: 0 }, { dx: 0.45, dy: 0 },
                                { dx: 0, dy: -0.45 }, { dx: 0, dy: 0.45 }
                            ] : []
                            delegate: Primitives.StyledText {
                       styleId: "calendarDayFont"
                                required property var modelData
                                x: root.effectiveCalendarDayX + modelData.dx
                                y: root.effectiveCalendarDayY + modelData.dy
                                width: dayCell.width
                                height: dayCell.height
                                text: root.calendarGridDayNumber(dayCell.day)
                                color: Config.calendarWeekendColor
                                opacity: 0.9
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: Config.uiFontSize(root.effectiveCalendarDayFontSize)
                                font.family: Config.calendarDayFont
                            }
                        }

                        Primitives.StyledText {
                       styleId: "calendarDayFont"
                            id: dayNumberText
                            x: root.effectiveCalendarDayX
                            width: parent.width
                            height: parent.height
                            y: root.effectiveCalendarDayY
                            text: root.calendarGridDayNumber(parent.day)
                            color: root.calendarDayTextColor(parent.dateKey, parent.day, dayMouse.containsMouse)
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.pixelSize: Config.uiFontSize(root.effectiveCalendarDayFontSize)
                            font.family: Config.calendarDayFont
                        }

                        TextMetrics {
                            id: noteDayMetrics
                            font: dayNumberText.font
                            text: dayNumberText.text
                        }

                        // A frame surrounds the number; all other marker styles can be
                        // placed at any of the eight positions around the glyph.
                        Rectangle {
                            visible: parent.hasEvent && Config.calendarNoteMarkerStyle === "frame"
                            // Extra right-side breathing room helps fonts such as LED,
                            // whose glyphs can look visually cramped against a centered frame.
                            width: Math.max(8, noteDayMetrics.advanceWidth + 12)
                            height: root.effectiveCalendarDayFontSize + 6
                            x: (parent.width - width) / 2 + root.effectiveCalendarDayX + 2
                            y: root.effectiveCalendarDayY + (parent.height - root.effectiveCalendarDayFontSize) / 2 - 3
                            color: "transparent"
                            border.color: root.noteMarkerColor(parent.dateKey, Config.calendarNoteFrameColor)
                            border.width: 1
                            radius: 3
                        }

                        Item {
                            id: noteMarker
                            property string markerStyle: Config.calendarNoteMarkerStyle
                            property string markerPosition: Config.calendarNoteMarkerPosition
                            property string dateKey: parent.dateKey
                            property color markerColor: root.noteMarkerColor(dateKey, Config.accent)
                            property real noteIconPixelSize: Math.max(6, Config.uiFontSize(Config.calendarNoteMarkerIconSize))
                            property color noteIconColor: String(Config.calendarNoteMarkerIconColor || "").trim().length > 0
                                ? Config.calendarNoteMarkerIconColor : markerColor
                            property real glyphWidth: Math.max(1, noteDayMetrics.advanceWidth)
                            property real glyphLeft: (parent.width - glyphWidth) / 2 + root.effectiveCalendarDayX
                            property real glyphRight: glyphLeft + glyphWidth
                            property real glyphTop: root.effectiveCalendarDayY + (parent.height - root.effectiveCalendarDayFontSize) / 2
                            property real glyphBottom: glyphTop + root.effectiveCalendarDayFontSize
                            property bool sideCenter: markerPosition === "leftCenter" || markerPosition === "rightCenter"
                            visible: parent.hasEvent && markerStyle !== "frame"
                                && (markerStyle !== "note" || Config.calendarNoteMarkerIconEnabled)
                            width: markerStyle === "note" ? noteIconPixelSize + 2
                                 : markerStyle === "ring" ? 7
                                 : markerStyle === "line" ? (sideCenter ? 2 : glyphWidth + 12)
                                 : 5
                            height: markerStyle === "note" ? noteIconPixelSize + 2
                                  : markerStyle === "ring" ? 7
                                  : markerStyle === "line" ? (sideCenter ? Math.max(8, root.effectiveCalendarDayFontSize - 2) : 2)
                                  : 5
                            x: {
                                var iconOffsetX = markerStyle === "note" ? Config.calendarNoteMarkerIconX : 0
                                if (markerPosition === "leftCenter") return glyphLeft - width - 1 + iconOffsetX
                                if (markerPosition === "rightCenter") return glyphRight + 1 + iconOffsetX
                                if (markerPosition === "topLeft" || markerPosition === "bottomLeft")
                                    return glyphLeft - (markerStyle === "line" ? 0 : width / 2) + iconOffsetX
                                if (markerPosition === "topRight" || markerPosition === "bottomRight")
                                    return glyphRight - (markerStyle === "line" ? width : width / 2) + iconOffsetX
                                // Match the frame's extra right-side breathing room for horizontal lines.
                                return (parent.width - width) / 2 + root.effectiveCalendarDayX
                                    + (markerStyle === "line" && !sideCenter ? 2 : 0) + iconOffsetX
                            }
                            y: {
                                var iconOffsetY = markerStyle === "note" ? Config.calendarNoteMarkerIconY : 0
                                if (markerPosition.indexOf("top") === 0) return glyphTop - height - 1 + iconOffsetY
                                if (markerPosition.indexOf("bottom") === 0) return glyphBottom + 1 + iconOffsetY
                                return glyphTop + (root.effectiveCalendarDayFontSize - height) / 2 + iconOffsetY
                            }

                            Rectangle {
                                anchors.fill: parent
                                visible: noteMarker.markerStyle !== "note"
                                radius: noteMarker.markerStyle === "dot" ? width / 2
                                      : noteMarker.markerStyle === "ring" ? width / 2
                                      : noteMarker.markerStyle === "line" && !noteMarker.sideCenter ? 1
                                      : 0
                                color: noteMarker.markerStyle === "ring" ? Config.transparent : noteMarker.markerColor
                                border.color: noteMarker.markerStyle === "ring" ? noteMarker.markerColor : Config.transparent
                                border.width: noteMarker.markerStyle === "ring" ? 1 : 0
                            }

                            Text {
                                anchors.fill: parent
                                visible: noteMarker.markerStyle === "note" && Config.calendarNoteMarkerIconEnabled
                                text: Config.calendarNoteMarkerIcon
                                color: noteMarker.noteIconColor
                                font.family: "Sans Serif"
                                font.pixelSize: noteMarker.noteIconPixelSize
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: function(mouse) {
                                // Adjacent-month dates navigate to that month; note actions
                                // remain reserved for dates belonging to the visible month.
                                if (parent.day < 1) {
                                    root.shiftMonth(-1)
                                    return
                                }
                                if (parent.day > root.daysInMonth()) {
                                    root.shiftMonth(1)
                                    return
                                }
                                if (!parent.dateKey) return
                                if (mouse.button === Qt.RightButton)
                                    root.openNoteEditor(parent.dateKey)
                                else if (mouse.button === Qt.LeftButton)
                                    root.openNoteViewer(parent.dateKey)
                            }
                        }
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: function(wheel) {
            if (root.noteOverlayMode !== "") return
            if (wheel.angleDelta.y > 0)
                root.shiftMonth(1)
            else if (wheel.angleDelta.y < 0)
                root.shiftMonth(-1)
            wheel.accepted = true
        }
    }

    // Compact in-widget editor/viewer. Right-click edits the date's note and
    // one-time timers; left-click views either kind of existing calendar event.
    Primitives.MorphGeometry {
        id: noteOverlayMorph
        x: 0
        y: 0
        width: root.width
        height: root.height
        z: 100
        fromGeometry: Qt.rect(0, 0, root.width, root.height)
        toGeometry: Qt.rect(0, 0, root.width, root.height)
        fromRadius: Config.frameRadius + 4
        toRadius: Config.frameRadius
        progress: root.noteOverlayMode !== "" ? 1 : 0
        visible: root.noteOverlayMode !== "" || root.noteOverlayOpacityProgress > 0.001
        animationDuration: Config.animationDurationForProfile(true, Config.animationCalendarMorphProfile, Config.animationCalendarMorphDuration, "appearance")
        animationProfile: Config.animationCalendarMorphProfile
        animationPhase: root.noteOverlayMode !== "" ? "enter" : "exit"
        animationEasing: Config.animationEasingType(Config.animationCalendarMorphProfile, root.noteOverlayMode !== "" ? "enter" : "exit")
        animationBezierCurve: Config.animationBezierCurve(Config.animationCalendarMorphProfile, root.noteOverlayMode !== "" ? "enter" : "exit")

        // Keep the interaction shield full-size while the visible overlay content
        // performs a restrained scale morph. This avoids clipping the TextArea or
        // changing its wrapping while the note editor opens and closes.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: function(mouse) { mouse.accepted = true }
        }

        Item {
            anchors.fill: parent
            // Use the raw eased value for scale: normalizedProgress intentionally
            // clamps alpha, but that clamp would erase a cubic-bezier spring overshoot.
            opacity: root.noteOverlayOpacityProgress
            scale: 0.90 + 0.10 * noteOverlayMorph.animatedProgress
            transformOrigin: Item.Center

            Rectangle {
                anchors.fill: parent
                color: "#e6000000"
                border.color: Config.baseColor
                border.width: Config.frameBorderWidth
                radius: noteOverlayMorph.geometryRadius
            }

            Flickable {
                id: noteOverlayScroll
                anchors.fill: parent
                anchors.margins: 10
                contentWidth: width
                contentHeight: overlayContent.implicitHeight + 2
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: overlayContent
                    width: noteOverlayScroll.width
                    spacing: 7

                    Row {
                        width: parent.width
                        height: 24
                        Text {
                            width: parent.width - 28
                            height: parent.height
                            text: (root.noteOverlayMode === "view" ? "Просмотр · " : "Дата · ") + root.noteDialogDate
                            color: Config.accent
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(12)
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        Primitives.HoverIconButton {
                            id: noteOverlayCloseButton
                            width: 24
                            height: parent.height
                            iconText: "×"
                            accessibleName: "Закрыть календарь"
                            iconSize: 20
                            baseColor: Config.text
                            iconFontFamily: "Sans Serif"
                            hoverMode: "none"
                            cursorShape: Qt.ArrowCursor
                            onClicked: root.closeNoteOverlay()
                        }
                    }

                    Row {
                        width: parent.width
                        height: 22
                        spacing: 3
                        visible: root.noteOverlayMode === "edit" || root.hasNoteForDate(root.noteDialogDate)

                        Text {
                            width: parent.width - noteSaveButton.width - calendarMarkButton.width - noteDeleteButton.width - 9
                            height: parent.height
                            text: "Заметка"
                            color: Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(10)
                            verticalAlignment: Text.AlignVCenter
                        }
                        Primitives.HoverIconButton {
                            id: noteSaveButton
                            width: root.noteOverlayMode === "edit" ? 22 : 0
                            height: parent.height
                            visible: root.noteOverlayMode === "edit"
                            iconText: "\uf0c7"
                            iconSize: 13
                            baseColor: Config.textMuted
                            hoverMode: "text"
                            toolTipText: "Сохранить заметку"
                            accessibleName: toolTipText
                            onClicked: root.saveCalendarNote()
                        }
                        Primitives.HoverIconButton {
                            id: calendarMarkButton
                            width: root.noteOverlayMode === "edit" ? 26 : 0
                            height: parent.height
                            visible: root.noteOverlayMode === "edit"
                            iconText: Config.calendarMarkDayIcon
                            iconSize: Config.calendarMarkDayIconSize
                            iconX: Config.calendarMarkDayIconX
                            iconY: Config.calendarMarkDayIconY
                            baseColor: String(Config.calendarMarkDayIconColor || "").trim().length > 0
                                ? Config.calendarMarkDayIconColor
                                : (root.isCalendarDateMarked(root.noteDialogDate) ? Config.calendarWeekendColor : Config.text)
                            hoverMode: "text"
                            iconFontFamily: Config.font
                            toolTipText: root.isCalendarDateMarked(root.noteDialogDate) ? "Снять отметку дня" : "Отметить день"
                            accessibleName: toolTipText
                            onClicked: root.setCalendarDateMarked(root.noteDialogDate, !root.isCalendarDateMarked(root.noteDialogDate))
                        }
                        Primitives.HoverIconButton {
                            id: noteDeleteButton
                            width: root.noteOverlayMode === "edit" && root.hasNoteForDate(root.noteDialogDate) ? 22 : 0
                            height: parent.height
                            visible: root.noteOverlayMode === "edit" && root.hasNoteForDate(root.noteDialogDate)
                            iconText: "\uf1f8"
                            iconSize: 13
                            baseColor: Config.textMuted
                            hoverColor: "#e06c75"
                            hoverMode: "text"
                            toolTipText: "Удалить заметку"
                            accessibleName: toolTipText
                            onClicked: { root.noteDraft = ""; noteArea.text = ""; root.saveCalendarNote() }
                        }
                    }

                    TextArea {
                        id: noteArea
                        width: parent.width
                        height: root.noteOverlayMode === "view"
                            ? (root.hasNoteForDate(root.noteDialogDate) ? 72 : 0) : 72
                        visible: root.noteOverlayMode === "edit" || root.hasNoteForDate(root.noteDialogDate)
                        text: ""
                        focus: root.noteOverlayMode === "edit"
                        activeFocusOnPress: root.noteOverlayMode === "edit"
                        readOnly: root.noteOverlayMode === "view"
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        color: Config.text
                        selectedTextColor: Config.text
                        selectionColor: Config.baseColor
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(12)
                        placeholderText: "Заметка на выбранную дату…"
                        background: Rectangle {
                            color: Config.settingsBackground
                            border.color: Config.baseColor
                            border.width: 1
                            radius: Config.scaledCornerRadius(4)
                        }
                        onTextChanged: {
                            if (root.noteOverlayMode === "edit")
                                root.noteDraft = text
                        }
                    }



                    Column {
                        id: calendarTimerSection
                        width: parent.width
                        spacing: 4
                        visible: root.noteOverlayMode === "edit"
                            || root.timerEventsForDate(root.noteDialogDate).length > 0

                        Row {
                            width: parent.width
                            height: 22
                            spacing: 4

                            Text {
                                width: parent.width - calendarAddTimerButton.width - 4
                                height: parent.height
                                text: root.timerFormVisible
                                    ? (root.timerEditingEventId.length > 0 ? "Изменение таймера" : "Новый таймер")
                                    : "Таймеры"
                                color: Config.accent
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.settingsUiSize(10)
                                font.bold: true
                                verticalAlignment: Text.AlignVCenter
                            }

                            Primitives.StyledTextButton {
                                id: calendarAddTimerButton
                                width: root.noteOverlayMode === "edit" && !root.timerFormVisible ? 88 : 0
                                height: parent.height
                                visible: root.noteOverlayMode === "edit" && !root.timerFormVisible
                                text: "+ Добавить"
                                textFontPixelSize: Config.settingsUiSize(9)
                                hoverMode: "text"
                                normalBackground: Config.transparent
                                outlineColor: Config.transparent
                                onClicked: root.openCalendarTimerForm()
                            }
                        }

                        Repeater {
                            model: root.timerEventsForDate(root.noteDialogDate)
                            delegate: Item {
                                required property var modelData
                                required property int index
                                width: calendarTimerSection.width
                                height: timerEventContent.implicitHeight + 5

                                Column {
                                    id: timerEventContent
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    spacing: 2

                                    Row {
                                        width: parent.width
                                        height: 18
                                        spacing: 4

                                        Text {
                                            width: 43
                                            height: parent.height
                                            text: String(modelData.time || "--:--")
                                            color: Config.text
                                            font.family: Config.settingsFontFamily
                                            font.pixelSize: Config.settingsUiSize(10)
                                            font.bold: true
                                            verticalAlignment: Text.AlignVCenter
                                        }

                                        Text {
                                            width: Math.max(0, parent.width - 43 - timerEventDuration.implicitWidth - 8)
                                            height: parent.height
                                            text: String(modelData.message || "Без комментария")
                                            color: Config.text
                                            font.family: Config.settingsFontFamily
                                            font.pixelSize: Config.settingsUiSize(9)
                                            elide: Text.ElideRight
                                            verticalAlignment: Text.AlignVCenter
                                        }

                                        Text {
                                            id: timerEventDuration
                                            height: parent.height
                                            text: String(modelData.duration || 0) + " мин"
                                            color: Config.textMuted
                                            font.family: Config.settingsFontFamily
                                            font.pixelSize: Config.settingsUiSize(9)
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        height: 21
                                        spacing: 3

                                        Text {
                                            id: timerEventStatus
                                            width: Math.max(0, parent.width - calendarTimerRowActions.width - 3)
                                            height: parent.height
                                            text: CalendarTimerEvents.eventStatus(modelData)
                                            color: modelData.missed ? "#e06c75"
                                                : modelData.enabled ? Config.accent : Config.textMuted
                                            font.family: Config.settingsFontFamily
                                            font.pixelSize: Config.settingsUiSize(8)
                                            verticalAlignment: Text.AlignVCenter
                                        }

                                        Row {
                                            id: calendarTimerRowActions
                                            width: visible ? 72 : 0
                                            height: parent.height
                                            spacing: 2
                                            visible: root.noteOverlayMode === "edit"
                                                && String(modelData.id || "") !== root.timerEditingEventId

                                            Primitives.HoverIconButton {
                                                width: 22
                                                height: parent.height
                                                iconText: "\uf044"
                                                iconSize: 12
                                                toolTipText: "Изменить таймер"
                                                accessibleName: toolTipText
                                                baseColor: Config.textMuted
                                                hoverMode: "text"
                                                interactionEnabled: root.canEditCalendarTimer(modelData)
                                                    && !TimerSchedule.actionPending && !root.timerActionSubmitted
                                                onClicked: root.beginCalendarTimerEdit(modelData)
                                            }
                                            Primitives.HoverIconButton {
                                                width: 22
                                                height: parent.height
                                                iconText: modelData.enabled ? "\uf04c" : "\uf04b"
                                                iconSize: 11
                                                toolTipText: modelData.enabled ? "Приостановить таймер" : "Включить таймер"
                                                accessibleName: toolTipText
                                                baseColor: Config.textMuted
                                                hoverMode: "text"
                                                interactionEnabled: !modelData.completed
                                                    && !TimerSchedule.actionPending && !root.timerActionSubmitted
                                                onClicked: root.runCalendarTimerAction("toggle", modelData)
                                            }
                                            Primitives.HoverIconButton {
                                                width: 22
                                                height: parent.height
                                                iconText: "\uf1f8"
                                                iconSize: 12
                                                toolTipText: "Удалить таймер"
                                                accessibleName: toolTipText
                                                baseColor: Config.textMuted
                                                hoverColor: "#e06c75"
                                                hoverMode: "text"
                                                interactionEnabled: !TimerSchedule.actionPending && !root.timerActionSubmitted
                                                onClicked: root.runCalendarTimerAction("delete", modelData)
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    color: Config.settingsBorder
                                    opacity: 0.55
                                    visible: index < root.timerEventsForDate(root.noteDialogDate).length - 1
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 4
                            visible: root.timerFormVisible

                            Row {
                                width: parent.width
                                spacing: 4

                                Text {
                                    width: 10
                                    height: 28
                                    text: "В"
                                    color: Config.textMuted
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(10)
                                    verticalAlignment: Text.AlignVCenter
                                }

                                TextField {
                                    id: timerHourField
                                    width: 38
                                    height: 28
                                    text: "09"
                                    maximumLength: 2
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    horizontalAlignment: Text.AlignHCenter
                                    color: Config.text
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(11)
                                    background: Rectangle {
                                        color: Config.settingsBackground
                                        border.color: root.timerValidationAttempted && !root.timerClockText() ? "#e06c75" : Config.baseColor
                                        border.width: 1
                                        radius: Config.scaledCornerRadius(4)
                                    }
                                    onEditingFinished: root.normalizeTimerClockField(timerHourField, 23)

                                    MouseArea {
                                        anchors.fill: parent
                                        z: 10
                                        acceptedButtons: Qt.MiddleButton
                                        hoverEnabled: true
                                        cursorShape: Qt.IBeamCursor
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.MiddleButton)
                                                root.setTimerHourToCurrent()
                                        }
                                        onWheel: wheel => root.adjustTimerClock("hours", wheel)
                                    }
                                }

                                Text {
                                    width: 7
                                    height: 28
                                    text: ":"
                                    color: Config.text
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(12)
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }

                                TextField {
                                    id: timerMinuteField
                                    width: 38
                                    height: 28
                                    text: "30"
                                    maximumLength: 2
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    horizontalAlignment: Text.AlignHCenter
                                    color: Config.text
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(11)
                                    background: Rectangle {
                                        color: Config.settingsBackground
                                        border.color: root.timerValidationAttempted && !root.timerClockText() ? "#e06c75" : Config.baseColor
                                        border.width: 1
                                        radius: Config.scaledCornerRadius(4)
                                    }
                                    onEditingFinished: root.normalizeTimerClockField(timerMinuteField, 59)

                                    MouseArea {
                                        anchors.fill: parent
                                        z: 10
                                        acceptedButtons: Qt.MiddleButton
                                        hoverEnabled: true
                                        cursorShape: Qt.IBeamCursor
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.MiddleButton)
                                                root.resetTimerMinutes()
                                        }
                                        onWheel: wheel => root.adjustTimerClock("minutes", wheel)
                                    }
                                }

                                Text {
                                    width: 13
                                    height: 28
                                    text: "на"
                                    color: Config.textMuted
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(10)
                                    verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: Text.AlignHCenter
                                }

                                TextField {
                                    id: timerDurationField
                                    width: 38
                                    height: 28
                                    text: "30"
                                    maximumLength: 5
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    color: Config.text
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(11)
                                    horizontalAlignment: Text.AlignHCenter
                                    background: Rectangle {
                                        color: Config.settingsBackground
                                        border.color: root.timerValidationAttempted && (!/^[0-9]{1,5}$/.test(timerDurationField.text) || Number(timerDurationField.text) < 1 || Number(timerDurationField.text) > 10080) ? "#e06c75" : Config.baseColor
                                        border.width: 1
                                        radius: Config.scaledCornerRadius(4)
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        z: 10
                                        acceptedButtons: Qt.MiddleButton
                                        hoverEnabled: true
                                        cursorShape: Qt.IBeamCursor
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.MiddleButton)
                                                root.resetTimerDuration()
                                        }
                                        onWheel: wheel => root.adjustTimerDuration(wheel)
                                    }
                                }

                                Text {
                                    width: 22
                                    height: 28
                                    text: "мин"
                                    color: Config.textMuted
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(9)
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Item { width: Math.max(0, parent.width - 10 - 38 - 7 - 38 - 13 - 38 - 22 - 8 * 4 - 22); height: 1 }

                                Primitives.HoverIconButton {
                                    width: 22
                                    height: 28
                                    iconText: "\uf1f8"
                                    iconSize: 13
                                    baseColor: Config.textMuted
                                    hoverColor: "#e06c75"
                                    hoverMode: "text"
                                    toolTipText: root.timerEditingEventId.length > 0
                                        ? "Удалить таймер" : "Убрать черновик таймера"
                                    accessibleName: toolTipText
                                    interactionEnabled: !TimerSchedule.actionPending && !root.timerActionSubmitted
                                    onClicked: root.removeCalendarTimerForm()
                                }
                            }

                            Row {
                                width: parent.width
                                height: 28
                                spacing: 4

                                TextField {
                                    id: timerCommentField
                                    width: parent.width - calendarTimerSaveButton.width - parent.spacing
                                    height: parent.height
                                    text: ""
                                    maximumLength: 160
                                    placeholderText: "Комментарий к таймеру (необязательно)"
                                    color: Config.text
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(10)
                                    background: Rectangle {
                                        color: Config.settingsBackground
                                        border.color: root.timerValidationAttempted
                                            && (timerCommentField.text.length > 160 || /[\r\n]/.test(timerCommentField.text))
                                            ? "#e06c75" : Config.baseColor
                                        border.width: 1
                                        radius: Config.scaledCornerRadius(4)
                                    }
                                    onTextChanged: root.timerCommentDraft = text
                                }

                                Primitives.HoverIconButton {
                                    id: calendarTimerSaveButton
                                    width: 26
                                    height: parent.height
                                    iconText: "✓"
                                    iconSize: 16
                                    iconFontFamily: Config.settingsFont
                                    baseColor: Config.accent
                                    hoverMode: "frame"
                                    hoverColor: Config.accent
                                    toolTipText: root.timerEditingEventId.length > 0
                                        ? "Сохранить таймер" : "Добавить таймер"
                                    accessibleName: toolTipText
                                    interactionEnabled: !TimerSchedule.actionPending && !root.timerActionSubmitted
                                    onClicked: root.submitCalendarTimer()
                                }
                            }

                            Text {
                                width: parent.width
                                visible: root.timerFormVisible && root.timerValidationAttempted
                                    && !root.validCalendarTimerForm()
                                text: "Время должно быть в будущем; длительность — 1–10080 минут; комментарий — до 160 символов в одну строку."
                                color: "#e06c75"
                                wrapMode: Text.WordWrap
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.settingsUiSize(8)
                            }
                        }

                        Text {
                            width: parent.width
                            visible: root.timerStatusText.length > 0
                            text: root.timerStatusText
                            color: root.timerStatusError ? "#e06c75" : Config.textMuted
                            wrapMode: Text.WordWrap
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(8)
                        }
                    }
                }

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    width: 4
                }
            }

        }
        }

    function shiftMonth(delta) {
        const d = new Date(root.year, root.month + delta, 1)
        root.year = d.getFullYear()
        root.month = d.getMonth()
    }

    function firstDay() { let d = new Date(year, month, 1).getDay(); return d === 0 ? 6 : d - 1 }
    function daysInMonth() { return new Date(year, month + 1, 0).getDate() }
    function monthName(m) { return ["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"][m] }
}
