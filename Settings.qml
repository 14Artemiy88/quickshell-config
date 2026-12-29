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
import "js/bar/BarSettings.js" as BarSettings
import "js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "js/settings/SettingsResetVisibility.js" as SettingsResetVisibility
import "."

QtObject {
    id: root
    property bool loaded: false
    // True while one complete disk/profile/reset snapshot is being applied.
    // Long-lived services use this transaction boundary to avoid starting work
    // against a partially updated set of module flags.
    property bool applying: false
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
    property bool powerWindow: true
    property bool bar: true
    property var barSettings: BarSettings.defaults()
    readonly property var defaultBarSettings: BarSettings.defaults()
    property var moduleFrames: ({time:true, calendar:true, cpu:true, cpuGraph:true, topAppsCpu:true, topAppsRam:true, networkStat:true, weatherNow:true, weatherHourly:true, weatherDaily:true, timer:true, volumes:true, player:true, mopidy:false, cava:true, networks:true, notifications:true, dashboard:true, launcher:true, powerWindow:true, bar:true})
    property var moduleMonitors: ({})
    // Bottom-to-top order for ordinary modules hosted in the shared Bottom
    // surface. Dedicated WidgetWindow modules remain outside this Item stack.
    readonly property var defaultModuleBottomOrder: [
        "time", "cpu", "cpuGraph", "topAppsCpu", "topAppsRam", "networkStat",
        "weatherNow", "weatherHourly", "weatherDaily", "timer",
        "volumes", "player", "cava"
    ]
    property var moduleBottomOrder: defaultModuleBottomOrder.slice(0)
    property var moduleBackgrounds: ({time:true, calendar:true, cpu:true, cpuGraph:true, topAppsCpu:true, topAppsRam:true, networkStat:true, weatherNow:true, weatherHourly:true, weatherDaily:true, timer:true, volumes:true, player:true, mopidy:false, cava:true, networks:true, notifications:true, dashboard:true, launcher:true, powerWindow:true, bar:true})
    property var moduleBlurEnabled: ({time:false, calendar:false, cpu:false, cpuGraph:false, topAppsCpu:false, topAppsRam:false, networkStat:false, weatherNow:false, weatherHourly:false, weatherDaily:false, timer:false, volumes:false, player:false, mopidy:false, cava:false, networks:false, notifications:false, dashboard:false, launcher:false, powerWindow:false, bar:false, settings:false})
    // Temporary geometry used while dragging modules in layout-edit mode.
    // It is never persisted until the mouse button is released.
    property var layoutEditGeometry: ({})
    // Runtime-only resolved Bar geometry is published by Bar.qml so the
    // Modules overview can show the real auto-position without persisting it.
    property var barRuntimeGeometry: [0, 4, 360, 34]
    // Runtime-only height used to preserve the visible notification placement when switching top/bottom anchoring.
    property real notificationsWindowHeight: 0

    property var geometry: ({
        time: [3,5,315,55], cpu: [5,65,315,170], cpuGraph: [5,235,315,82],
        topAppsCpu: [5,322,315,96], topAppsRam: [5,423,315,96], networkStat: [5,526,313,55], weatherNow: [3,585,315,80],
        weatherHourly: [3,665,335,125], weatherDaily: [3,795,325,125], timer: [3,930,315,145],
        timerOptions: [325,888,90,95], calendar: [5,65,315,285], volumes: [331,72,275,210],
        player: [330,405,300,320], mopidy: [330,865,300,150], cava: [325,578,300,80], networks: [331,675,300,180], notifications: [-999999,16,380,0], dashboard: [-999999,-999999,560,0], launcher: [-999999,-999999,720,640], powerWindow: [-999999,-999999,560,0], bar: [-999999,4,0,34]
    })
    // Geometry of the settings window itself: X, Y, Width, Height.
    property var settingsGeometry: [640, 40, 560, 850]
    property string settingsMonitorName: Config.monitorName
    property var settingsGeometryDragStart: [640, 40, 560, 850]
    // Named configuration profiles (first feature outside the original layout).
    property var profiles: ({})
    property var profileList: []
    property string activeProfile: ""
    // Text controls refresh only for explicit Reset/profile changes, never for
    // every persisted setting edit. This keeps font edits from invalidating all
    // 57 text editors and their five child controls.
    property int textStyleResetRevision: 0
    onActiveProfileChanged: textStyleResetRevision++
    // Cached sparse overrides used by reset-button visibility. Rebuilt from
    // the live settings snapshot after edits and when persistence is prepared,
    // never per individual button.
    property var resetOverrides: ({})
    // Precompute dirty paths once per cache update. Scoped Save bindings then
    // apply their path matcher without traversing the full override tree for
    // every row/page button independently.
    readonly property var resetOverridePaths: SettingsProfiles.changedPathsFromDelta(resetOverrides)
    // Explicit reactive token for QML bindings that query the imported JS
    // visibility helper. Profile controls observe this scalar revision
    // directly whenever the sparse cache is replaced.
    property int resetOverridesRevision: 0
    onResetOverridesChanged: resetOverridesRevision++
    // Track the complete persisted settings snapshot independently of whether
    // an individual editor calls save(). QML records every Config/Settings
    // property read made by snapshotObject() as a binding dependency, so edits
    // on every page invalidate this probe.
    property var resetOverridesSnapshotProbe: root.loaded
        ? SettingsPersistence.snapshotObject(root, Config) : null
    // Snapshot changes refresh only the sparse Save/Reset visibility cache.
    // Text controls use the targeted textStyleResetRevision instead, so a
    // normal font edit never fans out to every editor on the page.
    onResetOverridesSnapshotProbeChanged: root.scheduleResetOverridesRefresh()
    property bool resetOverridesRefreshQueued: false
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
    readonly property var moduleOverviewNames: SettingsMetadata.moduleOverviewNames
    readonly property var moduleLabels: SettingsMetadata.moduleLabels
    readonly property var colorNames: SettingsMetadata.colorNames
    readonly property var themeManagedColorNames: SettingsMetadata.themeManagedColorNames
    readonly property var independentThemeColorNames: SettingsMetadata.independentThemeColorNames
    // Canonical defaults shared by Config initialization, profile migration and Reset.
    // SettingsDefaults.js is the single source of truth for persisted and runtime settings.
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

    // Expose the pure navigation registry without coupling shared settings
    // helpers to QML import directives.
    function normalizeSettingsNavigationOrder(value) {
        return SettingsPageRegistry.normalizeNavigationOrder(value)
    }
    function settingsNavigationOrderFromLegacyTabOrder(value) {
        return SettingsPageRegistry.navigationOrderFromLegacyTabOrder(value)
    }
    function applyObject(o) {
        if (!o) return
        var wasApplying = root.applying
        root.applying = true
        try {
            SettingsApply.applyObject(root, Config, o, moduleNames, defaultModuleFrames, defaultModuleBackgrounds, colorNames, defaultModuleBlurEnabled)
        } finally {
            // Keep nested callers inside the outer transaction, if one is ever
            // introduced, and publish completion only at the outer boundary.
            if (!wasApplying) root.applying = false
        }
    }
    function setBarSetting(name, value, saveNow) {
        root.barSettings = BarSettings.withValue(root.barSettings, name, value)
        if (saveNow !== false) root.save()
    }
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

    function resetConfigKeys(names) { SettingsResets.resetConfigKeys(root, Config, names); root.markTextStyleReset() }

    // Reset-button visibility follows the sparse profileOverrides payload used by
    // settings.json: a present override means the setting differs from the active
    // profile baseline. This keeps the UI aligned with the actual persistence model.
    function hasResetChanges(scope, argument) {
        return SettingsResetVisibility.hasResetChanges(root, activeProfile, profiles, colorNames, scope, argument)
    }

    function hasSaveChanges(scope, argument) {
        return SettingsProfiles.hasSaveChanges(root, scope, argument)
    }

    function refreshResetOverridesNow() {
        if (!root.loaded) return false
        SettingsPersistence.refreshResetOverridesCache(root, Config)
        return true
    }

    function scheduleResetOverridesRefresh() {
        if (!root.loaded || root.resetOverridesRefreshQueued) return
        root.resetOverridesRefreshQueued = true
        Qt.callLater(function() {
            root.resetOverridesRefreshQueued = false
            root.refreshResetOverridesNow()
        })
    }

    function activeProfileData() { return SettingsResets.activeProfileData(root) }

    function expandedProfileData(name) { return SettingsProfiles.expandedProfileByName(root, name) }

    function markTextStyleReset() { root.textStyleResetRevision++ }

    function applyConfigKeysFromProfile(profile, names) {
        SettingsResets.applyConfigKeysFromProfile(root, Config, profile, names)
        root.markTextStyleReset()
    }

    function resetColorsFromProfile(names) {
        SettingsResets.resetColorsFromProfile(root, Config, names, SettingsThemes, colorNames)
        root.markTextStyleReset()
    }

    function resetSettingsWindowFromProfile() { SettingsResets.resetSettingsWindowFromProfile(root, Config); root.markTextStyleReset() }

    function resetModule(moduleName) { SettingsResets.resetModule(root, Config, moduleName); root.markTextStyleReset() }

    function resetModuleRow(moduleName) { SettingsResets.resetModuleRow(root, Config, moduleName); root.markTextStyleReset() }

    function resetModules() { SettingsResets.resetModules(root, Config); root.markTextStyleReset() }
    function resetBarSettings() { SettingsResets.resetBarSettings(root, Config); root.markTextStyleReset() }
    function resetBarSettingsPage(pageScope) { SettingsResets.resetBarSettingsPage(root, Config, pageScope); root.markTextStyleReset() }

    function resetColors(names) { SettingsResets.resetColors(root, Config, names, SettingsThemes, colorNames); root.markTextStyleReset() }

    function resetThemesSettings() { SettingsResets.resetThemesSettings(root, Config, SettingsThemes, colorNames); root.markTextStyleReset() }

    function resetCpuSettings() { SettingsResets.resetCpuSettings(root, Config); root.markTextStyleReset() }

    function resetNetworkSettings() { SettingsResets.resetNetworkSettings(root, Config, SettingsThemes, colorNames); root.markTextStyleReset() }

    function resetVolumeSettings() { SettingsResets.resetVolumeSettings(root, Config); root.markTextStyleReset() }
    function resetOsdSettings() { SettingsResets.resetOsdSettings(root, Config); root.markTextStyleReset() }

    function resetTimerSettings() { SettingsResets.resetTimerSettings(root, Config); root.markTextStyleReset() }

    function resetPlayerSettings() { SettingsResets.resetPlayerSettings(root, Config); root.markTextStyleReset() }
    function resetMopidySettings() { SettingsResets.resetMopidySettings(root, Config); root.markTextStyleReset() }

    function resetWeatherSettings() { SettingsResets.resetWeatherSettings(root, Config); root.markTextStyleReset() }

    function resetCalendarSettings() { SettingsResets.resetCalendarSettings(root, Config); root.markTextStyleReset() }

    function resetClockSettings() { SettingsResets.resetClockSettings(root, Config); root.markTextStyleReset() }

    function resetCavaSettings() { SettingsResets.resetCavaSettings(root, Config); root.markTextStyleReset() }

    function resetGeneralSettings() { SettingsResets.resetGeneralSettings(root, Config); root.markTextStyleReset() }
    function resetHotkeysSettings() { SettingsResets.resetHotkeysSettings(root, Config); root.markTextStyleReset() }
    function resetPowerWindowSettings() { SettingsResets.resetPowerWindowSettings(root, Config) }


    function resetSettingsWindow() { SettingsResets.resetSettingsWindow(root, Config); root.markTextStyleReset() }

    function resetDashboardSettings() { SettingsResets.resetDashboardSettings(root, Config); root.markTextStyleReset() }
    function resetDashboardModule() { SettingsResets.resetDashboardModule(root, Config); root.markTextStyleReset() }
    function resetLauncherSettings() { SettingsResets.resetLauncherSettings(root, Config); root.markTextStyleReset() }
    function resetNotificationsSettings() { SettingsResets.resetNotificationsSettings(root, Config); root.markTextStyleReset() }

    function resetAllSettings() {
        var reset = SettingsResets.resetAllSettings(root, SettingsThemes, colorNames)
        if (!reset) return false
        // A disk writer can still be busy and only queue the refreshed snapshot;
        // clear the live dirty cache immediately so every page heading hides its
        // Save/Reset actions as soon as the active profile has been re-applied.
        SettingsPersistence.refreshResetOverridesCache(root, Config)
        root.markTextStyleReset()
        return true
    }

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
        var result = SettingsProfiles.loadProfile(root, name)
        if (result) root.markTextStyleReset()
        return result
    }

    function deleteProfile(name) {
        return SettingsProfiles.deleteProfile(root, name)
    }

}
