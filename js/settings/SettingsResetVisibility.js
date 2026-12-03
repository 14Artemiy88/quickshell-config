.pragma library

// Determines reset-button visibility from the cached sparse profile override map.
// Kept as a pure helper so the exact production logic can be exercised by QML tests.
function hasResetChanges(root, activeProfile, profiles, colorNames, scope, argument) {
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
            return hasResetChanges(root, activeProfile, profiles, colorNames, "module", "launcher") || hasPrefixed(["launcher"])
        if (scope === "themes") {
            // Theme identity can change while keeping an identical palette, so
            // include activeTheme as well as any changed palette color.
            return hasAny(["activeTheme"]) || hasResetChanges(root, activeProfile, profiles, colorNames, "colors", colorNames)
        }
        if (scope === "all") {
            // A theme can change its identity while producing the same effective
            // palette, so activeTheme must be considered in addition to colors.
            return hasAny(["activeTheme"]) || ["general", "clock", "timer", "player", "weather", "cava", "cpu", "network", "volume", "osd", "calendar", "settingsWindow", "mopidy", "launcher", "dashboard", "notifications", "modules"].some(function(item) {
                return hasResetChanges(root, activeProfile, profiles, colorNames, item)
            }) || hasResetChanges(root, activeProfile, profiles, colorNames, "hotkeys") || hasResetChanges(root, activeProfile, profiles, colorNames, "colors", colorNames)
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

