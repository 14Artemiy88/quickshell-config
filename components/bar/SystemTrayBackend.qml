import QtQuick
import Quickshell.Services.SystemTray

// Quickshell owns StatusNotifierWatcher registration and DBusMenu transport.
// Loading this backend is the opt-in point that starts tracking tray items.
QtObject {
    id: root

    readonly property var model: SystemTray.items
    // ObjectModel.values is a reactive list view suitable for count/visibility
    // bindings, while the original ObjectModel remains the Repeater model.
    readonly property var items: SystemTray.items.values
    readonly property int count: SystemTray.items.values.length
}
