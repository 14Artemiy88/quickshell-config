import QtQuick
import Quickshell
import ".."
import "../.." // Import the root Config singleton in this component scope.
import "../primitives" as Primitives
import "../../js/bar/BarModel.js" as BarModel

// Custom DBusMenu renderer. Menu contents/actions remain owned by the SNI
// application; only presentation is drawn by this shell using the active
// quickshell-widgets theme palette from Config.
Item {
    id: root

    property var menuHandle: null
    property Item anchorItem: null
    property bool verticalOrientation: false
    property bool barOnRight: false
    property bool barOnBottom: true
    property string menuFont: ""
    property int menuFontSize: 12
    property int menuHorizontalPadding: 5
    property int menuVerticalPadding: 8
    property int menuOffset: 0
    property var menuPath: []
    property bool replacingMenu: false
    readonly property string effectiveMenuFont: menuFont.trim().length > 0 ? menuFont : Config.font
    readonly property int effectiveMenuFontSize: Config.uiFontSize(
        Math.max(8, Math.min(24, Number(menuFontSize) || 12)))
    readonly property int effectiveMenuHorizontalPadding: Math.max(0, Math.min(24, Number(menuHorizontalPadding) || 0))
    readonly property int effectiveMenuVerticalPadding: Math.max(0, Math.min(20, Number(menuVerticalPadding) || 0))
    readonly property int menuEntryContentHeight: BarModel.systemTrayMenuEntryContentHeight(effectiveMenuFontSize)
    readonly property int menuEntryHeight: BarModel.systemTrayMenuEntryHeight(
        effectiveMenuFontSize, effectiveMenuVerticalPadding)
    readonly property var anchorOffset: BarModel.systemTrayMenuAnchorOffset(
        menuOffset, verticalOrientation ? "vertical" : "horizontal", barOnRight, barOnBottom)

    function openFor(handle, item) {
        if (!handle || !item) return
        var trayItem = item.modelData
        // A repeated click on the same tray icon toggles its menu closed.
        // A different icon still replaces the currently open menu in place.
        if (root.menuHandle !== null && root.anchorItem === item) {
            root.closeMenu()
            return
        }
        root.menuPath = []
        root.menuHandle = handle
        root.anchorItem = item
        var currentSurface = rootMenuLoader.item
        if (!currentSurface) return // The always-active Loader will finish and open from onLoaded.
        root.replacingMenu = true
        currentSurface.isOpen = false
        currentSurface.menuHandle = handle
        currentSurface.anchorItem = item
        currentSurface.ancestorPath = []
        currentSurface.isRootMenu = true
        Qt.callLater(function() {
            if (rootMenuLoader.item && root.menuHandle === handle)
                rootMenuLoader.item.isOpen = true
            root.replacingMenu = false
        })
    }

    function closeMenu() {
        root.menuPath = []
        if (rootMenuLoader.item) {
            rootMenuLoader.item.isOpen = false
            rootMenuLoader.item.menuHandle = null
            rootMenuLoader.item.anchorItem = null
        }
        root.menuHandle = null
        root.anchorItem = null
    }

    function submenuIsOpen(ancestorPath, entry) {
        var path = root.menuPath || []
        var ancestors = ancestorPath || []
        if (path.length !== ancestors.length + 1 || path[path.length - 1] !== entry)
            return false
        for (var i = 0; i < ancestors.length; ++i) {
            if (path[i] !== ancestors[i]) return false
        }
        return true
    }

    function hoverEntry(ancestorPath, entry) {
        var ancestors = (ancestorPath || []).slice(0)
        root.menuPath = entry && entry.hasChildren === true ? ancestors.concat([entry]) : ancestors
    }

    function activateEntry(ancestorPath, entry) {
        if (!entry || entry.enabled === false) return
        var ancestors = (ancestorPath || []).slice(0)
        if (entry.hasChildren === true) {
            if (root.submenuIsOpen(ancestors, entry)) root.menuPath = ancestors
            else root.menuPath = ancestors.concat([entry])
            return
        }
        try {
            entry.triggered()
        } catch (error) {
            console.warn("Bar: could not trigger tray menu entry " + String(entry.text || "") + ": " + error)
        }
        root.closeMenu()
    }

    // The documented ObjectModel.values list may not reflect the same update
    // instant as Repeater's live delegates. Geometry should follow the rows
    // that are actually rendered, with ObjectModel.values as a fallback.
    function menuEntryCount(children, repeater) {
        // Prefer the live delegate count: it tracks the same rows that are
        // actually rendered, even if ObjectModel.values is temporarily stale
        // while the DBusMenu tree is populated asynchronously.
        if (repeater && typeof repeater.count === "number") return repeater.count
        if (!children) return 0
        if (children.values && typeof children.values.length === "number")
            return children.values.length
        return 0
    }

    function menuEntryAt(children, index, repeater) {
        if (repeater && typeof repeater.itemAt === "function") {
            var delegate = repeater.itemAt(index)
            if (delegate && delegate.menuEntry !== undefined) return delegate.menuEntry
        }
        if (!children) return null
        if (children.values && typeof children.values.length === "number")
            return children.values[index] || null
        return null
    }

    function menuEntryHasLeadingIcon(entry) {
        return !!entry
            && entry.buttonType === QsMenuButtonType.None
            && String(entry.icon || "").length > 0
    }

    function menuEntryHasCheckIndicator(entry) {
        return !!entry
            && entry.buttonType !== undefined
            && entry.buttonType !== QsMenuButtonType.None
    }

    function menuHasLeadingColumn(children, repeater) {
        var count = root.menuEntryCount(children, repeater)
        for (var i = 0; i < count; ++i) {
            var entry = root.menuEntryAt(children, i, repeater)
            if (!entry || entry.isSeparator === true) continue
            if (BarModel.systemTrayMenuHasLeadingColumn(
                    root.menuEntryHasLeadingIcon(entry),
                    root.menuEntryHasCheckIndicator(entry),
                    root.effectiveMenuHorizontalPadding,
                    root.effectiveMenuFontSize))
                return true
        }
        return false
    }

    function menuHasSubmenuColumn(children, repeater) {
        var count = root.menuEntryCount(children, repeater)
        for (var i = 0; i < count; ++i) {
            var entry = root.menuEntryAt(children, i, repeater)
            if (entry && entry.hasChildren === true) return true
        }
        return false
    }

    function menuWidth(children, revision, repeater) {
        var count = root.menuEntryCount(children, repeater)
        var longest = 0
        for (var i = 0; i < count; ++i) {
            var entry = root.menuEntryAt(children, i, repeater)
            if (entry && entry.isSeparator !== true)
                longest = Math.max(longest, String(entry.text || "").length)
        }
        return BarModel.systemTrayMenuWidth(longest, root.effectiveMenuFontSize,
            root.menuHasLeadingColumn(children, repeater), root.menuHasSubmenuColumn(children, repeater),
            root.effectiveMenuHorizontalPadding)
    }

    function menuHeight(children, revision, repeater) {
        var count = root.menuEntryCount(children, repeater)
        var total = 14
        for (var i = 0; i < count; ++i) {
            var entry = root.menuEntryAt(children, i, repeater)
            total += entry && entry.isSeparator === true ? 9 : root.menuEntryHeight
        }
        return total
    }

    function menuContentHeight(children, revision, repeater) {
        return Math.max(0, root.menuHeight(children, revision, repeater) - 14)
    }

    readonly property int rootAnchorEdges: verticalOrientation
        ? (barOnRight ? Edges.Top | Edges.Left : Edges.Top | Edges.Right)
        : (barOnBottom ? Edges.Bottom | Edges.Left : Edges.Top | Edges.Left)
    readonly property int rootAnchorGravity: verticalOrientation
        ? (barOnRight ? Edges.Bottom | Edges.Left : Edges.Bottom | Edges.Right)
        : (barOnBottom ? Edges.Top | Edges.Right : Edges.Bottom | Edges.Right)

    Loader {
        id: rootMenuLoader
        // Keep the root menu surface and QsMenuOpener ready before the first click.
        // This avoids losing the initial activation while the PopupWindow is being created.
        active: true
        sourceComponent: menuSurfaceComponent
        onLoaded: {
            item.menuHandle = root.menuHandle
            item.anchorItem = root.anchorItem
            item.ancestorPath = []
            item.isRootMenu = true
            if (root.menuHandle !== null) {
                Qt.callLater(function() {
                    if (rootMenuLoader.item && root.menuHandle !== null)
                        rootMenuLoader.item.isOpen = true
                })
            }
        }
    }

    // Loader always creates an Item. PopupWindow is its child window rather
    // than the Loader root, so recursive submenus remain valid QML components.
    Component {
        id: menuSurfaceComponent

        Item {
            id: surface
            property var menuHandle: null
            property Item anchorItem: null
            property var ancestorPath: []
            property bool isRootMenu: false
            property bool isOpen: false
            // QsMenuOpener may populate its ObjectModel after the popup opens.
            // These mutations invalidate the sizing bindings below.
            property int menuModelRevision: 0
            onMenuHandleChanged: menuModelRevision += 1

            width: 0
            height: 0

            PopupWindow {
                id: popupWindow
                implicitWidth: root.menuWidth(menuOpener.children, surface.menuModelRevision, menuRepeater)
                // Keep popup sizing tied to the live DBusMenu model. Repeater
                // delegates are created directly below, while the model may
                // still be populating during the first frame after opening.
                implicitHeight: Math.min(root.menuHeight(menuOpener.children, surface.menuModelRevision, menuRepeater), availableHeight)
                readonly property var menuChildren: menuOpener.children
                visible: surface.isOpen
                color: "transparent"
                grabFocus: surface.isRootMenu

                readonly property real availableHeight: {
                    var screenHeight = Number(screen && screen.height) || 900
                    return Math.max(120, screenHeight - 32)
                }

                anchor.item: surface.anchorItem
                // Positive offset always moves the root menu away from the Bar.
                // Horizontal panels use Y; vertical panels use X. Submenus stay adjacent.
                anchor.rect.x: surface.isRootMenu ? root.anchorOffset.x : 0
                anchor.rect.y: surface.isRootMenu ? root.anchorOffset.y : 0
                anchor.edges: surface.isRootMenu ? root.rootAnchorEdges : (Edges.Right | Edges.Top)
                anchor.gravity: surface.isRootMenu ? root.rootAnchorGravity : (Edges.Right | Edges.Bottom)
                anchor.adjustment: PopupAdjustment.All

                onVisibleChanged: {
                    if (surface.isRootMenu && !visible && root.menuHandle !== null && !root.replacingMenu)
                        root.closeMenu()
                }

                QsMenuOpener {
                    id: menuOpener
                    menu: surface.menuHandle
                }

                Connections {
                    target: menuOpener.children
                    function onObjectInsertedPost(object, index) { surface.menuModelRevision += 1 }
                    function onObjectRemovedPost(object, index) { surface.menuModelRevision += 1 }
                }

                Rectangle {
                    anchors.fill: parent
                    color: Config.settingsBackground
                    border.color: Config.settingsBorder
                    border.width: Config.buttonBordersEnabled ? 1 : 0
                    radius: Config.scaledCornerRadius(8)
                    antialiasing: true
                }

                Flickable {
                    id: menuScroll
                    anchors.fill: parent
                    // Keep the compact vertical frame inset, but do not add
                    // another horizontal inset on top of the configured row
                    // padding. The configured value is measured from the
                    // popup's inner left/right edges.
                    anchors.leftMargin: 0
                    anchors.rightMargin: 0
                    anchors.topMargin: 3
                    anchors.bottomMargin: 3
                    clip: true
                    contentWidth: menuColumn.width
                    contentHeight: root.menuContentHeight(menuOpener.children, surface.menuModelRevision, menuRepeater)
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.VerticalFlick

                    Column {
                        id: menuColumn
                        width: menuScroll.width
                        height: root.menuContentHeight(menuOpener.children, surface.menuModelRevision, menuRepeater)
                        spacing: 0

                        Repeater {
                            id: menuRepeater
                            model: menuOpener.children
                            onItemAdded: function(index, item) { surface.menuModelRevision += 1 }
                            onItemRemoved: function(index, item) { surface.menuModelRevision += 1 }
                            delegate: Item {
                                id: entryRoot
                                required property var modelData
                                width: menuColumn.width
                                height: separator ? 9 : root.menuEntryHeight

                                // Render each row directly in the Repeater delegate.
                                // No per-row Loader means labels are present in the
                                // first visible frame instead of waiting for a later
                                // settings-driven relayout.
                                property var menuEntry: modelData
                                property var menuWindow: popupWindow
                                property var ancestorPath: surface.ancestorPath || []
                                property bool hovered: false
                                readonly property bool separator: menuEntry && menuEntry.isSeparator === true
                                readonly property bool hasChildren: menuEntry && menuEntry.hasChildren === true
                                readonly property bool entryEnabled: menuEntry && menuEntry.enabled !== false
                                readonly property bool showLeadingColumn: root.menuHasLeadingColumn(menuWindow ? menuWindow.menuChildren : null, menuRepeater)
                                readonly property bool showSubmenuColumn: root.menuHasSubmenuColumn(menuWindow ? menuWindow.menuChildren : null, menuRepeater)

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: root.effectiveMenuHorizontalPadding
                                    anchors.rightMargin: root.effectiveMenuHorizontalPadding
                                    height: 1
                                    visible: entryRoot.separator
                                    color: Qt.rgba(Config.settingsBorder.r, Config.settingsBorder.g,
                                                   Config.settingsBorder.b, 0.62)
                                }

                                Item {
                                    id: entryContent
                                    x: root.effectiveMenuHorizontalPadding
                                    y: root.effectiveMenuVerticalPadding
                                    width: Math.max(0, parent.width - root.effectiveMenuHorizontalPadding * 2)
                                    height: root.menuEntryContentHeight
                                    visible: !entryRoot.separator

                                    Item {
                                        id: menuCheckIndicator
                                        x: entryRoot.showLeadingColumn ? 0 : -root.effectiveMenuHorizontalPadding
                                        width: entryRoot.showLeadingColumn ? 16 : root.effectiveMenuHorizontalPadding
                                        height: parent.height
                                        visible: root.menuEntryHasCheckIndicator(entryRoot.menuEntry)

                                        Text {
                                            anchors.centerIn: parent
                                            visible: entryRoot.menuEntry
                                                && entryRoot.menuEntry.buttonType === QsMenuButtonType.CheckBox
                                            text: entryRoot.menuEntry && entryRoot.menuEntry.checkState === Qt.Checked
                                                ? "✓" : (entryRoot.menuEntry && entryRoot.menuEntry.checkState === Qt.PartiallyChecked ? "−" : "")
                                            color: Config.accent
                                            font.family: root.effectiveMenuFont
                                            font.pixelSize: Math.min(root.effectiveMenuFontSize, Math.max(8, menuCheckIndicator.width))
                                            font.bold: true
                                        }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: Math.min(9, parent.width)
                                            height: Math.min(9, parent.width)
                                            radius: width / 2
                                            visible: entryRoot.menuEntry
                                                && entryRoot.menuEntry.buttonType === QsMenuButtonType.RadioButton
                                            color: entryRoot.menuEntry && entryRoot.menuEntry.checkState === Qt.Checked
                                                ? Config.accent : "transparent"
                                            border.width: parent.width >= 9 ? 1 : 0
                                            border.color: Config.accent
                                        }
                                    }

                                    Row {
                                        anchors.fill: parent
                                        // Add gaps only beside columns that are actually present.
                                        // A hidden leading column must not leave Row.spacing before
                                        // the label: that was the unexplained ~20px left inset.
                                        spacing: 0

                                        Item {
                                            width: entryRoot.showLeadingColumn ? 16 : 0
                                            height: parent.height

                                            Image {
                                                id: leadingIcon
                                                anchors.centerIn: parent
                                                width: 16
                                                height: 16
                                                visible: String(entryRoot.menuEntry && entryRoot.menuEntry.icon || "").length > 0
                                                    && (!entryRoot.menuEntry || entryRoot.menuEntry.buttonType === QsMenuButtonType.None)
                                                source: visible ? String(entryRoot.menuEntry.icon) : ""
                                                sourceSize.width: width
                                                sourceSize.height: height
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: true
                                                smooth: true
                                            }

                                        }

                                        Item {
                                            width: entryRoot.showLeadingColumn ? 5 : 0
                                            height: parent.height
                                        }

                                        Primitives.StyledText {
                                            width: Math.max(30, parent.width
                                                - (entryRoot.showLeadingColumn ? 21 : 0)
                                                - (entryRoot.showSubmenuColumn ? 17 : 0))
                                            height: parent.height
                                            styleId: "systemTrayMenuFont"
                                            verticalAlignment: Text.AlignVCenter
                                            // DBusMenu labels are untrusted presentation text, not rich text.
                                            // Keep markup-looking labels literal and prevent them from
                                            // changing the menu's visual structure.
                                            textFormat: Text.PlainText
                                            text: String(entryRoot.menuEntry ? entryRoot.menuEntry.text || "" : "")
                                            color: !entryRoot.entryEnabled ? Config.textDisabled
                                                : (entryRoot.hovered ? Config.accent : Config.text)
                                            font.family: root.effectiveMenuFont
                                            font.pixelSize: root.effectiveMenuFontSize
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }

                                        Item {
                                            width: entryRoot.showSubmenuColumn ? 5 : 0
                                            height: parent.height
                                        }

                                        Text {
                                            width: entryRoot.showSubmenuColumn ? 12 : 0
                                            height: parent.height
                                            visible: entryRoot.hasChildren
                                            text: "›"
                                            color: entryRoot.hovered ? Config.accent : Config.textMuted
                                            font.family: root.effectiveMenuFont
                                            font.pixelSize: root.effectiveMenuFontSize
                                            horizontalAlignment: Text.AlignRight
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !entryRoot.separator && entryRoot.entryEnabled
                                    hoverEnabled: true
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    acceptedButtons: Qt.LeftButton
                                    onEntered: {
                                        entryRoot.hovered = true
                                        root.hoverEntry(entryRoot.ancestorPath, entryRoot.menuEntry)
                                    }
                                    onExited: entryRoot.hovered = false
                                    onClicked: root.activateEntry(entryRoot.ancestorPath, entryRoot.menuEntry)
                                }

                                Loader {
                                    id: submenuLoader
                                    active: entryRoot.hasChildren
                                        && root.submenuIsOpen(entryRoot.ancestorPath, entryRoot.menuEntry)
                                    sourceComponent: menuSurfaceComponent
                                    onLoaded: {
                                        item.menuHandle = entryRoot.menuEntry
                                        item.anchorItem = entryRoot
                                        item.ancestorPath = (entryRoot.ancestorPath || []).concat([entryRoot.menuEntry])
                                        item.isRootMenu = false
                                        item.isOpen = true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

}
