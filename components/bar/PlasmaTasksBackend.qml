import QtQuick
import org.kde.taskmanager as TaskManager
import "../../js/bar/BarModel.js" as BarModel
import "../../js/bar/BarSettings.js" as BarSettings
import "../.."

// KDE Plasma's task model reads KWin's restricted window-management protocol.
// This component is loaded only in a KDE session; other compositors continue
// using Quickshell's ToplevelManager backend in Bar.qml. The model is global
// across screens and includes minimized tasks for the Bar's app-presence view.
Item {
    id: root

    property int revision: 0
    readonly property var barOptions: BarSettings.normalize(Settings.barSettings)

    // The revision dependency makes model data changes visible to Bar.qml even
    // though the task manager is a QAbstractItemModel rather than a JS array.
    readonly property var applications: {
        var currentRevision = revision
        return root.collectApplications()
    }

    readonly property int roleAppId: TaskManager.AbstractTasksModel.AppId
    readonly property int roleAppName: TaskManager.AbstractTasksModel.AppName
    readonly property int roleLauncherUrl: TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon
    readonly property int roleIsWindow: TaskManager.AbstractTasksModel.IsWindow
    readonly property int roleIsGroupParent: TaskManager.AbstractTasksModel.IsGroupParent
    readonly property int roleIsActive: TaskManager.AbstractTasksModel.IsActive

    function taskData(index, role) {
        try {
            return tasksModel.data(index, role)
        } catch (error) {
            return null
        }
    }

    function collectApplications() {
        var groups = []
        var rows = Number(tasksModel.count) || 0
        for (var row = 0; row < rows; ++row) {
            var index = tasksModel.index(row, 0)
            if (!index || index.valid === false) continue

            var isGroupParent = taskData(index, roleIsGroupParent) === true
            var isWindow = taskData(index, roleIsWindow) === true
            if (!isGroupParent && !isWindow) continue

            var appId = taskData(index, roleAppId)
            var launcherUrl = taskData(index, roleLauncherUrl)
            var appName = taskData(index, roleAppName)
            var childCount = isGroupParent ? Number(tasksModel.rowCount(index)) : 1
            var active = taskData(index, roleIsActive) === true

            // Group parents aggregate their child windows. Read child activation
            // explicitly because not every TaskManager version mirrors it onto
            // the parent row.
            if (isGroupParent && childCount > 0) {
                for (var childRow = 0; childRow < childCount; ++childRow) {
                    var childIndex = tasksModel.index(childRow, 0, index)
                    if (!childIndex || childIndex.valid === false) continue
                    active = active || taskData(childIndex, roleIsActive) === true
                    if (!appId) appId = taskData(childIndex, roleAppId)
                    if (!launcherUrl) launcherUrl = taskData(childIndex, roleLauncherUrl)
                    if (!appName) appName = taskData(childIndex, roleAppName)
                }
            }

            groups.push({
                appId: String(appId || ""),
                launcherUrl: String(launcherUrl || ""),
                appName: String(appName || ""),
                isGroupParent: isGroupParent,
                isWindow: isWindow,
                childCount: childCount,
                active: active
            })
        }
        return BarModel.runningApplicationsFromPlasmaGroups(groups, barOptions.groupApplications !== false)
    }

    function rebuild() {
        revision += 1
    }

    TaskManager.TasksModel {
        id: tasksModel
        groupMode: root.barOptions.groupApplications !== false
            ? TaskManager.TasksModel.GroupApplications : TaskManager.TasksModel.GroupDisabled
        // A flat root list of application groups is easier to consume than a
        // per-window tree, while preserving the group's child count and active state.
        groupInline: false
        groupingWindowTasksThreshold: -1
        // Application positions must not jump when focus changes. Alphabetic
        // ordering is stable across activation, minimize, and restore events.
        sortMode: TaskManager.TasksModel.SortAlpha
        launcherList: []
        // The single Bar represents the desktop-wide running-app set rather
        // than a per-monitor task switcher. Include minimized windows unless
        // the user explicitly disables their visibility in Bar settings.
        filterByScreen: false
        filterMinimized: root.barOptions.showMinimized === false
        // On WaylandTasksModel IsHidden aliases the minimized state, so both
        // filters must follow the same preference to keep their behavior aligned.
        filterHidden: root.barOptions.showMinimized === false
    }

    Connections {
        target: tasksModel
        ignoreUnknownSignals: true
        function onCountChanged() { root.rebuild() }
        function onDataChanged() { root.rebuild() }
        function onRowsInserted() { root.rebuild() }
        function onRowsRemoved() { root.rebuild() }
        function onRowsMoved() { root.rebuild() }
        function onLayoutChanged() { root.rebuild() }
        function onModelReset() { root.rebuild() }
    }

    Component.onCompleted: rebuild()
}
