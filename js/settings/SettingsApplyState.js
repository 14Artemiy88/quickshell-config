.pragma library

.import "SettingsSchema.js" as Schema
.import "SettingsProfiles.js" as Profiles
.import "SettingsBottomOrder.js" as BottomOrder
.import "SettingsThemes.js" as Themes
.import "../bar/BarSettings.js" as BarSettings

function migrateLegacyTopAppsMap(source) {
    var result = Object.assign({}, source || {})
    if (result.topApps !== undefined) {
        if (result.topAppsCpu === undefined) result.topAppsCpu = result.topApps
        if (result.topAppsRam === undefined) result.topAppsRam = result.topApps
        delete result.topApps
    }
    return result
}

function splitLegacyTopAppsGeometry(geometry) {
    var x = Number(geometry[0]) || 0
    var y = Number(geometry[1]) || 0
    var width = Math.max(1, Number(geometry[2]) || 315)
    var totalHeight = Math.max(7, Number(geometry[3]) || 198)
    var gap = 5
    var sectionHeight = Math.max(1, Math.floor((totalHeight - gap) / 2))
    return [[x, y, width, sectionHeight], [x, y + sectionHeight + gap, width, sectionHeight]]
}

function apply(owner, Config, o, moduleNames, defaultModuleFrames, defaultModuleBackgrounds, colorNames, defaultModuleBlurEnabled) {
        // Remove an obsolete Player time-padding override after TimerPlayer has
        // already folded it into the effective X value for this legacy snapshot.
        if (owner.resetOverrides && Object.prototype.hasOwnProperty.call(owner.resetOverrides, "playerTimeRightPadding")) {
            var migratedPlayerOverrides = Object.assign({}, owner.resetOverrides)
            migratedPlayerOverrides.playerTimeX = Number(Config.playerTimeX)
            delete migratedPlayerOverrides.playerTimeRightPadding
            owner.resetOverrides = migratedPlayerOverrides
            owner.profileMigrationPending = true
        }

        // v1781 temporarily forced the Clock frame off and persisted that value.
        // Restore the pre-existing frame behavior once when loading schema v1.
        var restoreClockFrame = Number(o.settingsSchemaVersion || 0) === 1
        if (restoreClockFrame) {
            owner.profileMigrationPending = true
            var cachedOverrides = Object.assign({}, owner.resetOverrides || {})
            if (cachedOverrides.moduleFrames && typeof cachedOverrides.moduleFrames === "object") {
                var frameOverrides = Object.assign({}, cachedOverrides.moduleFrames)
                delete frameOverrides.time
                if (Object.keys(frameOverrides).length > 0)
                    cachedOverrides.moduleFrames = frameOverrides
                else
                    delete cachedOverrides.moduleFrames
            }
            owner.resetOverrides = cachedOverrides
        }

        // Old full-snapshot files can still carry this UI-only preference inside
        // their named profiles. Recover the active value before stripping it so
        // profile migration does not change the user's expanded navigation state.
        var requestedNavigationProfile = String(o.activeProfile || "").trim()
        var rawNavigationProfiles = o.profiles && typeof o.profiles === "object" ? o.profiles : {}
        var legacyNavigationState = o.profileOverrides && o.profileOverrides.settingsNavigationCollapsedGroups
        if (o.settingsNavigationCollapsedGroups === undefined && legacyNavigationState === undefined
                && requestedNavigationProfile && rawNavigationProfiles[requestedNavigationProfile])
            legacyNavigationState = rawNavigationProfiles[requestedNavigationProfile].settingsNavigationCollapsedGroups
        if (o.settingsNavigationCollapsedGroups === undefined && legacyNavigationState !== undefined) {
            Config.settingsNavigationCollapsedGroups = Schema.normalizeSettingsNavigationCollapsedGroups(
                legacyNavigationState, Config.settingsNavigationCollapsedGroups)
            owner.profileMigrationPending = true
        }
        if (o.profileOverrides && Object.prototype.hasOwnProperty.call(o.profileOverrides, "settingsNavigationCollapsedGroups")) {
            var cleanedProfileOverrides = Object.assign({}, o.profileOverrides)
            delete cleanedProfileOverrides.settingsNavigationCollapsedGroups
            owner.resetOverrides = cleanedProfileOverrides
            owner.profileMigrationPending = true
        }
        var presetSource = o.timerPresetDefaults instanceof Array ? o.timerPresetDefaults : o.timerPresets
        if (presetSource instanceof Array) {
            var presets = []
            for (var p = 0; p < presetSource.length; ++p) {
                var value = Number(presetSource[p])
                if (isFinite(value)) presets.push(Math.max(0, Math.round(value)))
            }
            owner.timerPresetDefaults = presets
            owner.timerPresets = presets.slice()
        }
        var modules = migrateLegacyTopAppsMap(o.modules || {})
        for (var i=0; i<moduleNames.length; ++i) if (modules[moduleNames[i]] !== undefined) owner[moduleNames[i]] = !!modules[moduleNames[i]]
        if (modules.bar !== undefined) owner.bar = !!modules.bar
        if (o.barSettings !== undefined) owner.barSettings = BarSettings.normalize(o.barSettings)
        var frames = Object.assign({}, defaultModuleFrames)
        var savedFrames = migrateLegacyTopAppsMap(o.moduleFrames || {})
        for (var fi=0; fi<moduleNames.length; ++fi) if (savedFrames[moduleNames[fi]] !== undefined) frames[moduleNames[fi]] = !!savedFrames[moduleNames[fi]]
        if (savedFrames.bar !== undefined) frames.bar = !!savedFrames.bar
        if (restoreClockFrame) {
            frames.time = true
            owner.profileMigrationPending = true
        }
        // The launcher is a separate window, but shares the module-level frame toggle.
        if (savedFrames.launcher !== undefined) frames.launcher = !!savedFrames.launcher
        owner.moduleFrames = frames
        var backgrounds = Object.assign({}, defaultModuleBackgrounds)
        var savedBackgrounds = migrateLegacyTopAppsMap(o.moduleBackgrounds || {})
        for (var bi=0; bi<moduleNames.length; ++bi) if (savedBackgrounds[moduleNames[bi]] !== undefined) backgrounds[moduleNames[bi]] = !!savedBackgrounds[moduleNames[bi]]
        if (savedBackgrounds.bar !== undefined) backgrounds.bar = !!savedBackgrounds.bar
        // The launcher is a separate window, but shares the module-level background toggle.
        if (savedBackgrounds.launcher !== undefined) backgrounds.launcher = !!savedBackgrounds.launcher
        owner.moduleBackgrounds = backgrounds

        // Individual blur toggles were introduced after the legacy Player-only
        // switch. Prefer the new map when present; migrate old Player settings.
        var blurEnabled = Object.assign({}, defaultModuleBlurEnabled || {})
        var savedBlurEnabled = migrateLegacyTopAppsMap(o.moduleBlurEnabled || {})
        var blurNames = moduleNames.concat(["launcher", "bar", "settings"])
        for (var bli = 0; bli < blurNames.length; ++bli) {
            var blurName = blurNames[bli]
            if (savedBlurEnabled[blurName] !== undefined)
                blurEnabled[blurName] = !!savedBlurEnabled[blurName]
        }
        if (savedBlurEnabled.player === undefined && o.playerBlurEnabled !== undefined)
            blurEnabled.player = !!o.playerBlurEnabled
        owner.moduleBlurEnabled = blurEnabled
        Config.playerBlurEnabled = !!blurEnabled.player

        var monitors = {}
        var savedMonitors = migrateLegacyTopAppsMap(o.moduleMonitors || {})
        for (var mi=0; mi<moduleNames.length; ++mi) {
            var monitorValue = savedMonitors[moduleNames[mi]]
            if (monitorValue !== undefined && String(monitorValue).trim() !== "")
                monitors[moduleNames[mi]] = String(monitorValue)
        }
        // Launcher has its own row in Modules, but uses the same monitor/geometry system.
        if (savedMonitors.launcher !== undefined && String(savedMonitors.launcher).trim() !== "")
            monitors.launcher = String(savedMonitors.launcher)
        if (savedMonitors.bar !== undefined && String(savedMonitors.bar).trim() !== "")
            monitors.bar = String(savedMonitors.bar)
        owner.moduleMonitors = monitors

        // Normalize the shared Bottom stack as a strict permutation of the
        // supported modules. Missing or invalid entries from older snapshots
        // inherit the stable release defaults, and unknown IDs are discarded.
        var bottomOrderDefaults = Array.isArray(owner.defaultModuleBottomOrder)
            ? owner.defaultModuleBottomOrder : []
        owner.moduleBottomOrder = BottomOrder.normalize(o.moduleBottomOrder, bottomOrderDefaults)

        if (o.geometry) {
            var g = Object.assign({}, owner.geometry)
            for (var k in o.geometry) if (o.geometry[k] && o.geometry[k].length === 4) g[k] = o.geometry[k].map(Number)

            // Split the legacy combined Top Apps window into independently movable CPU/RAM windows.
            var legacyTopAppsGeometry = o.geometry.topApps
            if (legacyTopAppsGeometry && legacyTopAppsGeometry.length === 4) {
                var splitTopApps = splitLegacyTopAppsGeometry(legacyTopAppsGeometry)
                if (!o.geometry.topAppsCpu) g.topAppsCpu = splitTopApps[0]
                if (!o.geometry.topAppsRam) g.topAppsRam = splitTopApps[1]
            }
            delete g.topApps

            // v408 placed Mopidy over the default Networks surface, so its input
            // could be intercepted even though the module was visibly rendered.
            // Migrate only the untouched old default; preserve any user-moved layout.
            var mopidyGeometry = g.mopidy
            if (mopidyGeometry && mopidyGeometry.length === 4
                    && Number(mopidyGeometry[0]) === 330
                    && Number(mopidyGeometry[1]) === 730
                    && Number(mopidyGeometry[2]) === 300
                    && Number(mopidyGeometry[3]) === 150) {
                g.mopidy = [330, 865, 300, 150]
            }

            owner.geometry = g
        }

        // Notification width moved into the module layout controls. Keep the
        // legacy scalar in sync even when loading settings without a geometry map.
        var notificationGeometry = Object.assign({}, owner.geometry || {})
        var notificationValues = (notificationGeometry.notifications || [-999999, 16, 380, 0]).slice()
        notificationValues[2] = Math.max(280, Math.min(600,
            Number(Config.notificationsCardWidth) || Number(notificationValues[2]) || 380))
        var notificationHeight = Number(notificationValues[3])
        notificationValues[3] = isFinite(notificationHeight) && notificationHeight > 0
            ? Math.min(10000, Math.round(notificationHeight)) : 0
        notificationGeometry.notifications = notificationValues
        owner.geometry = notificationGeometry

        if (o.settingsGeometry && o.settingsGeometry.length === 4) {
            owner.settingsGeometry = o.settingsGeometry.map(Number)
        }
        if (o.settingsMonitorName !== undefined && String(o.settingsMonitorName).trim() !== "") {
            owner.settingsMonitorName = String(o.settingsMonitorName)
        }
        var colors = o.colors || {}
        for (var j=0; j<colorNames.length; ++j) {
            var name = colorNames[j]
            if (colors[name] !== undefined)
                Config[name] = Schema.normalizeSavedColor(colors[name], String(Config[name]))
        }
        if (o.profiles !== undefined && o.profiles && typeof o.profiles === "object") {
            var sparseProfiles = String(o.profileStorageFormat || "") === Profiles.SPARSE_FORMAT
            var hasLegacyPlayerTimePadding = false
            for (var playerProfileName in o.profiles) {
                if (!Object.prototype.hasOwnProperty.call(o.profiles, playerProfileName)) continue
                var playerProfile = o.profiles[playerProfileName]
                if (playerProfile && Object.prototype.hasOwnProperty.call(playerProfile, "playerTimeRightPadding")) {
                    hasLegacyPlayerTimePadding = true
                    break
                }
            }
            var normalizedProfiles = Schema.normalizeProfiles(o.profiles, sparseProfiles)
            if (hasLegacyPlayerTimePadding) owner.profileMigrationPending = true
            if (sparseProfiles) {
                owner.profileStorageFormat = Profiles.SPARSE_FORMAT
                if (restoreClockFrame) {
                    var frameRestoredProfiles = {}
                    for (var frameProfileName in normalizedProfiles) {
                        if (!Object.prototype.hasOwnProperty.call(normalizedProfiles, frameProfileName)) continue
                        var expandedFrameProfile = Profiles.expandProfile(owner, normalizedProfiles[frameProfileName])
                        if (!expandedFrameProfile) continue
                        var profileFrames = Object.assign({}, expandedFrameProfile.moduleFrames || {})
                        profileFrames.time = true
                        expandedFrameProfile.moduleFrames = profileFrames
                        Profiles.setOwn(frameRestoredProfiles, frameProfileName, Profiles.sparseProfile(owner, expandedFrameProfile))
                    }
                    normalizedProfiles = frameRestoredProfiles
                    owner.profileMigrationPending = true
                }
                owner.profiles = normalizedProfiles

                // Upgrade existing sparse profiles that omit colors. Older
                // sparse profiles inherited these values from release defaults;
                // pin their currently resolved palette once so future default
                // changes cannot keep shifting the same profile on each launch.
                var pinnedProfiles = {}
                var needsColorPinning = false
                var needsLegacyNavigationCleanup = false
                for (var sparseProfileName in normalizedProfiles) {
                    if (!Object.prototype.hasOwnProperty.call(normalizedProfiles, sparseProfileName)) continue
                    var storedProfile = normalizedProfiles[sparseProfileName]
                    if (storedProfile && Object.prototype.hasOwnProperty.call(storedProfile, "settingsNavigationCollapsedGroups")) {
                        storedProfile = Object.assign({}, storedProfile)
                        delete storedProfile.settingsNavigationCollapsedGroups
                        needsLegacyNavigationCleanup = true
                    }
                    var storedProfileColors = storedProfile && storedProfile.colors
                    var missingProfileColor = false
                    for (var colorIndex = 0; colorIndex < colorNames.length; ++colorIndex) {
                        if (!storedProfileColors || storedProfileColors[colorNames[colorIndex]] === undefined) {
                            missingProfileColor = true
                            break
                        }
                    }
                    if (missingProfileColor) needsColorPinning = true
                    var expandedProfile = Profiles.expandProfile(owner, storedProfile)
                    Profiles.setOwn(pinnedProfiles, sparseProfileName, Profiles.sparseProfile(owner, expandedProfile))
                }
                if (needsColorPinning || needsLegacyNavigationCleanup) {
                    owner.profiles = pinnedProfiles
                    owner.profileMigrationPending = true
                }
            } else {
                // Legacy full snapshots can predate settings added by newer
                // releases. Fill missing top-level and nested values from the
                // captured defaults before diffing, so new launcher fields,
                // module toggles, geometry, and colors inherit valid defaults
                // instead of turning the entire old snapshot into a replacement.
                var completedLegacyProfiles = {}
                for (var legacyProfileName in normalizedProfiles) {
                    if (!Object.prototype.hasOwnProperty.call(normalizedProfiles, legacyProfileName)) continue
                    var legacyProfileSource = Object.assign({}, normalizedProfiles[legacyProfileName])
                    delete legacyProfileSource.settingsNavigationCollapsedGroups
                    var completedLegacyProfile = Profiles.completeLegacySnapshot(
                        owner.profileDefaults || {}, legacyProfileSource)
                    if (restoreClockFrame) {
                        var legacyProfileFrames = Object.assign({}, completedLegacyProfile.moduleFrames || {})
                        legacyProfileFrames.time = true
                        completedLegacyProfile.moduleFrames = legacyProfileFrames
                        owner.profileMigrationPending = true
                    }
                    if (Number(o.settingsSchemaVersion || 0) < 1
                            && normalizedProfiles[legacyProfileName].animationTimerOptionsVisibilityStyle === undefined) {
                        completedLegacyProfile.animationTimerOptionsVisibilityStyle = String(
                            completedLegacyProfile.animationTimerVisibilityStyle !== undefined
                                ? completedLegacyProfile.animationTimerVisibilityStyle
                                : (Config.animationTimerOptionsVisibilityStyle || "fade"))
                    }
                    Profiles.setOwn(completedLegacyProfiles, legacyProfileName, completedLegacyProfile)
                }
                owner.profiles = Profiles.sparsifyProfiles(owner, completedLegacyProfiles)
                owner.profileStorageFormat = Profiles.SPARSE_FORMAT
                owner.profileMigrationPending = true
            }
            owner.rebuildProfileList()
        } else if (String(o.profileStorageFormat || "") === Profiles.SPARSE_FORMAT) {
            owner.profileStorageFormat = Profiles.SPARSE_FORMAT
        }
        owner.customThemes = Schema.normalizeCustomThemes(
            o.customThemes !== undefined ? o.customThemes : (owner.customThemes || {}),
            Themes.palette("14 Theme", {}))

        var requestedProfile = o.activeProfile !== undefined
            ? String(o.activeProfile).trim()
            : String(owner.activeProfile || "").trim()
        // Older snapshots can retain an active-profile name after the profile
        // was deleted, or after malformed profile entries were filtered out.
        // Never leave the UI pointing at a profile that cannot be loaded/reset.
        owner.activeProfile = requestedProfile !== ""
                && owner.profiles
                && Object.prototype.hasOwnProperty.call(owner.profiles, requestedProfile)
            ? requestedProfile
            : ""

        // Old settings can retain the name of a custom theme that was renamed
        // or deleted, or an active theme unavailable in the current release.
        // Keep the loaded color values untouched: select an exact matching
        // available palette when possible, otherwise use a valid default name
        // and let the UI correctly represent those colors as modified.
        var requestedTheme = o.activeTheme !== undefined
            ? String(o.activeTheme)
            : String(owner.activeTheme || "14 Theme")
        var themeNames = Themes.builtinThemeNames.slice()
        Object.keys(owner.customThemes || {}).sort(function(a, b) { return a.localeCompare(b) }).forEach(function(name) {
            if (themeNames.indexOf(name) < 0) themeNames.push(name)
        })
        if (themeNames.indexOf(requestedTheme) >= 0) {
            owner.activeTheme = requestedTheme
        } else {
            var matchingTheme = ""
            for (var ti = 0; ti < themeNames.length; ++ti) {
                var candidatePalette = Themes.palette(themeNames[ti], owner.customThemes)
                var matches = true
                for (var ci = 0; ci < colorNames.length; ++ci) {
                    var colorKey = colorNames[ci]
                    // Older snapshots naturally lack color keys introduced in
                    // later releases. Compare only colors actually persisted;
                    // the missing keys are migrated from the resolved palette
                    // below instead of preventing an otherwise exact match.
                    if (colors[colorKey] === undefined) continue
                    if (candidatePalette[colorKey] === undefined
                            || String(Schema.normalizeSavedColor(colors[colorKey], String(Config[colorKey]))) !== String(candidatePalette[colorKey])) {
                        matches = false
                        break
                    }
                }
                if (matches) {
                    matchingTheme = themeNames[ti]
                    break
                }
            }
            owner.activeTheme = matchingTheme || "14 Theme"
        }

        // Color keys added in newer releases were absent from old root-level
        // color maps. Initialize only those missing keys from the resolved
        // active palette so a custom theme keeps its identity after upgrade.
        var resolvedPalette = Themes.palette(owner.activeTheme, owner.customThemes)
        for (var missingColorIndex = 0; missingColorIndex < colorNames.length; ++missingColorIndex) {
            var missingColorName = colorNames[missingColorIndex]
            if (colors[missingColorName] === undefined && resolvedPalette[missingColorName] !== undefined)
                Config[missingColorName] = resolvedPalette[missingColorName]
        }
        owner.rebuildProfileList()
        owner.loaded = true
        owner.themeStateRevision++
        owner.changed()


}
