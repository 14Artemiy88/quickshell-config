import QtQuick
import QtQuick.Controls
import Quickshell
import "../../.."
import "../primitives"
import "../../../js/NotificationsGeometry.js" as NotificationsGeometry
import "../../../js/dashboard/DashboardCards.js" as DashboardCards
import "../../../js/power/PowerWindowActions.js" as PowerWindowActions

Item {
    id: modulesSection

    property var host: null
    property var settings: Settings

    function resetScroll() {
        modulesFlick.contentY = 0
    }

    function launcherTargetScreen() {
        var wanted = String((settings.moduleMonitors || {}).launcher || Config.monitorName || "").trim().toLowerCase()
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var screen = Quickshell.screens[i]
            if (!screen) continue
            if (wanted && (String(screen.name || "").trim().toLowerCase() === wanted
                    || String(screen.model || "").trim().toLowerCase() === wanted
                    || String(screen).trim().toLowerCase() === wanted))
                return screen
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    function launcherDefaultCoordinate(index) {
        var screen = launcherTargetScreen()
        var available = screen ? Number(index === 0 ? screen.width : screen.height) : (index === 0 ? 1920 : 1080)
        var size = Number(index === 0 ? Config.launcherWidth : Config.launcherHeight)
        return Math.max(0, Math.round((available - size) / 2))
    }

    function launcherCoordinate(index) {
        var geometry = settings.geometry || {}
        var g = geometry.launcher || [-999999, -999999, Config.launcherWidth, Config.launcherHeight]
        var value = Number(g[index])
        if (index < 2 && (!isFinite(value) || value < -10000))
            return launcherDefaultCoordinate(index)
        return isFinite(value) ? value : 0
    }


    // Column headers already identify ordinary geometry fields. Only retain
    // hover text when a special module-specific behavior needs explanation.
    function geometryTooltip(moduleName, index) {
        if (moduleName === "notifications" && index === 1)
            return "Y — отступ от " + (Config.notificationsVerticalAnchor === "bottom" ? "нижнего" : "верхнего") + " края"
        if (moduleName === "notifications" && index === 2) return "Ширина окна уведомлений (280–600)"
        if (moduleName === "notifications" && index === 3) return "Максимальная высота окна; 0 — автоматически по содержимому"
        if (moduleName === "dashboard" && index === 0) return "X — отступ слева; по умолчанию панель справа"
        if (moduleName === "dashboard" && index === 1) return "Y — отступ сверху; по умолчанию по центру"
        if (moduleName === "dashboard" && index === 2) return "Ширина панели Dashboard"
        if (moduleName === "dashboard" && index === 3) return "Высота панели; 0 — автоматически"
        if (moduleName === "powerWindow" && index === 0) return "X — положение окна питания от левого края выбранного экрана"
        if (moduleName === "powerWindow" && index === 1) return "Y — положение окна питания от верхнего края выбранного экрана"
        if (moduleName === "powerWindow" && index === 2) return "Ширина окна питания"
        if (moduleName === "powerWindow" && index === 3) return "Высота окна питания; 0 — автоматически по числу действий"
        if (moduleName === "bar" && index === 0) return "X — положение панели от левого края выбранного экрана; по умолчанию справа"
        if (moduleName === "bar" && index === 1) return "Y — положение панели от верхнего края выбранного экрана"
        if (moduleName === "bar" && index === 2) return barIsVertical()
            ? "Максимальная длина вертикальной капсулы; 0 — автоматически по содержимому"
            : "Максимальная ширина горизонтальной капсулы; 0 — автоматически по содержимому"
        if (moduleName === "bar" && index === 3) return barIsVertical()
            ? "Точная ширина (толщина) вертикальной капсулы Bar; 0 — автоматически по содержимому"
            : "Высота горизонтальной капсулы Bar; 0 — автоматически по содержимому"
        return ""
    }

    function dashboardTargetScreen() {
        var wanted = String((settings.moduleMonitors || {}).dashboard || Config.monitorName || "").trim().toLowerCase()
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var screen = Quickshell.screens[i]
            if (!screen) continue
            if (wanted && (String(screen.name || "").trim().toLowerCase() === wanted
                    || String(screen.model || "").trim().toLowerCase() === wanted
                    || String(screen).trim().toLowerCase() === wanted))
                return screen
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    function dashboardGeometryValue(index) {
        var geometry = settings.geometry || ({})
        var a = geometry.dashboard || [-999999, -999999, 560, 0]
        var screen = dashboardTargetScreen()
        var screenWidth = screen ? Number(screen.width) : 1920
        var screenHeight = screen ? Number(screen.height) : 1080
        var width = Math.max(1, Math.min(Math.max(1, screenWidth - 32),
            Number(a[2]) > 0 ? Number(a[2]) : DashboardCards.drawerWidthForScreenWidth(screenWidth)))
        var height = Number(a[3]) > 0 ? Math.max(280, Math.min(screenHeight - 32, Number(a[3]))) : 0
        if (index === 0) return Number(a[0]) > -10000 ? Number(a[0]) : Math.max(16, screenWidth - width - 16)
        if (index === 1) return Number(a[1]) > -10000 ? Number(a[1]) : (height > 0 ? Math.max(0, (screenHeight - height) / 2) : Math.max(16, (screenHeight - 600) / 2))
        if (index === 2) return Math.round(width)
        return Math.round(height)
    }

    function writeDashboardGeometry(index, value) {
        var next = Number(value)
        if (!isFinite(next)) return
        var current = dashboardGeometryValue(index)
        var geometry = Object.assign({}, settings.geometry || ({}))
        var a = (geometry.dashboard || [-999999, -999999, 560, 0]).slice()
        if (index < 2) {
            next = Math.round(next)
            if (next === current) return
            a[index] = next
        } else if (index === 2) {
            next = Math.max(320, Math.min(1600, Math.round(next / 10) * 10))
            if (next === current) return
            a[2] = next
        } else {
            next = Math.max(0, Math.min(10000, Math.round(next)))
            if (next === current) return
            a[3] = next
        }
        geometry.dashboard = a
        settings.geometry = geometry
        settings.save()
    }

    function powerWindowTargetScreen() {
        var wanted = String((settings.moduleMonitors || {}).powerWindow || Config.monitorName || "").trim().toLowerCase()
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var screen = Quickshell.screens[i]
            if (!screen) continue
            if (wanted && (String(screen.name || "").trim().toLowerCase() === wanted
                    || String(screen.model || "").trim().toLowerCase() === wanted
                    || String(screen).trim().toLowerCase() === wanted))
                return screen
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    function barIsVertical() {
        var options = settings && settings.barSettings && typeof settings.barSettings === "object"
            ? settings.barSettings : ({})
        return String(options.orientation || "horizontal").toLowerCase() === "vertical"
    }

    function barTargetScreen() {
        var wanted = String((settings.moduleMonitors || {}).bar || Config.monitorName || "").trim().toLowerCase()
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var screen = Quickshell.screens[i]
            if (!screen) continue
            if (wanted && (String(screen.name || "").trim().toLowerCase() === wanted
                    || String(screen.model || "").trim().toLowerCase() === wanted
                    || String(screen).trim().toLowerCase() === wanted))
                return screen
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    function barGeometryValue(index) {
        var geometry = settings.geometry || ({})
        var a = geometry.bar || [-999999, 4, 0, 34]
        var runtime = Array.isArray(settings.barRuntimeGeometry) ? settings.barRuntimeGeometry : [0, 4, 360, 34]
        var screen = barTargetScreen()
        var screenWidth = screen ? Number(screen.width) : 1920
        var screenHeight = screen ? Number(screen.height) : 1080
        if (!isFinite(screenWidth) || screenWidth <= 0) screenWidth = 1920
        if (!isFinite(screenHeight) || screenHeight <= 0) screenHeight = 1080
        if (index === 0) {
            var runtimeX = Number(runtime[0])
            var runtimeWidth = Number(runtime[2])
            var fallbackX = screenWidth - (isFinite(runtimeWidth) && runtimeWidth > 0 ? runtimeWidth : 360) - 8
            return Number(a[0]) > -10000 ? Number(a[0]) : Math.max(0, isFinite(runtimeX) ? runtimeX : fallbackX)
        }
        if (index === 1) {
            var runtimeY = Number(runtime[1])
            return Number(a[1]) > -10000 ? Number(a[1]) : (isFinite(runtimeY) ? runtimeY : 4)
        }
        if (index === 2) {
            var width = Number(a[2])
            var mainAxisLength = barIsVertical() ? screenHeight : screenWidth
            return isFinite(width) && width > 0 ? Math.round(Math.min(mainAxisLength, width)) : 0
        }
        var height = Number(a[3])
        // Zero means content-sized Bar thickness; only missing/invalid values
        // fall back to the legacy 34px default.
        return isFinite(height) && height >= 0 ? Math.min(100, Math.round(height)) : 34
    }

    function writeBarGeometry(index, value) {
        var next = Number(value)
        if (!isFinite(next)) return
        var current = barGeometryValue(index)
        var geometry = Object.assign({}, settings.geometry || ({}))
        var a = (geometry.bar || [-999999, 4, 0, 34]).slice()
        if (index < 2) {
            next = Math.round(next)
            if (next === Math.round(current)) return
        } else if (index === 2) {
            var screen = barTargetScreen()
            var screenLength = screen ? Number(barIsVertical() ? screen.height : screen.width) : (barIsVertical() ? 1080 : 1920)
            if (!isFinite(screenLength) || screenLength <= 0) screenLength = barIsVertical() ? 1080 : 1920
            next = Math.max(0, Math.min(Math.round(screenLength), Math.round(next)))
            if (next === Math.round(current)) return
        } else {
            // Allow zero to select automatic, content-driven thickness.
            next = Math.max(0, Math.min(100, Math.round(next)))
            if (next === Math.round(current)) return
        }
        a[index] = next
        geometry.bar = a
        settings.geometry = geometry
        settings.save()
    }

    function powerWindowAutoHeight() {
        var count = PowerWindowActions.normalizeEnabledActions(Config.powerWindowEnabledActions).length
        return PowerWindowActions.panelHeight(count, false)
    }

    function powerWindowGeometryValue(index) {
        var geometry = settings.geometry || ({})
        var a = geometry.powerWindow || [-999999, -999999, 560, 0]
        var screen = powerWindowTargetScreen()
        var screenWidth = screen ? Number(screen.width) : 1920
        var screenHeight = screen ? Number(screen.height) : 1080
        if (!isFinite(screenWidth) || screenWidth <= 0) screenWidth = 1920
        if (!isFinite(screenHeight) || screenHeight <= 0) screenHeight = 1080
        var width = Math.max(320, Math.min(1000, Number(a[2]) > 0 ? Number(a[2]) : 560))
        var configuredHeight = Number(a[3])
        var hasConfiguredHeight = isFinite(configuredHeight) && configuredHeight > 0
        var height = hasConfiguredHeight
            ? Math.max(240, Math.min(1200, configuredHeight)) : powerWindowAutoHeight()
        if (index === 0)
            return Number(a[0]) > -10000 ? Number(a[0]) : Math.max(0, Math.round((screenWidth - width) / 2))
        if (index === 1)
            return Number(a[1]) > -10000 ? Number(a[1]) : Math.max(0, Math.round((screenHeight - height) / 2))
        if (index === 2) return Math.round(width)
        // Match other auto-sized surfaces: zero is the explicit automatic-height value.
        return hasConfiguredHeight ? Math.round(height) : 0
    }

    function writePowerWindowGeometry(index, value) {
        var next = Number(value)
        if (!isFinite(next)) return
        var current = powerWindowGeometryValue(index)
        var geometry = Object.assign({}, settings.geometry || ({}))
        var a = (geometry.powerWindow || [-999999, -999999, 560, 0]).slice()
        if (index < 2) {
            if (Math.round(next) === Math.round(current)) return
            if (!isFinite(Number(a[0])) || Number(a[0]) < -10000) a[0] = powerWindowGeometryValue(0)
            if (!isFinite(Number(a[1])) || Number(a[1]) < -10000) a[1] = powerWindowGeometryValue(1)
            a[index] = Math.round(next)
        } else if (index === 2) {
            next = Math.max(320, Math.min(1000, Math.round(next)))
            if (next === current) return
            a[2] = next
        } else {
            next = Math.max(0, Math.min(1200, Math.round(next)))
            if (next > 0) next = Math.max(240, next)
            if (next === current && (next === 0 ? !(Number(a[3]) > 0) : Number(a[3]) > 0)) return
            a[3] = next
        }
        geometry.powerWindow = a
        settings.geometry = geometry
        settings.save()
    }

    function notificationsTargetScreen() {
        var wanted = String((settings.moduleMonitors || {}).notifications || Config.monitorName || "").trim().toLowerCase()
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var screen = Quickshell.screens[i]
            if (!screen) continue
            if (wanted && (String(screen.name || "").trim().toLowerCase() === wanted
                    || String(screen.model || "").trim().toLowerCase() === wanted
                    || String(screen).trim().toLowerCase() === wanted))
                return screen
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    function notificationsCoordinate(index) {
        var geometry = settings.geometry || {}
        var a = geometry.notifications || [-999999, 16, Config.notificationsCardWidth, 0]
        var screen = notificationsTargetScreen()
        return NotificationsGeometry.resolvedCoordinate(a, index, screen ? screen.width : 1920, Config.notificationsCardWidth, 16)
    }

    function notificationsGeometryValue(index) {
        var geometry = settings.geometry || {}
        var a = geometry.notifications || [-999999, 16, Config.notificationsCardWidth, 0]
        if (index === 2)
            return Math.max(280, Math.min(600, Number(Config.notificationsCardWidth) || Number(a[2]) || 380))
        if (index === 3) {
            var height = Number(a[3])
            return isFinite(height) && height > 0 ? Math.min(10000, Math.round(height)) : 0
        }
        return notificationsCoordinate(index)
    }

    function writeNotificationsGeometry(index, value) {
        var next = Number(value)
        if (!isFinite(next)) return
        var geometry = Object.assign({}, settings.geometry || {})
        var a = NotificationsGeometry.normalizeGeometry(
            geometry.notifications || [-999999, 16, Config.notificationsCardWidth, 0],
            Config.notificationsCardWidth
        )

        if (index < 2) {
            next = Math.round(next)
            if (next === notificationsCoordinate(index)) return
            a[0] = notificationsCoordinate(0)
            a[1] = notificationsCoordinate(1)
            a[index] = next
        } else if (index === 2) {
            next = Math.max(280, Math.min(600, Math.round(next / 10) * 10))
            if (next === Number(Config.notificationsCardWidth)) return
            a[2] = next
            Config.notificationsCardWidth = next
        } else {
            next = Math.max(0, Math.min(10000, Math.round(next)))
            if (next === notificationsGeometryValue(3)) return
            a[3] = next
        }

        geometry.notifications = a
        settings.geometry = geometry
        settings.save()
    }

    function writeNotificationsCoordinate(index, value) {
        writeNotificationsGeometry(index, value)
    }

    function writeLauncherCoordinate(index, value) {
        // A focus/blur without an edit should preserve the responsive auto-center default.
        if (Math.round(Number(value) || 0) === Math.round(launcherCoordinate(index)))
            return
        var geometry = Object.assign({}, settings.geometry || {})
        var a = (geometry.launcher || [-999999, -999999, Config.launcherWidth, Config.launcherHeight]).slice()
        if (!isFinite(Number(a[0])) || Number(a[0]) < -10000) a[0] = launcherDefaultCoordinate(0)
        if (!isFinite(Number(a[1])) || Number(a[1]) < -10000) a[1] = launcherDefaultCoordinate(1)
        a[index] = Math.round(Number(value) || 0)
        a[2] = Config.launcherWidth
        a[3] = Config.launcherHeight
        geometry.launcher = a
        settings.geometry = geometry
        settings.save()
    }
    visible: host && host.currentPageId === "modules"
    width: parent ? parent.width : 0
    height: visible ? parent.height - y : 0

    Flickable {
        id: modulesFlick
        visible: host.currentPageId === "modules"
        width: parent.width
        height: parent.height - y
        contentWidth: Math.max(width, modulesColumn.width)
        contentHeight: modulesColumn.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        MouseArea {
            anchors.fill: parent
            z: -1
            acceptedButtons: Qt.LeftButton
            onClicked: host.clearSettingsFocus()
        }
        ScrollBar.vertical: SettingsScrollBar { visible: modulesFlick.contentHeight > modulesFlick.height + 1 }

        Column {
            id: modulesColumn
            width: modulesFlick.width - 12
            spacing: 10

            SettingsPageHeading {
                width: parent.width
                host: modulesSection.host
                saveScope: "modules"
                showResetButton: true
                resetTooltip: "Сбросить модули"
                onResetRequested: modulesSection.settings.resetModules()
            }

            Row {
                visible: host && host.currentPageSubTabs.length > 0
                width: parent.width
                height: 34
                spacing: 5

                Repeater {
                    model: host ? host.currentPageSubTabs : []

                    delegate: SettingsSubTab {
                        width: host && host.currentPageSubTabs.length > 0
                            ? (parent.width - (host.currentPageSubTabs.length - 1) * 5) / host.currentPageSubTabs.length
                            : parent.width
                        selected: host && host.currentPageSubTabIndex === index
                        persistentSelectionHighlight: true
                        modified: host && host.settingsSubTabHasChanges("modules", index)
                        settingsSearchMatched: host && host.settingsSearchSubTabHasMatches("modules", index)
                        settingsSearchMatchHint: host ? host.settingsSearchSubTabMatchHint("modules", index) : ""
                        settingsSearchMatchCount: host ? host.settingsSearchSubTabMatchCount("modules", index) : 0
                        text: modelData
                        onClicked: {
                            if (!host) return
                            host.currentPageSubTabIndex = index
                            modulesSection.resetScroll()
                        }
                    }
                }
            }

    SettingsGroup {
        visible: host && host.currentPageId === "modules" && host.currentPageSubTabIndex === 0
        width: parent.width
        // The Modules page is a compact control table, not a framed settings card.
        // Keep the same content inset while removing the outer outline.
        showFrame: false
        padding: 8
        contentSpacing: 6
        settingsSearchSubTabIndex: 0

                    
                    Row {
                        width: parent.width
                        height: 18
                        spacing: 6

                        Item { width: 96; height: 18 }

                        Repeater {
                            model: ["X", "Y", "Width", "Height"]
                            delegate: Text {
                                width: 48
                                height: 18
                                text: modelData
                                color: Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.settingsUiSize(10)
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        Text { width: 30; height: 18; text: "Рамка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(9); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        Text { width: 30; height: 18; text: "Фон"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(9); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        Text { width: 30; height: 18; text: "Блюр"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(9); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    }

                    Repeater {
                        model: settings.moduleNames

                        delegate: Row {
                            id: moduleRow
                            width: parent.width
                            height: 30
                            spacing: 6
                            property string moduleName: modelData
                            // Keep the enable toggle usable, but visually mute every
                            // setting that only affects a disabled module.
                            property bool moduleEnabled: settings[moduleName] !== false

                            SettingsCheckBox {
                                id: enabledBox
                                width: 96
                                height: 30
                                text: settings.moduleLabels[moduleRow.moduleName]
                                checked: settings[moduleRow.moduleName]
                                opacity: moduleRow.moduleEnabled ? 1 : 0.76
                                onToggled: {
                                    settings[moduleRow.moduleName] = checked
                                    settings.save()
                                }
                            }

                            Repeater {
                                model: ["X", "Y", "Width", "Height"]

                                delegate: SettingsNumberField {
                                    id: geometryField
                                    width: 48
                                    height: 30
                                    opacity: moduleRow.moduleEnabled ? 1 : 0.42
                                    value: moduleRow.moduleName === "notifications"
                                        ? modulesSection.notificationsGeometryValue(index)
                                        : (moduleRow.moduleName === "dashboard"
                                            ? modulesSection.dashboardGeometryValue(index)
                                            : (moduleRow.moduleName === "powerWindow"
                                                ? modulesSection.powerWindowGeometryValue(index)
                                                : Number(settings.geometry[moduleRow.moduleName][index])))
                                    minimum: moduleRow.moduleName === "notifications"
                                        ? (index === 2 ? 280 : (index === 3 ? 0 : -10000))
                                        : (moduleRow.moduleName === "dashboard"
                                            ? (index === 2 ? 320 : (index === 3 ? 0 : -10000))
                                            : (moduleRow.moduleName === "powerWindow"
                                                ? (index === 2 ? 320 : (index === 3 ? 0 : -10000))
                                                : (index >= 2 ? 1 : -Infinity)))
                                    maximum: moduleRow.moduleName === "notifications"
                                        ? (index === 2 ? 600 : (index === 3 ? 10000 : 10000))
                                        : (moduleRow.moduleName === "dashboard"
                                            ? (index >= 2 ? 1600 : 10000)
                                            : (moduleRow.moduleName === "powerWindow"
                                                ? (index === 2 ? 1000 : (index === 3 ? 1200 : 10000))
                                                : Infinity))
                                    step: 1
                                    wheelStep: 1
                                    compact: true
                                    fieldWidth: 48
                                    fieldFontSize: 10
                                    settingsSearchId: "module." + moduleRow.moduleName + ".geometry." + ["x", "y", "width", "height"][index]
                                    settingsSearchLabel: (settings.moduleLabels[moduleRow.moduleName] || moduleRow.moduleName) + " · " + ["X", "Y", "Ширина", "Высота"][index]
                                    settingsSearchKeywords: "координаты положение расположение геометрия экран"
                                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                                    valueWriter: function(n) {
                                        if (moduleRow.moduleName === "notifications") {
                                            modulesSection.writeNotificationsGeometry(index, n)
                                            return
                                        }
                                        if (moduleRow.moduleName === "dashboard") {
                                            modulesSection.writeDashboardGeometry(index, n)
                                            return
                                        }
                                        if (moduleRow.moduleName === "powerWindow") {
                                            modulesSection.writePowerWindowGeometry(index, n)
                                            return
                                        }
                                        var g = Object.assign({}, settings.geometry)
                                        var a = (g[moduleRow.moduleName] || [0, 0, 100, 100]).slice()
                                        a[index] = n
                                        g[moduleRow.moduleName] = a
                                        settings.geometry = g
                                        settings.save()
                                    }
                                    SettingsToolTip {
                                        parent: geometryField
                                        visible: modulesSection.geometryTooltip(moduleRow.moduleName, index).length > 0
                                            && geometryField.pointerHovered
                                        text: modulesSection.geometryTooltip(moduleRow.moduleName, index)
                                        delay: 500
                                    }
                                }
                            }

                            SettingsCheckBox {
                                id: frameBox
                                width: 30
                                height: 30
                                text: ""
                                indicatorOnly: true
                                opacity: moduleRow.moduleEnabled ? 1 : 0.42
                                settingsSearchId: "module." + moduleRow.moduleName + ".frame"
                                settingsSearchLabel: "Рамка " + (settings.moduleLabels[moduleRow.moduleName] || moduleRow.moduleName)
                                settingsSearchKeywords: "обводка граница оформление"
                                checked: settings.moduleFrames[moduleRow.moduleName] !== false
                                onToggled: {
                                    var values = Object.assign({}, settings.moduleFrames)
                                    values[moduleRow.moduleName] = checked
                                    settings.moduleFrames = values
                                    settings.save()
                                }
                            }

                            SettingsCheckBox {
                                id: backgroundBox
                                width: 30
                                height: 30
                                text: ""
                                indicatorOnly: true
                                opacity: moduleRow.moduleEnabled ? 1 : 0.42
                                settingsSearchId: "module." + moduleRow.moduleName + ".background"
                                settingsSearchLabel: "Фон " + (settings.moduleLabels[moduleRow.moduleName] || moduleRow.moduleName)
                                settingsSearchKeywords: "подложка задний цвет"
                                checked: settings.moduleBackgrounds[moduleRow.moduleName] !== false
                                onToggled: {
                                    var values = Object.assign({}, settings.moduleBackgrounds)
                                    values[moduleRow.moduleName] = checked
                                    settings.moduleBackgrounds = values
                                    settings.save()
                                }
                            }

                            SettingsCheckBox {
                                id: moduleBlurBox
                                width: 30
                                height: 30
                                text: ""
                                indicatorOnly: true
                                opacity: moduleRow.moduleEnabled ? 1 : 0.42
                                settingsSearchId: "module." + moduleRow.moduleName + ".blur"
                                settingsSearchLabel: "Блюр " + (settings.moduleLabels[moduleRow.moduleName] || moduleRow.moduleName)
                                settingsSearchKeywords: "размытие прозрачность"
                                checked: settings.moduleBlurEnabled[moduleRow.moduleName] === true
                                onToggled: settings.setModuleBlurEnabled(moduleRow.moduleName, checked)
                            }

                            SettingsSaveButton {
                                opacity: moduleRow.moduleEnabled ? 1 : 0.42
                                actionAvailable: host && host.profileController.canSaveScope("moduleRow", moduleRow.moduleName)
                                tooltip: "Сохранить параметры строки: " + (settings.moduleLabels[moduleRow.moduleName] || moduleRow.moduleName)
                                onClicked: host.profileController.saveScope("moduleRow", moduleRow.moduleName)
                            }
                            SettingsResetButton {
                                width: 30
                                height: 30
                                opacity: moduleRow.moduleEnabled ? 1 : 0.42
                                enabled: host && host.profileController.hasActiveProfile
                                actionAvailable: host.profileController.canResetScope("moduleRow", moduleRow.moduleName)
                                tooltip: "Сбросить параметры строки модуля"
                                onClicked: settings.resetModuleRow(moduleRow.moduleName)
                            }
                        }
                    }

                    // Launcher remains a separate, non-repeater row because its size and
                    // appearance have dedicated controls. Its position participates in
                    // the shared Smart Editing workflow alongside Dashboard and widgets.
                    Row {
                        id: launcherModuleRow
                        width: parent.width
                        height: 30
                        spacing: 6
                        property bool moduleEnabled: Config.launcherEnabled !== false

                        SettingsCheckBox {
                            id: launcherEnabledBox
                            width: 96
                            height: 30
                            text: "Лаунчер"
                            checked: Config.launcherEnabled
                            opacity: launcherModuleRow.moduleEnabled ? 1 : 0.76
                            onToggled: {
                                Config.launcherEnabled = checked
                                settings.save()
                            }
                            Connections {
                                target: Config
                                function onLauncherEnabledChanged() {
                                    launcherEnabledBox.checked = Config.launcherEnabled
                                }
                            }
                        }

                        Repeater {
                            model: ["X", "Y"]
                            delegate: SettingsNumberField {
                                id: launcherCoordinateField
                                width: 48
                                height: 30
                                opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42
                                compact: true
                                fieldWidth: 48
                                fieldFontSize: 10
                                value: modulesSection.launcherCoordinate(index)
                                minimum: -10000
                                maximum: 10000
                                step: 1
                                wheelStep: 1
                                inputMethodHints: Qt.ImhFormattedNumbersOnly
                                settingsSearchId: "module.launcher.geometry." + ["x", "y"][index]
                                settingsSearchLabel: "Лаунчер · " + ["X", "Y"][index]
                                settingsSearchKeywords: "координаты положение расположение геометрия экран"
                                valueWriter: function(n) { modulesSection.writeLauncherCoordinate(index, n) }
                            }
                        }

                        SettingsNumberField {
                            id: launcherWidthField
                            width: 48
                            settingsSearchId: "module.launcher.geometry.width"
                            settingsSearchLabel: "Ширина лаунчера"
                            settingsSearchKeywords: "ширина размер окна"
                            height: 30
                            opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42
                            compact: true
                            fieldWidth: 48
                            fieldFontSize: 10
                            value: Config.launcherWidth
                            minimum: 500
                            maximum: 1400
                            step: 1
                            wheelStep: 1
                            targetObject: Config
                            targetProperty: "launcherWidth"
                            settingsObject: settings
                            saveOnEdit: true
                        }

                        SettingsNumberField {
                            id: launcherHeightField
                            width: 48
                            settingsSearchId: "module.launcher.geometry.height"
                            settingsSearchLabel: "Высота лаунчера"
                            settingsSearchKeywords: "высота размер окна"
                            height: 30
                            opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42
                            compact: true
                            fieldWidth: 48
                            fieldFontSize: 10
                            value: Config.launcherHeight
                            minimum: 400
                            maximum: 1200
                            step: 1
                            wheelStep: 1
                            targetObject: Config
                            targetProperty: "launcherHeight"
                            settingsObject: settings
                            saveOnEdit: true
                        }

                        SettingsCheckBox {
                            id: launcherFrameBox
                            width: 30
                            settingsSearchId: "module.launcher.frame"
                            settingsSearchLabel: "Рамка лаунчера"
                            settingsSearchKeywords: "обводка граница оформление"
                            height: 30
                            text: ""
                            indicatorOnly: true
                            opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42
                            checked: settings.moduleFrames.launcher !== false
                            onToggled: {
                                var values = Object.assign({}, settings.moduleFrames)
                                values.launcher = checked
                                settings.moduleFrames = values
                                settings.save()
                            }
                        }

                        SettingsCheckBox {
                            id: launcherBackgroundBox
                            width: 30
                            settingsSearchId: "module.launcher.background"
                            settingsSearchLabel: "Фон лаунчера"
                            settingsSearchKeywords: "подложка задний цвет"
                            height: 30
                            text: ""
                            indicatorOnly: true
                            opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42
                            checked: settings.moduleBackgrounds.launcher !== false
                            onToggled: {
                                var values = Object.assign({}, settings.moduleBackgrounds)
                                values.launcher = checked
                                settings.moduleBackgrounds = values
                                settings.save()
                            }
                        }

                        SettingsCheckBox {
                            id: launcherBlurBox
                            width: 30
                            settingsSearchId: "module.launcher.blur"
                            settingsSearchLabel: "Блюр лаунчера"
                            settingsSearchKeywords: "размытие прозрачность"
                            height: 30
                            text: ""
                            indicatorOnly: true
                            opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42
                            checked: settings.moduleBlurEnabled.launcher === true
                            onToggled: settings.setModuleBlurEnabled("launcher", checked)
                        }

                        SettingsSaveButton {
                            opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42
                            actionAvailable: host && host.profileController.canSaveScope("moduleRow", "launcher")
                            tooltip: "Сохранить параметры строки Лаунчер"
                            onClicked: host.profileController.saveScope("moduleRow", "launcher")
                        }
                        SettingsResetButton {
                            width: 30
                            height: 30
                            opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42
                            enabled: host && host.profileController.hasActiveProfile
                            actionAvailable: host.profileController.canResetScope("moduleRow", "launcher")
                            tooltip: "Сбросить параметры строки лаунчера"
                            onClicked: settings.resetModuleRow("launcher")
                        }
                    }

                    Row {
                        id: barModuleRow
                        width: parent.width
                        height: 30
                        spacing: 6
                        property bool moduleEnabled: settings.bar !== false

                        SettingsCheckBox {
                            width: 96
                            height: 30
                            text: "Bar"
                            checked: settings.bar
                            opacity: barModuleRow.moduleEnabled ? 1 : 0.76
                            settingsSearchId: "module.bar.enabled"
                            settingsSearchLabel: "Bar · компактная верхняя панель"
                            settingsSearchKeywords: "панель индикаторы приложения раскладка gmail обновления"
                            onToggled: {
                                settings.bar = checked
                                settings.save()
                            }
                        }

                        Repeater {
                            model: ["X", "Y", modulesSection.barIsVertical() ? "Length" : "Width", modulesSection.barIsVertical() ? "Width" : "Height"]
                            delegate: SettingsNumberField {
                                id: barGeometryField
                                width: 48
                                height: 30
                                opacity: barModuleRow.moduleEnabled ? 1 : 0.42
                                compact: true
                                fieldWidth: 48
                                fieldFontSize: 10
                                value: modulesSection.barGeometryValue(index)
                                minimum: index < 2 ? -10000 : 0
                                maximum: index < 2 ? 10000 : (index === 2
                                    ? Math.max(1, Number(modulesSection.barTargetScreen()
                                        ? (modulesSection.barIsVertical() ? modulesSection.barTargetScreen().height : modulesSection.barTargetScreen().width)
                                        : (modulesSection.barIsVertical() ? 1080 : 1920))) : 100)
                                step: 1
                                wheelStep: 1
                                inputMethodHints: Qt.ImhFormattedNumbersOnly
                                settingsSearchId: "module.bar.geometry." + ["x", "y", "width", "height"][index]
                                settingsSearchLabel: "Bar · " + (index === 0 ? "X" : index === 1 ? "Y"
                                    : index === 2 ? (modulesSection.barIsVertical() ? "Длина" : "Ширина")
                                    : (modulesSection.barIsVertical() ? "Толщина" : "Высота") + (index === 3 ? " (0 — авто)" : ""))
                                settingsSearchKeywords: "bar координаты положение расположение геометрия размер экран ширина высота длина толщина вертикальная горизонтальная авто автоматическая толщина"
                                valueWriter: function(n) { modulesSection.writeBarGeometry(index, n) }
                                SettingsToolTip {
                                    parent: barGeometryField
                                    visible: modulesSection.geometryTooltip("bar", index).length > 0
                                        && barGeometryField.pointerHovered
                                    text: modulesSection.geometryTooltip("bar", index)
                                    delay: 500
                                }
                            }
                        }

                        SettingsCheckBox {
                            width: 30
                            height: 30
                            text: ""
                            indicatorOnly: true
                            opacity: barModuleRow.moduleEnabled ? 1 : 0.42
                            settingsSearchId: "module.bar.frame"
                            settingsSearchLabel: "Рамка Bar"
                            settingsSearchKeywords: "обводка граница оформление bar"
                            checked: settings.moduleFrames.bar !== false
                            onToggled: {
                                var values = Object.assign({}, settings.moduleFrames)
                                values.bar = checked
                                settings.moduleFrames = values
                                settings.save()
                            }
                        }

                        SettingsCheckBox {
                            width: 30
                            height: 30
                            text: ""
                            indicatorOnly: true
                            opacity: barModuleRow.moduleEnabled ? 1 : 0.42
                            settingsSearchId: "module.bar.background"
                            settingsSearchLabel: "Фон Bar"
                            settingsSearchKeywords: "подложка задний цвет bar"
                            checked: settings.moduleBackgrounds.bar !== false
                            onToggled: {
                                var values = Object.assign({}, settings.moduleBackgrounds)
                                values.bar = checked
                                settings.moduleBackgrounds = values
                                settings.save()
                            }
                        }

                        SettingsCheckBox {
                            width: 30
                            height: 30
                            text: ""
                            indicatorOnly: true
                            opacity: barModuleRow.moduleEnabled ? 1 : 0.42
                            settingsSearchId: "module.bar.blur"
                            settingsSearchLabel: "Блюр Bar"
                            settingsSearchKeywords: "размытие прозрачность bar"
                            checked: settings.moduleBlurEnabled.bar === true
                            onToggled: settings.setModuleBlurEnabled("bar", checked)
                        }

                        SettingsSaveButton {
                            opacity: barModuleRow.moduleEnabled ? 1 : 0.42
                            actionAvailable: host && host.profileController.canSaveScope("moduleRow", "bar")
                            tooltip: "Сохранить параметры Bar в профиль"
                            onClicked: host.profileController.saveScope("moduleRow", "bar")
                        }
                        SettingsResetButton {
                            width: 30
                            height: 30
                            opacity: barModuleRow.moduleEnabled ? 1 : 0.42
                            enabled: host && host.profileController.hasActiveProfile
                            actionAvailable: host.profileController.canResetScope("moduleRow", "bar")
                            tooltip: "Сбросить параметры Bar из профиля"
                            onClicked: settings.resetModuleRow("bar")
                        }
                    }

                    Item { width: 1; height: 4 }
    }

    SettingsGroup {
        id: bottomModuleOrderGroup
        visible: host && host.currentPageId === "modules" && host.currentPageSubTabIndex === 1
        width: parent.width
        showFrame: true
        heading: "Порядок наложения Bottom-модулей"
        padding: 8
        contentSpacing: 6
        settingsSearchSubTabIndex: 1
        changeKeys: ({ keys: ["moduleBottomOrder"] })

        SettingsDescription {
            width: parent.width
            text: "Порядок сверху вниз: первый модуль отображается поверх остальных. Перетащи модуль выше, чтобы поднять его над соседними. Выключенные модули показаны серым, но остаются в списке и могут переставляться; их положение начнёт влиять на отображение после включения. Все эти модули остаются ниже окон приложений. Calendar, Mopidy, Networks, окно настроек, Dashboard, Launcher, Окно питания и уведомления используют отдельные поверхности и здесь не участвуют."
        }

        SettingsSortOrder {
            width: parent.width
            dropIndicatorHost: bottomModuleOrderGroup
            items: settings.defaultModuleBottomOrder.map(function(moduleId) {
                return {
                    id: moduleId,
                    label: settings.moduleLabels[moduleId] || moduleId,
                    enabled: settings[moduleId] !== false
                }
            })
            orderIds: settings.moduleBottomOrder
            settingsSearchId: "bottom-module-z-order"
            settingsSearchSubTabIndex: 1
            settingsSearchLabel: "Порядок наложения Bottom-модулей"
            settingsSearchKeywords: "слои z порядок наложения поверх под низом модуль виджет перетаскивание bottom bottom layer"
            onReordered: function(nextOrderIds) {
                settings.moduleBottomOrder = nextOrderIds.slice(0)
                settings.save()
            }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "modules" && host.currentPageSubTabIndex === 0
        width: parent.width
        showFrame: false
        padding: 4
        contentSpacing: 6
        settingsSearchSubTabIndex: 0

                    Row {
                        x: 4
                        width: parent.width - 8
                        height: Math.max(46, layoutEditHelp.implicitHeight)
                        spacing: 10

                        SettingsButton {
                            id: layoutEditButton
                            width: 270
                            height: 46
                            text: "УМНОЕ РЕДАКТИРОВАНИЕ"
                            // AnimatedVisibility disables its content while the
                            // settings window exits. Keep this action rendered so
                            // the adjacent description does not reflow mid-slide.
                            visible: true
                            disabledTextColor: Config.accent
                            disabledBorderColor: Config.baseColor
                            fontSize: 11
                            fontBold: true
                            fillOnHover: false
                            borderOnHover: true
                            accentColor: Config.accent
                            backgroundColor: "transparent"
                            textColor: Config.accent
                            onClicked: host.layoutEditRequested()
                        }
                        SettingsDescription {
                            id: layoutEditHelp
                            width: parent.width - 280
                            text: "Скрывает окно настроек и позволяет перетаскивать видимые модули, включая Dashboard, Launcher, Bar и Окно питания, мышью.\nEsc — завершить редактирование и вернуться сюда."
                            color: Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(10)
                            wrapMode: Text.WordWrap
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
    }
    }
}
}
