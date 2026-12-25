import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"

// Shared editor for one icon role or a dynamic icon family. A family may
// provide several independent Glyph/font variants while sharing one set of
// size, color, X/Y offset and visibility controls.
Item {
    id: root

    property var targetObject: Config
    property var settingsObject: Settings
    property string sectionLabel: ""
    property color sectionLabelColor: Config.text
    property string iconProperty: ""
    // Optional per-variant Glyph/font rows for one dynamic icon family. Shared
    // size/color/offset/visibility controls below apply to every variant.
    property var iconVariants: []
    // Optional readers/writers let dynamic icon variants persist in structured
    // profile maps instead of requiring one static Config property per variant.
    property var iconVariantValueReader: null
    property var iconVariantValueWriter: null
    property var fontVariantValueReader: null
    property var fontVariantValueWriter: null
    property int iconVariantLabelWidth: 130
    property int iconVariantFontWidth: 194
    property int iconVariantColumnSpacing: 6
    property int iconVariantRowSpacing: 4
    property int iconVariantSectionSpacing: 6
    property int iconVariantHeaderHeight: 22
    property string sizeProperty: ""
    property string colorProperty: ""
    property color colorFallback: Config.text
    property string offsetXProperty: ""
    property string offsetYProperty: ""
    property string enabledProperty: ""
    property string iconFallback: ""
    property bool saveOnEdit: true
    property bool colorAllowAlpha: true
    property bool colorAllowTransparent: true
    property bool showIconColumn: root.iconProperty.trim().length > 0
    property bool showSizeColumn: root.sizeProperty.trim().length > 0
    property bool showColorColumn: root.colorProperty.trim().length > 0
    property bool showOffsetXColumn: root.offsetXProperty.trim().length > 0
    property bool showOffsetYColumn: root.offsetYProperty.trim().length > 0
    property bool reserveEnabledColumn: false
    property bool showEnabledColumn: root.enabledProperty.trim().length > 0 || root.reserveEnabledColumn

    property int labelWidth: 82
    property int iconWidth: 58
    property int sizeWidth: 58
    // Keep the color editor consistently readable across every consumer.
    // compactColor uses the full column for the hex field; non-compact callers
    // use the same column width with this shared text-field width.
    property int colorWidth: 104
    property bool compactColor: true
    property string colorLabel: "Цвет"
    property int colorLabelWidth: 42
    property int colorFieldWidth: 58
    property string colorSearchLabel: ""
    property int offsetWidth: 58
    property int enabledWidth: 58
    property int rowHeight: 30
    property int columnSpacing: 6
    property int fieldFontSize: 11

    property int sizeMinimum: 6
    property int sizeMaximum: 64
    property real offsetMinimum: -20
    property real offsetMaximum: 20
    property bool showResetButton: false
    property int resetButtonWidth: 30
    property string resetTooltip: "Сбросить настройки иконки к значениям профиля"
    property int iconMaxLength: 32
    property string searchPrefix: ""
    property string iconSearchId: ""
    property string sizeSearchId: ""
    property string colorSearchId: ""
    property string offsetXSearchId: ""
    property string offsetYSearchId: ""
    property string enabledSearchId: ""
    property string searchKeywords: ""

    readonly property bool hasIconVariants: root.iconVariants && root.iconVariants.length > 0
    readonly property int iconVariantCount: root.hasIconVariants ? root.iconVariants.length : 0
    readonly property int iconVariantListHeight: root.hasIconVariants
        ? root.iconVariantHeaderHeight + root.iconVariantRowSpacing
            + root.iconVariantCount * root.rowHeight
            + Math.max(0, root.iconVariantCount - 1) * root.iconVariantRowSpacing
        : 0

    // Profiles and page/module Reset update these revisions. Direct edits keep
    // their local control state and do not fan out to every icon editor.
    readonly property string externalValueRevision: [
        root.settingsObject ? Number(root.settingsObject.textStyleResetRevision || 0) : 0,
        root.settingsObject ? Number(root.settingsObject.profilesRevision || 0) : 0
    ].join(":")

    readonly property int contentWidth: root.labelWidth
        + (root.showIconColumn ? root.iconWidth : 0)
        + (root.showSizeColumn ? root.sizeWidth : 0)
        + (root.showColorColumn ? root.colorWidth : 0)
        + (root.showOffsetXColumn ? root.offsetWidth : 0)
        + (root.showOffsetYColumn ? root.offsetWidth : 0)
        + (root.showEnabledColumn ? root.enabledWidth : 0)
        + (root.showResetButton ? root.resetButtonWidth : 0)

    onExternalValueRevisionChanged: {
        if (iconField && !iconField.activeFocus)
            iconField.text = String(root.currentValue(root.iconProperty, root.iconFallback))
        if (enabledControl && root.enabledProperty.trim().length > 0)
            enabledControl.checked = root.currentValue(root.enabledProperty, false) === true
    }

    onIconPropertyChanged: {
        if (iconField && !iconField.activeFocus)
            iconField.text = String(root.currentValue(root.iconProperty, root.iconFallback))
    }

    width: parent ? parent.width : root.contentWidth
    height: root.hasIconVariants
        ? root.iconVariantListHeight + root.iconVariantSectionSpacing
            + root.iconVariantHeaderHeight + root.iconVariantSectionSpacing + root.rowHeight
        : root.rowHeight
    implicitHeight: height

    function searchId(suffix) {
        return root.searchPrefix.trim().length > 0 ? root.searchPrefix.trim() + "-" + suffix : ""
    }

    function currentValue(propertyName, fallback) {
        var revision = root.externalValueRevision
        if (revision === null || !root.targetObject || !propertyName)
            return fallback
        var value = root.targetObject[propertyName]
        return value === undefined || value === null ? fallback : value
    }

    function writeValue(propertyName, value) {
        if (!root.targetObject || !propertyName)
            return false
        root.targetObject[propertyName] = value
        if (root.saveOnEdit && root.settingsObject && root.settingsObject.save)
            root.settingsObject.save()
        return true
    }

    readonly property bool canResetStyle: !!root.settingsObject
        && String(root.settingsObject.activeProfile || "").length > 0
        && !!root.settingsObject.profiles
        && Object.prototype.hasOwnProperty.call(root.settingsObject.profiles, root.settingsObject.activeProfile)

    function resetIconStyle() {
        if (!root.targetObject || !root.settingsObject || !root.canResetStyle) {
            if (root.settingsObject && root.settingsObject.resetUnavailable)
                root.settingsObject.resetUnavailable("Сначала сохраните профиль")
            return false
        }

        var profile = typeof root.settingsObject.expandedProfileData === "function"
            ? root.settingsObject.expandedProfileData(root.settingsObject.activeProfile) : null
        if (!profile) {
            if (root.settingsObject.resetUnavailable)
                root.settingsObject.resetUnavailable("Не удалось получить настройки активного профиля")
            return false
        }

        var properties = [root.iconProperty, root.sizeProperty, root.colorProperty,
            root.offsetXProperty, root.offsetYProperty, root.enabledProperty]
        var profileDefaults = root.settingsObject.profileDefaults || ({})
        for (var i = 0; i < properties.length; ++i) {
            var propertyName = String(properties[i] || "").trim()
            if (!propertyName) continue
            var value = profile[propertyName]
            if (value === undefined) value = profileDefaults[propertyName]
            if (value !== undefined) root.targetObject[propertyName] = value
        }

        if (root.saveOnEdit && root.settingsObject.save) root.settingsObject.save()
        return true
    }

    function normalizedIcon(value) {
        var text = String(value === undefined || value === null ? "" : value)
            .replace(/[\r\n\t]/g, " ").slice(0, root.iconMaxLength)
        if (text.trim().length === 0)
            text = root.iconFallback
        return text
    }

    Column {
        anchors.fill: parent
        spacing: root.hasIconVariants ? root.iconVariantSectionSpacing : 0

        Column {
            width: root.width
            height: root.hasIconVariants ? root.iconVariantListHeight : 0
            visible: root.hasIconVariants
            spacing: root.iconVariantRowSpacing

            Row {
                width: parent.width
                height: root.iconVariantHeaderHeight
                spacing: root.iconVariantColumnSpacing
                Text {
                    width: root.iconVariantLabelWidth
                    height: parent.height
                    text: "Направление"
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                    verticalAlignment: Text.AlignVCenter
                }
                Text {
                    width: root.iconWidth
                    height: parent.height
                    text: "Glyph"
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                Text {
                    width: root.iconVariantFontWidth
                    height: parent.height
                    text: "Шрифт"
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Repeater {
                model: root.hasIconVariants ? root.iconVariants : []
                delegate: SettingsIconVariantRow {
                    width: root.width
                    height: root.rowHeight
                    targetObject: root.targetObject
                    settingsObject: root.settingsObject
                    variant: modelData
                    iconValueReader: root.iconVariantValueReader
                    iconValueWriter: root.iconVariantValueWriter
                    fontValueReader: root.fontVariantValueReader
                    fontValueWriter: root.fontVariantValueWriter
                    labelWidth: root.iconVariantLabelWidth
                    iconWidth: root.iconWidth
                    fontWidth: root.iconVariantFontWidth
                    columnSpacing: root.iconVariantColumnSpacing
                    fieldFontSize: root.fieldFontSize
                    saveOnEdit: root.saveOnEdit
                    searchPrefix: root.searchPrefix + "-direction-" + String(modelData.key || index)
                    searchKeywords: root.searchKeywords
                    externalValueRevision: root.externalValueRevision
                }
            }
        }

        Row {
            visible: root.hasIconVariants
            width: root.width
            height: visible ? root.iconVariantHeaderHeight : 0
            spacing: root.columnSpacing
            Text {
                width: root.labelWidth
                height: parent.height
                text: "Общий стиль"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                visible: root.showSizeColumn
                width: root.showSizeColumn ? root.sizeWidth : 0
                height: parent.height
                text: "Размер"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                visible: root.showColorColumn
                width: root.showColorColumn ? root.colorWidth : 0
                height: parent.height
                text: "Цвет"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                visible: root.showOffsetXColumn
                width: root.showOffsetXColumn ? root.offsetWidth : 0
                height: parent.height
                text: "X"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                visible: root.showOffsetYColumn
                width: root.showOffsetYColumn ? root.offsetWidth : 0
                height: parent.height
                text: "Y"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                visible: root.showEnabledColumn
                width: root.showEnabledColumn ? root.enabledWidth : 0
                height: parent.height
                text: "Вкл."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                visible: root.showResetButton
                width: root.showResetButton ? root.resetButtonWidth : 0
                height: parent.height
                text: "Сброс"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        Row {
            width: root.width
            height: root.rowHeight
            spacing: root.columnSpacing

        Text {
            width: root.labelWidth
            height: root.rowHeight
            text: root.sectionLabel
            color: root.sectionLabelColor
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            wrapMode: Text.WordWrap
        }

        Item {
            width: root.showIconColumn ? root.iconWidth : 0
            height: root.rowHeight
            visible: root.showIconColumn

            SettingsTextField {
                id: iconField
                anchors.fill: parent
                text: String(root.currentValue(root.iconProperty, root.iconFallback))
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(12)
                horizontalAlignment: Text.AlignHCenter
                activeFocusOnTab: true
                settingsSearchId: root.iconSearchId || root.searchId("glyph")
                settingsSearchLabel: "Иконка: " + root.sectionLabel
                settingsSearchKeywords: root.searchKeywords + " icon glyph symbol значок иконка символ"
                background: Rectangle {
                    color: "transparent"
                    border.color: (iconField.activeFocus || iconField.pointerHovered) ? Config.accent : Config.baseColor
                    border.width: (Config.inputBordersEnabled || iconField.activeFocus) ? 1 : 0
                    radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
                }
                onEditingFinished: {
                    var nextIcon = root.normalizedIcon(text)
                    root.writeValue(root.iconProperty, nextIcon)
                    text = nextIcon
                }
                onActiveFocusChanged: {
                    if (!activeFocus)
                        text = String(root.currentValue(root.iconProperty, root.iconFallback))
                }
            }
        }

        Item {
            width: root.showSizeColumn ? root.sizeWidth : 0
            height: root.rowHeight
            visible: root.showSizeColumn
            SettingsNumberField {
                anchors.fill: parent
                value: Number(root.currentValue(root.sizeProperty, root.sizeMinimum))
                minimum: root.sizeMinimum
                maximum: root.sizeMaximum
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: parent.width
                fieldFontSize: root.fieldFontSize
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: root.targetObject
                targetProperty: root.sizeProperty
                settingsObject: root.settingsObject
                saveOnEdit: root.saveOnEdit
                externalValueRevision: root.externalValueRevision
                settingsSearchId: root.sizeSearchId || root.searchId("size")
                settingsSearchLabel: "Размер иконки: " + root.sectionLabel
                settingsSearchKeywords: root.searchKeywords + " icon size размер иконки"
            }
        }

        Item {
            width: root.showColorColumn ? root.colorWidth : 0
            height: root.rowHeight
            visible: root.showColorColumn
            SettingsColorField {
                anchors.fill: parent
                compact: root.compactColor
                label: root.colorLabel
                labelWidth: root.colorLabelWidth
                swatchSize: 18
                fieldWidth: root.compactColor ? Math.max(42, parent.width - 26) : root.colorFieldWidth
                fieldFontSize: root.fieldFontSize
                value: String(root.currentValue(root.colorProperty, root.colorFallback) || root.colorFallback)
                targetObject: root.targetObject
                targetProperty: root.colorProperty
                settingsObject: root.settingsObject
                saveOnEdit: root.saveOnEdit
                allowAlpha: root.colorAllowAlpha
                allowTransparent: root.colorAllowTransparent
                externalValueRevision: root.externalValueRevision
                settingsSearchId: root.colorSearchId || root.searchId("color")
                settingsSearchLabel: root.colorSearchLabel || ("Цвет иконки: " + root.sectionLabel)
                settingsSearchKeywords: root.searchKeywords + " icon color цвет иконки"
            }
        }

        Item {
            width: root.showOffsetXColumn ? root.offsetWidth : 0
            height: root.rowHeight
            visible: root.showOffsetXColumn
            SettingsNumberField {
                anchors.fill: parent
                value: Number(root.currentValue(root.offsetXProperty, 0))
                minimum: root.offsetMinimum
                maximum: root.offsetMaximum
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: parent.width
                fieldFontSize: root.fieldFontSize
                inputMethodHints: Qt.ImhNone
                targetObject: root.targetObject
                targetProperty: root.offsetXProperty
                settingsObject: root.settingsObject
                saveOnEdit: root.saveOnEdit
                externalValueRevision: root.externalValueRevision
                settingsSearchId: root.offsetXSearchId || root.searchId("offset-x")
                settingsSearchLabel: "Смещение X иконки: " + root.sectionLabel
                settingsSearchKeywords: root.searchKeywords + " icon x offset horizontal смещение"
            }
        }

        Item {
            width: root.showOffsetYColumn ? root.offsetWidth : 0
            height: root.rowHeight
            visible: root.showOffsetYColumn
            SettingsNumberField {
                anchors.fill: parent
                value: Number(root.currentValue(root.offsetYProperty, 0))
                minimum: root.offsetMinimum
                maximum: root.offsetMaximum
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: parent.width
                fieldFontSize: root.fieldFontSize
                inputMethodHints: Qt.ImhNone
                targetObject: root.targetObject
                targetProperty: root.offsetYProperty
                settingsObject: root.settingsObject
                saveOnEdit: root.saveOnEdit
                externalValueRevision: root.externalValueRevision
                settingsSearchId: root.offsetYSearchId || root.searchId("offset-y")
                settingsSearchLabel: "Смещение Y иконки: " + root.sectionLabel
                settingsSearchKeywords: root.searchKeywords + " icon y offset vertical смещение"
            }
        }

        Item {
            width: root.showEnabledColumn ? root.enabledWidth : 0
            height: root.rowHeight
            visible: root.showEnabledColumn
            SettingsCheckBox {
                id: enabledControl
                anchors.fill: parent
                indicatorOnly: true
                accessibleLabel: "Показывать иконку: " + root.sectionLabel
                settingsSearchId: root.enabledSearchId || root.searchId("enabled")
                settingsSearchLabel: "Показывать иконку: " + root.sectionLabel
                settingsSearchKeywords: root.searchKeywords + " icon show visibility показывать видимость"
                visible: root.enabledProperty.trim().length > 0
                checked: root.currentValue(root.enabledProperty, false) === true
                onClicked: root.writeValue(root.enabledProperty, checked)
            }
        }

        SettingsResetButton {
            width: root.showResetButton ? root.resetButtonWidth : 0
            height: root.rowHeight
            enabled: root.showResetButton
            actionAvailable: root.canResetStyle
            tooltip: root.resetTooltip
            onClicked: root.resetIconStyle()
        }
        }
    }
}
