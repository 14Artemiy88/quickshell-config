.pragma library

// Canonical ownership catalog for profile Save and Reset scopes.
// A changed path belongs to a scope only when this matcher accepts it.
function startsWithAny(value, prefixes) {
    for (var i = 0; i < prefixes.length; ++i)
        if (String(value).indexOf(prefixes[i]) === 0) return true
    return false
}

function textStyleRoleMatchesModule(roleId, moduleName) {
    var prefixes = {
        calendar: ["calendar"], time: ["clock"], cpu: ["topApps"], cpuGraph: ["topApps"],
        topAppsCpu: ["topApps"], topAppsRam: ["topApps"], networkStat: ["network"], networks: ["network"],
        weatherNow: ["weather"], weatherHourly: ["weather"], weatherDaily: ["weather"],
        timer: ["timer"], volumes: ["volume"], player: ["player"], mopidy: ["mopidy"],
        launcher: ["launcher"], notifications: ["notifications"], dashboard: ["dashboard"], cava: ["cava"]
    }[String(moduleName)] || []
    return startsWithAny(String(roleId || ""), prefixes)
}

function textStyleRoleMatchesScope(owner, scope, argument, roleId) {
    var role = String(roleId || "")
    var key = String(scope || "")
    if (key === "all") return true
    if (key === "module") return textStyleRoleMatchesModule(role, argument)
    if (key === "clock" || key === "time") return startsWithAny(role, ["clock"])
    if (key === "dashboard" || key === "dashboardModule") return startsWithAny(role, ["dashboard"])
    if (key === "launcher") return startsWithAny(role, ["launcher"])
    if (key === "player") return startsWithAny(role, ["player"])
    if (key === "volume") return startsWithAny(role, ["volume"])
    if (key === "notifications") return startsWithAny(role, ["notifications"])
    if (key === "timer") return startsWithAny(role, ["timer"])
    if (key === "weather") return startsWithAny(role, ["weather"])
    if (key === "cava") return startsWithAny(role, ["cava"])
    if (key === "cpu") return startsWithAny(role, ["topApps"])
    if (key === "network") return startsWithAny(role, ["network"])
    if (key === "calendar") return startsWithAny(role, ["calendar"])
    if (key === "mopidy") return startsWithAny(role, ["mopidy"])
    if (key === "bar" || key === "barGmail") return role === "gmailCountFont"
    return false
}

function modulePathMatches(path, moduleName) {
    var root = path[0]
    if (root === "textStyleOutlineSettings")
        return path.length > 1 && textStyleRoleMatchesModule(path[1], moduleName)
    var mapRoots = ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]
    if (mapRoots.indexOf(root) >= 0)
        return path.length > 1 && String(path[1]) === String(moduleName)

    var prefixes = {
        calendar: ["calendar", "animationCalendar"],
        dashboard: ["dashboard", "animationDashboard"],
        time: ["clock"],
        cpu: ["cpu", "animationCpu"],
        cpuGraph: ["cpuGraph"],
        topAppsCpu: ["topApps"], topAppsRam: ["topApps"],
        networkStat: ["network", "systemMonitor"], networks: ["network", "systemMonitor", "animationNetwork"],
        weatherNow: ["weather", "animationWeather"], weatherHourly: ["weather", "animationWeather"], weatherDaily: ["weather", "animationWeather"],
        timer: ["timer"], volumes: ["volume", "animationVolume"], player: ["player", "animationPlayer"],
        mopidy: ["mopidy", "animationMopidy"], cava: ["cava", "animationCava"], launcher: ["launcher", "animationLauncher"], notifications: ["notifications", "animationNotifications"]
    }[String(moduleName)] || []
    if (String(moduleName) === "cpu" && root === "cpuGraphMode") return false
    if (String(moduleName) === "volumes" && startsWithAny(root, ["volumeOsd", "animationVolumeOsd"])) return false
    if (String(moduleName) === "player" && startsWithAny(root, ["playerOsd", "animationPlayerOsd"])) return false
    if (String(moduleName) === "notifications" && startsWithAny(root, ["notificationsDndOsd", "animationNotificationsDndOsd"])) return false
    return startsWithAny(root, prefixes)
}

