import QtQuick
import org.kde.kirigami.primitives as Kirigami

// TaskManager's DecorationRole is a QIcon, not an image URL. Kirigami.Icon
// accepts QIcon/QImage/QPixmap variants through its source property. This
// component is loaded only in KDE Plasma sessions.
Item {
    id: root

    property var icon: null
    readonly property bool valid: iconItem.valid

    Kirigami.Icon {
        id: iconItem
        anchors.fill: parent
        source: root.icon
        roundToIconSize: false
    }
}
