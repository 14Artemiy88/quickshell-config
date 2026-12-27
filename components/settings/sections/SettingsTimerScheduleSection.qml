import QtQuick
import QtQuick.Controls
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "../../.."
import "../../../js/timer/AlarmTime.js" as AlarmTime
import "../primitives"

Column {
    id: root
    property var host
    property var settings: Settings
    property var scheduleEvents: []
    property var selectedWeekdays: [true, true, true, true, true, false, false]
    property string statusText: ""
    property bool statusError: false
    property bool actionPending: false
    property bool reloadPending: false
    property bool validationAttempted: false
    property int eventTypeIndex: 0
    property string editingEventId: ""
    property var calendarMonth: new Date(new Date().getFullYear(), new Date().getMonth(), 1)
    readonly property real popupUiScale: Config.settingsUiScaleFactor()
    spacing: 10
    width: parent ? parent.width : 0

    function refreshSchedule() {
        if (listProcess.running) {
            root.reloadPending = true
            return false
        }
        listProcess.running = true
        return true
    }

    function setWeekday(index, checked) {
        var next = root.selectedWeekdays.slice(0)
        next[index] = checked
        root.selectedWeekdays = next
    }

    function selectedDaysCsv() {
        var days = []
        for (var i = 0; i < root.selectedWeekdays.length; ++i)
            if (root.selectedWeekdays[i]) days.push(String(i + 1))
        return days.join(",")
    }

    function clockParts() {
        return {
            hours: Number(String(hourField.text).trim()),
            minutes: Number(String(minuteField.text).trim())
        }
    }

    function clockText() {
        var parts = root.clockParts()
        if (!Number.isInteger(parts.hours) || !Number.isInteger(parts.minutes))
            return ""
        return String(parts.hours).padStart(2, "0") + ":" + String(parts.minutes).padStart(2, "0")
    }

    function setClockParts(parts) {
        if (!parts) return
        hourField.text = String(parts.hours).padStart(2, "0")
        minuteField.text = String(parts.minutes).padStart(2, "0")
    }

    function normalizeClockField(field, maximum) {
        var raw = String(field.text).trim()
        if (/^[0-9]{1,2}$/.test(raw) && Number(raw) <= maximum)
            field.text = raw.padStart(2, "0")
    }

    function adjustScheduleClock(unit, wheelEvent) {
        var parts = root.clockParts()
        if (!Number.isInteger(parts.hours) || parts.hours < 0 || parts.hours > 23) parts.hours = 0
        if (!Number.isInteger(parts.minutes) || parts.minutes < 0 || parts.minutes > 59) parts.minutes = 0
        var direction = Number(wheelEvent.angleDelta.y) > 0 ? 1
            : Number(wheelEvent.angleDelta.y) < 0 ? -1 : 0
        if (direction !== 0) {
            var adjusted = AlarmTime.adjustClockParts(
                parts.hours, parts.minutes, unit, direction,
                (wheelEvent.modifiers & Qt.ShiftModifier) !== 0
            )
            root.setClockParts(adjusted)
        }
        wheelEvent.accepted = true
    }

    function setScheduleHourToCurrent() {
        var parts = root.clockParts()
        if (!Number.isInteger(parts.minutes) || parts.minutes < 0 || parts.minutes > 59)
            parts.minutes = 0
        var adjusted = AlarmTime.setClockHourToCurrent(
            Number.isInteger(parts.hours) && parts.hours >= 0 && parts.hours <= 23 ? parts.hours : 0,
            parts.minutes, new Date()
        )
        root.setClockParts(adjusted)
    }

    function resetScheduleMinutes() {
        minuteField.text = "00"
    }

    function adjustScheduleDuration(wheelEvent) {
        var raw = String(durationField.text).trim()
        var current = /^[0-9]{1,5}$/.test(raw) ? Number(raw) : AlarmTime.defaultDuration()
        if (!Number.isInteger(current) || current < 1 || current > 10080)
            current = AlarmTime.defaultDuration()
        var delta = Number(wheelEvent.angleDelta.y)
        var direction = delta > 0 ? 1 : delta < 0 ? -1 : 0
        var adjusted = AlarmTime.adjustDuration(
            current, direction, (wheelEvent.modifiers & Qt.ShiftModifier) !== 0
        )
        if (adjusted !== null)
            durationField.text = String(adjusted)
        wheelEvent.accepted = true
    }

    function resetScheduleDuration() {
        durationField.text = String(AlarmTime.defaultDuration())
    }

    function calendarCellDate(index) {
        var firstWeekday = (new Date(calendarMonth.getFullYear(), calendarMonth.getMonth(), 1).getDay() + 6) % 7
        return new Date(calendarMonth.getFullYear(), calendarMonth.getMonth(), 1 + index - firstWeekday)
    }

    function calendarCellLabel(index) {
        var cellDate = calendarCellDate(index)
        return cellDate.getMonth() === calendarMonth.getMonth() ? String(cellDate.getDate()) : ""
    }

    function calendarCellSelectable(index) {
        var cellDate = calendarCellDate(index)
        var today = new Date()
        today.setHours(0, 0, 0, 0)
        cellDate.setHours(0, 0, 0, 0)
        return cellDate.getMonth() === calendarMonth.getMonth() && cellDate >= today
    }

    function calendarCellSelected(index) {
        var cellDate = calendarCellDate(index)
        var selected = /^([0-9]{4})-([0-9]{2})-([0-9]{2})$/.exec(String(dateField.text).trim())
        return selected !== null && cellDate.getFullYear() === Number(selected[1])
            && cellDate.getMonth() === Number(selected[2]) - 1 && cellDate.getDate() === Number(selected[3])
    }

    function moveCalendarMonth(delta) {
        calendarMonth = new Date(calendarMonth.getFullYear(), calendarMonth.getMonth() + delta, 1)
    }

    function openDatePicker() {
        var match = /^([0-9]{4})-([0-9]{2})-([0-9]{2})$/.exec(String(dateField.text).trim())
        if (match)
            calendarMonth = new Date(Number(match[1]), Number(match[2]) - 1, 1)
        else {
            var now = new Date()
            calendarMonth = new Date(now.getFullYear(), now.getMonth(), 1)
        }
        datePopup.open()
    }

    function selectCalendarDate(index) {
        if (!calendarCellSelectable(index))
            return
        var chosen = calendarCellDate(index)
        var year = chosen.getFullYear()
        var month = String(chosen.getMonth() + 1).padStart(2, "0")
        var day = String(chosen.getDate()).padStart(2, "0")
        dateField.text = year + "-" + month + "-" + day
        datePopup.close()
    }

    function validDate() {
        var match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(dateField.text).trim())
        if (!match)
            return false
        var year = Number(match[1])
        var month = Number(match[2])
        var day = Number(match[3])
        var date = new Date(year, month - 1, day)
        if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day)
            return false
        if (!validTime())
            return true
        var clock = root.clockParts()
        date.setHours(clock.hours, clock.minutes, 0, 0)
        return date.getTime() > Date.now()
    }

    function validHours() {
        var raw = String(hourField.text).trim()
        var value = Number(raw)
        return /^[0-9]{1,2}$/.test(raw) && Number.isInteger(value) && value >= 0 && value <= 23
    }

    function validMinutes() {
        var raw = String(minuteField.text).trim()
        var value = Number(raw)
        return /^[0-9]{1,2}$/.test(raw) && Number.isInteger(value) && value >= 0 && value <= 59
    }

    function validTime() {
        return root.validHours() && root.validMinutes()
    }

    function validDuration() {
        var raw = String(durationField.text).trim()
        if (!/^[0-9]{1,5}$/.test(raw))
            return false
        var value = Number(raw)
        return value >= 1 && value <= 10080
    }

    function validWeekdays() {
        return root.selectedWeekdays.some(function(checked) { return checked === true })
    }

    function validMessage() {
        var value = String(messageField.text).trim()
        return value.length <= 160 && !/[\r\n]/.test(value)
    }

    function hasValidationErrors() {
        if (!validTime() || !validDuration() || !validMessage())
            return true
        if (root.eventTypeIndex === 0)
            return !validDate()
        return !validWeekdays()
    }

    readonly property bool dateValidationFailed: root.validationAttempted
        && root.eventTypeIndex === 0 && !root.validDate()
    readonly property bool timeValidationFailed: root.validationAttempted && !root.validTime()
    readonly property bool hourValidationFailed: root.validationAttempted && !root.validHours()
    readonly property bool minuteValidationFailed: root.validationAttempted && !root.validMinutes()
    readonly property string timeValidationHint: !root.validHours() && !root.validMinutes()
        ? "Часы: 00–23. Минуты: 00–59."
        : (!root.validHours() ? "Часы должны быть от 00 до 23." : "Минуты должны быть от 00 до 59.")
    readonly property bool durationValidationFailed: root.validationAttempted && !root.validDuration()
    readonly property bool weekdaysValidationFailed: root.validationAttempted
        && root.eventTypeIndex === 1 && !root.validWeekdays()
    readonly property bool messageValidationFailed: root.validationAttempted && !root.validMessage()

    function submitEvent() {
        if (root.actionPending)
            return
        root.validationAttempted = true
        if (root.hasValidationErrors()) {
            // Each invalid control carries its own red outline and local hint;
            // avoid a generic form-level warning that cannot identify the field.
            root.statusText = ""
            root.statusError = false
            return
        }
        var duration = String(durationField.text).trim()
        var clock = root.clockText()
        var message = String(messageField.text).trim()
        var colorMode = String(Config.timerRandomColorMode || "full")
        var colorMin = String(Config.timerRandomColorMin || "#000000")
        var colorMax = String(Config.timerRandomColorMax || "#ffffff")
        var command = [Quickshell.shellDir + "/scripts/timer-schedule"]
        if (root.eventTypeIndex === 0) {
            command.push(root.editingEventId.length > 0 ? "edit-once" : "add-once")
            if (root.editingEventId.length > 0)
                command.push(root.editingEventId)
            command.push(String(dateField.text).trim(), clock, duration, message, colorMode, colorMin, colorMax)
        } else {
            command.push(root.editingEventId.length > 0 ? "edit-weekly" : "add-weekly")
            if (root.editingEventId.length > 0)
                command.push(root.editingEventId)
            command.push(root.selectedDaysCsv(), clock, duration, message, colorMode, colorMin, colorMax)
        }
        actionProcess.command = command
        root.actionPending = true
        actionProcess.running = true
    }

    function beginEdit(event) {
        if (!event || root.actionPending)
            return
        root.editingEventId = String(event.id || "")
        root.eventTypeIndex = event.kind === "weekly" ? 1 : 0
        var fallbackDate = event.nextRun
            ? Qt.formatDate(new Date(Number(event.nextRun) * 1000), "yyyy-MM-dd")
            : Qt.formatDate(new Date(Date.now() + 86400000), "yyyy-MM-dd")
        dateField.text = String(event.date || fallbackDate)
        var dayFlags = [true, true, true, true, true, false, false]
        if (Array.isArray(event.weekdays)) {
            dayFlags = [false, false, false, false, false, false, false]
            for (var i = 0; i < event.weekdays.length; ++i) {
                var dayIndex = Number(event.weekdays[i]) - 1
                if (dayIndex >= 0 && dayIndex < 7)
                    dayFlags[dayIndex] = true
            }
        }
        root.selectedWeekdays = dayFlags
        var eventClock = String(event.time || "09:30").split(":")
        hourField.text = String(eventClock[0] || "09").padStart(2, "0")
        minuteField.text = String(eventClock[1] || "30").padStart(2, "0")
        durationField.text = String(event.duration || 30)
        messageField.text = String(event.message || "")
        root.validationAttempted = false
        root.statusText = ""
        root.statusError = false
    }

    function cancelEdit() {
        root.editingEventId = ""
        root.validationAttempted = false
        root.statusText = ""
        root.statusError = false
    }

    function runEventAction(kind, eventId, enabled) {
        if (root.actionPending)
            return
        actionProcess.command = kind === "delete"
            ? [Quickshell.shellDir + "/scripts/timer-schedule", "delete", eventId]
            : [Quickshell.shellDir + "/scripts/timer-schedule", "toggle", eventId, enabled ? "1" : "0"]
        root.actionPending = true
        actionProcess.running = true
    }

    Component.onCompleted: root.refreshSchedule()
    onVisibleChanged: {
        if (root.visible)
            root.refreshSchedule()
    }

    // Calendar edits the same timer-schedule.json records through the shared
    // TimerSchedule service. Refresh this settings view when either surface
    // changes the schedule so the two entry points never drift apart.
    Connections {
        target: TimerSchedule
        function onScheduleChanged() {
            if (root.visible)
                root.refreshSchedule()
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.visible
        onTriggered: root.refreshSchedule()
    }

    Process {
        id: listProcess
        command: [Quickshell.shellDir + "/scripts/timer-schedule", "list"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text)
                    root.scheduleEvents = Array.isArray(parsed.events) ? parsed.events : []
                } catch (e) {
                    root.statusText = "Не удалось прочитать расписание."
                    root.statusError = true
                }
            }
        }
        onExited: function(exitCode) {
            if (root.reloadPending) {
                root.reloadPending = false
                root.refreshSchedule()
                return
            }
            if (exitCode !== 0) {
                root.statusText = "Ошибка чтения расписания (код " + exitCode + ")."
                root.statusError = true
            }
        }
    }

    Process {
        id: actionProcess
        command: []
        running: false
        stdout: StdioCollector { id: actionOutput }
        stderr: StdioCollector {}
        onExited: function(exitCode) {
            root.actionPending = false
            var result = {}
            try { result = JSON.parse(actionOutput.text) } catch (e) {}
            if (exitCode === 0 && result.ok === true) {
                var operation = String(actionProcess.command.length > 1 ? actionProcess.command[1] : "")
                var wasEditing = operation.indexOf("edit-") === 0
                root.statusText = wasEditing ? "Изменения сохранены." : "Расписание обновлено."
                root.statusError = false
                root.refreshSchedule()
                TimerSchedule.refresh()
                if (operation.indexOf("add-") === 0) {
                    messageField.text = ""
                }
                if (wasEditing) {
                    root.editingEventId = ""
                    root.validationAttempted = false
                }
            } else {
                if (exitCode === 2) {
                    root.validationAttempted = true
                    root.statusText = "Исправь поля, выделенные красным."
                } else {
                    root.statusText = "Не удалось изменить расписание (код " + exitCode + ")."
                }
                root.statusError = true
            }
        }
    }

    Popup {
        id: datePopup
        // Quickshell PanelWindow is not an ApplicationWindow and therefore
        // does not provide a Qt Quick Controls overlay. Parent the
        // popup to the owning QQuickWindow content item instead.
        parent: root.Window.window && root.Window.window.contentItem
            ? root.Window.window.contentItem : root
        width: Math.round(284 * root.popupUiScale)
        height: Math.round(330 * root.popupUiScale)
        padding: Math.round(10 * root.popupUiScale)
        modal: false
        focus: true
        z: 10000
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        x: {
            var host = datePopup.parent
            if (!host || !datePickerButton)
                return Math.round(8 * root.popupUiScale)
            var edge = Math.round(8 * root.popupUiScale)
            var point = datePickerButton.mapToItem(host, 0, 0)
            return Math.max(edge, Math.min(point.x, host.width - width - edge))
        }
        y: {
            var host = datePopup.parent
            if (!host || !datePickerButton)
                return Math.round(8 * root.popupUiScale)
            var edge = Math.round(8 * root.popupUiScale)
            var point = datePickerButton.mapToItem(host, 0, datePickerButton.height)
            return Math.max(edge, Math.min(point.y, host.height - height - edge))
        }

        background: Rectangle {
            color: Config.settingsBackground
            border.color: Config.baseColor
            border.width: Config.popupBordersEnabled ? Math.max(1, Math.round(Config.frameBorderWidth * root.popupUiScale)) : 0
            radius: Math.round(Config.scaledCornerRadius(Config.frameRadius) * root.popupUiScale)
        }

        contentItem: Column {
            spacing: Math.round(8 * root.popupUiScale)
            Row {
                width: parent.width
                height: Math.round(30 * root.popupUiScale)
                spacing: Math.round(6 * root.popupUiScale)
                SettingsButton {
                    width: Math.round(30 * root.popupUiScale)
                    height: Math.round(28 * root.popupUiScale)
                    text: "‹"
                    fontSize: 15 * root.popupUiScale
                    onClicked: root.moveCalendarMonth(-1)
                }
                Text {
                    width: parent.width - Math.round(72 * root.popupUiScale)
                    height: parent.height
                    text: Qt.formatDate(root.calendarMonth, "MMMM yyyy")
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Math.max(6, Math.round(Config.settingsUiSize(11) * root.popupUiScale))
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                SettingsButton {
                    width: Math.round(30 * root.popupUiScale)
                    height: Math.round(28 * root.popupUiScale)
                    text: "›"
                    fontSize: 15 * root.popupUiScale
                    onClicked: root.moveCalendarMonth(1)
                }
            }
            Row {
                width: parent.width
                height: Math.round(22 * root.popupUiScale)
                Repeater {
                    model: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
                    delegate: Text {
                        required property string modelData
                        width: (parent.width - Math.round(6 * root.popupUiScale)) / 7
                        height: parent.height
                        text: modelData
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Math.max(6, Math.round(Config.settingsUiSize(9) * root.popupUiScale))
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
            Grid {
                width: parent.width
                columns: 7
                rowSpacing: Math.max(1, Math.round(2 * root.popupUiScale))
                columnSpacing: Math.max(1, Math.round(root.popupUiScale))
                Repeater {
                    model: 42
                    delegate: Rectangle {
                        required property int index
                        width: (parent.width - Math.round(6 * root.popupUiScale)) / 7
                        height: Math.round(32 * root.popupUiScale)
                        radius: Math.round(Config.scaledCornerRadius(3) * root.popupUiScale)
                        color: root.calendarCellSelected(index) ? Config.accent
                            : (dayMouse.containsMouse ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.16) : Config.transparent)
                        opacity: root.calendarCellSelectable(index) ? 1 : 0.35
                        Text {
                            anchors.fill: parent
                            text: root.calendarCellLabel(index)
                            color: root.calendarCellSelected(index) ? Config.black : Config.text
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Math.max(6, Math.round(Config.settingsUiSize(10) * root.popupUiScale))
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            enabled: root.calendarCellSelectable(index)
                            hoverEnabled: true
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.selectCalendarDate(index)
                        }
                    }
                }
            }
        }
    }

    SettingsGroup {
        width: parent.width
        showFrame: true
        heading: root.editingEventId.length > 0 ? "Редактирование события" : "Новое событие"
        padding: 10
        contentSpacing: 8

        SettingsDescription {
            width: parent.width
            text: "События сохраняются отдельно от профилей и запускаются, пока работает Quickshell, даже если виджет Таймера скрыт. Если планировщик проснулся позже времени запуска, таймер начнётся с оставшимся временем и завершится в исходный срок. После этого событие считается пропущенным; повторение перейдёт к следующей выбранной дате."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsGroup {
            width: parent.width
            showFrame: false
            heading: ""
            padding: 0
            contentSpacing: 6

            SettingsRow {
                width: parent.width
                height: 30
                label: "Тип события"
                labelWidth: 120
                labelFontSize: 10
                controlSpacing: 8

                SettingsComboBox {
                    id: eventTypeBox
                    width: 180
                    height: 30
                    model: ["Однократно", "По дням недели"]
                    currentIndex: root.eventTypeIndex
                    settingsSearchable: false
                    onItemChosen: function(index) {
                        if (index < 0 || index > 1)
                            return
                        root.eventTypeIndex = index
                        root.validationAttempted = false
                    }
                    Connections {
                        target: root
                        function onEventTypeIndexChanged() {
                            eventTypeBox.currentIndex = root.eventTypeIndex
                        }
                    }
                }
            }
        }

        Row {
            visible: root.eventTypeIndex === 0
            width: parent.width
            spacing: 8
            Text {
                width: 92
                height: 30
                text: "Дата"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                verticalAlignment: Text.AlignVCenter
            }
            SettingsTextField {
                id: dateField
                width: Math.max(105, Math.min(132, parent.width - 142))
                height: 30
                text: Qt.formatDate(new Date(Date.now() + 86400000), "yyyy-MM-dd")
                placeholderText: "ГГГГ-ММ-ДД"
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                color: Config.text
                settingsSearchable: false
                validationFailed: root.dateValidationFailed
            }
            SettingsButton {
                id: datePickerButton
                width: 30
                height: 30
                iconText: ""
                iconFontFamily: "Symbols Nerd Font Mono"
                fontSize: 11
                tooltip: "Выбрать дату"
                onClicked: root.openDatePicker()
            }
        }

        Text {
            visible: root.dateValidationFailed
            width: parent.width
            text: "Укажи корректную дату и будущее время."
            color: "#e06c75"
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsGroup {
            visible: root.eventTypeIndex === 1
            width: parent.width
            showFrame: true
            heading: "Дни недели"
            padding: 7
            contentSpacing: 0
            forceFrameBorder: root.weekdaysValidationFailed
            borderColor: root.weekdaysValidationFailed ? "#e06c75" : Config.baseColor
            borderWidth: root.weekdaysValidationFailed ? Math.max(1, Config.frameBorderWidth) : Config.frameBorderWidth

            Row {
                width: parent.width
                spacing: 5
                Repeater {
                    model: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
                    delegate: SettingsCheckBox {
                        required property int index
                        required property string modelData
                        width: Math.max(36, Math.min(44, (parent.width - 30) / 7))
                        height: 30
                        text: modelData
                        accessibleLabel: modelData
                        labelFontSize: 9
                        labelLeftPadding: 3
                        labelElide: false
                        checked: root.selectedWeekdays[index]
                        onToggled: root.setWeekday(index, checked)
                        settingsSearchable: false
                    }
                }
            }
        }

        Text {
            visible: root.weekdaysValidationFailed
            width: parent.width
            text: "Выбери хотя бы один день недели."
            color: "#e06c75"
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }

        Row {
            width: parent.width
            spacing: 5
            Text {
                width: 92
                height: 30
                text: "Время"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                verticalAlignment: Text.AlignVCenter
            }
            SettingsTextField {
                id: hourField
                width: 42
                height: 30
                text: "09"
                placeholderText: "ЧЧ"
                maximumLength: 2
                inputMethodHints: Qt.ImhDigitsOnly
                horizontalAlignment: Text.AlignHCenter
                accessibleLabel: "Часы запуска"
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                color: Config.text
                settingsSearchable: false
                validationFailed: root.hourValidationFailed
                onEditingFinished: root.normalizeClockField(hourField, 23)

                MouseArea {
                    anchors.fill: parent
                    z: 10
                    acceptedButtons: Qt.MiddleButton
                    hoverEnabled: true
                    cursorShape: Qt.IBeamCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton)
                            root.setScheduleHourToCurrent()
                    }
                    onWheel: wheel => root.adjustScheduleClock("hours", wheel)
                }
            }
            Text {
                width: 8
                height: 30
                text: ":"
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(12)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            SettingsTextField {
                id: minuteField
                width: 42
                height: 30
                text: "30"
                placeholderText: "ММ"
                maximumLength: 2
                inputMethodHints: Qt.ImhDigitsOnly
                horizontalAlignment: Text.AlignHCenter
                accessibleLabel: "Минуты запуска"
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                color: Config.text
                settingsSearchable: false
                validationFailed: root.minuteValidationFailed
                onEditingFinished: root.normalizeClockField(minuteField, 59)

                MouseArea {
                    anchors.fill: parent
                    z: 10
                    acceptedButtons: Qt.MiddleButton
                    hoverEnabled: true
                    cursorShape: Qt.IBeamCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton)
                            root.resetScheduleMinutes()
                    }
                    onWheel: wheel => root.adjustScheduleClock("minutes", wheel)
                }
            }
        }

        Text {
            visible: root.timeValidationFailed
            width: parent.width
            text: root.timeValidationHint
            color: "#e06c75"
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }

        Row {
            width: parent.width
            spacing: 8
            Text {
                width: 92
                height: 30
                text: "Длительность"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                verticalAlignment: Text.AlignVCenter
            }
            SettingsTextField {
                id: durationField
                width: 90
                height: 30
                text: "30"
                placeholderText: "Минуты"
                maximumLength: 5
                validationFailed: root.durationValidationFailed
                inputMethodHints: Qt.ImhDigitsOnly
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                color: Config.text
                settingsSearchable: false

                MouseArea {
                    anchors.fill: parent
                    z: 10
                    acceptedButtons: Qt.MiddleButton
                    hoverEnabled: true
                    cursorShape: Qt.IBeamCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton)
                            root.resetScheduleDuration()
                    }
                    onWheel: wheel => root.adjustScheduleDuration(wheel)
                }
            }
        }

        Text {
            visible: root.durationValidationFailed
            width: parent.width
            text: "Длительность должна быть от 1 до 10080 минут."
            color: "#e06c75"
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }

        Row {
            width: parent.width
            spacing: 8
            Text {
                width: 92
                height: 30
                text: "Текст таймера"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                verticalAlignment: Text.AlignVCenter
            }
            SettingsTextField {
                id: messageField
                width: Math.max(150, parent.width - 110)
                height: 30
                placeholderText: "Необязательно, например Обед"
                validationFailed: root.messageValidationFailed
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
                color: Config.text
                settingsSearchable: false
            }
        }

        Text {
            visible: root.messageValidationFailed
            width: parent.width
            text: "Комментарий — одна строка, не более 160 символов."
            color: "#e06c75"
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }

        SettingsButton {
            width: 168
            height: 30
            text: root.actionPending ? "Сохранение…" : (root.editingEventId.length > 0 ? "Сохранить изменения" : "Добавить событие")
            enabled: !root.actionPending
            emphasized: true
            onClicked: root.submitEvent()
        }
        SettingsButton {
            visible: root.editingEventId.length > 0
            width: 90
            height: 30
            text: "Отмена"
            enabled: !root.actionPending
            onClicked: root.cancelEdit()
        }
    }

    SettingsGroup {
        width: parent.width
        showFrame: true
        heading: "Сохранённые события"
        padding: 10
        contentSpacing: 7

        Text {
            visible: root.scheduleEvents.length === 0
            width: parent.width
            text: "Расписание пока пустое. Добавь одноразовый таймер или выбери дни недели для повторения."
            color: Config.textMuted
            wrapMode: Text.WordWrap
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
        }

        Repeater {
            model: root.scheduleEvents
            delegate: Rectangle {
                required property var modelData
                width: parent.width
                height: 78
                radius: Config.scaledCornerRadius(5)
                color: Config.transparent
                border.color: Config.baseColor
                border.width: Config.frameBorderWidth > 0 ? Config.frameBorderWidth : 1

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.right: actionButtons.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Text {
                        width: parent.width
                        text: String(modelData.message || "Без комментария") + (modelData.missed ? " · пропущено" : (modelData.completed ? " · завершено" : ""))
                        color: modelData.enabled ? Config.text : Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(11)
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: modelData.kind === "once"
                            ? "Однократно · " + String(modelData.duration || 0) + " мин"
                            : root.weekdaySummary(modelData.weekdays) + " · " + String(modelData.time || "") + " · " + String(modelData.duration || 0) + " мин"
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(9)
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: modelData.nextRun
                            ? "Следующий запуск: " + Qt.formatDateTime(new Date(Number(modelData.nextRun) * 1000), "dd.MM.yyyy HH:mm")
                            : (modelData.missed ? "Не выполнено из-за пропуска времени" : "Событие завершено")
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(9)
                        elide: Text.ElideRight
                    }
                }
                Row {
                    id: actionButtons
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    SettingsButton {
                        width: 46
                        height: 26
                        text: "Изм."
                        tooltip: "Редактировать событие"
                        enabled: !root.actionPending
                        fontSize: 9
                        onClicked: root.beginEdit(modelData)
                    }
                    SettingsButton {
                        width: 58
                        height: 26
                        text: modelData.enabled ? "Пауза" : (modelData.completed ? "Готово" : "Вкл.")
                        enabled: !root.actionPending && !modelData.completed
                        fontSize: 9
                        onClicked: root.runEventAction("toggle", String(modelData.id), !modelData.enabled)
                    }
                    SettingsButton {
                        width: 58
                        height: 26
                        text: "Удалить"
                        enabled: !root.actionPending
                        fontSize: 9
                        onClicked: root.runEventAction("delete", String(modelData.id), false)
                    }
                }
            }
        }
    }

    Text {
        visible: root.statusText.length > 0
        width: parent.width
        text: root.statusText
        color: root.statusError ? "#e06c75" : Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(9)
        wrapMode: Text.WordWrap
    }

    function weekdaySummary(days) {
        var labels = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
        if (!Array.isArray(days)) return "Еженедельно"
        var result = []
        for (var i = 0; i < days.length; ++i) {
            var index = Number(days[i]) - 1
            if (index >= 0 && index < labels.length) result.push(labels[index])
        }
        return result.join(", ")
    }
}