function profileSavePathMatches(owner, scope, argument, path) {
    if (!path || !path.length || path[0] === "weatherToken") return false
    var root = String(path[0])
    var child = path.length > 1 ? String(path[1]) : ""

    if (root === "textStyleOutlineSettings") {
        if (scope === "keys") {
            var outlineSpec = argument || ({})
            var outlineKeys = Array.isArray(outlineSpec.keys) ? outlineSpec.keys : []
            var outlinePrefixes = Array.isArray(outlineSpec.prefixes) ? outlineSpec.prefixes : []
            var outlineExcludes = Array.isArray(outlineSpec.exclude) ? outlineSpec.exclude : []
            return outlineExcludes.indexOf(child) < 0
                && (outlineKeys.indexOf(child) >= 0 || startsWithAny(child, outlinePrefixes))
        }
        return path.length > 1 && textStyleRoleMatchesScope(owner, scope, argument, child)
    }
    if (scope === "keys") {
        // Save must mirror hasKeySpecChanges so groups with changeKeys specs
        // have identical Save and Reset visibility/persistence ownership.
        var spec = argument || ({})
        var keyList = Array.isArray(spec.keys) ? spec.keys : []
        var prefixList = Array.isArray(spec.prefixes) ? spec.prefixes : []
        var excludedKeys = Array.isArray(spec.exclude) ? spec.exclude : []
        if (excludedKeys.indexOf(root) >= 0) return false
        if (keyList.indexOf(root) >= 0 || startsWithAny(root, prefixList)) return true
        var arrayContains = spec.arrayContains || ({})
        if (Object.prototype.hasOwnProperty.call(arrayContains, root)) return true
        var nestedSpec = spec.nested || ({})
        if (Object.prototype.hasOwnProperty.call(nestedSpec, root)) {
            var nestedKeys = Array.isArray(nestedSpec[root]) ? nestedSpec[root] : []
            return path.length > 1 && nestedKeys.indexOf(child) >= 0
        }
        return false
    }
    if (scope === "all") return true
    if (scope === "bar") return root === "barSettings"
    var barPageKeys = {
        barGeneral: ["orientation", "widgetOrder"],
        barApplications: ["showApplications", "showMinimized", "currentDesktopOnly", "groupApplications", "applicationIconSize", "showWindowCount", "showActiveIndicator"],
        barKeyboard: ["showKeyboardLayout", "keyboardIcons", "keyboardIconFonts", "keyboardIconSize", "keyboardIconColor", "keyboardIconX", "keyboardIconY"],
        barUpdates: ["showUpdates", "updatesIcon", "updatesIconEnabled", "updatesIconSize", "updatesIconColor", "updatesIconX", "updatesIconY"],
        barGmail: ["showGmail", "gmailIcon", "gmailIconEnabled", "gmailIconSize", "gmailIconColor", "gmailIconX", "gmailIconY", "gmailCountFont", "gmailCountFontSize", "gmailCountTextColor", "gmailCountTextX", "gmailCountTextY"],
        barTray: ["showSystemTray", "systemTrayMenuFont", "systemTrayMenuFontSize", "systemTrayMenuHorizontalPadding", "systemTrayMenuVerticalPadding", "systemTrayMenuOffset"],
        barWidgets: ["showCustomWidgets", "customWidgets"]
    }
    if (Object.prototype.hasOwnProperty.call(barPageKeys, scope))
        return root === "barSettings" && (path.length === 1 || barPageKeys[scope].indexOf(child) >= 0)
    if (scope === "themes") return root === "activeTheme" || root === "colors"
    if (scope === "colors") {
        if (root !== "colors") return false
        if (path.length < 2) return true
        return Array.isArray(argument) && argument.indexOf(child) >= 0
    }
    if (scope === "moduleRow") {
        // A Save button in the Modules overview belongs to the same narrow
        // contract as that row's Reset button. It must not save detailed page
        // settings merely because they belong to the same module.
        var rowName = String(argument || "")
        var rowNames = Array.isArray(owner && owner.moduleOverviewNames)
            ? owner.moduleOverviewNames : (Array.isArray(owner && owner.moduleNames) ? owner.moduleNames.concat(["launcher", "bar"]) : ["launcher", "bar"])
        if (rowNames.indexOf(rowName) < 0) return false
        // Bar has a dedicated top-level surface, but its position and visual
        // capsule options are edited by the same Modules overview row as other
        // modules. Detailed Bar provider settings remain in their own page.
        if (rowName === "bar") {
            return ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"].indexOf(root) >= 0
                && path.length >= 2 && child === "bar"
        }
        if (["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"].indexOf(root) >= 0) {
            if (path.length < 2 || child !== rowName) return false
            if (root === "modules" && rowName === "launcher") return false
            return true
        }
        if (rowName === "launcher")
            return ["launcherEnabled", "launcherWidth", "launcherHeight"].indexOf(root) >= 0
        if (rowName === "notifications") return root === "notificationsCardWidth"
        return false
    }
    if (scope === "modules") {
        if (root === "moduleBottomOrder") return true
        var overviewNames = Array.isArray(owner && owner.moduleOverviewNames)
            ? owner.moduleOverviewNames : (Array.isArray(owner && owner.moduleNames) ? owner.moduleNames.concat(["launcher", "bar"]) : ["launcher", "bar"])
        if (["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"].indexOf(root) >= 0) {
            // A root replacement is expanded to visible row children below;
            // ordinary leaf diffs must match one of those rows exactly.
            if (path.length < 2) return true
            if (root === "modules" && child === "launcher") return false
            return overviewNames.indexOf(child) >= 0 && !(root === "moduleBlurEnabled" && child === "settings")
        }
        if (["launcherEnabled", "launcherWidth", "launcherHeight", "notificationsCardWidth"].indexOf(root) >= 0)
            return true
        return false
    }
    if (scope === "module") return modulePathMatches(path, argument)
    if (scope === "clock") return startsWithAny(root, ["clock"])
    if (scope === "osd") return startsWithAny(root, ["volumeOsd", "animationVolumeOsd", "playerOsd", "animationPlayerOsd", "notificationsDndOsd", "animationNotificationsDndOsd"])
    if (scope === "dashboard") return startsWithAny(root, ["dashboard"]) || root === "animationDashboardVisibilityStyle" || root === "animationDashboardVisibilityProfile" || root === "animationDashboardVisibilityDuration"
    if (scope === "dashboardModule") {
        if (root === "modules" || root === "moduleFrames" || root === "moduleBackgrounds"
                || root === "moduleBlurEnabled" || root === "moduleMonitors" || root === "geometry")
            return path.length > 1 && child === "dashboard"
        return startsWithAny(root, ["dashboard"])
            || root === "animationDashboardVisibilityStyle" || root === "animationDashboardVisibilityProfile" || root === "animationDashboardVisibilityDuration"
    }
    if (scope === "launcher") {
        if (["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"].indexOf(root) >= 0)
            return path.length < 2 || child === "launcher"
        return startsWithAny(root, ["launcher", "animationLauncher"])
    }
    if (scope === "settingsWindow") {
        if (root === "colors") return path.length < 2 || ["settingsBackground", "settingsBorder"].indexOf(child) >= 0
        if (root === "moduleBlurEnabled") return path.length < 2 || child === "settings"
        return startsWithAny(root, ["settingsGeometry", "settingsMonitorName", "settingsFont", "settingsFontSize", "settingsFontScale", "settingsUiScale", "settingsShowDescriptions", "settingsDescriptionIcon", "settingsDescriptionIconSize", "settingsDescriptionIconColor", "settingsDescriptionIconX", "settingsDescriptionIconY", "settingsSidebarActiveTabStyle", "settingsSubTabActiveTabStyle", "settingsActiveTabColor", "settingsPadding", "settingsSpacing", "settingsSearchHighlightColor", "settingsSearchHighlightBorderWidth", "settingsSearchMatchCountFontSize", "settingsSearchVisible", "settingsNavigationOrder", "settingsTabLabels", "animationSettings"])
    }
    if (scope === "general")
        return ["font", "fontSize", "fontScale", "uiScale", "ledFont", "frameBorderWidth", "frameRadius", "cornerRadiusScale", "buttonBordersEnabled", "inputBordersEnabled", "popupBordersEnabled", "cardBordersEnabled", "backgroundBlurRadius"].indexOf(root) >= 0
    if (scope === "hotkeys") return root === "hotkeyBindings"
    if (scope === "powerWindow") return startsWithAny(root, ["powerWindow", "animationPowerWindowVisibility"])

    if (scope === "cpu" && root === "colors")
        return ["topAppsCpuBarColor", "topAppsCpuBarTrackColor", "topAppsRamBarColor", "topAppsRamBarTrackColor"].indexOf(child) >= 0

    if (scope === "player")
        return startsWithAny(root, ["player", "animationPlayer"])
            && !startsWithAny(root, ["playerOsd", "animationPlayerOsd"])
    if (scope === "volume")
        return startsWithAny(root, ["volume", "animationVolume"])
            && !startsWithAny(root, ["volumeOsd", "animationVolumeOsd"])
    if (scope === "notifications")
        return root !== "notificationsCardWidth"
            && startsWithAny(root, ["notifications", "animationNotifications"])
            && !startsWithAny(root, ["notificationsDndOsd", "animationNotificationsDndOsd"])
    if (scope === "network" && root === "colors")
        return ["networkUpload", "networkDownload"].indexOf(child) >= 0

    var prefixesByScope = {
        timer: ["timer", "animationTimer"], weather: ["weather", "animationWeather"],
        cava: ["cava", "animationCava"], cpu: ["cpu", "cpuGraph", "topApps", "animationCpu"],
        network: ["network", "systemMonitor", "animationNetwork"],
        calendar: ["calendar", "animationCalendar"], mopidy: ["mopidy", "animationMopidy"]
    }
    var prefixes = prefixesByScope[scope]
    if (prefixes) return startsWithAny(root, prefixes)
    return false
}


