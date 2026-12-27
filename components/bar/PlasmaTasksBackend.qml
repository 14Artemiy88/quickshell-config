import QtQuick
import Quickshell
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
    // KDE returns a fully resolved QIcon through the same DecorationRole used
    // by its own Task Manager, including window-provided icons.
    readonly property int roleDecoration: Qt.DecorationRole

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
            var taskTitle = String(taskData(index, 0) || "")
            var activeTitle = ""
            var childCount = isGroupParent ? Number(tasksModel.rowCount(index)) : 1
            var active = taskData(index, roleIsActive) === true
            var taskIcon = taskData(index, roleDecoration)

            // Group parents aggregate their child windows. Read child activation
            // explicitly because not every TaskManager version mirrors it onto
            // the parent row.
            if (isGroupParent && childCount > 0) {
                for (var childRow = 0; childRow < childCount; ++childRow) {
                    var childIndex = tasksModel.index(childRow, 0, index)
                    if (!childIndex || childIndex.valid === false) continue
                    var childActive = taskData(childIndex, roleIsActive) === true
                    var childIcon = taskData(childIndex, roleDecoration)
                    if (childActive && childIcon !== null && childIcon !== undefined) taskIcon = childIcon
                    else if ((taskIcon === null || taskIcon === undefined) && childIcon !== null && childIcon !== undefined) taskIcon = childIcon
                    active = active || childActive
                    if (childActive) activeTitle = String(taskData(childIndex, 0) || activeTitle)
                    if (!appId) appId = taskData(childIndex, roleAppId)
                    if (!launcherUrl) launcherUrl = taskData(childIndex, roleLauncherUrl)
                    if (!appName) appName = taskData(childIndex, roleAppName)
                }
                if (activeTitle) taskTitle = activeTitle
            }

            groups.push({
                appId: String(appId || ""),
                launcherUrl: String(launcherUrl || ""),
                appName: String(appName || ""),
                isGroupParent: isGroupParent,
                isWindow: isWindow,
                childCount: childCount,
                active: active,
                taskRow: row,
                taskTitle: taskTitle,
                taskIcon: taskIcon
            })
        }
        return BarModel.runningApplicationsFromPlasmaGroups(groups, barOptions.groupApplications !== false)
    }

    function taskRowMatches(index, appId, launcherUrl, grouped) {
        if (!index || index.valid === false) return false
        var isGroupParent = taskData(index, roleIsGroupParent) === true
        var isWindow = taskData(index, roleIsWindow) === true
        if (grouped ? !isGroupParent : !isWindow) return false

        var actualId = String(taskData(index, roleAppId) || "").trim().toLowerCase()
        var wantedId = String(appId || "").trim().toLowerCase()
        if (actualId && wantedId && actualId === wantedId) return true

        var actualLauncher = BarModel.plasmaLauncherDesktopId(taskData(index, roleLauncherUrl))
        var wantedLauncher = BarModel.plasmaLauncherDesktopId(launcherUrl)
        return Boolean(actualLauncher && wantedLauncher && actualLauncher.toLowerCase() === wantedLauncher.toLowerCase())
    }

    function taskTitleMatchScore(actualValue, expectedValue) {
        var actual = String(actualValue || "").trim().toLowerCase()
        var expected = String(expectedValue || "").trim().toLowerCase()
        if (!actual || !expected) return 0
        if (actual === expected) return 2
        return actual.indexOf(expected) === 0 ? 1 : 0
    }

    function resolveTaskIndex(taskRow, appId, launcherUrl, taskTitle) {
        var grouped = root.barOptions.groupApplications !== false
        var count = Number(tasksModel.count) || 0
        var firstMatch = null
        var titleMatch = null
        var titleMatchScore = 0

        // Resolve against the live model before using a stored row. Rows can
        // shift after a window opens/closes between a delegate update and click.
        for (var row = 0; row < count; ++row) {
            var candidate = tasksModel.index(row, 0)
            if (!root.taskRowMatches(candidate, appId, launcherUrl, grouped)) continue
            if (!firstMatch) firstMatch = candidate
            if (!grouped) {
                var score = taskTitleMatchScore(taskData(candidate, 0), taskTitle)
                if (score > titleMatchScore) {
                    titleMatch = candidate
                    titleMatchScore = score
                }
            }
        }
        if (titleMatch) return titleMatch

        var preferredRow = Number(taskRow)
        if (Number.isInteger(preferredRow) && preferredRow >= 0 && preferredRow < count) {
            var preferred = tasksModel.index(preferredRow, 0)
            if (root.taskRowMatches(preferred, appId, launcherUrl, grouped)) return preferred
        }
        return firstMatch
    }

    function requestKWinActivation(appId, launcherUrl, taskTitle) {
        if (!String(appId || "").trim()) return false
        try {
            Quickshell.execDetached([
                "bash",
                Quickshell.shellDir + "/scripts/bar/activate_plasma_window.sh",
                String(appId || ""),
                String(launcherUrl || ""),
                String(taskTitle || "")
            ])
            if (!root.activationFallbackWarningShown) {
                root.activationFallbackWarningShown = true
                console.info("Bar: using KWin scripting fallback for Plasma task activation")
            }
            return true
        } catch (error) {
            console.warn("Bar: could not request KWin window activation: " + error)
            return false
        }
    }

    function activateApplication(taskRow, appId, launcherUrl, taskTitle) {
        var index = root.resolveTaskIndex(taskRow, appId, launcherUrl, taskTitle)

        // Some Plasma 6.6 TaskManager QML exports expose this model as read-only
        // even though the C++ API has requestActivate(). Prefer it when invokable;
        // otherwise use KWin's own scripting API to activate the existing window.
        if (typeof tasksModel.requestActivate !== "function" || !index)
            return root.requestKWinActivation(appId, launcherUrl, taskTitle)

        try {
            tasksModel.requestActivate(index)
            return true
        } catch (error) {
            console.warn("Bar: TaskManager activation request failed; trying KWin: " + error)
            return root.requestKWinActivation(appId, launcherUrl, taskTitle)
        }
    }

    property bool activationFallbackWarningShown: false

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
        // KWin tracks the active virtual desktop internally and updates this
        // filter when the user switches desktops. Keep it opt-in to preserve
        // the established desktop-wide task list for existing profiles.
        filterByCurrentVirtualDesktop: root.barOptions.currentDesktopOnly === true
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
