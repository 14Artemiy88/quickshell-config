import QtQuick
import "primitives" as Primitives
import ".."

Primitives.ModuleFrame {
    id: root
    moduleName: "networkStat"
    width: 313
    property var monitor

    // Keep the configured regular presentation unchanged. Compact trims visual
    // density, while wide separates live throughput from accumulated totals.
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
    readonly property real networkStatBaseContentHeight: Math.max(
        Config.uiFontSize(Config.networkIconSize) * root.presentationSizeFactor,
        Config.uiFontSize(Config.networkValueFontSize) * root.presentationSizeFactor
    )
    readonly property real networkUploadRowHeight: root.networkStatBaseContentHeight
        + 2 * Math.max(root.effectiveNetworkSpacing, Math.abs(Config.networkUploadIconOffsetY))
    readonly property real networkDownloadRowHeight: root.networkStatBaseContentHeight
        + 2 * Math.max(root.effectiveNetworkSpacing, Math.abs(Config.networkDownloadIconOffsetY))
    // Keep the row gap proportional to whichever direction is configured first.
    // This preserves smooth collapse/expand in both Upload-first and Download-first layouts.
    readonly property real firstRowGeometryHeight: Config.networkUploadFirst
        ? uploadRowMorph.geometryHeight : downloadRowMorph.geometryHeight
    readonly property real firstRowTargetHeight: Config.networkUploadFirst
        ? root.networkUploadRowHeight : root.networkDownloadRowHeight
    readonly property real networkStatRowGap: root.firstRowTargetHeight > 0
        ? root.effectiveNetworkSpacing * root.firstRowGeometryHeight / root.firstRowTargetHeight
        : 0

    // Grow the module only when a custom icon offset needs extra row space.
    // This prevents clipping and keeps adjacent modules from being overlapped.
    height: Math.max(55, root.effectiveTopPadding
        + uploadRowMorph.geometryHeight + downloadRowMorph.geometryHeight
        + ((uploadRowMorph.geometryHeight > 0 && downloadRowMorph.geometryHeight > 0) ? root.networkStatRowGap : 0)
        + root.effectiveBottomPadding)

    Item {
        anchors.fill: parent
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
                glyph: Config.networkUploadIcon
                iconOffsetY: Config.networkUploadIconOffsetY
                accentColor: Config.networkUpload
                speedText: root.monitor?.data?.net_stat?.speed_up ?? "0 B/s"
                totalText: root.monitor?.data?.net_stat?.up ?? "0 B"
                valueText: (root.monitor?.data?.net_stat?.speed_up ?? "0 B/s") + " / " + (root.monitor?.data?.net_stat?.up ?? "0 B")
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
                glyph: Config.networkDownloadIcon
                iconOffsetY: Config.networkDownloadIconOffsetY
                accentColor: Config.networkDownload
                speedText: root.monitor?.data?.net_stat?.speed_down ?? "0 B/s"
                totalText: root.monitor?.data?.net_stat?.down ?? "0 B"
                valueText: (root.monitor?.data?.net_stat?.speed_down ?? "0 B/s") + " / " + (root.monitor?.data?.net_stat?.down ?? "0 B")
            }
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
