import QtQuick
import "primitives" as Primitives
import "../js/networks/NetworkStatIconLayout.js" as NetworkStatIconLayout
import ".."

Primitives.ModuleFrame {
    id: root
    moduleName: "networkStat"
    width: 313
    property var monitor

    // Presentation modes scale the same combined speed / total text field;
    // none of them split or hide either value.
    readonly property real presentationSizeFactor: root.compactPresentation ? 0.9
        : root.widePresentation ? 1.05 : 1
    readonly property int effectiveNetworkSpacing: root.compactPresentation
        ? Math.max(1, Math.round(Config.networkSpacing * 0.75))
        : root.widePresentation ? Math.max(1, Math.round(Config.networkSpacing * 1.25))
        : Config.networkSpacing
    readonly property int effectiveTopPadding: root.compactPresentation
        ? Math.round(Config.networkTopPadding * 0.75)
        : root.widePresentation ? Math.round(Config.networkTopPadding * 1.2)
        : Config.networkTopPadding
    readonly property int effectiveBottomPadding: root.compactPresentation ? 3
        : root.widePresentation ? 7 : 5
    readonly property int networkUploadTextPixelSize: Math.round(Config.uiFontSize(Config.networkUploadTextFontSize) * root.presentationSizeFactor)
    readonly property int networkDownloadTextPixelSize: Math.round(Config.uiFontSize(Config.networkDownloadTextFontSize) * root.presentationSizeFactor)
    readonly property int networkUploadIconPixelSize: Math.round(Config.uiFontSize(Config.networkUploadIconSize) * root.presentationSizeFactor)
    readonly property int networkDownloadIconPixelSize: Math.round(Config.uiFontSize(Config.networkDownloadIconSize) * root.presentationSizeFactor)
    // Icon offsets are visual-only: they must never change row geometry or
    // move the opposite direction. Text Y still reserves its own row space.
    readonly property real networkUploadRowHeight: NetworkStatIconLayout.rowHeight(
        root.networkUploadIconPixelSize, root.networkUploadTextPixelSize, root.effectiveNetworkSpacing,
        Config.networkUploadTextY * root.presentationSizeFactor)
    readonly property real networkDownloadRowHeight: NetworkStatIconLayout.rowHeight(
        root.networkDownloadIconPixelSize, root.networkDownloadTextPixelSize, root.effectiveNetworkSpacing,
        Config.networkDownloadTextY * root.presentationSizeFactor)
    readonly property real effectiveIconLeftPadding: root.compactPresentation
        ? Math.round(Config.networkIconLeftPadding * 0.75) : Config.networkIconLeftPadding
    readonly property real networkUploadIconX: root.effectiveIconLeftPadding + Math.round(Config.networkUploadIconX * root.presentationSizeFactor)
    readonly property real networkDownloadIconX: root.effectiveIconLeftPadding + Math.round(Config.networkDownloadIconX * root.presentationSizeFactor)
    readonly property real networkUploadIconY: uploadRowMorph.y + NetworkStatIconLayout.iconY(
        root.networkUploadIconPixelSize, root.networkUploadTextPixelSize, root.effectiveNetworkSpacing,
        Config.networkUploadTextY * root.presentationSizeFactor, Config.networkUploadIconY)
    readonly property real networkDownloadIconY: downloadRowMorph.y + NetworkStatIconLayout.iconY(
        root.networkDownloadIconPixelSize, root.networkDownloadTextPixelSize, root.effectiveNetworkSpacing,
        Config.networkDownloadTextY * root.presentationSizeFactor, Config.networkDownloadIconY)
    // Keep the row gap proportional to whichever direction is configured first.
    // This preserves smooth collapse/expand in both Upload-first and Download-first layouts.
    readonly property real firstRowGeometryHeight: Config.networkUploadFirst
        ? uploadRowMorph.geometryHeight : downloadRowMorph.geometryHeight
    readonly property real firstRowTargetHeight: Config.networkUploadFirst
        ? root.networkUploadRowHeight : root.networkDownloadRowHeight
    readonly property real networkStatRowGap: root.firstRowTargetHeight > 0
        ? root.effectiveNetworkSpacing * root.firstRowGeometryHeight / root.firstRowTargetHeight
        : 0

    // Icon offsets do not participate in row geometry, so changing one icon
    // never changes the sibling row's position or the module's height.
    height: Math.max(55, root.effectiveTopPadding
        + uploadRowMorph.geometryHeight + downloadRowMorph.geometryHeight
        + ((uploadRowMorph.geometryHeight > 0 && downloadRowMorph.geometryHeight > 0) ? root.networkStatRowGap : 0)
        + root.effectiveBottomPadding)

    Item {
        anchors.fill: parent
        clip: false
        anchors.topMargin: root.effectiveTopPadding
        anchors.bottomMargin: root.effectiveBottomPadding

        Primitives.MorphGeometry {
            id: uploadRowMorph
            y: Config.networkUploadFirst ? 0 : downloadRowMorph.geometryHeight + root.networkStatRowGap
            clip: true
            visible: Config.networkShowUpload || normalizedProgress > 0.001
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, root.networkUploadRowHeight)
            progress: Config.networkShowUpload ? 1 : 0
            animationDuration: Config.animationDuration(180, "appearance")
            animationProfile: Config.animationNetworkMorphProfile
            animationPhase: Config.networkShowUpload ? "enter" : "exit"

            NetworkStatRow {
                width: parent.width
                presentationMode: root.presentationMode
                iconSize: Config.networkUploadIconSize
                rowFont: Config.networkUploadTextFont
                rowStyleId: "networkUploadTextFont"
                rowFontSize: Config.networkUploadTextFontSize
                rowTextColor: String(Config.networkUploadTextColor || "").trim().length > 0 ? Config.networkUploadTextColor : Config.networkUpload
                textOffsetX: Config.networkUploadTextX
                textOffsetY: Config.networkUploadTextY
                speedText: root.monitor?.data?.net_stat?.speed_up ?? "0 B/s"
                totalText: root.monitor?.data?.net_stat?.up ?? "0 B"
            }
        }

        Primitives.MorphGeometry {
            id: downloadRowMorph
            y: Config.networkUploadFirst ? uploadRowMorph.geometryHeight + root.networkStatRowGap : 0
            clip: true
            visible: Config.networkShowDownload || normalizedProgress > 0.001
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, root.networkDownloadRowHeight)
            progress: Config.networkShowDownload ? 1 : 0
            animationDuration: Config.animationDuration(180, "appearance")
            animationProfile: Config.animationNetworkMorphProfile
            animationPhase: Config.networkShowDownload ? "enter" : "exit"

            NetworkStatRow {
                width: parent.width
                presentationMode: root.presentationMode
                iconSize: Config.networkDownloadIconSize
                rowFont: Config.networkDownloadTextFont
                rowStyleId: "networkDownloadTextFont"
                rowFontSize: Config.networkDownloadTextFontSize
                rowTextColor: String(Config.networkDownloadTextColor || "").trim().length > 0 ? Config.networkDownloadTextColor : Config.networkDownload
                textOffsetX: Config.networkDownloadTextX
                textOffsetY: Config.networkDownloadTextY
                speedText: root.monitor?.data?.net_stat?.speed_down ?? "0 B/s"
                totalText: root.monitor?.data?.net_stat?.down ?? "0 B"
            }
        }

        // Icons live outside the clipped row morph. Their Y offsets are purely
        // visual and therefore cannot change either row's height or position.
        Text {
            id: uploadIconText
            x: root.networkUploadIconX
            y: root.networkUploadIconY
            width: root.networkUploadIconPixelSize + 2
            height: root.networkUploadIconPixelSize
            text: Config.networkUploadIcon
            color: String(Config.networkUploadIconColor || "").trim().length > 0 ? Config.networkUploadIconColor : Config.networkUpload
            font.pixelSize: root.networkUploadIconPixelSize
            verticalAlignment: Text.AlignVCenter
            visible: Config.networkUploadIconEnabled && uploadRowMorph.normalizedProgress > 0.001
            opacity: uploadRowMorph.normalizedProgress
            z: 2
        }

        Text {
            id: downloadIconText
            x: root.networkDownloadIconX
            y: root.networkDownloadIconY
            width: root.networkDownloadIconPixelSize + 2
            height: root.networkDownloadIconPixelSize
            text: Config.networkDownloadIcon
            color: String(Config.networkDownloadIconColor || "").trim().length > 0 ? Config.networkDownloadIconColor : Config.networkDownload
            font.pixelSize: root.networkDownloadIconPixelSize
            verticalAlignment: Text.AlignVCenter
            visible: Config.networkDownloadIconEnabled && downloadRowMorph.normalizedProgress > 0.001
            opacity: downloadRowMorph.normalizedProgress
            z: 2
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: Settings.networks && !Config.networksAlwaysVisible
        acceptedButtons: Qt.LeftButton
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.networksRequested()
    }

    signal networksRequested()
}
