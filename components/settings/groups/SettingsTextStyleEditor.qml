import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../../primitives"

// Compact table row for one text role. Consecutive rows share one header row.
// Saving and Reset are handled by the containing settings page/profile controls.
Item {
    id: root

    property var targetObject: null
    property var settingsObject: null
    property string sectionLabel: ""
    property bool saveOnEdit: true
    // Dynamic Config property lookup is not a reliable QML binding dependency.
    // Only explicit global Reset and profile changes invalidate these bindings;
    // ordinary edits stay local to their own input control.
    readonly property string externalValueRevision: [
        root.settingsObject ? Number(root.settingsObject.textStyleResetRevision || 0) : 0,
        root.settingsObject ? Number(root.settingsObject.profilesRevision || 0) : 0
    ].join(":")
    property bool showColumnHeaders: false
    property bool showOutlineSettings: true
    property bool showColorColumn: true
    property bool showOffsetXColumn: true
    property bool showOffsetYColumn: true

    property string fontFamilyProperty: ""
    // Optional statically-bound source for properties whose Config notify signal
    // cannot be tracked through targetObject[propertyName] dynamic lookup.
    property bool useExplicitFontFamilyValue: false
    property string explicitFontFamilyValue: ""
    property string fontSizeProperty: ""
    property string colorProperty: ""
    // Outline is a built-in capability of every text-style row. A stable role
    // id is inferred from its existing font-family Config key; consumers do not
    // need to add outline properties or wire extra controls.
    property string outlineEnabledLabel: "Обводка"
    property int outlineWidthMinimum: 0
    property int outlineWidthMaximum: 4
    property string offsetXProperty: ""
    property string offsetYProperty: ""

    property string fontFamilyLabel: "Шрифт"
    property string fontSizeLabel: "Размер"
    property string colorLabel: "Цвет"
    property string outlineColorLabel: "Цвет обводки"
    property string outlineWidthLabel: "Толщина обводки"
    property string offsetXLabel: "X"
    property string offsetYLabel: "Y"

    property string fontPlaceholderText: "Системный шрифт"
    property int fontSizeMinimum: 6
    property real fontSizeMaximum: 72
    property int offsetMinimum: -100
    property int offsetMaximum: 100
    property int offsetXMinimum: root.offsetMinimum
    property int offsetXMaximum: root.offsetMaximum
    property int offsetYMinimum: root.offsetMinimum
    property int offsetYMaximum: root.offsetMaximum
    property int roleColumnWidth: 100
    property int sizeColumnWidth: 54
    property int colorColumnWidth: 104
    property int offsetColumnWidth: 44
    property int columnSpacing: 8
    property int fieldFontSize: 11
    property bool colorAllowAlpha: false
    // Optional consumer hook for color fields whose mode has legacy aliases.
    // It runs after the target property is updated and before saveOnEdit.
    property var colorValueEditedHandler: null
    // An empty configured color means "follow the current theme color".
    property color colorFallback: Config.text
    property string searchPrefix: ""
    property string searchKeywords: ""

    readonly property bool hasFontFamily: root.fontFamilyProperty.trim().length > 0
    readonly property bool hasFontSize: root.fontSizeProperty.trim().length > 0
    readonly property bool hasColor: root.colorProperty.trim().length > 0
    readonly property string outlineStyleId: root.fontFamilyProperty.trim().length > 0
        ? root.fontFamilyProperty.trim()
        : (root.colorProperty.trim().length > 0 ? root.colorProperty.trim() : root.searchPrefix.trim())
    readonly property bool hasOutlineSettings: root.showOutlineSettings
        && root.outlineStyleId.length > 0 && root.hasAnyBaseTextProperty
    readonly property int outlineRowsTargetHeight: 30 + root.columnSpacing + 30
    readonly property bool hasOffsetX: root.offsetXProperty.trim().length > 0
    readonly property bool hasOffsetY: root.offsetYProperty.trim().length > 0
    readonly property bool hasAnyBaseTextProperty: hasFontFamily || hasFontSize || hasColor || hasOffsetX || hasOffsetY
    readonly property bool hasAnyProperty: hasAnyBaseTextProperty || hasOutlineSettings
    readonly property int visibleDataColumns: 2 + (root.showColorColumn ? 1 : 0)
        + (root.showOffsetXColumn ? 1 : 0) + (root.showOffsetYColumn ? 1 : 0)
    readonly property int fixedColumnsWidth: root.roleColumnWidth + root.sizeColumnWidth
        + (root.showColorColumn ? root.colorColumnWidth : 0)
        + (root.showOffsetXColumn ? root.offsetColumnWidth : 0)
        + (root.showOffsetYColumn ? root.offsetColumnWidth : 0)
        + root.columnSpacing * root.visibleDataColumns
    readonly property int fontColumnWidth: Math.max(92, Math.floor((root.width - root.fixedColumnsWidth) / 2))
    readonly property int headerHeight: root.showColumnHeaders ? 24 : 0
    readonly property int rowHeight: 31

    function currentValue(propertyName, fallback) {
        // Reading this scalar makes the binding reactive even though the
        // actual Config property is selected by a dynamic name.
        var revision = root.externalValueRevision
        if (revision === null || !root.targetObject || !propertyName) return fallback
        var value = root.targetObject[propertyName]
        return value === undefined || value === null ? fallback : value
    }

    function searchId(suffix) {
        return root.searchPrefix.trim().length > 0
            ? root.searchPrefix.trim() + "-" + suffix : ""
    }

    function effectiveColorValue(propertyName) {
        var value = root.currentValue(propertyName, "")
        return value === undefined || value === null || String(value).trim() === ""
            ? String(root.colorFallback) : String(value)
    }

    function currentOutlineValue(field) {
        var settings = Config.textStyleOutlineSettings || ({})
        var entry = settings[root.outlineStyleId]
        if (entry && entry[field] !== undefined) return entry[field]

        // Keep existing Player metadata appearance and profiles intact while
        // the old scalar Config fields remain as renderer compatibility aliases.
        if (root.outlineStyleId === "playerMetaFont") {
            if (field === "enabled") return Config.playerTextOutlineEnabled === true
            if (field === "color") return String(Config.playerTextOutlineColor || "#000000")
            if (field === "width") return Number(Config.playerTextOutlineWidth || 1)
        }
        if (root.outlineStyleId === "playerFont") {
            if (field === "enabled") return Number(Config.playerSilenceOutlineWidth || 0) > 0
            if (field === "color") return String(Config.playerSilenceOutlineColor || "#000000")
            if (field === "width") return Number(Config.playerSilenceOutlineWidth || 1)
        }
        if (root.outlineStyleId === "weatherNowComfortFont") {
            if (field === "enabled") return Number(Config.weatherComfortOutlineWidth || 0) > 0
            if (field === "color") return String(Config.weatherComfortOutlineColor || "#000000")
            if (field === "width") return Number(Config.weatherComfortOutlineWidth || 1)
        }
        if (root.outlineStyleId === "timerElapsedFont") {
            if (field === "enabled") return true
            if (field === "color") return "#000000"
            if (field === "width") return 1
        }
        if (field === "enabled") return false
        if (field === "color") return "#000000"
        if (field === "width") return 1
        return undefined
    }

    function setOutlineValue(field, value) {
        var settings = Config.textStyleOutlineSettings || ({})
        var next = ({})
        var keys = Object.keys(settings)
        for (var i = 0; i < keys.length; ++i)
            next[keys[i]] = settings[keys[i]]

        var entry = ({
            enabled: root.currentOutlineValue("enabled") === true,
            color: String(root.currentOutlineValue("color") || "#000000"),
            width: Number(root.currentOutlineValue("width"))
        })
        if (!isFinite(entry.width)) entry.width = 1
        if (field === "enabled") entry.enabled = value === true
        else if (field === "color") entry.color = String(value || "#000000")
        else if (field === "width") entry.width = Math.max(root.outlineWidthMinimum,
            Math.min(root.outlineWidthMaximum, Math.round(Number(value) || 0)))

        // Remove a completely default entry so sparse profiles stay sparse.
        if (!entry.enabled && entry.color === "#000000" && entry.width === 1)
            delete next[root.outlineStyleId]
        else
            next[root.outlineStyleId] = entry
        Config.textStyleOutlineSettings = next

        // Player's established rendering path is kept as a compatibility alias;
        // every other text style is stored only in the shared role map.
        if (root.outlineStyleId === "playerMetaFont") {
            Config.playerTextOutlineEnabled = entry.enabled
            Config.playerTextOutlineColor = entry.color
            Config.playerTextOutlineWidth = entry.width
        }
        if (root.outlineStyleId === "playerFont") {
            Config.playerSilenceOutlineColor = entry.color
            Config.playerSilenceOutlineWidth = entry.width
        } else if (root.outlineStyleId === "weatherNowComfortFont") {
            Config.weatherComfortOutlineColor = entry.color
            Config.weatherComfortOutlineWidth = entry.width
        }

        if (root.saveOnEdit && root.settingsObject && root.settingsObject.save)
            root.settingsObject.save()
    }

    width: parent ? parent.width : 620
    height: root.headerHeight + root.rowHeight + (root.hasOutlineSettings ? 30 : 0) + outlineMorph.geometryHeight
    implicitHeight: height

    Column {
        anchors.fill: parent
        spacing: 0

        Row {
            width: parent.width
            height: root.headerHeight
            spacing: root.columnSpacing
            visible: root.showColumnHeaders

            Item { width: root.roleColumnWidth; height: parent.height
                Text {
                    anchors.fill: parent
                    text: "Элемент"
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                }
            }
            Item { width: root.fontColumnWidth; height: parent.height
                Text {
                    anchors.fill: parent
                    text: root.fontFamilyLabel
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
            Item { width: root.sizeColumnWidth; height: parent.height
                Text {
                    anchors.fill: parent
                    text: root.fontSizeLabel
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
            Item { width: root.showColorColumn ? root.colorColumnWidth : 0; height: parent.height; visible: root.showColorColumn
                Text {
                    anchors.fill: parent
                    text: root.colorLabel
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
            Item { width: root.showOffsetXColumn ? root.offsetColumnWidth : 0; height: parent.height; visible: root.showOffsetXColumn
                Text {
                    anchors.fill: parent
                    text: root.offsetXLabel
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
            Item { width: root.showOffsetYColumn ? root.offsetColumnWidth : 0; height: parent.height; visible: root.showOffsetYColumn
                Text {
                    anchors.fill: parent
                    text: root.offsetYLabel
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        Row {
            width: parent.width
            height: root.rowHeight
            spacing: root.columnSpacing

            Text {
                width: root.roleColumnWidth
                height: parent.height
                text: root.sectionLabel
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }

            Item {
                width: root.fontColumnWidth
                height: 30
                SettingsFontField {
                    anchors.fill: parent
                    compact: true
                    showResetButton: false
                    fieldWidth: parent.width
                    fieldFontSize: root.fieldFontSize
                    value: root.useExplicitFontFamilyValue
                        ? root.explicitFontFamilyValue
                        : String(root.currentValue(root.fontFamilyProperty, ""))
                    placeholderText: root.fontPlaceholderText
                    targetObject: root.targetObject
                    targetProperty: root.fontFamilyProperty
                    settingsObject: root.settingsObject
                    saveOnEdit: root.saveOnEdit
                    externalValueRevision: root.externalValueRevision
                    settingsSearchId: root.searchId("font")
                    settingsSearchLabel: root.fontFamilyLabel
                    settingsSearchKeywords: root.searchKeywords + " font шрифт типографика"
                    visible: root.hasFontFamily
                }
            }
            Item { width: root.sizeColumnWidth; height: 30
                SettingsNumberField {
                    anchors.fill: parent
                    visible: root.hasFontSize
                    compact: true
                    fieldWidth: parent.width
                    fieldFontSize: root.fieldFontSize
                    value: Number(root.currentValue(root.fontSizeProperty, root.fontSizeMinimum))
                    minimum: root.fontSizeMinimum
                    maximum: root.fontSizeMaximum
                    targetObject: root.targetObject
                    targetProperty: root.fontSizeProperty
                    settingsObject: root.settingsObject
                    saveOnEdit: root.saveOnEdit
                    externalValueRevision: root.externalValueRevision
                    settingsSearchId: root.searchId("size")
                    settingsSearchLabel: root.fontSizeLabel
                    settingsSearchKeywords: root.searchKeywords + " font size размер текста"
                }
            }
            Item { width: root.showColorColumn ? root.colorColumnWidth : 0; height: 30; visible: root.showColorColumn
                SettingsColorField {
                    anchors.fill: parent
                    visible: root.hasColor
                    compact: true
                    swatchSize: 16
                    fieldWidth: Math.max(48, parent.width - 24)
                    fieldFontSize: root.fieldFontSize
                    value: root.effectiveColorValue(root.colorProperty)
                    targetObject: root.targetObject
                    targetProperty: root.colorProperty
                    settingsObject: root.settingsObject
                    saveOnEdit: root.saveOnEdit
                    externalValueRevision: root.externalValueRevision
                    allowAlpha: root.colorAllowAlpha
                    allowTransparent: false
                    settingsSearchId: root.searchId("color")
                    settingsSearchLabel: root.colorLabel
                    settingsSearchKeywords: root.searchKeywords + " color цвет текста"
                    onValueEdited: function(value) {
                        if (typeof root.colorValueEditedHandler === "function")
                            root.colorValueEditedHandler(value)
                    }
                }
            }
            Item { width: root.showOffsetXColumn ? root.offsetColumnWidth : 0; height: 30; visible: root.showOffsetXColumn
                SettingsNumberField {
                    anchors.fill: parent
                    visible: root.hasOffsetX
                    compact: true
                    fieldWidth: parent.width
                    fieldFontSize: root.fieldFontSize
                    value: Number(root.currentValue(root.offsetXProperty, 0))
                    minimum: root.offsetXMinimum
                    maximum: root.offsetXMaximum
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    targetObject: root.targetObject
                    targetProperty: root.offsetXProperty
                    settingsObject: root.settingsObject
                    saveOnEdit: root.saveOnEdit
                    externalValueRevision: root.externalValueRevision
                    settingsSearchId: root.searchId("offset-x")
                    settingsSearchLabel: root.offsetXLabel
                    settingsSearchKeywords: root.searchKeywords + " x horizontal offset смещение по горизонтали"
                }
            }
            Item { width: root.showOffsetYColumn ? root.offsetColumnWidth : 0; height: 30; visible: root.showOffsetYColumn
                SettingsNumberField {
                    anchors.fill: parent
                    visible: root.hasOffsetY
                    compact: true
                    fieldWidth: parent.width
                    fieldFontSize: root.fieldFontSize
                    value: Number(root.currentValue(root.offsetYProperty, 0))
                    minimum: root.offsetYMinimum
                    maximum: root.offsetYMaximum
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    targetObject: root.targetObject
                    targetProperty: root.offsetYProperty
                    settingsObject: root.settingsObject
                    saveOnEdit: root.saveOnEdit
                    externalValueRevision: root.externalValueRevision
                    settingsSearchId: root.searchId("offset-y")
                    settingsSearchLabel: root.offsetYLabel
                    settingsSearchKeywords: root.searchKeywords + " y vertical offset смещение по вертикали"
                }
            }
        }

        // Built-in outline controls are placed immediately below the five-field
        // text row. The toggle is always visible; color and thickness expand
        // directly beneath it rather than appearing elsewhere in the settings page.
        Item {
            width: parent.width
            height: root.hasOutlineSettings ? 30 : 0
            visible: root.hasOutlineSettings

            SettingsCheckBox {
                anchors.fill: parent
                text: root.outlineEnabledLabel
                checked: root.currentOutlineValue("enabled") === true
                settingsSearchId: root.searchId("outline-enabled")
                settingsSearchLabel: root.outlineEnabledLabel
                settingsSearchKeywords: root.searchKeywords + " outline stroke обводка контур включить"
                onToggled: root.setOutlineValue("enabled", checked)
            }
        }

        Item {
            id: outlineSettingsContainer
            width: parent.width
            height: outlineMorph.geometryHeight
            clip: true
            visible: root.hasOutlineSettings || outlineMorph.normalizedProgress > 0.001

            MorphGeometry {
                id: outlineMorph
                width: parent.width
                fromGeometry: Qt.rect(0, 0, parent.width, 0)
                toGeometry: Qt.rect(0, 0, parent.width, root.outlineRowsTargetHeight)
                progress: root.hasOutlineSettings && root.currentOutlineValue("enabled") === true ? 1 : 0
                animationDuration: Config.animationDuration(180, "appearance")
                animationEasing: Config.animationEasingType("ease-out", root.currentOutlineValue("enabled") === true ? "enter" : "exit")

                Column {
                    width: parent.width
                    spacing: root.columnSpacing

                    SettingsRow {
                        width: parent.width
                        height: 30
                        spacing: 8
                        label: root.outlineColorLabel
                        labelWidth: 210
                        SettingsColorField {
                            width: 120
                            height: 30
                            compact: true
                            fieldWidth: 88
                            fieldFontSize: root.fieldFontSize
                            swatchSize: 24
                            value: String(root.currentOutlineValue("color") || "#000000")
                            allowAlpha: false
                            allowTransparent: false
                            externalValueRevision: root.externalValueRevision
                            settingsSearchId: root.searchId("outline-color")
                            settingsSearchLabel: root.outlineColorLabel
                            settingsSearchKeywords: root.searchKeywords + " outline stroke обводка цвет"
                            onValueEdited: function(value) { root.setOutlineValue("color", value) }
                        }
                    }

                    SettingsRow {
                        width: parent.width
                        height: 30
                        spacing: 8
                        label: root.outlineWidthLabel
                        labelWidth: 210
                        SettingsNumberField {
                            width: 100
                            height: 30
                            compact: true
                            fieldWidth: 72
                            fieldFontSize: root.fieldFontSize
                            value: Number(root.currentOutlineValue("width"))
                            minimum: root.outlineWidthMinimum
                            maximum: root.outlineWidthMaximum
                            step: 1
                            wheelStep: 1
                            inputMethodHints: Qt.ImhDigitsOnly
                            externalValueRevision: root.externalValueRevision
                            settingsSearchId: root.searchId("outline-width")
                            settingsSearchLabel: root.outlineWidthLabel
                            settingsSearchKeywords: root.searchKeywords + " outline stroke width thickness обводка толщина"
                            valueWriter: function(value) { root.setOutlineValue("width", value) }
                        }
                    }
                }
            }
        }
    }
}