function pathMatches(owner, scope, argument, path) {
    return profileSavePathMatches(owner, String(scope || ""), argument, path)
}

function hasKeySpecChanges(owner, spec) {
    var overrides = owner && owner.resetOverrides ? owner.resetOverrides : ({})
    spec = spec || ({})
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
    var keys = Array.isArray(spec.keys) ? spec.keys : []
    for (var k = 0; k < keys.length; ++k)
        if (present(overrides, keys[k]) && hasLeaves(overrides[keys[k]])) return true

    var prefixes = Array.isArray(spec.prefixes) ? spec.prefixes : []
    var excluded = Array.isArray(spec.exclude) ? spec.exclude : []
    var overrideKeys = Object.keys(overrides)
    for (var p = 0; p < overrideKeys.length; ++p) {
        var key = overrideKeys[p]
        if (excluded.indexOf(key) >= 0) continue
        if (startsWithAny(key, prefixes) && hasLeaves(overrides[key])) return true
    }

    var arrays = spec.arrayContains || ({})
    var arrayRoots = Object.keys(arrays)
    for (var a = 0; a < arrayRoots.length; ++a) {
        var arrayRoot = arrayRoots[a]
        var actual = Array.isArray(overrides[arrayRoot]) ? overrides[arrayRoot] : []
        var expected = Array.isArray(arrays[arrayRoot]) ? arrays[arrayRoot] : []
        for (var av = 0; av < actual.length; ++av)
            if (expected.indexOf(String(actual[av])) >= 0) return true
    }

    // Every shared text editor stores its outline under its existing font-role
    // key. Reuse the containing group's ordinary keys/prefixes for dirty state;
    // no consumer-specific outline wiring is required.
    var textOutlines = overrides.textStyleOutlineSettings || ({})
    var textOutlineRoles = Object.keys(textOutlines)
    for (var tr = 0; tr < textOutlineRoles.length; ++tr) {
        var roleId = textOutlineRoles[tr]
        if (!hasLeaves(textOutlines[roleId])) continue
        if (keys.indexOf(roleId) >= 0 || startsWithAny(roleId, prefixes)) return true
    }

    var nested = spec.nested || ({})
    var nestedRoots = Object.keys(nested)
    for (var n = 0; n < nestedRoots.length; ++n) {
        var mapName = nestedRoots[n]
        var nestedNames = Array.isArray(nested[mapName]) ? nested[mapName] : []
        for (var j = 0; j < nestedNames.length; ++j)
            if (present(overrides[mapName], nestedNames[j]) && hasLeaves(overrides[mapName][nestedNames[j]])) return true
        if (nestedNames.length === 0 && hasLeaves(overrides[mapName])) return true
    }
    return false
}

function hasChanges(owner, scope, argument) {
    if (!owner) return false
    var key = String(scope || "")
    if (key === "keys") return hasKeySpecChanges(owner, argument)
    var paths = Array.isArray(owner.resetOverridePaths) ? owner.resetOverridePaths : []
    if (!paths.length && owner.resetOverrides) {
        // Fallback for isolated callers that have not materialized the cached path list.
        paths = changedPathsFromOverrides(owner.resetOverrides)
    }
    for (var i = 0; i < paths.length; ++i)
        if (pathMatches(owner, key, argument, paths[i])) return true
    return false
}

function changedPathsFromOverrides(value, prefix, output) {
    var path = prefix || []
    var result = output || []
    if (value === null || value === undefined) return result
    if (value && typeof value === "object" && !Array.isArray(value)) {
        var keys = Object.keys(value)
        if (keys.length === 1 && keys[0] === "__reset_deleted__") {
            result.push(path.slice())
            return result
        }
        if (!keys.length) return result
        for (var i = 0; i < keys.length; ++i)
            changedPathsFromOverrides(value[keys[i]], path.concat([keys[i]]), result)
        return result
    }
    result.push(path.slice())
    return result
}
