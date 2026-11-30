pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "js/settings/SettingsDefaults.js" as SettingsDefaults
import "js/settings/SettingsThemes.js" as SettingsThemes
import "js/settings/SettingsProfiles.js" as SettingsProfiles
import "js/settings/SettingsResets.js" as SettingsResets
import "js/settings/SettingsPersistence.js" as SettingsPersistence
import "js/settings/SettingsThemeManager.js" as SettingsThemeManager
import "js/settings/SettingsTimerPresets.js" as SettingsTimerPresets
import "js/settings/SettingsLauncherProjects.js" as SettingsLauncherProjects
import "js/settings/SettingsLauncherActions.js" as SettingsLauncherActions
import "js/settings/SettingsGeometry.js" as SettingsGeometry
import "js/NotificationsGeometry.js" as NotificationsGeometry
import "js/settings/SettingsApply.js" as SettingsApply
import "js/settings/SettingsMetadata.js" as SettingsMetadata
import "js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "."

QtObject {
    id: root
    property bool loaded: false
    property string weatherToken: ""
    // Last weather token confirmed by disk load or a successful settings write.
    // Full UI snapshots use this baseline to avoid overwriting a newer CLI update.
    property string persistedWeatherToken: ""
    property var timerPresets: [5, 7, 15]
    property var timerPresetDefaults: [5, 7, 15]
    property bool time: true
    property bool cpu: true
    property bool cpuGraph: true
    property bool topAppsCpu: true
    property bool topAppsRam: true
    property bool networkStat: true
    property bool weatherNow: true
    property bool weatherHourly: true
    property bool weatherDaily: true
    property bool timer: true
    property bool volumes: true
    property bool player: true
    property bool mopidy: false
    property bool cava: true
    property bool networks: true
    property bool notifications: true
    property bool calendar: true
    property bool dashboard: true
    property var moduleFrames: ({time:true, calendar:true, cpu:true, cpuGraph:true, topAppsCpu:true, topAppsRam:true, networkStat:true, weatherNow:true, weatherHourly:true, weatherDaily:true, timer:true, volumes:true, player:true, mopidy:false, cava:true, networks:true, notifications:true, dashboard:true, launcher:true})
    property var moduleMonitors: ({})
    property var moduleBackgrounds: ({time:true, calendar:true, cpu:true, cpuGraph:true, topAppsCpu:true, topAppsRam:true, networkStat:true, weatherNow:true, weatherHourly:true, weatherDaily:true, timer:true, volumes:true, player:true, mopidy:false, cava:true, networks:true, notifications:true, dashboard:true, launcher:true})
    property var moduleBlurEnabled: ({time:false, calendar:false, cpu:false, cpuGraph:false, topAppsCpu:false, topAppsRam:false, networkStat:false, weatherNow:false, weatherHourly:false, weatherDaily:false, timer:false, volumes:false, player:false, mopidy:false, cava:false, networks:false, notifications:false, dashboard:false, launcher:false, settings:false})
    // Temporary geometry used while dragging modules in layout-edit mode.
    // It is never persisted until the mouse button is released.
    property var layoutEditGeometry: ({})
    // Runtime-only height used to preserve the visible notification placement when switching top/bottom anchoring.
    property real notificationsWindowHeight: 0

    property var geometry: ({
        time: [3,5,315,55], cpu: [5,65,315,170], cpuGraph: [5,235,315,82],
        topAppsCpu: [5,322,315,96], topAppsRam: [5,423,315,96], networkStat: [5,526,313,55], weatherNow: [3,585,315,80],
        weatherHourly: [3,665,335,125], weatherDaily: [3,795,325,125], timer: [3,930,315,145],
        timerOptions: [325,888,90,95], calendar: [5,65,315,285], volumes: [331,72,275,210],
        player: [330,405,300,320], mopidy: [330,865,300,150], cava: [325,578,300,80], networks: [331,675,300,180], notifications: [-999999,16,380,0], dashboard: [-999999,-999999,560,0], launcher: [-999999,-999999,720,640]
    })
    // Geometry of the settings window itself: X, Y, Width, Height.
    property var settingsGeometry: [640, 40, 560, 850]
    property string settingsMonitorName: Config.monitorName
    property var settingsGeometryDragStart: [640, 40, 560, 850]
    // Named configuration profiles (first feature outside the original layout).
    property var profiles: ({})
    property var profileList: []
    property string activeProfile: ""
    // Cached sparse overrides used by reset-button visibility. Recomputed once
    // when the settings snapshot is prepared for persistence, never per button.
    property var resetOverrides: ({})
    property int profilesRevision: 0
    // Profiles store deltas relative to this immutable startup baseline.
    property var profileDefaults: ({})
    property string profileStorageFormat: "sparse-v1"
    property bool profileMigrationPending: false
    property var customThemes: ({})
    property string activeTheme: "14 Theme"
    property var themeDraft: ({})
    property string themeDraftSource: ""
    property int themeDraftRevision: 0
    property int themeStateRevision: 0
    readonly property bool currentThemeModified: {
        var revision = themeStateRevision
        var currentName = activeTheme
        return SettingsThemeManager.isCurrentThemeModified(root, SettingsThemes, colorNames, Config)
    }
    readonly property var moduleNames: SettingsMetadata.moduleNames
    readonly property var moduleLabels: SettingsMetadata.moduleLabels
    readonly property var colorNames: SettingsMetadata.colorNames
    readonly property var themeManagedColorNames: SettingsMetadata.themeManagedColorNames
    readonly property var independentThemeColorNames: SettingsMetadata.independentThemeColorNames
    // Built-in defaults used by the reset controls in the settings UI.
    // These values are intentionally taken from the current settings.json baseline.
    readonly property var defaultConfig: SettingsDefaults.defaultConfig
    readonly property string defaultWeatherToken: SettingsMetadata.defaultWeatherToken
    readonly property var defaultTimerPresetDefaults: SettingsMetadata.defaultTimerPresetDefaults
    readonly property var defaultGeometry: SettingsMetadata.defaultGeometry
    readonly property var defaultSettingsGeometry: SettingsMetadata.defaultSettingsGeometry
    readonly property var defaultModules: SettingsMetadata.defaultModules
    readonly property var defaultModuleFrames: SettingsMetadata.defaultModuleFrames
    readonly property var defaultModuleBackgrounds: SettingsMetadata.defaultModuleBackgrounds
    readonly property var defaultModuleBlurEnabled: SettingsMetadata.defaultModuleBlurEnabled
    readonly property var defaultModuleMonitors: SettingsMetadata.defaultModuleMonitors
    signal changed()
    signal saved()
    signal resetUnavailable(string message)

    // Expose the pure navigation registry to shared settings JS modules without
    // coupling those modules to QML import directives. This also keeps their
    // Node-based regression harnesses portable.
    function normalizeSettingsNavigationOrder(value) {
        return SettingsPageRegistry.normalizeNavigationOrder(value)
    }
    function settingsNavigationOrderFromLegacyTabOrder(value) {
        return SettingsPageRegistry.navigationOrderFromLegacyTabOrder(value)
    }
    function applyObject(o) { return SettingsApply.applyObject(root, Config, o, moduleNames, defaultModuleFrames, defaultModuleBackgrounds, colorNames, defaultModuleBlurEnabled) }
    function setModuleBlurEnabled(moduleName, enabled) {
        var values = Object.assign({}, root.moduleBlurEnabled || {})
        values[String(moduleName)] = !!enabled
        root.moduleBlurEnabled = values
        if (String(moduleName) === "player") Config.playerBlurEnabled = !!enabled
        root.save()
    }
    function setNotificationsVerticalAnchor(anchor) {
        var next = String(anchor || "top").toLowerCase() === "bottom" ? "bottom" : "top"
        var current = String(Config.notificationsVerticalAnchor || "top").toLowerCase() === "bottom" ? "bottom" : "top"
        if (next === current) return

        var wanted = String((root.moduleMonitors || {}).notifications || Config.monitorName || "").trim().toLowerCase()
        var targetScreen = null
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var candidate = Quickshell.screens[i]
            if (!candidate) continue
            if (wanted && (String(candidate.name || "").trim().toLowerCase() === wanted
                    || String(candidate.model || "").trim().toLowerCase() === wanted
                    || String(candidate).trim().toLowerCase() === wanted)) {
                targetScreen = candidate
                break
            }
        }
        if (!targetScreen && Quickshell.screens.length > 0) targetScreen = Quickshell.screens[0]

        var screenHeight = Math.max(1, Number(targetScreen && targetScreen.height || 1080))
        var geometry = Object.assign({}, root.geometry || {})
        var values = (geometry.notifications || [-999999, 16, Number(Config.notificationsCardWidth) || 380, 0]).slice()
        var y = Number(values[1])
        if (!isFinite(y) || y < -10000) y = 16

        var panelHeight = Number(root.notificationsWindowHeight)
        if (!isFinite(panelHeight) || panelHeight <= 0) {
            var configuredHeight = Number(values[3])
            var availableHeight = Math.max(52, screenHeight - Math.max(0, y) - 16)
            panelHeight = configuredHeight > 0
                ? Math.min(configuredHeight, availableHeight)
                : Math.min(180, availableHeight)
        }
        // Convert the stored inset to the opposite edge while preserving the
        // current panel's lower/upper edge as closely as its current height allows.
        values[1] = NotificationsGeometry.convertVerticalOffset(y, screenHeight, Math.max(52, panelHeight))
        geometry.notifications = values
        root.geometry = geometry
        Config.notificationsVerticalAnchor = next
        root.save()
    }

    property var loader: null
    property var writer: null
    property bool pendingWriteRequested: false

    function flushPendingWrite() {
        if (!root.loaded || !root.pendingWriteRequested || !root.writer || root.writer.running)
            return
        // Defer until the current QML property-change stack has settled. If a
        // newer save starts first, it captures the current complete snapshot.
        Qt.callLater(function() {
            SettingsPersistence.flushPendingWrite(root, Config)
        })
    }

    onLoadedChanged: {
        if (root.loaded)
            root.flushPendingWrite()
    }

    property Component loaderComponent: Component {
        Process {
            command: [Quickshell.shellDir + "/scripts/settings", "get"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        var diskObject = JSON.parse(this.text)
                        root.resetOverrides = diskObject.profileOverrides && typeof diskObject.profileOverrides === "object"
                            ? diskObject.profileOverrides : ({})
                        var storageFormatNeedsMigration = String(diskObject.settingsPersistenceFormat || "") !== SettingsPersistence.STORAGE_FORMAT
                        var schemaNeedsMigration = Number(diskObject.settingsSchemaVersion || 0) < SettingsPersistence.SETTINGS_SCHEMA_VERSION
                        if (!storageFormatNeedsMigration)
                            diskObject = SettingsProfiles.expandStoredSettings(root, diskObject)
                        root.applyObject(diskObject)
                        root.persistedWeatherToken = String(root.weatherToken || "").trim()
                        if (root.profileMigrationPending || storageFormatNeedsMigration || schemaNeedsMigration) {
                            root.profileMigrationPending = false
                            Qt.callLater(function() { root.save() })
                        }
                    } catch (e) {
                        root.persistedWeatherToken = String(root.weatherToken || "").trim()
                        root.loaded = true
                        root.changed()
                    }
                }
            }
        }
    }

    property Component writerComponent: Component {
        Process {
            id: writeProc
            property string payload: "{}"
            property string commandMode: "set-json-ui"
            property string tokenBaseline: ""
            property string tokenRequested: ""
            property string tokenResult: ""
            property bool tokenOutputFinished: false
            property bool processExited: false
            property int writerExitCode: -1
            command: [Quickshell.shellDir + "/scripts/settings", commandMode, payload, tokenBaseline]
            function finalizeWriteIfReady() {
                if (!writeProc.processExited || !writeProc.tokenOutputFinished)
                    return
                if (writeProc.writerExitCode === 0 && writeProc.commandMode === "set-json-ui") {
                    var committedToken = String(writeProc.tokenResult || "").trim()
                    var requestedToken = String(writeProc.tokenRequested || "").trim()
                    // Reconcile the token returned by disk only if the user has
                    // not edited the field again while this write was in flight.
                    if (String(root.weatherToken || "").trim() === requestedToken)
                        root.weatherToken = committedToken
                    root.persistedWeatherToken = committedToken
                }
                writeProc.processExited = false
                writeProc.tokenOutputFinished = false
                writeProc.writerExitCode = -1
                if (root.pendingWriteRequested)
                    root.flushPendingWrite()
            }
            stdout: StdioCollector {
                onStreamFinished: {
                    writeProc.tokenResult = this.text
                    writeProc.tokenOutputFinished = true
                    writeProc.finalizeWriteIfReady()
                }
            }
            onExited: function(exitCode) {
                writeProc.writerExitCode = exitCode
                writeProc.processExited = true
                writeProc.finalizeWriteIfReady()
            }
        }
    }

    Component.onCompleted: {
        // Capture QML's actual initial defaults before loading user settings.
        profileDefaults = SettingsProfiles.captureDefaults(root)
        writer = writerComponent.createObject(root)
        loader = loaderComponent.createObject(root)
    }

    function geometryForLayout(moduleName) { return SettingsGeometry.geometryForLayout(root, moduleName) }

    function beginGeometryDrag(moduleName) { SettingsGeometry.beginGeometryDrag(root, moduleName) }

    function updateGeometryDrag(moduleName, x, y) { SettingsGeometry.updateGeometryDrag(root, moduleName, x, y) }

    function endGeometryDrag(moduleName, monitorName, x, y) { SettingsGeometry.endGeometryDrag(root, moduleName, monitorName, x, y) }

    function cancelGeometryDrag(moduleName) { SettingsGeometry.cancelGeometryDrag(root, moduleName) }

    function adjustGeometry(moduleName, index, delta) { SettingsGeometry.adjustGeometry(root, moduleName, index, delta) }

    function adjustSettingsGeometry(index, delta) { SettingsGeometry.adjustSettingsGeometry(root, index, delta) }

    function beginSettingsGeometryDrag() { SettingsGeometry.beginSettingsGeometryDrag(root) }

    function updateSettingsGeometryDrag(newX, newY, monitorName) { SettingsGeometry.updateSettingsGeometryDrag(root, newX, newY, monitorName) }

    function endSettingsGeometryDrag(monitorName, x, y) { SettingsGeometry.endSettingsGeometryDrag(root, monitorName, x, y) }

    function updateTimerPreset(index, value) {
        SettingsTimerPresets.updateTimerPreset(root, index, value)
    }

    function setTimerPresetDefault(index, value) {
        SettingsTimerPresets.setTimerPresetDefault(root, index, value)
    }

    function adjustTimerPreset(index, delta) {
        SettingsTimerPresets.adjustTimerPreset(root, index, delta)
    }

    function adjustTimerPresetDefault(index, delta) {
        SettingsTimerPresets.adjustTimerPresetDefault(root, index, delta)
    }

    function resetTimerPreset(index) {
        SettingsTimerPresets.resetTimerPreset(root, index)
    }

    function addTimerPreset(value) {
        SettingsTimerPresets.addTimerPreset(root, value)
    }

    function removeTimerPreset(index) {
        SettingsTimerPresets.removeTimerPreset(root, index)
    }

    function updateLauncherProject(index, field, value) {
        Config.launcherProjects = SettingsLauncherProjects.update(Config.launcherProjects, index, field, value)
        root.save()
    }

    function addLauncherProject() {
        Config.launcherProjects = SettingsLauncherProjects.add(Config.launcherProjects)
        root.save()
    }

    function removeLauncherProject(index) {
        Config.launcherProjects = SettingsLauncherProjects.remove(Config.launcherProjects, index)
        root.save()
    }

    function moveLauncherProject(index, delta) {
        Config.launcherProjects = SettingsLauncherProjects.move(Config.launcherProjects, index, delta)
        root.save()
    }

    function moveLauncherProjectTo(fromIndex, toIndex) {
        Config.launcherProjects = SettingsLauncherProjects.moveTo(Config.launcherProjects, fromIndex, toIndex)
        root.save()
    }

    function updateLauncherCustomAction(index, field, value) {
        Config.launcherCustomActions = SettingsLauncherActions.update(Config.launcherCustomActions, index, field, value)
        root.save()
    }

    function updateLauncherCustomActionFields(index, values) {
        Config.launcherCustomActions = SettingsLauncherActions.updateFields(Config.launcherCustomActions, index, values)
        root.save()
    }

    function addLauncherCustomAction() {
        Config.launcherCustomActions = SettingsLauncherActions.add(Config.launcherCustomActions)
        root.save()
    }

    function removeLauncherCustomAction(index) {
        Config.launcherCustomActions = SettingsLauncherActions.remove(Config.launcherCustomActions, index)
        root.save()
    }

    function moveLauncherCustomAction(index, delta) {
        Config.launcherCustomActions = SettingsLauncherActions.move(Config.launcherCustomActions, index, delta)
        root.save()
    }

    function moveLauncherCustomActionTo(fromIndex, toIndex) {
        Config.launcherCustomActions = SettingsLauncherActions.moveTo(Config.launcherCustomActions, fromIndex, toIndex)
        root.save()
    }

    function resetConfigKeys(names) { SettingsResets.resetConfigKeys(root, Config, names) }

    // Reset-button visibility follows the sparse profileOverrides payload used by
    // settings.json: a present override means the setting differs from the active
    // profile baseline. This keeps the UI aligned with the actual persistence model.
    function hasResetChanges(scope, argument) {
        var name = String(activeProfile || "")
        if (!name || !profiles || !Object.prototype.hasOwnProperty.call(profiles, name)) return false

        // Read a cached reference: calling payloadObject here used to clone and
        // diff the entire settings snapshot once per reset-button binding on each
        // dependency change, which made the Settings window severely sluggish.
        var overrides = root.resetOverrides || {}
        function present(object, key) {
            return object !== null && object !== undefined
                && Object.prototype.hasOwnProperty.call(object, key)
        }
        function hasLeaves(value) {
            if (value === null || value === undefined) return false
            if (Array.isArray(value)) return value.length > 0
            if (typeof value !== "object") return true
            var keys = Object.keys(value)
            for (var i = 0; i < keys.length; ++i)
                if (hasLeaves(value[keys[i]])) return true
            return false
        }
        function hasAny(keys) {
            for (var i = 0; i < keys.length; ++i)
                if (present(overrides, keys[i]) && hasLeaves(overrides[keys[i]])) return true
            return false
        }
        function hasPrefixed(prefixes, excludedKeys) {
            var keys = Object.keys(overrides)
            var exclusions = excludedKeys || []
            for (var i = 0; i < keys.length; ++i) {
                if (exclusions.indexOf(keys[i]) >= 0) continue
                if (prefixes.some(function(prefix) { return keys[i].indexOf(prefix) === 0 })
                    && hasLeaves(overrides[keys[i]])) return true
            }
            return false
        }
        function hasNested(mapName, key) {
            return present(overrides[mapName], key)
                && hasLeaves(overrides[mapName][key])
        }

        if (scope === "keys") {
            // Lightweight selector for subtab and frame indicators. It reads only
            // the sparse cached override map; it never builds a settings snapshot.
            var spec = argument || {}
            if (hasAny(Array.isArray(spec.keys) ? spec.keys : [])) return true
            var prefixList = Array.isArray(spec.prefixes) ? spec.prefixes : []
            if (prefixList.length > 0 && hasPrefixed(prefixList, Array.isArray(spec.exclude) ? spec.exclude : [])) return true
            // Some settings store independent UI groups in one sparse array.
            // `arrayContains` lets subtab/frame indicators track only their own
            // IDs instead of lighting every sibling that shares the same key.
            var arrayContainsSpec = spec.arrayContains || {}
            var arrayContainsRoots = Object.keys(arrayContainsSpec)
            for (var ai = 0; ai < arrayContainsRoots.length; ++ai) {
                var arrayRootName = arrayContainsRoots[ai]
                var arrayValues = Array.isArray(overrides[arrayRootName]) ? overrides[arrayRootName] : []
                var expectedValues = Array.isArray(arrayContainsSpec[arrayRootName]) ? arrayContainsSpec[arrayRootName] : []
                for (var av = 0; av < arrayValues.length; ++av) {
                    if (expectedValues.indexOf(String(arrayValues[av])) >= 0)
                        return true
                }
            }
            var nestedSpec = spec.nested || {}
            var nestedRoots = Object.keys(nestedSpec)
            for (var ni = 0; ni < nestedRoots.length; ++ni) {
                var nestedRootName = nestedRoots[ni]
                var nestedRootValue = overrides[nestedRootName]
                var nestedNames = Array.isArray(nestedSpec[nestedRootName]) ? nestedSpec[nestedRootName] : []
                for (var nj = 0; nj < nestedNames.length; ++nj)
                    if (hasNested(nestedRootName, nestedNames[nj])) return true
                if (nestedNames.length === 0 && hasLeaves(nestedRootValue)) return true
            }
            return false
        }
        if (scope === "colors") {
            var names = argument || []
            var colors = overrides.colors || {}
            for (var c = 0; c < names.length; ++c)
                if (present(colors, names[c])) return true
            return false
        }
        if (scope === "modules") {
            // The module-list reset deliberately preserves Settings-window blur;
            // do not show this button for that setting alone. Launcher blur is
            // included because resetModules restores the launcher module map too.
            if (hasAny(["modules", "moduleFrames", "moduleBackgrounds", "moduleMonitors", "geometry"]))
                return true
            var blurOverrides = overrides.moduleBlurEnabled || {}
            var blurKeys = Object.keys(blurOverrides)
            for (var b = 0; b < blurKeys.length; ++b)
                if (blurKeys[b] !== "settings" && hasLeaves(blurOverrides[blurKeys[b]])) return true
            return false
        }
        if (scope === "module") {
            var moduleName = String(argument || "")
            if (["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]
                    .some(function(mapName) { return hasNested(mapName, moduleName) })) return true
            var prefixes = {
                calendar: ["calendar", "animationCalendar"], cpu: ["cpu"], cpuGraph: ["cpuGraph"],
                topAppsCpu: ["topApps"], topAppsRam: ["topApps"], networkStat: ["network", "systemMonitor"], networks: ["network", "systemMonitor"],
                weatherNow: ["weather", "animationWeather"], weatherHourly: ["weather", "animationWeather"], weatherDaily: ["weather", "animationWeather"], timer: ["timer"],
                volumes: ["volume", "animationVolume"], player: ["player"], cava: ["cava"], mopidy: ["mopidy", "animationMopidy"], notifications: ["notifications", "animationNotifications"],
                time: ["clock"]
            }[moduleName] || [moduleName]
            // The individual CPU row resets shared graph geometry but not the
            // graph mode itself; that belongs to the CPU Graph row's reset.
            var excludedKeys = moduleName === "cpu" ? ["cpuGraphMode"] : []
            return hasPrefixed(prefixes, excludedKeys)
        }
        if (scope === "dashboard")
            return hasAny(["dashboardVisibleCards", "dashboardCardOrder", "dashboardColumnsMode", "dashboardCardSizes", "animationDashboardVisibilityStyle", "animationDashboardVisibilityDuration"])
        if (scope === "dashboardModule")
            return ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]
                .some(function(key) { return hasNested(key, "dashboard") })
                || hasAny(["dashboardVisibleCards", "dashboardCardOrder", "dashboardColumnsMode", "dashboardCardSizes", "animationDashboardVisibilityStyle", "animationDashboardVisibilityDuration"])
        if (scope === "launcher")
            return hasResetChanges("module", "launcher") || hasPrefixed(["launcher"])
        if (scope === "themes") {
            // Theme identity can change while keeping an identical palette, so
            // include activeTheme as well as any changed palette color.
            return hasAny(["activeTheme"]) || hasResetChanges("colors", colorNames)
        }
        if (scope === "all") {
            // A theme can change its identity while producing the same effective
            // palette, so activeTheme must be considered in addition to colors.
            return hasAny(["activeTheme"]) || ["general", "clock", "timer", "player", "weather", "cava", "cpu", "network", "volume", "osd", "calendar", "settingsWindow", "mopidy", "launcher", "dashboard", "notifications", "modules"].some(function(item) {
                return hasResetChanges(item)
            }) || hasResetChanges("hotkeys") || hasResetChanges("colors", colorNames)
        }
        if (scope === "general")
            return hasAny(["font", "fontSize", "fontScale", "uiScale", "ledFont", "frameBorderWidth", "frameRadius", "cornerRadiusScale", "buttonBordersEnabled", "inputBordersEnabled", "popupBordersEnabled", "cardBordersEnabled", "backgroundBlurRadius"])
        if (scope === "hotkeys")
            return hasAny(["hotkeyBindings"])
        if (scope === "osd")
            return hasAny(["osdIntegrateWithNotifications"])
                || hasPrefixed(["volumeOsd", "animationVolumeOsd", "playerOsd", "animationPlayerOsd", "notificationsDndOsd", "animationNotificationsDndOsd"])

        // Top Apps bar colors are stored in the nested `colors` palette map,
        // not as top-level `topApps*` settings. Include those four palette
        // overrides in the CPU/RAM page scope so its page-level Save/Reset
        // actions appear and cover the same values as the Top Apps color group.
        if (scope === "cpu" && [
                "topAppsCpuBarColor", "topAppsCpuBarTrackColor",
                "topAppsRamBarColor", "topAppsRamBarTrackColor"
            ].some(function(key) { return hasNested("colors", key) })) return true

        if (scope === "player")
            return hasPrefixed(["player", "animationPlayer"], ["playerOsdEnabled", "playerOsdHideDelay", "playerOsdAnimationDuration", "animationPlayerOsdMorphProfile"])
        if (scope === "volume")
            return hasPrefixed(["volume", "animationVolume"], ["volumeOsdEnabled", "volumeOsdHideDelay", "volumeOsdAnimationDuration", "animationVolumeOsdMorphProfile"])
        if (scope === "notifications")
            return hasPrefixed(["notifications", "animationNotifications"], ["notificationsDndOsdEnabled", "notificationsDndOsdHideDelay", "notificationsDndOsdAnimationDuration", "animationNotificationsDndOsdMorphProfile"])

        var prefixesByScope = {
            timer: ["timer", "animationTimer"], weather: ["weather", "animationWeather"], cava: ["cava"],
            cpu: ["cpu", "cpuGraph", "topApps"], network: ["network", "systemMonitor"],
            calendar: ["calendar", "animationCalendar"], mopidy: ["mopidy", "animationMopidy"],
            dashboard: ["dashboard"],
            settingsWindow: ["settingsGeometry", "settingsMonitorName", "settingsFont", "settingsFontSize", "settingsShowDescriptions", "settingsPadding", "settingsSpacing", "settingsNavigationOrder", "settingsTabLabels", "animationSettings", "settingsBackground", "settingsBorder"],
            clock: ["clock"]
        }
        if (scope === "network" && (hasNested("colors", "networkUpload") || hasNested("colors", "networkDownload")))
            return true
        if (scope === "settingsWindow") {
            if (hasNested("moduleBlurEnabled", "settings")) return true
            // These two settings live in the colors map in settings.json but
            // are reset by resetSettingsWindowFromProfile().
            var windowColors = overrides.colors || {}
            if (present(windowColors, "settingsBackground") || present(windowColors, "settingsBorder")) return true
        }
        if (scope === "timer" && present(overrides, "timerPresetDefaults")) return true
        return hasPrefixed(prefixesByScope[scope] || [String(scope)])
    }

    function activeProfileData() { return SettingsResets.activeProfileData(root) }

    function expandedProfileData(name) { return SettingsProfiles.expandedProfileByName(root, name) }

    function applyConfigKeysFromProfile(profile, names) { SettingsResets.applyConfigKeysFromProfile(root, Config, profile, names) }

    function resetColorsFromProfile(names) { SettingsResets.resetColorsFromProfile(root, Config, names, SettingsThemes, colorNames) }

    function resetSettingsWindowFromProfile() { SettingsResets.resetSettingsWindowFromProfile(root, Config) }

    function resetModule(moduleName) { SettingsResets.resetModule(root, Config, moduleName) }

    function resetModules() { SettingsResets.resetModules(root, Config) }

    function resetColors(names) { SettingsResets.resetColors(root, Config, names, SettingsThemes, colorNames) }

    function resetCpuSettings() { SettingsResets.resetCpuSettings(root, Config) }

    function resetNetworkSettings() { SettingsResets.resetNetworkSettings(root, Config, SettingsThemes, colorNames) }

    function resetVolumeSettings() { SettingsResets.resetVolumeSettings(root, Config) }
    function resetOsdSettings() { SettingsResets.resetOsdSettings(root, Config) }

    function resetTimerSettings() { SettingsResets.resetTimerSettings(root, Config) }

    function resetPlayerSettings() { SettingsResets.resetPlayerSettings(root, Config) }
    function resetMopidySettings() { SettingsResets.resetMopidySettings(root, Config) }

    function resetWeatherSettings() { SettingsResets.resetWeatherSettings(root, Config) }

    function resetCalendarSettings() { SettingsResets.resetCalendarSettings(root, Config) }

    function resetClockSettings() { SettingsResets.resetClockSettings(root, Config) }

    function resetCavaSettings() { SettingsResets.resetCavaSettings(root, Config) }

    function resetGeneralSettings() { SettingsResets.resetGeneralSettings(root, Config) }
    function resetHotkeysSettings() { SettingsResets.resetHotkeysSettings(root, Config) }


    function resetSettingsWindow() { SettingsResets.resetSettingsWindow(root, Config) }

    function resetDashboardSettings() { SettingsResets.resetDashboardSettings(root, Config) }
    function resetDashboardModule() { SettingsResets.resetDashboardModule(root, Config) }
    function resetLauncherSettings() { SettingsResets.resetLauncherSettings(root, Config) }
    function resetNotificationsSettings() { SettingsResets.resetNotificationsSettings(root, Config) }

    function resetAllSettings() { SettingsResets.resetAllSettings(root, SettingsThemes, colorNames) }

    function snapshotObject() { return SettingsPersistence.snapshotObject(root, Config) }

    function save() { return SettingsPersistence.save(root, Config) }

    function rebuildProfileList() {
        SettingsProfiles.rebuildProfileList(root)
    }

    function profileNames() {
        return SettingsProfiles.profileNames(root)
    }

    readonly property var builtinThemeNames: SettingsThemes.builtinThemeNames
    readonly property var themeNames: builtinThemeNames.concat(Object.keys(customThemes || {}).sort(function(a, b) { return a.localeCompare(b) }))

    function themePalette(name) { return SettingsThemeManager.palette(root, SettingsThemes, name) }

    function currentThemeColors() { return SettingsThemeManager.currentThemeColors(root, colorNames, Config) }

    function isCurrentThemeModified() { return currentThemeModified }

    function bumpThemeStateRevision() { themeStateRevision++ }

    function saveCurrentTheme(name) { return SettingsThemeManager.saveCurrentTheme(root, colorNames, Config, name) }

    function applyTheme(name) { SettingsThemeManager.applyTheme(root, SettingsThemes, Config, name) }

    function applyGeneratedTheme(name, palette) {
        return SettingsThemeManager.applyGeneratedTheme(root, SettingsThemes, Config, colorNames, name, palette)
    }

    function themePreview(name) { return SettingsThemeManager.preview(root, SettingsThemes, name) }

    function themeDescription(name) { return SettingsThemeManager.description(SettingsThemes, name) }

    function isCustomTheme(name) { return SettingsThemeManager.isCustomTheme(root, name) }

    function beginThemeEdit(name) { return SettingsThemeManager.beginThemeEdit(root, SettingsThemes, name, Config) }

    function themeDraftValue(name) { return SettingsThemeManager.themeDraftValue(root, Config, name) }

    function setThemeDraftColor(name, value) { return SettingsThemeManager.setThemeDraftColor(root, name, value) }

    function saveCustomTheme(name) { return SettingsThemeManager.saveCustomTheme(root, SettingsThemes, Config, name) }

    function deleteCustomTheme(name) { return SettingsThemeManager.deleteCustomTheme(root, SettingsThemes, Config, name) }

    function renameCustomTheme(oldName, newName) { return SettingsThemeManager.renameCustomTheme(root, SettingsThemes, Config, oldName, newName) }

    function saveProfile(name) {
        return SettingsProfiles.saveProfile(root, name)
    }

    function saveProfileScope(name, scope, argument) {
        return SettingsProfiles.saveProfileScope(root, name, scope, argument)
    }

    function loadProfile(name) {
        return SettingsProfiles.loadProfile(root, name)
    }

    function deleteProfile(name) {
        return SettingsProfiles.deleteProfile(root, name)
    }

}
