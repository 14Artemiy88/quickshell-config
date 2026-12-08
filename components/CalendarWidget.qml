import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../js/calendar/CalendarDatePresentation.js" as CalendarDatePresentation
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
    property var names: ["Пн","Вт","Ср","Чт","Пт","Сб","Вс"]
    readonly property var calendarNotes: CalendarNotes.entries
    readonly property bool notesLoaded: CalendarNotes.loaded
    property var calendarMarkedDates: ({})
    property bool markedDatesLoaded: false
    property string noteOverlayMode: "" // "edit", "view", or empty
    // Fade independently from the eased scale morph so cubic-bezier overshoot
    // remains visible all the way through both opening and closing.
    property real noteOverlayOpacityProgress: noteOverlayMode !== "" ? 1 : 0
    property string noteDialogDate: ""
    property string noteDraft: ""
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
        if (!root.hasNoteForDate(key)) return
        root.noteDialogDate = key
        root.noteDraft = String(root.calendarNotes[key] || "")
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
        noteArea.text = ""
    }

    function saveCalendarNote() {
        const key = root.noteDialogDate
        if (!key) return
        const text = String(root.noteDraft || "")
        CalendarNotes.setNote(key, text)
        root.closeNoteOverlay()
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
                        property bool hasNote: root.hasNoteForDate(dateKey)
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
                            visible: parent.hasNote && Config.calendarNoteMarkerStyle === "frame"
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
                            visible: parent.hasNote && markerStyle !== "frame"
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

    // Compact in-widget editor/viewer. Right-click opens editing; left-click
    // opens this viewer only for dates that already have a note.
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

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 7

            Row {
                width: parent.width
                height: 24
                Text {
                    width: parent.width - 30
                    height: parent.height
                    text: "Заметка · " + root.noteDialogDate
                    color: Config.accent
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(12)
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                Primitives.HoverIconButton {
                    width: 30
                    height: parent.height
                    iconText: "×"
                    accessibleName: "Закрыть заметку"
                    iconSize: 20
                    baseColor: Config.text
                    iconFontFamily: "Sans Serif"
                    hoverMode: "none"
                    cursorShape: Qt.ArrowCursor
                    onClicked: root.closeNoteOverlay()
                }
            }

            TextArea {
                id: noteArea
                width: parent.width
                height: Math.max(48, parent.height - 103)
                text: ""
                focus: root.noteOverlayMode === "edit"
                activeFocusOnPress: true
                readOnly: root.noteOverlayMode === "view"
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                color: Config.text
                selectedTextColor: Config.text
                selectionColor: Config.baseColor
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(12)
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

            Row {
                width: parent.width
                height: 28
                spacing: 6
                Text {
                    width: parent.width - 126
                    height: parent.height
                    text: root.isCalendarDateMarked(root.noteDialogDate) ? "День отмечен цветом" : "Отметка отпуска / события"
                    color: Config.calendarWeekendColor
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                Primitives.StyledTextButton {
                    id: calendarMarkButton
                    width: 120
                    height: parent.height
                    text: root.isCalendarDateMarked(root.noteDialogDate) ? "Снять отметку" : "Отметить день"
                    onClicked: root.setCalendarDateMarked(root.noteDialogDate, !root.isCalendarDateMarked(root.noteDialogDate))
                }
            }

            Row {
                width: parent.width
                height: 28
                spacing: 6
                visible: root.noteOverlayMode === "edit"
                Primitives.StyledTextButton {
                    id: noteSaveButton
                    width: 100
                    height: parent.height
                    text: "Сохранить"
                    onClicked: root.saveCalendarNote()
                }
                Primitives.StyledTextButton {
                    id: noteDeleteButton
                    width: 82
                    height: parent.height
                    text: "Удалить"
                    onClicked: { root.noteDraft = ""; root.saveCalendarNote() }
                }
                Item { width: Math.max(0, parent.width - 100 - 82 - 64 - 18); height: 1 }
                Primitives.StyledTextButton {
                    id: noteCancelButton
                    width: 64
                    height: parent.height
                    text: "Отмена"
                    onClicked: root.closeNoteOverlay()
                }
            }

            Row {
                width: parent.width
                height: 28
                spacing: 6
                visible: root.noteOverlayMode === "view"
                Primitives.StyledTextButton {
                    id: noteEditButton
                    width: 90
                    height: parent.height
                    text: "Изменить"
                    onClicked: root.openNoteEditor(root.noteDialogDate)
                }
                Item { width: Math.max(0, parent.width - 90 - 70 - 12); height: 1 }
                Primitives.StyledTextButton {
                    id: noteCloseButton
                    width: 70
                    height: parent.height
                    text: "Закрыть"
                    onClicked: root.closeNoteOverlay()
                }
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
