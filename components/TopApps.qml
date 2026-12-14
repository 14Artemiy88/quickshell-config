import QtQuick
import ".."
import "primitives" as Primitives

Item {
    id: root
    width: 315
    height: 96
    property var monitor
    // One UI instance now represents one independently positionable section.
    // The System Monitor service remains shared and publishes both data sets.
    property string sectionType: "cpu" // "cpu" or "ram"
    readonly property var cpuEntries: root.monitor?.data?.top_apps?.cpu ?? []
    readonly property var memoryEntries: root.monitor?.data?.top_apps?.mem ?? []
    readonly property var sectionEntries: sectionType === "ram" ? memoryEntries : cpuEntries
    readonly property bool sectionDataReady: sectionType === "ram"
        ? root.monitor?.data?.top_apps?.mem_ready === true
        : root.monitor?.data?.top_apps?.cpu_ready === true
    // Cache the most recent successful section snapshot while the module is
    // active. Disabling RAM also stops its collector, so the live payload can
    // become not-ready before the host's 180 ms exit animation has finished.
    // Freeze the last rendered rows for that short transition to avoid a
    // one-frame collapse/flicker while the parent fades the module out.
    property var lastReadySectionEntries: []
    property bool hasLastReadySectionSnapshot: false
    property var exitSectionEntries: []
    property bool exitSectionReady: false
    property bool exitSnapshotLocked: false
    readonly property var displayedSectionEntries: root.exitSnapshotLocked
        ? root.exitSectionEntries : root.sectionEntries
    readonly property bool displayedSectionDataReady: root.exitSnapshotLocked
        ? root.exitSectionReady : root.sectionDataReady
    // BottomWidget/WidgetWindow expose their enabled state through the visual
    // host. Keep the loading label out of the module's exit transition.
    readonly property bool sectionActive: root.parent && root.parent.active !== undefined
        ? root.parent.active === true : true

    function rememberReadySectionSnapshot() {
        if (!root.sectionActive || !root.sectionDataReady)
            return
        const entries = root.sectionEntries
        root.lastReadySectionEntries = Array.isArray(entries) ? entries.slice(0) : []
        root.hasLastReadySectionSnapshot = true
    }

    function handleSectionActiveChanged() {
        if (!root.sectionActive) {
            // The collector may invalidate its live payload in response to the
            // same setting change. Use the last good snapshot captured while
            // active rather than whichever update happens to arrive first.
            root.exitSectionEntries = root.hasLastReadySectionSnapshot
                ? root.lastReadySectionEntries.slice(0) : []
            root.exitSectionReady = root.hasLastReadySectionSnapshot
            root.exitSnapshotLocked = true
            return
        }

        root.exitSnapshotLocked = false
        root.exitSectionEntries = []
        root.exitSectionReady = false
        root.rememberReadySectionSnapshot()
    }

    onSectionEntriesChanged: rememberReadySectionSnapshot()
    onSectionDataReadyChanged: rememberReadySectionSnapshot()
    onSectionActiveChanged: handleSectionActiveChanged()
    Component.onCompleted: rememberReadySectionSnapshot()
    readonly property string sectionTitle: sectionType === "ram" ? Config.topAppsRamHeaderTitle : Config.topAppsCpuHeaderTitle
    readonly property string sectionSubtitle: sectionType === "ram" ? Config.topAppsRamHeaderSubtitle : Config.topAppsCpuHeaderSubtitle
    readonly property color sectionFillColor: sectionType === "ram" ? Config.topAppsRamBarColor : Config.topAppsCpuBarColor
    readonly property color sectionTrackColor: sectionType === "ram" ? Config.topAppsRamBarTrackColor : Config.topAppsCpuBarTrackColor
    readonly property string sectionModuleName: sectionType === "ram" ? "topAppsRam" : "topAppsCpu"
    // Forward the host context through this wrapper so the nested ModuleFrame
    // and the row layout see the same logical width and presentation mode.
    readonly property real widthBudget: parent && parent.widthBudget !== undefined
        ? Number(parent.widthBudget) : Number(root.width)
    readonly property string presentationMode: parent && parent.presentationMode !== undefined
        ? String(parent.presentationMode) : "regular"
    readonly property string headerTitleFontFamily: Config.resolveFontFamily(root.sectionType === "ram" ? Config.topAppsRamTitleFont : Config.topAppsCpuTitleFont)
    readonly property string headerSubtitleFontFamily: Config.resolveFontFamily(root.sectionType === "ram" ? Config.topAppsRamSubtitleFont : Config.topAppsCpuSubtitleFont)
    readonly property int headerTitleFontSize: Config.uiFontSize(root.sectionType === "ram" ? Config.topAppsRamTitleFontSize : Config.topAppsCpuTitleFontSize)
    readonly property int headerSubtitleFontSize: Config.uiFontSize(root.sectionType === "ram" ? Config.topAppsRamSubtitleFontSize : Config.topAppsCpuSubtitleFontSize)
    readonly property string processNameFontFamily: Config.resolveFontFamily(Config.topAppsProcessNameFont)
    readonly property string processValueFontFamily: Config.resolveFontFamily(Config.topAppsProcessValueFont)
    readonly property int processNameFontSize: Config.uiFontSize(Config.topAppsProcessNameFontSize)
    readonly property int processValueFontSize: Config.uiFontSize(Config.topAppsProcessValueFontSize)
    readonly property real responsiveFontFactor: Math.max(0.5, Math.min(1, root.layoutRowWidth / 260))
    readonly property int effectiveProcessNameFontSize: Math.max(1, Math.min(root.processNameFontSize, Math.floor(root.processNameFontSize * root.responsiveFontFactor)))
    readonly property int effectiveProcessValueFontSize: Math.max(1, Math.min(root.processValueFontSize, Math.floor(root.processValueFontSize * root.responsiveFontFactor)))
    readonly property int displayRowHeight: Math.max(1, Math.max(root.effectiveProcessNameFontSize, root.effectiveProcessValueFontSize) + 2)
    // The contents now follow the actual host width. Bars and values are
    // compressed together when the module is narrower than the saved default.
    readonly property int layoutContentWidth: Math.max(1, Math.round(root.widthBudget))
    readonly property int layoutRowWidth: Math.max(1, root.layoutContentWidth - 20)
    readonly property int effectiveHorizontalGap: Math.max(2, Math.min(5, Math.round(root.layoutRowWidth * 0.02)))
    readonly property int effectiveValueColumnWidth: Math.max(1, Math.min(root.sectionValueColumnWidth,
        root.layoutRowWidth, Math.max(28, Math.floor(root.layoutRowWidth * 0.34))))
    readonly property int effectiveBarMinimumWidth: Math.max(1, Math.min(18, Math.floor(root.layoutRowWidth * 0.10)))
    readonly property int effectiveBarStartX: Math.max(0, Math.min(Math.max(0, Number(Config.topAppsBarX)),
        Math.max(0, root.layoutRowWidth - root.effectiveValueColumnWidth - root.effectiveHorizontalGap - root.effectiveBarMinimumWidth)))
    readonly property int effectiveBarWidth: Math.max(0, Math.min(Number(Config.topAppsBarWidth),
        root.layoutRowWidth - root.effectiveValueColumnWidth - root.effectiveHorizontalGap - root.effectiveBarStartX))
    // Calculate the widest value once per data/font update, not once per row.
    // The old per-delegate scan made each refresh O(rows²) for no visual benefit.
    readonly property int sectionValueColumnWidth: root.valueColumnWidth(root.displayedSectionEntries)

    // Reserve enough width for the longest value so larger RAM values
    // (for example "1001.1 Mb") remain fully readable.
    function valueColumnWidth(entries) {
        let maxLength = 1
        if (entries) {
            for (let i = 0; i < entries.length; ++i) {
                const length = String(entries[i]?.value ?? "").length
                if (length > maxLength)
                    maxLength = length
            }
        }
        return Math.max(72, Math.ceil(maxLength * root.processValueFontSize * 0.68 + 8))
    }

    Primitives.ModuleFrame {
        id: moduleFrame
        anchors.fill: parent
        moduleName: root.sectionModuleName

        Item {
            x: 10
            y: Math.min(Math.max(0, Config.topAppsTopOffset), Math.max(0, root.height - 6))
            width: Math.max(1, root.width - 20)
            height: Math.max(0, root.height - y - 3)
            clip: false

            Column {
                anchors.fill: parent
                spacing: 0

                // Keep the header row completely collapsed and clipped when disabled,
                // so hidden text cannot paint outside a zero-height row or shift the list.
                Item {
                    width: parent.width
                    height: Config.topAppsShowHeaders ? 12 : 0
                    // Keep the disabled row fully collapsed, but let enabled header text
                    // honor its independent X/Y offsets without clipping at 12 px.
                    clip: !Config.topAppsShowHeaders

                    Row {
                        anchors.fill: parent
                        spacing: 5

                        Primitives.StyledText {
                    styleId: root.sectionType === "ram" ? "topAppsRamTitleFont" : "topAppsCpuTitleFont"
                            text: root.sectionTitle
                            color: String((root.sectionType === "ram" ? Config.topAppsRamTitleColor : Config.topAppsCpuTitleColor) || "").trim().length > 0
                                ? (root.sectionType === "ram" ? Config.topAppsRamTitleColor : Config.topAppsCpuTitleColor) : root.sectionFillColor
                            font.family: root.headerTitleFontFamily
                            font.pixelSize: root.headerTitleFontSize
                            transform: Translate {
                                x: root.sectionType === "ram" ? Config.topAppsRamTitleX : Config.topAppsCpuTitleX
                                y: root.sectionType === "ram" ? Config.topAppsRamTitleY : Config.topAppsCpuTitleY
                            }
                            font.bold: true
                            verticalAlignment: Text.AlignVCenter
                        }

                        Primitives.StyledText {
                    styleId: root.sectionType === "ram" ? "topAppsRamSubtitleFont" : "topAppsCpuSubtitleFont"
                            text: root.sectionSubtitle
                            color: String((root.sectionType === "ram" ? Config.topAppsRamSubtitleColor : Config.topAppsCpuSubtitleColor) || "").trim().length > 0
                                ? (root.sectionType === "ram" ? Config.topAppsRamSubtitleColor : Config.topAppsCpuSubtitleColor) : Config.textMuted
                            font.family: root.headerSubtitleFontFamily
                            font.pixelSize: root.headerSubtitleFontSize
                            transform: Translate {
                                x: root.sectionType === "ram" ? Config.topAppsRamSubtitleX : Config.topAppsCpuSubtitleX
                                y: root.sectionType === "ram" ? Config.topAppsRamSubtitleY : Config.topAppsCpuSubtitleY
                            }
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: Config.topAppsRowSpacing

                    Repeater {
                        model: root.displayedSectionDataReady ? root.displayedSectionEntries : []

                        delegate: Item {
                            id: appRow
                            property real relativeUsage: Math.max(0, Math.min(1, Number(modelData.ratio ?? 0)))
                            property int horizontalGap: root.effectiveHorizontalGap
                            property int valueWidth: root.effectiveValueColumnWidth
                            property int barStartX: root.effectiveBarStartX
                            property int effectiveBarHeight: Math.max(1, Math.min(root.displayRowHeight, Number(Config.topAppsBarHeight)))
                            width: parent.width
                            height: root.displayRowHeight
                            // Text owns elision; do not clip user-configured X/Y movement
                            // at the row bounds.
                            clip: false

                            Primitives.StyledText {
                    styleId: "topAppsProcessNameFont"
                                x: 0
                                y: 0
                                width: Config.topAppsShowBars
                                       ? Math.max(0, Math.min(appRow.barStartX - appRow.horizontalGap,
                                                              parent.width - appRow.valueWidth - 2 * appRow.horizontalGap))
                                       : Math.max(0, root.layoutRowWidth - appRow.valueWidth - 2 * appRow.horizontalGap)
                                height: parent.height
                                text: modelData.name ?? ""
                                color: String(Config.topAppsProcessNameColor || "").trim().length > 0 ? Config.topAppsProcessNameColor : Config.text
                                font.family: root.processNameFontFamily
                                font.pixelSize: root.effectiveProcessNameFontSize
                                transform: Translate { x: Config.topAppsProcessNameX; y: Config.topAppsProcessNameY }
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }

                            Item {
                                id: usageBar
                                visible: Config.topAppsShowBars && root.effectiveBarWidth > 0
                                x: appRow.barStartX
                                y: Math.round((appRow.height - height) / 2) + Number(Config.topAppsBarY)
                                width: root.effectiveBarWidth
                                height: appRow.effectiveBarHeight
                                clip: true

                                Primitives.ProgressTrack {
                                    anchors.fill: parent
                                    value: appRow.relativeUsage * 100
                                    radius: Math.min(3, parent.height / 2)
                                    fillColor: root.sectionFillColor
                                    trackColor: root.sectionTrackColor
                                }
                            }

                            Primitives.StyledText {
                    styleId: "topAppsProcessValueFont"
                                // Keep the numeric column anchored to the live module width.
                                x: root.layoutRowWidth - width
                                y: 0
                                width: appRow.valueWidth
                                height: parent.height
                                text: modelData.value ?? ""
                                color: String(Config.topAppsProcessValueColor || "").trim().length > 0 ? Config.topAppsProcessValueColor : Config.text
                                font.family: root.processValueFontFamily
                                font.pixelSize: root.effectiveProcessValueFontSize
                                transform: Translate { x: Config.topAppsProcessValueX; y: Config.topAppsProcessValueY }
                                horizontalAlignment: Text.AlignRight
                                verticalAlignment: Text.AlignVCenter
                                // Keep values right-aligned; the column and font contract
                                // shrink together before they can collide with the bar.
                                elide: Text.ElideNone
                            }
                        }
                    }
                }
            }
        }

        // Center the loading state over the complete module block, not as an
        // extra row below the optional heading. This keeps CPU and RAM aligned.
        Primitives.StyledText {
            z: 2
            anchors.centerIn: parent
            width: Math.max(1, parent.width - 20)
            height: root.displayRowHeight
            visible: root.sectionActive && !root.sectionDataReady
            text: "Сбор данных"
            color: Config.textMuted
            font.family: root.processNameFontFamily
            font.pixelSize: root.effectiveProcessNameFontSize
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
