import QtQuick
import "../.."
import "../primitives" as Primitives
import "../settings/primitives" as SettingsPrimitives
import "../../js/mopidy/TrackArtistGapGeometry.js" as TrackArtistGapGeometry
import "../../js/mouse/MouseActions.js" as MouseActions

// One playback queue track row. All queue mutations remain in Mopidy.qml.
Rectangle {
    id: trackRow
    property var controller
    property var itemData: null
    width: parent ? parent.width : 0
    height: controller.effectiveTrackRowHeight
    radius: Config.scaledCornerRadius(4)
    color: rowMouse.containsMouse ? controller.hoverBackgroundColor(true) : Config.transparent
    border.width: controller.hoverBorderWidth(rowMouse.containsMouse)
    border.color: controller.hoverBorderColor(rowMouse.containsMouse)

    readonly property int actionWidth: 32
    readonly property real numberWidth: trackNumberSlot.width
    readonly property int durationWidth: 38

    Row {
        anchors.fill: parent
        anchors.margins: 5
        spacing: 5

        Item {
            id: trackNumberSlot
            width: trackNumberMorph.geometryWidth
            height: parent.height

            Primitives.MorphGeometry {
                id: trackNumberMorph
                fromGeometry: Qt.rect(0, 0, 0, parent.height)
                toGeometry: Qt.rect(0, 0, 18, parent.height)
                progress: Config.mopidyShowTrackNumbers ? 1 : 0
                visible: Config.mopidyShowTrackNumbers || normalizedProgress > 0.001
                animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")
                animationProfile: Config.animationMopidyMorphProfile
                animationPhase: Config.mopidyShowTrackNumbers ? "enter" : "exit"

                Text {
                    width: 18
                    height: parent.height
                    opacity: trackNumberMorph.normalizedProgress
                    transform: Scale {
                        xScale: trackNumberMorph.normalizedProgress
                        yScale: 1
                        origin.x: 0
                        origin.y: trackNumberMorph.geometryHeight / 2
                    }
                    text: Number(itemData.track.tlid) === controller.currentTlid ? "▶" : String(itemData.queueIndex + 1)
                    color: Number(itemData.track.tlid) === controller.currentTlid ? Config.accent : controller.hoverTextColor(rowMouse.containsMouse, Config.textMuted)
                    font.family: Config.font
                    font.pixelSize: Config.uiFontSize(Config.fontSize)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        Item {
            id: trackTextArea
            width: parent.width - trackRow.numberWidth - trackRow.durationWidth - trackRow.actionWidth - 15
            height: parent.height
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: artistLineMorph.normalizedProgress * 2
            readonly property bool oneLineModeSettled: Config.mopidyTrackArtistDisplayMode === "one-line"
                && artistLineMorph.normalizedProgress <= 0.001
            readonly property string fullTitleTooltipText: {
                var trackName = itemData.track.name || "Без названия"
                var artistName = itemData.track.artist || ""
                return oneLineModeSettled && artistName
                    ? artistName + Config.mopidyTrackArtistSeparator + trackName
                    : trackName
            }
            readonly property real artistLineY: TrackArtistGapGeometry.artistLineY(
                artistLineMorph.baseSplitY, artistLineMorph.artistGap)
            readonly property real artistLineHeight: TrackArtistGapGeometry.artistLineHeight(
                height, artistLineMorph.baseSplitY, artistLineMorph.artistGap)

            Primitives.StyledText {
                       styleId: "mopidyTrackFont"
                id: trackTitleText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: TrackArtistGapGeometry.titleHeight(artistLineMorph.geometryY,
                    artistLineMorph.artistGap, artistLineMorph.normalizedProgress)
                text: {
                    var trackName = itemData.track.name || "Без названия"
                    var artistName = itemData.track.artist || ""
                    return trackTextArea.oneLineModeSettled
                        ? controller.formatOneLineTrack(artistName, trackName)
                        : trackName
                }
                textFormat: trackTextArea.oneLineModeSettled ? Text.StyledText : Text.PlainText
                color: Number(itemData.track.tlid) === controller.currentTlid ? Config.accent : (String(Config.mopidyTrackColor || "").trim().length > 0 ? Config.mopidyTrackColor : controller.hoverTextColor(rowMouse.containsMouse, Config.text))
                font.family: Config.mopidyTrackFont
                transform: Translate { x: Config.mopidyTrackX; y: Config.mopidyTrackY }
                font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyTrackFontSize))
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter

                SettingsPrimitives.SettingsToolTip {
                    parent: trackTitleText
                    visible: rowMouse.containsMouse && !controller.queueReorderDragging
                    text: trackTextArea.fullTitleTooltipText
                    delay: 450
                }
            }

            Primitives.MorphGeometry {
                id: artistLineMorph
                width: parent.width
                clip: true
                visible: (Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist)
                    || normalizedProgress > 0.001
                fromGeometry: Qt.rect(0, parent.height, parent.width, 0)
                readonly property real artistGap: TrackArtistGapGeometry.normalizedGap(Config.mopidyTrackArtistGap)
                readonly property real baseSplitY: TrackArtistGapGeometry.baseSplitY(parent.height)
                toGeometry: Qt.rect(0, trackTextArea.artistLineY, parent.width, trackTextArea.artistLineHeight)
                progress: Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist ? 1 : 0
                animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")
                animationProfile: Config.animationMopidyMorphProfile
                animationPhase: Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist ? "enter" : "exit"

                Primitives.StyledText {
                       styleId: "mopidyArtistFont"
                    id: trackArtistText
                    anchors.fill: parent
                    text: itemData.track.artist || ""
                    color: Number(itemData.track.tlid) === controller.currentTlid ? Config.accent : (String(Config.mopidyArtistColor || "").trim().length > 0 ? Config.mopidyArtistColor : controller.hoverTextColor(rowMouse.containsMouse, Config.textMuted))
                    font.family: Config.mopidyArtistFont
                    transform: Translate { x: Config.mopidyArtistX; y: Config.mopidyArtistY }
                    font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyArtistFontSize))
                    font.bold: Config.mopidyArtistBold
                    font.italic: Config.mopidyArtistItalic
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        Item {
            width: trackRow.durationWidth
            height: parent.height
        }
    }

    Primitives.StyledText {
                       styleId: "mopidyDurationFont"
        id: trackDurationText
        z: 3
        width: trackRow.durationWidth
        height: Math.min(28, Math.max(20, trackRow.height - 6))
        x: trackRow.width - width - 5
        y: Math.round((trackRow.height - height) / 2)
        text: controller.formatDuration(controller.trackDisplayDuration(itemData.track), controller.trackShowsRemainingTime(itemData.track))
        color: Number(itemData.track.tlid) === controller.currentTlid ? Config.accent : (String(Config.mopidyDurationColor || "").trim().length > 0 ? Config.mopidyDurationColor : controller.hoverTextColor(rowMouse.containsMouse, Config.textMuted))
        font.family: Config.mopidyDurationFont
        transform: Translate { x: Config.mopidyDurationX; y: Config.mopidyDurationY }
        font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyDurationFontSize))
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignVCenter
    }

    Primitives.DragReorderHandle {
        id: queueReorderHandle
        visible: controller.tracks.length > 1
        z: 4
        width: 26
        height: 26
        x: trackRow.width - trackRow.durationWidth - 31
        y: Math.round((trackRow.height - height) / 2)
        reorderAdapter: controller.queueReorderAdapter
        itemIndex: Number(itemData.queueIndex)
        dropIndicatorHost: controller.queueReorderHost
        interactionEnabled: controller.queueReorderEnabled
            && (!controller.queueReorderDragging || controller.queueActiveDragHandle === queueReorderHandle)
        accessibleLabel: itemData.track.name || "трек в очереди"
        toolTipEnabled: false
        onDraggingChanged: controller.setQueueReorderDragging(dragging, queueReorderHandle)
        onDragPositionChanged: function(sceneX, sceneY) { controller.updateQueueDragPosition(sceneX, sceneY) }
        onReorderRequested: function(fromIndex, toIndex) {
            controller.moveTrack(Number(itemData.track.tlid), toIndex)
        }
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        anchors.rightMargin: trackRow.actionWidth
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            var action = MouseActions.actionForButton(mouse.button,
                Config.mopidyQueueMouseLeftAction, Config.mopidyQueueMouseMiddleAction, Config.mopidyQueueMouseRightAction)
            if (action === "remove_track")
                controller.removeTrack(Number(itemData.track.tlid))
            else if (action === "play_track")
                controller.playTrack(Number(itemData.track.tlid))
        }
    }
}
