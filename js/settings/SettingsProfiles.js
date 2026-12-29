.pragma library

.import "SettingsScopeRegistry.js" as ScopeRegistry



function normalizeAnimationProfileValue(value) {
    var name = String(value === undefined || value === null ? "" : value).trim().toLowerCase()
    var legacy = {
        standard: "ease-out", spatial: "ease-out", effects: "ease-in",
        expressive: "ease-in-out", expressivespatial: "ease-out", expressiveeffects: "ease-in"
    }
    if (name === "none" || name === "linear" || name === "ease" || name === "ease-in"
            || name === "ease-out" || name === "ease-in-out") return name
    if (Object.prototype.hasOwnProperty.call(legacy, name)) return legacy[name]
    var match = name.match(/^cubic-bezier\(\s*([^)]*)\s*\)$/i)
    if (!match) return ""
    var parts = match[1].split(",")
    if (parts.length !== 4) return ""
    var values = []
    for (var i = 0; i < 4; ++i) {
        var number = Number(String(parts[i]).trim())
        if (!isFinite(number)) return ""
        values.push(number)
    }
    if (values[0] < 0 || values[0] > 1 || values[2] < 0 || values[2] > 1) return ""
    var formatted = []
    for (var j = 0; j < 4; ++j) formatted.push(String(Math.round(values[j] * 1000) / 1000))
    return "cubic-bezier(" + formatted.join(", ") + ")"
}

var SPARSE_FORMAT = "sparse-v1"
var PROFILE_SETTINGS_SCHEMA_VERSION = 1
var REPLACE_MARKER = "__profile_replace__"
var MAX_PROFILE_NAME_LENGTH = 32


// v1864: calendar arrows now have independent Y offsets. Preserve the former
// shared offset for both arrows unless a profile/override already has a more
// specific value, then remove the obsolete shared key.
function migrateLegacyCalendarArrowY(target) {
    if (!isObject(target) || !Object.prototype.hasOwnProperty.call(target, "calendarArrowY"))
        return false
    var legacyY = Number(target.calendarArrowY)
    if (isFinite(legacyY)) {
        var normalizedY = Math.max(-20, Math.min(20, Math.round(legacyY)))
        if (target.calendarPreviousY === undefined) target.calendarPreviousY = normalizedY
        if (target.calendarNextY === undefined) target.calendarNextY = normalizedY
    }
    delete target.calendarArrowY
    return true
}

// Power Window used Dashboard's visibility animation until settings schema
// v5. Migrate only when loading an older persisted document; doing this during
// every profile normalization would incorrectly couple new sparse profiles.
function migratePowerWindowVisibilityFromDashboard(target) {
    if (!isObject(target)) return false
    var pairs = [
        ["animationPowerWindowVisibilityStyle", "animationDashboardVisibilityStyle"],
        ["animationPowerWindowVisibilityProfile", "animationDashboardVisibilityProfile"],
        ["animationPowerWindowVisibilityDuration", "animationDashboardVisibilityDuration"]
    ]
    var changed = false
    for (var i = 0; i < pairs.length; ++i) {
        var destination = pairs[i][0]
        var source = pairs[i][1]
        if (!Object.prototype.hasOwnProperty.call(target, destination)
                && Object.prototype.hasOwnProperty.call(target, source)) {
            target[destination] = clone(target[source])
            changed = true
        }
    }
    return changed
}

// Schema v9: hibernation became an independently configurable Power Window
// action. Add it once to the exact four-action set used by older releases;
// runtime normalization must not infer this legacy shape because users can
// now intentionally disable hibernation and keep the other four actions.
function migrateLegacyPowerWindowHibernate(target) {
    if (!isObject(target) || !Array.isArray(target.powerWindowEnabledActions)) return false
    var values = target.powerWindowEnabledActions
    var legacyIds = ["lock", "suspend", "reboot", "poweroff"]
    if (values.length !== legacyIds.length) return false
    var seen = []
    for (var i = 0; i < values.length; ++i) {
        var id = String(values[i] === undefined || values[i] === null ? "" : values[i])
        if (legacyIds.indexOf(id) < 0 || seen.indexOf(id) >= 0) return false
        seen.push(id)
    }
    if (seen.length !== legacyIds.length) return false
    var migrated = values.map(function(value) { return String(value) })
    migrated.push("hibernate")
    target.powerWindowEnabledActions = migrated
    return true
}

// v1872: Network Upload/Download icons now own independent complete styles.
// Preserve the former shared size and per-direction Y offsets in profile,
// override and legacy snapshot layers before defaults are merged into them.
function migrateLegacyNetworkIconStyle(target) {
    if (!isObject(target)) return false
    var changed = false
    var hasLegacySize = Object.prototype.hasOwnProperty.call(target, "networkIconSize")
    var legacySize = Number(target.networkIconSize)
    var roles = ["networkUpload", "networkDownload"]
    for (var i = 0; i < roles.length; ++i) {
        var role = roles[i]
        var sizeKey = role + "IconSize"
        var yKey = role + "IconY"
        var legacyYKey = role + "IconOffsetY"
        if (hasLegacySize && target[sizeKey] === undefined && isFinite(legacySize))
            target[sizeKey] = Math.max(8, Math.min(40, Math.round(legacySize)))
        if (Object.prototype.hasOwnProperty.call(target, legacyYKey)) {
            var legacyY = Number(target[legacyYKey])
            if (target[yKey] === undefined && isFinite(legacyY))
                target[yKey] = Math.max(-24, Math.min(24, Math.round(legacyY)))
            delete target[legacyYKey]
            changed = true
        }
    }
    if (hasLegacySize) {
        delete target.networkIconSize
        changed = true
    }
    return changed
}

// v1851: Player time's old right padding is now the same control as X.
// Preserve the displayed right edge by folding the old padding into X, then
// drop the obsolete key from every profile/override snapshot.
function migrateLegacyPlayerTimeRightPadding(target) {
    if (!isObject(target) || !Object.prototype.hasOwnProperty.call(target, "playerTimeRightPadding"))
        return false
    var padding = Number(target.playerTimeRightPadding)
    var offsetX = target.playerTimeX === undefined ? 0 : Number(target.playerTimeX)
    if (isFinite(padding) && isFinite(offsetX))
        target.playerTimeX = Math.max(-100, Math.min(100, Math.round(offsetX - padding)))
    delete target.playerTimeRightPadding
    return true
}

// v1819 migration: a single OSD timeout-indicator preference previously drove
// Volume, Player and DND together. Fan out that legacy value while retaining any
// explicit per-presentation overrides already present in the profile.
function migrateLegacyOsdTimeoutIndicatorSettings(target) {
    if (!isObject(target)) return false
    var legacyKeys = ["osdShowTimeoutIndicator", "osdTimeoutIndicatorColor", "osdTimeoutIndicatorStyle", "osdTimeoutIndicatorDirection"]
    var suffixes = ["ShowTimeoutIndicator", "TimeoutIndicatorColor", "TimeoutIndicatorStyle", "TimeoutIndicatorDirection"]
    var changed = false
    var hasLegacy = false
    for (var li = 0; li < legacyKeys.length; ++li)
        if (Object.prototype.hasOwnProperty.call(target, legacyKeys[li])) hasLegacy = true
    if (!hasLegacy) return false
    var prefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
    for (var pi = 0; pi < prefixes.length; ++pi) {
        for (var si = 0; si < suffixes.length; ++si) {
            var legacyKey = legacyKeys[si]
            var nextKey = prefixes[pi] + suffixes[si]
            if (target[nextKey] === undefined && target[legacyKey] !== undefined) {
                target[nextKey] = clone(target[legacyKey])
                changed = true
            }
        }
    }
    for (var di = 0; di < legacyKeys.length; ++di) {
        if (Object.prototype.hasOwnProperty.call(target, legacyKeys[di])) {
            delete target[legacyKeys[di]]
            changed = true
        }
    }
    return changed
}

// v6 migration: split the shared System OSD notification-card setting into
// independent Volume, Player and DND values, preserving explicit new choices.
function migrateLegacyOsdIntegrationSettings(target) {
    if (!isObject(target) || !Object.prototype.hasOwnProperty.call(target, "osdIntegrateWithNotifications"))
        return false
    var legacyValue = typeof target.osdIntegrateWithNotifications === "boolean"
        ? target.osdIntegrateWithNotifications : false
    var prefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
    for (var i = 0; i < prefixes.length; ++i) {
        var key = prefixes[i] + "IntegrateWithNotifications"
        if (typeof target[key] !== "boolean") target[key] = legacyValue
    }
    delete target.osdIntegrateWithNotifications
    return true
}

// Profile catalogs are dictionaries keyed by user-controlled names. Define
// keys explicitly so names such as "__proto__" remain ordinary JSON keys
// instead of invoking Object.prototype setters.
function setOwn(object, key, value) {
    Object.defineProperty(object, String(key), {
        value: value, enumerable: true, configurable: true, writable: true
    })
}

function copyProfileMap(source) {
    var result = {}
    if (!isObject(source)) return result
    var names = Object.keys(source)
    for (var i = 0; i < names.length; ++i)
        setOwn(result, names[i], clone(source[names[i]]))
    return result
}

function hasProfile(owner, name) {
    return !!(owner && isObject(owner.profiles)
        && Object.prototype.hasOwnProperty.call(owner.profiles, String(name)))
}

function normalizedProfileName(value) {
    return String(value === undefined || value === null ? "" : value).trim()
}

function clone(value) {
    if (value === undefined) return undefined
    return JSON.parse(JSON.stringify(value))
}

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function sameValue(a, b) {
    if (a === b) return true
    if (a === null || b === null || a === undefined || b === undefined) return a === b
    if (Array.isArray(a) || Array.isArray(b)) {
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length) return false
        for (var i = 0; i < a.length; ++i) if (!sameValue(a[i], b[i])) return false
        return true
    }
    if (isObject(a) && isObject(b)) {
        var ak = Object.keys(a).sort()
        var bk = Object.keys(b).sort()
        if (ak.length !== bk.length) return false
        for (var j = 0; j < ak.length; ++j) {
            if (ak[j] !== bk[j] || !sameValue(a[ak[j]], b[bk[j]])) return false
        }
        return true
    }
    return false
}

// UI dirty-state needs path-level deletions. The persisted profile diff uses a
// whole-object replacement marker when a map key is removed, but that loses
// which module row changed and causes every scoped Save/Reset indicator to
// become ambiguous. This cache-only diff keeps deleted children explicit.
function diffResetVisibilityValue(base, current) {
    if (sameValue(base, current)) return undefined
    if (isObject(base) && isObject(current)) {
        var out = {}
        var baseKeys = Object.keys(base)
        var currentKeys = Object.keys(current)
        for (var i = 0; i < baseKeys.length; ++i) {
            var key = baseKeys[i]
            if (!Object.prototype.hasOwnProperty.call(current, key)) {
                out[key] = { __reset_deleted__: true }
                continue
            }
            var delta = diffResetVisibilityValue(base[key], current[key])
            if (delta !== undefined) out[key] = delta
        }
        for (var j = 0; j < currentKeys.length; ++j) {
            var currentKey = currentKeys[j]
            if (!Object.prototype.hasOwnProperty.call(base, currentKey))
                out[currentKey] = clone(current[currentKey])
        }
        return out
    }
    return clone(current)
}

// Return only values that differ from the captured application defaults.
// Arrays are atomic values; objects are diffed recursively to keep nested
// structures such as colors, module toggles and geometry compact too.
function diffValue(base, current) {
    if (sameValue(base, current)) return undefined

    if (isObject(base) && isObject(current)) {
        var baseKeys = Object.keys(base)
        var currentKeys = Object.keys(current)
        for (var m = 0; m < baseKeys.length; ++m) {
            if (!Object.prototype.hasOwnProperty.call(current, baseKeys[m])) {
                var replacement = {}
                replacement[REPLACE_MARKER] = clone(current)
                return replacement
            }
        }
        var out = {}
        for (var i = 0; i < currentKeys.length; ++i) {
            var key = currentKeys[i]
            var delta = diffValue(base[key], current[key])
            if (delta !== undefined) out[key] = delta
        }
        return out
    }

    return clone(current)
}

function mergeValue(base, delta) {
    if (isObject(delta) && Object.keys(delta).length === 1 && Object.prototype.hasOwnProperty.call(delta, REPLACE_MARKER))
        return clone(delta[REPLACE_MARKER])

    if (isObject(base) && isObject(delta)) {
        var merged = clone(base)
        for (var key in delta) {
            if (!Object.prototype.hasOwnProperty.call(delta, key)) continue
            merged[key] = mergeValue(base[key], delta[key])
        }
        return merged
    }
    return clone(delta)
}

function profileBase(owner) {
    var base = clone(owner.profileDefaults || {})
    // Weather credentials belong to the installation, not to a visual profile.
    delete base.weatherToken
    return base
}


var STORAGE_FORMAT = "profile-overrides-v1"

// Expand the compact settings file back into the effective flat snapshot used
// by the existing QML settings adapters. The active profile is the base;
// profileOverrides contains only deliberate differences from that profile.

function fallbackNavigationOrder(source) {
    var groupOrder = ["appearance", "modules", "dashboard", "launcher", "bar", "notifications", "general"]
    var defaults = {
        appearance: ["themes", "interface", "settingsWindow"],
        modules: ["modules", "time", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "osd", "calendar"],
        dashboard: ["dashboard"],
        launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"],
        bar: ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"],
        notifications: ["notifications", "notificationsDnd"],
        general: ["general", "hotkeys", "powerWindow"]
    }
    var input = source && typeof source === "object" && !Array.isArray(source) ? source : {}
    var result = { groupOrder: [], pagesByGroup: {}, standalonePages: [] }
    var seenGroups = {}
    var savedStandaloneCandidates = Array.isArray(input.standalonePages) ? input.standalonePages : []
    var validNavigationPages = {}
    for (var validNavigationGroupIndex = 0; validNavigationGroupIndex < groupOrder.length; ++validNavigationGroupIndex) {
        var validNavigationGroupId = groupOrder[validNavigationGroupIndex]
        for (var validNavigationPageIndex = 0; validNavigationPageIndex < defaults[validNavigationGroupId].length; ++validNavigationPageIndex)
            validNavigationPages[defaults[validNavigationGroupId][validNavigationPageIndex]] = true
    }
    var standaloneCandidateSet = {}
    for (var standaloneCandidateIndex = 0; standaloneCandidateIndex < savedStandaloneCandidates.length; ++standaloneCandidateIndex) {
        var standaloneCandidateId = savedStandaloneCandidates[standaloneCandidateIndex]
        if (typeof standaloneCandidateId === "string" && validNavigationPages[standaloneCandidateId] === true)
            standaloneCandidateSet[standaloneCandidateId] = true
    }
    var savedGroups = Array.isArray(input.groupOrder) ? input.groupOrder : []
    for (var g = 0; g < savedGroups.length; ++g) {
        var groupId = savedGroups[g]
        var standalonePageId = typeof groupId === "string" && groupId.indexOf("standalone:") === 0
            ? groupId.slice("standalone:".length) : ""
        var validFolder = typeof groupId === "string" && !!defaults[groupId]
        var validStandalone = standalonePageId !== "" && standaloneCandidateSet[standalonePageId] === true
        if ((validFolder || validStandalone) && !seenGroups[groupId]) {
            seenGroups[groupId] = true
            result.groupOrder.push(groupId)
        }
    }
    for (var dg = 0; dg < groupOrder.length; ++dg)
        if (!seenGroups[groupOrder[dg]]) result.groupOrder.push(groupOrder[dg])
    var savedPages = input.pagesByGroup && typeof input.pagesByGroup === "object" && !Array.isArray(input.pagesByGroup) ? input.pagesByGroup : {}
    var barPageIds = defaults.bar
    var savedBarItems = Array.isArray(savedPages.bar) ? savedPages.bar : []
    var barHasDefaultMembers = false
    for (var barPageIndex = 0; barPageIndex < barPageIds.length; ++barPageIndex) {
        var barPageId = barPageIds[barPageIndex]
        if (savedBarItems.indexOf(barPageId) >= 0) { barHasDefaultMembers = true; break }
        var assignedElsewhere = standaloneCandidateSet[barPageId] === true
        for (var savedPageGroupId in savedPages) {
            if (savedPageGroupId === "bar" || !Object.prototype.hasOwnProperty.call(savedPages, savedPageGroupId)) continue
            var savedPageGroupItems = Array.isArray(savedPages[savedPageGroupId]) ? savedPages[savedPageGroupId] : []
            if (savedPageGroupItems.indexOf(barPageId) >= 0) { assignedElsewhere = true; break }
        }
        if (!assignedElsewhere) { barHasDefaultMembers = true; break }
    }
    if (savedGroups.indexOf("bar") < 0) {
        var missingBarIndex = result.groupOrder.indexOf("bar")
        if (missingBarIndex >= 0) {
            result.groupOrder.splice(missingBarIndex, 1)
            if (barHasDefaultMembers) {
                var launcherGroupIndex = result.groupOrder.indexOf("launcher")
                result.groupOrder.splice(launcherGroupIndex >= 0 ? launcherGroupIndex + 1 : result.groupOrder.length, 0, "bar")
            }
        }
    } else if (!barHasDefaultMembers) {
        var emptyBarGroupIndex = result.groupOrder.indexOf("bar")
        if (emptyBarGroupIndex >= 0) result.groupOrder.splice(emptyBarGroupIndex, 1)
    }
    var validPages = {}
    for (var validGroupIndex = 0; validGroupIndex < groupOrder.length; ++validGroupIndex) {
        var validGroupId = groupOrder[validGroupIndex]
        for (var validPageIndex = 0; validPageIndex < defaults[validGroupId].length; ++validPageIndex)
            validPages[defaults[validGroupId][validPageIndex]] = true
    }
    var seenPages = {}
    for (var p = 0; p < groupOrder.length; ++p) {
        var id = groupOrder[p]
        var pages = []
        var candidates = Array.isArray(savedPages[id]) ? savedPages[id] : []
        for (var c = 0; c < candidates.length; ++c) {
            var pageId = candidates[c]
            if (typeof pageId === "string" && validPages[pageId] && !seenPages[pageId]) {
                seenPages[pageId] = true
                pages.push(pageId)
            }
        }
        result.pagesByGroup[id] = pages
    }
    var savedStandalone = savedStandaloneCandidates
    for (var standaloneIndex = 0; standaloneIndex < savedStandalone.length; ++standaloneIndex) {
        var standalonePageId = savedStandalone[standaloneIndex]
        if (typeof standalonePageId === "string" && validPages[standalonePageId] && !seenPages[standalonePageId]) {
            seenPages[standalonePageId] = true
            result.standalonePages.push(standalonePageId)
        }
    }
    for (var defaultGroupIndex = 0; defaultGroupIndex < groupOrder.length; ++defaultGroupIndex) {
        var defaultGroupId = groupOrder[defaultGroupIndex]
        for (var d = 0; d < defaults[defaultGroupId].length; ++d) {
            var defaultPageId = defaults[defaultGroupId][d]
            if (!seenPages[defaultPageId]) {
                result.pagesByGroup[defaultGroupId].push(defaultPageId)
                seenPages[defaultPageId] = true
            }
        }
    }
    // Preserve sortable top-level slots for standalone tabs. Profiles saved
    // before mixed folder/tab ordering are upgraded by appending missing slots.
    var normalizedTopLevelOrder = []
    var seenStandaloneTokens = {}
    for (var topLevelIndex = 0; topLevelIndex < result.groupOrder.length; ++topLevelIndex) {
        var topLevelId = result.groupOrder[topLevelIndex]
        if (topLevelId.indexOf("standalone:") === 0) {
            var tokenPageId = topLevelId.slice("standalone:".length)
            if (result.standalonePages.indexOf(tokenPageId) < 0 || seenStandaloneTokens[tokenPageId])
                continue
            seenStandaloneTokens[tokenPageId] = true
        }
        normalizedTopLevelOrder.push(topLevelId)
    }
    for (var tokenIndex = 0; tokenIndex < result.standalonePages.length; ++tokenIndex) {
        var missingTokenPageId = result.standalonePages[tokenIndex]
        if (!seenStandaloneTokens[missingTokenPageId]) {
            normalizedTopLevelOrder.push("standalone:" + missingTokenPageId)
            seenStandaloneTokens[missingTokenPageId] = true
        }
    }
    result.groupOrder = normalizedTopLevelOrder
    return result
}

function fallbackNavigationOrderFromLegacy(source) {
    var defaults = fallbackNavigationOrder(null)
    var pagesByGroup = {}
    for (var i = 0; i < defaults.groupOrder.length; ++i) pagesByGroup[defaults.groupOrder[i]] = []
    var seen = {}, saved = Array.isArray(source) ? source : []
    for (var j = 0; j < saved.length; ++j) {
        var pageId = saved[j]
        if (typeof pageId !== "string" || seen[pageId]) continue
        for (var g = 0; g < defaults.groupOrder.length; ++g) {
            var groupId = defaults.groupOrder[g]
            if (defaults.pagesByGroup[groupId].indexOf(pageId) >= 0) {
                pagesByGroup[groupId].push(pageId)
                seen[pageId] = true
                break
            }
        }
    }
    return fallbackNavigationOrder({ groupOrder: defaults.groupOrder, pagesByGroup: pagesByGroup })
}

function normalizeNavigationOrderForOwner(owner, source) {
    return owner && typeof owner.normalizeSettingsNavigationOrder === "function"
        ? owner.normalizeSettingsNavigationOrder(source) : fallbackNavigationOrder(source)
}

function legacyNavigationOrderForOwner(owner, source) {
    return owner && typeof owner.settingsNavigationOrderFromLegacyTabOrder === "function"
        ? owner.settingsNavigationOrderFromLegacyTabOrder(source) : fallbackNavigationOrderFromLegacy(source)
}

function migrateLegacyNavigationOrderObject(owner, value) {
    if (!isObject(value)) return false
    var changed = false
    if (value.settingsNavigationOrder === undefined && value.settingsTabOrder !== undefined) {
        value.settingsNavigationOrder = legacyNavigationOrderForOwner(owner, value.settingsTabOrder)
        changed = true
    }
    if (value.settingsTabOrder !== undefined) {
        delete value.settingsTabOrder
        changed = true
    }
    return changed
}

function expandStoredSettings(owner, stored) {
    if (!stored || typeof stored !== "object") return clone(stored)
    if (stored.settingsPersistenceFormat !== STORAGE_FORMAT) {
        var legacySnapshot = clone(stored)
        var legacySnapshotMigrated = migrateLegacyCalendarArrowY(legacySnapshot)
        if (migrateLegacyNetworkIconStyle(legacySnapshot)) legacySnapshotMigrated = true
        if (migrateLegacyOsdIntegrationSettings(legacySnapshot)) legacySnapshotMigrated = true
        if (Number(stored.settingsSchemaVersion || 0) < 9) {
            if (migrateLegacyPowerWindowHibernate(legacySnapshot)) legacySnapshotMigrated = true
            if (isObject(legacySnapshot.profileOverrides)
                    && migrateLegacyPowerWindowHibernate(legacySnapshot.profileOverrides))
                legacySnapshotMigrated = true
            if (isObject(legacySnapshot.profiles)) {
                for (var legacyHibernateProfileName in legacySnapshot.profiles) {
                    if (!Object.prototype.hasOwnProperty.call(legacySnapshot.profiles, legacyHibernateProfileName)) continue
                    if (migrateLegacyPowerWindowHibernate(legacySnapshot.profiles[legacyHibernateProfileName]))
                        legacySnapshotMigrated = true
                }
            }
        }
        if (isObject(legacySnapshot.profileOverrides)
                && migrateLegacyOsdIntegrationSettings(legacySnapshot.profileOverrides))
            legacySnapshotMigrated = true
        if (isObject(legacySnapshot.profiles)) {
            for (var legacyOsdProfileName in legacySnapshot.profiles) {
                if (!Object.prototype.hasOwnProperty.call(legacySnapshot.profiles, legacyOsdProfileName)) continue
                if (migrateLegacyOsdIntegrationSettings(legacySnapshot.profiles[legacyOsdProfileName]))
                    legacySnapshotMigrated = true
            }
        }
        if (Number(stored.settingsSchemaVersion || 0) < 5) {
            if (migratePowerWindowVisibilityFromDashboard(legacySnapshot)) legacySnapshotMigrated = true
            if (isObject(legacySnapshot.profileOverrides)
                    && migratePowerWindowVisibilityFromDashboard(legacySnapshot.profileOverrides))
                legacySnapshotMigrated = true
            if (isObject(legacySnapshot.profiles)) {
                for (var legacyPowerProfileName in legacySnapshot.profiles) {
                    if (!Object.prototype.hasOwnProperty.call(legacySnapshot.profiles, legacyPowerProfileName)) continue
                    if (migratePowerWindowVisibilityFromDashboard(legacySnapshot.profiles[legacyPowerProfileName]))
                        legacySnapshotMigrated = true
                }
            }
        }
        if (legacySnapshotMigrated && owner) owner.profileMigrationPending = true
        return legacySnapshot
    }

    var defaults = profileBase(owner)
    var storedProfiles = stored.profiles
    var profiles = copyProfileMap(storedProfiles || {})
    // A sparse catalog can be interrupted or hand-edited independently from
    // settings.json. Reject non-object entries before migration code reads
    // profile fields; otherwise a null/array/scalar entry crashes startup while
    // normalizing animation and schema keys. Keep valid own keys (including
    // prototype-sensitive names) and schedule one canonical rewrite.
    var invalidProfileEntriesMigrationPending = storedProfiles !== undefined && !isObject(storedProfiles)
    var profileEntryNames = Object.keys(profiles)
    for (var profileEntryIndex = 0; profileEntryIndex < profileEntryNames.length; ++profileEntryIndex) {
        var profileEntryName = profileEntryNames[profileEntryIndex]
        if (!isObject(profiles[profileEntryName])) {
            delete profiles[profileEntryName]
            invalidProfileEntriesMigrationPending = true
        }
    }
    var requestedProfileName = String(stored.activeProfile || "").trim()
    var originalActiveProfile = profiles[requestedProfileName] && isObject(profiles[requestedProfileName])
        ? clone(profiles[requestedProfileName]) : {}
    var inheritedLegacyPlayerTimePadding = Object.prototype.hasOwnProperty.call(originalActiveProfile, "playerTimeRightPadding")
        ? Number(originalActiveProfile.playerTimeRightPadding) : 0
    var inheritedLegacyPlayerTimeX = originalActiveProfile.playerTimeX !== undefined
        ? Number(originalActiveProfile.playerTimeX) : Number(defaults.playerTimeX || 0)
    var playerTimeProfileMigrationPending = false
    for (var playerTimeProfileName in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, playerTimeProfileName)) continue
        if (migrateLegacyPlayerTimeRightPadding(profiles[playerTimeProfileName]))
            playerTimeProfileMigrationPending = true
    }
    var calendarProfileMigrationPending = false
    for (var calendarProfileName in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, calendarProfileName)) continue
        if (migrateLegacyCalendarArrowY(profiles[calendarProfileName]))
            calendarProfileMigrationPending = true
    }
    var networkProfileMigrationPending = false
    for (var networkProfileName in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, networkProfileName)) continue
        if (migrateLegacyNetworkIconStyle(profiles[networkProfileName]))
            networkProfileMigrationPending = true
    }
    var osdProfileMigrationPending = false
    for (var osdProfileName in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, osdProfileName)) continue
        if (migrateLegacyOsdTimeoutIndicatorSettings(profiles[osdProfileName]))
            osdProfileMigrationPending = true
        if (migrateLegacyOsdIntegrationSettings(profiles[osdProfileName]))
            osdProfileMigrationPending = true
    }
    var sparse = String(stored.profileStorageFormat || "") === SPARSE_FORMAT
    var invalidProfileOverridesMigrationPending = stored.profileOverrides !== undefined
        && !isObject(stored.profileOverrides)
    var legacyOverrides = isObject(stored.profileOverrides) ? clone(stored.profileOverrides) : {}
    var needsPowerWindowHibernateMigration = Number(stored.settingsSchemaVersion || 0) < 9
    var powerWindowHibernateMigrationPending = false
    if (needsPowerWindowHibernateMigration) {
        if (migrateLegacyPowerWindowHibernate(legacyOverrides))
            powerWindowHibernateMigrationPending = true
        for (var hibernateProfileName in profiles) {
            if (!Object.prototype.hasOwnProperty.call(profiles, hibernateProfileName)) continue
            if (migrateLegacyPowerWindowHibernate(profiles[hibernateProfileName]))
                powerWindowHibernateMigrationPending = true
        }
    }
    var originalLegacyOverrideTimeX = legacyOverrides.playerTimeX !== undefined
        ? Number(legacyOverrides.playerTimeX) : NaN
    var playerTimeOverrideMigrationPending = false
    if (Object.prototype.hasOwnProperty.call(legacyOverrides, "playerTimeRightPadding")) {
        // An override padding replaced the active profile padding in the old
        // merge model. Materialize the effective X into the override layer.
        var overridePadding = Number(legacyOverrides.playerTimeRightPadding)
        var overrideBaseX = legacyOverrides.playerTimeX !== undefined
            ? Number(legacyOverrides.playerTimeX) : inheritedLegacyPlayerTimeX
        if (isFinite(overridePadding) && isFinite(overrideBaseX))
            legacyOverrides.playerTimeX = Math.max(-100, Math.min(100, Math.round(overrideBaseX - overridePadding)))
        delete legacyOverrides.playerTimeRightPadding
        playerTimeOverrideMigrationPending = true
    } else if (legacyOverrides.playerTimeX !== undefined && isFinite(inheritedLegacyPlayerTimePadding)
            && inheritedLegacyPlayerTimePadding !== 0) {
        // X overrides used to inherit the profile's separate right padding.
        var overrideXWithInheritedPadding = Number(legacyOverrides.playerTimeX)
        if (isFinite(overrideXWithInheritedPadding)) {
            legacyOverrides.playerTimeX = Math.max(-100, Math.min(100,
                Math.round(overrideXWithInheritedPadding - inheritedLegacyPlayerTimePadding)))
            playerTimeOverrideMigrationPending = true
        }
    }
    var osdOverrideMigrationPending = migrateLegacyOsdTimeoutIndicatorSettings(legacyOverrides)
    var osdIntegrationOverrideMigrationPending = migrateLegacyOsdIntegrationSettings(legacyOverrides)
    var calendarOverrideMigrationPending = migrateLegacyCalendarArrowY(legacyOverrides)
    var networkOverrideMigrationPending = migrateLegacyNetworkIconStyle(legacyOverrides)
    var rootPlayerTimeMigrationPending = false
    if (Object.prototype.hasOwnProperty.call(stored, "playerTimeRightPadding")) {
        // This top-level legacy key was merged after both the profile and
        // profileOverrides, so it replaced (rather than added to) inherited padding.
        var rootTimeX = stored.playerTimeX !== undefined ? Number(stored.playerTimeX)
            : (isFinite(originalLegacyOverrideTimeX) ? originalLegacyOverrideTimeX : inheritedLegacyPlayerTimeX)
        var rootTimePadding = Number(stored.playerTimeRightPadding)
        if (isFinite(rootTimeX) && isFinite(rootTimePadding))
            legacyOverrides.playerTimeX = Math.max(-100, Math.min(100, Math.round(rootTimeX - rootTimePadding)))
        rootPlayerTimeMigrationPending = true
    }
    var navigationOrderMigrationPending = migrateLegacyNavigationOrderObject(owner, legacyOverrides)
    var legacyRootNavigationOrder = stored.settingsNavigationOrder !== undefined
        ? normalizeNavigationOrderForOwner(owner, stored.settingsNavigationOrder)
        : (stored.settingsTabOrder !== undefined
            ? legacyNavigationOrderForOwner(owner, stored.settingsTabOrder) : undefined)
    if (stored.settingsTabOrder !== undefined)
        navigationOrderMigrationPending = true
    for (var navigationProfileName in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, navigationProfileName)) continue
        if (migrateLegacyNavigationOrderObject(owner, profiles[navigationProfileName]))
            navigationOrderMigrationPending = true
    }
    var navigationGroupState = stored.settingsNavigationCollapsedGroups
    var hasLegacyNavigationState = Object.prototype.hasOwnProperty.call(legacyOverrides, "settingsNavigationCollapsedGroups")
    for (var profileCheckName in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, profileCheckName)) continue
        if (isObject(profiles[profileCheckName])
                && Object.prototype.hasOwnProperty.call(profiles[profileCheckName], "settingsNavigationCollapsedGroups"))
            hasLegacyNavigationState = true
    }
    // Earlier releases stored this UI-only preference inside profile overrides
    // (and sometimes the profile itself). Recover the current value once, then
    // strip it from every profile so future profile saves cannot reintroduce it.
    if (navigationGroupState === undefined
            && Object.prototype.hasOwnProperty.call(legacyOverrides, "settingsNavigationCollapsedGroups"))
        navigationGroupState = clone(legacyOverrides.settingsNavigationCollapsedGroups)
    if (navigationGroupState === undefined && requestedProfileName
            && Object.prototype.hasOwnProperty.call(profiles, requestedProfileName)) {
        var requestedProfile = sparse
            ? mergeValue(defaults, profiles[requestedProfileName])
            : clone(profiles[requestedProfileName])
        if (requestedProfile && Object.prototype.hasOwnProperty.call(requestedProfile, "settingsNavigationCollapsedGroups"))
            navigationGroupState = clone(requestedProfile.settingsNavigationCollapsedGroups)
    }
    if (navigationGroupState === undefined)
        navigationGroupState = { appearance: false, modules: false, dashboard: false, launcher: false, bar: false, notifications: false, general: false }
    if ((invalidProfileEntriesMigrationPending || invalidProfileOverridesMigrationPending
            || hasLegacyNavigationState || navigationOrderMigrationPending
            || osdOverrideMigrationPending || osdProfileMigrationPending
            || osdIntegrationOverrideMigrationPending
            || playerTimeProfileMigrationPending || playerTimeOverrideMigrationPending || rootPlayerTimeMigrationPending
            || calendarProfileMigrationPending || calendarOverrideMigrationPending
            || powerWindowHibernateMigrationPending
            || networkProfileMigrationPending || networkOverrideMigrationPending) && owner)
        owner.profileMigrationPending = true

    if (sparse) {
        var cleanedProfiles = {}
        for (var cleanedProfileName in profiles) {
            if (!Object.prototype.hasOwnProperty.call(profiles, cleanedProfileName)) continue
            var cleanedProfile = clone(profiles[cleanedProfileName])
            if (isObject(cleanedProfile)) delete cleanedProfile.settingsNavigationCollapsedGroups
            setOwn(cleanedProfiles, cleanedProfileName, cleanedProfile)
        }
        profiles = cleanedProfiles
    }
    var needsTimerOptionsStyleMigration = Number(stored.settingsSchemaVersion || 0) < PROFILE_SETTINGS_SCHEMA_VERSION

    // New-format files are written with sparse profiles. If a hand-edited or
    // interrupted migration leaves a legacy profile representation under the
    // new marker, normalize it to sparse deltas before choosing the base.
    if (!sparse) {
        var migrated = {}
        for (var legacyName in profiles) {
            if (!Object.prototype.hasOwnProperty.call(profiles, legacyName)) continue
            var legacyProfile = clone(profiles[legacyName])
            if (isObject(legacyProfile)) delete legacyProfile.settingsNavigationCollapsedGroups
            var completed = completeLegacySnapshot(defaults, legacyProfile)
            setOwn(migrated, legacyName, sparseProfile(owner, completed))
        }
        profiles = migrated
    }

    // Schema v5 separates Power Window visibility animation from Dashboard.
    // Copy the old effective settings into sparse profile overrides exactly
    // once. On current-schema documents, Dashboard changes must not leak into
    // a Power Window profile that intentionally inherits its own defaults.
    var needsPowerWindowVisibilityMigration = Number(stored.settingsSchemaVersion || 0) < 5
    if (needsPowerWindowVisibilityMigration) {
        var migratedPowerWindowProfiles = {}
        var powerWindowProfileMigrationPending = false
        for (var powerWindowProfileName in profiles) {
            if (!Object.prototype.hasOwnProperty.call(profiles, powerWindowProfileName)) continue
            var powerWindowProfile = clone(profiles[powerWindowProfileName])
            if (migratePowerWindowVisibilityFromDashboard(powerWindowProfile))
                powerWindowProfileMigrationPending = true
            setOwn(migratedPowerWindowProfiles, powerWindowProfileName, powerWindowProfile)
        }
        profiles = migratedPowerWindowProfiles
        var powerWindowOverrideMigrationPending = migratePowerWindowVisibilityFromDashboard(legacyOverrides)
        if ((powerWindowProfileMigrationPending || powerWindowOverrideMigrationPending) && owner)
            owner.profileMigrationPending = true
    }

    // Prior releases used animationTimerVisibilityStyle for both the timer
    // widget and its options popup. Migrate old sparse profiles once, before
    // expanding the active profile, so their previous popup style is retained.
    if (needsTimerOptionsStyleMigration) {
        var migratedTimerStyles = {}
        for (var timerStyleProfileName in profiles) {
            if (!Object.prototype.hasOwnProperty.call(profiles, timerStyleProfileName)) continue
            var timerStyleProfile = mergeValue(defaults, profiles[timerStyleProfileName])
            timerStyleProfile.animationTimerOptionsVisibilityStyle = String(
                timerStyleProfile.animationTimerVisibilityStyle !== undefined
                    ? timerStyleProfile.animationTimerVisibilityStyle
                    : (defaults.animationTimerOptionsVisibilityStyle || "fade"))
            setOwn(migratedTimerStyles, timerStyleProfileName, sparseProfile(owner, timerStyleProfile))
        }
        profiles = migratedTimerStyles
    }

    // Normalize the former per-module master checkbox into the explicit
    // "none" curve profile. Remove the obsolete key from every stored profile
    // so a later scoped save cannot resurrect the old false value.
    var legacyAnimationPairs = [
        ["animationMopidyMorphEnabled", "animationMopidyMorphProfile"],
        ["animationPlayerMorphEnabled", "animationPlayerMorphProfile"],
        ["animationWeatherMorphEnabled", "animationWeatherMorphProfile"],
        ["animationTimerMorphEnabled", "animationTimerMorphProfile"]
    ]
    var normalizedAnimationProfiles = {}
    for (var animationProfileName in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, animationProfileName)) continue
        var animationProfile = mergeValue(defaults, profiles[animationProfileName])
        for (var ap = 0; ap < legacyAnimationPairs.length; ++ap) {
            var legacyEnabledKey = legacyAnimationPairs[ap][0]
            var animationProfileKey = legacyAnimationPairs[ap][1]
            if (animationProfile[legacyEnabledKey] === false)
                animationProfile[animationProfileKey] = "none"
            delete animationProfile[legacyEnabledKey]
        }
        setOwn(normalizedAnimationProfiles, animationProfileName, sparseProfile(owner, animationProfile))
    }
    profiles = normalizedAnimationProfiles

    // Migrate historical motion profiles to CSS timing functions. The profile
    // keys remain unchanged, so scoped saves and older user files stay compatible.
    var animationProfileKeys = [
        "animationNotificationsDndOsdMorphProfile", "animationNotificationsMorphProfile",
        "animationMopidyMorphProfile", "animationPlayerMorphProfile",
        "animationWeatherMorphProfile", "animationTimerMorphProfile",
        "animationNetworkMorphProfile", "animationCavaMorphProfile",
        "animationCalendarMorphProfile", "animationCpuMorphProfile",
        "animationLauncherMorphProfile", "animationLauncherEntranceProfile", "animationVolumeMorphProfile",
        "animationVolumeOsdMorphProfile", "animationPlayerOsdMorphProfile"
    ]
    var normalizedCurveProfiles = {}
    for (var curveProfileName in profiles) {
        if (!Object.prototype.hasOwnProperty.call(profiles, curveProfileName)) continue
        var curveProfile = mergeValue(defaults, profiles[curveProfileName])
        for (var curveIndex = 0; curveIndex < animationProfileKeys.length; ++curveIndex) {
            var curveKey = animationProfileKeys[curveIndex]
            var normalizedCurve = normalizeAnimationProfileValue(curveProfile[curveKey])
            if (normalizedCurve !== "") curveProfile[curveKey] = normalizedCurve
        }
        setOwn(normalizedCurveProfiles, curveProfileName, sparseProfile(owner, curveProfile))
    }
    profiles = normalizedCurveProfiles

    var requested = String(stored.activeProfile || "").trim()
    var active = requested && Object.prototype.hasOwnProperty.call(profiles, requested) ? requested : ""
    var base = clone(defaults)
    if (active)
        base = mergeValue(base, profiles[active])

    var overrides = isObject(legacyOverrides) ? clone(legacyOverrides) : {}
    if (isObject(overrides)) delete overrides.settingsNavigationCollapsedGroups
    if (legacyRootNavigationOrder !== undefined && overrides.settingsNavigationOrder === undefined)
        overrides.settingsNavigationOrder = legacyRootNavigationOrder
    if (owner) owner.resetOverrides = clone(overrides)
    var reserved = [
        "settingsPersistenceFormat", "profileOverrides", "managedKeys", "managedNestedKeys",
        "settingsNavigationCollapsedGroups", "settingsTabOrder", "settingsNavigationOrder",
        "weatherToken", "profiles", "profileStorageFormat", "activeProfile", "customThemes", "settingsSchemaVersion",
        "playerTimeRightPadding"
    ]
    // Preserve unrecognized top-level fields from newer app versions. They
    // are passthrough extensions, not part of this version's active schema.
    var extras = {}
    for (var key in stored) {
        if (!Object.prototype.hasOwnProperty.call(stored, key) || reserved.indexOf(key) >= 0) continue
        extras[key] = clone(stored[key])
    }
    if (needsPowerWindowHibernateMigration
            && migrateLegacyPowerWindowHibernate(extras) && owner)
        owner.profileMigrationPending = true
    if (rootPlayerTimeMigrationPending)
        delete extras.playerTimeX

    // Old compact files may contain scalar settings in the root passthrough
    // layer. Preserve their previous Power Window behavior without overriding
    // an explicit value already migrated from the active profile/override.
    if (needsPowerWindowVisibilityMigration
            && migratePowerWindowVisibilityFromDashboard(extras) && owner)
        owner.profileMigrationPending = true

    // The old shared OSD keys could survive as top-level passthrough values in
    // settings.json. They are only a fallback for typed settings that are not
    // explicitly present in either the active profile or profileOverrides.
    // Applying them as ordinary extras would merge them *after* the profile
    // and overwrite the user's newly independent Volume/Player/DND values on
    // every restart, recreating the cross-mode behavior the migration removes.
    var legacyRootOsdKeys = [
        "osdShowTimeoutIndicator", "osdTimeoutIndicatorColor",
        "osdTimeoutIndicatorStyle", "osdTimeoutIndicatorDirection"
    ]
    var osdIndicatorSuffixes = [
        "ShowTimeoutIndicator", "TimeoutIndicatorColor",
        "TimeoutIndicatorStyle", "TimeoutIndicatorDirection"
    ]
    var osdIndicatorPrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
    var activeProfileData = active && isObject(profiles[active]) ? profiles[active] : ({})
    var networkRootMigrationPending = false
    if (Object.prototype.hasOwnProperty.call(extras, "networkIconSize")) {
        var rootLegacyNetworkSize = Number(extras.networkIconSize)
        if (isFinite(rootLegacyNetworkSize)) {
            var rootNetworkSize = Math.max(8, Math.min(40, Math.round(rootLegacyNetworkSize)))
            var rootSizeRoles = ["networkUpload", "networkDownload"]
            for (var rootSizeIndex = 0; rootSizeIndex < rootSizeRoles.length; ++rootSizeIndex) {
                var rootSizeKey = rootSizeRoles[rootSizeIndex] + "IconSize"
                if (extras[rootSizeKey] === undefined
                        && !Object.prototype.hasOwnProperty.call(activeProfileData, rootSizeKey)
                        && !Object.prototype.hasOwnProperty.call(overrides, rootSizeKey))
                    overrides[rootSizeKey] = rootNetworkSize
            }
        }
        delete extras.networkIconSize
        networkRootMigrationPending = true
    }
    var rootNetworkYRoles = ["networkUpload", "networkDownload"]
    for (var rootNetworkYIndex = 0; rootNetworkYIndex < rootNetworkYRoles.length; ++rootNetworkYIndex) {
        var rootNetworkRole = rootNetworkYRoles[rootNetworkYIndex]
        var rootLegacyYKey = rootNetworkRole + "IconOffsetY"
        if (!Object.prototype.hasOwnProperty.call(extras, rootLegacyYKey)) continue
        var rootLegacyY = Number(extras[rootLegacyYKey])
        var rootModernYKey = rootNetworkRole + "IconY"
        if (isFinite(rootLegacyY) && extras[rootModernYKey] === undefined
                && !Object.prototype.hasOwnProperty.call(activeProfileData, rootModernYKey)
                && !Object.prototype.hasOwnProperty.call(overrides, rootModernYKey))
            overrides[rootModernYKey] = Math.max(-24, Math.min(24, Math.round(rootLegacyY)))
        delete extras[rootLegacyYKey]
        networkRootMigrationPending = true
    }
    if (networkRootMigrationPending && owner) {
        owner.profileMigrationPending = true
        owner.resetOverrides = clone(overrides)
    }
    var calendarRootMigrationPending = false
    if (Object.prototype.hasOwnProperty.call(extras, "calendarArrowY")) {
        var rootCalendarArrowY = Number(extras.calendarArrowY)
        if (isFinite(rootCalendarArrowY)) {
            var normalizedRootCalendarArrowY = Math.max(-20, Math.min(20, Math.round(rootCalendarArrowY)))
            if (!Object.prototype.hasOwnProperty.call(activeProfileData, "calendarPreviousY")
                    && !Object.prototype.hasOwnProperty.call(overrides, "calendarPreviousY"))
                overrides.calendarPreviousY = normalizedRootCalendarArrowY
            if (!Object.prototype.hasOwnProperty.call(activeProfileData, "calendarNextY")
                    && !Object.prototype.hasOwnProperty.call(overrides, "calendarNextY"))
                overrides.calendarNextY = normalizedRootCalendarArrowY
        }
        delete extras.calendarArrowY
        calendarRootMigrationPending = true
    }
    if (calendarRootMigrationPending && owner) {
        owner.profileMigrationPending = true
        owner.resetOverrides = clone(overrides)
    }
    var rootOsdMigrationPending = false
    for (var legacyIndex = 0; legacyIndex < legacyRootOsdKeys.length; ++legacyIndex) {
        var legacyRootKey = legacyRootOsdKeys[legacyIndex]
        if (!Object.prototype.hasOwnProperty.call(extras, legacyRootKey)) continue
        var legacyRootValue = clone(extras[legacyRootKey])
        for (var prefixIndex = 0; prefixIndex < osdIndicatorPrefixes.length; ++prefixIndex) {
            var typedRootKey = osdIndicatorPrefixes[prefixIndex] + osdIndicatorSuffixes[legacyIndex]
            var explicitInProfile = Object.prototype.hasOwnProperty.call(activeProfileData, typedRootKey)
            var explicitInOverrides = Object.prototype.hasOwnProperty.call(overrides, typedRootKey)
            if (!explicitInProfile && !explicitInOverrides)
                overrides[typedRootKey] = clone(legacyRootValue)
        }
        delete extras[legacyRootKey]
        rootOsdMigrationPending = true
    }
    if (rootOsdMigrationPending && owner) {
        owner.profileMigrationPending = true
        owner.resetOverrides = clone(overrides)
    }

    // The former shared integration value could be stored as a root passthrough.
    // Migrate it only into modes without an explicit profile or override value,
    // so a new per-mode setting can never be overwritten on restart.
    var rootOsdIntegrationMigrationPending = false
    if (Object.prototype.hasOwnProperty.call(extras, "osdIntegrateWithNotifications")) {
        var legacyIntegrationValue = extras.osdIntegrateWithNotifications === true
        var integrationPrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
        for (var integrationIndex = 0; integrationIndex < integrationPrefixes.length; ++integrationIndex) {
            var integrationKey = integrationPrefixes[integrationIndex] + "IntegrateWithNotifications"
            var explicitInProfile = typeof activeProfileData[integrationKey] === "boolean"
            var explicitInOverrides = typeof overrides[integrationKey] === "boolean"
            if (!explicitInProfile && !explicitInOverrides)
                overrides[integrationKey] = legacyIntegrationValue
        }
        delete extras.osdIntegrateWithNotifications
        rootOsdIntegrationMigrationPending = true
    }
    if (rootOsdIntegrationMigrationPending && owner) {
        owner.profileMigrationPending = true
        owner.resetOverrides = clone(overrides)
    }

    var effective = mergeValue(base, overrides)
    effective = mergeValue(effective, extras)
    if (needsTimerOptionsStyleMigration) {
        effective.animationTimerOptionsVisibilityStyle = String(
            effective.animationTimerVisibilityStyle !== undefined
                ? effective.animationTimerVisibilityStyle
                : (defaults.animationTimerOptionsVisibilityStyle || "fade"))
    }
    effective.settingsNavigationCollapsedGroups = clone(navigationGroupState)
    effective.settingsNavigationOrder = normalizeNavigationOrderForOwner(owner, effective.settingsNavigationOrder)
    effective.weatherToken = String(stored.weatherToken || "").trim()
    effective.profiles = profiles
    effective.profileStorageFormat = SPARSE_FORMAT
    effective.activeProfile = active
    effective.customThemes = clone(stored.customThemes || {})
    // Pass the on-disk schema through the expanded snapshot so ApplyState can
    // perform migrations that affect both the active state and named profiles.
    effective.settingsSchemaVersion = Number(stored.settingsSchemaVersion || 0)
    return effective
}

function captureDefaults(owner) {
    var base = clone(owner.snapshotObject())
    delete base.weatherToken
    return base
}

function rebuildProfileList(owner) {
    var names = Object.keys(owner.profiles || {}).sort(function(a, b) {
        return a.localeCompare(b)
    })
    owner.profileList = names
    owner.profilesRevision++
}

function profileNames(owner) {
    return Array.isArray(owner && owner.profileList) ? owner.profileList.slice() : []
}

// Complete a legacy full snapshot with defaults that did not exist when the
// profile was created. This is intentionally a recursive merge for plain
// objects (module flags, geometry, colors); arrays and scalar values stored by
// the legacy profile remain authoritative and replace the defaults atomically.
function completeLegacySnapshot(defaults, profile) {
    if (!isObject(defaults) || !isObject(profile)) return clone(profile)

    var result = clone(defaults)
    for (var key in profile) {
        if (!Object.prototype.hasOwnProperty.call(profile, key)) continue
        if (isObject(defaults[key]) && isObject(profile[key]))
            result[key] = completeLegacySnapshot(defaults[key], profile[key])
        else
            result[key] = clone(profile[key])
    }
    return result
}

function sparseProfile(owner, fullSnapshot) {
    var full = clone(fullSnapshot || {})
    delete full.weatherToken
    var sparse = diffValue(profileBase(owner), full) || {}

    // Colors are user-facing visual preferences. Keep a complete color map in
    // each saved profile instead of inheriting colors that happen to equal the
    // current release defaults. Otherwise a later release changing a default
    // can silently change an existing profile on its next load.
    if (isObject(full.colors)) {
        sparse.colors = clone(full.colors)
        var colorNames = owner && Array.isArray(owner.colorNames) ? owner.colorNames : []
        for (var i = 0; i < colorNames.length; ++i) {
            var colorName = colorNames[i]
            if (full.colors[colorName] !== undefined)
                sparse.colors[colorName] = String(full.colors[colorName])
        }
    }
    return sparse
}

function sparsifyProfiles(owner, fullProfiles) {
    var result = {}
    for (var name in (fullProfiles || {})) {
        if (!Object.prototype.hasOwnProperty.call(fullProfiles, name)) continue
        setOwn(result, name, sparseProfile(owner, fullProfiles[name]))
    }
    return result
}

function expandProfile(owner, profile) {
    if (!profile || typeof profile !== "object") return null
    var normalizedProfile = clone(profile)
    // Older profiles may still contain the flat tab order.
    // Convert it before merging sparse data with the new hierarchical defaults.
    migrateLegacyNavigationOrderObject(owner, normalizedProfile)
    var expanded
    if (owner.profileStorageFormat === SPARSE_FORMAT)
        expanded = mergeValue(profileBase(owner), normalizedProfile)
    else
        expanded = normalizedProfile
    delete expanded.weatherToken
    expanded.settingsNavigationOrder = normalizeNavigationOrderForOwner(owner, expanded.settingsNavigationOrder)
    // Profiles expose only the canonical hierarchy. The former flat array is
    // accepted only by the one-time migration reader and never recreated at runtime.
    delete expanded.settingsTabOrder
    return expanded
}

function expandedProfileByName(owner, name) {
    var key = String(name || owner.activeProfile || "")
    var profile = hasProfile(owner, key) ? owner.profiles[key] : null
    return profile ? expandProfile(owner, profile) : null
}

function updateResetOverrideCache(owner, profileBaseline, currentSnapshot) {
    if (!owner) return
    var current = clone(currentSnapshot || owner.snapshotObject() || {})
    delete current.weatherToken
    var next = diffResetVisibilityValue(profileBaseline || {}, current) || {}
    var existing = isObject(owner.resetOverrides) ? owner.resetOverrides : {}
    if (!sameValue(existing, next)) owner.resetOverrides = clone(next)
}

function saveProfile(owner, name) {
    var n = normalizedProfileName(name)
    if (!n) return false
    // Existing legacy names longer than the current limit remain saveable;
    // new names are rejected rather than silently truncated into collisions.
    if (n.length > MAX_PROFILE_NAME_LENGTH && !hasProfile(owner, n)) return false
    var current = owner.snapshotObject()
    var next = copyProfileMap(owner.profiles || {})
    setOwn(next, n, sparseProfile(owner, current))
    owner.profiles = next
    owner.profileStorageFormat = SPARSE_FORMAT
    owner.activeProfile = n
    rebuildProfileList(owner)
    // Hide Save/Reset controls immediately, even if a previous settings write
    // is still in flight and the disk writer has to queue the next snapshot.
    updateResetOverrideCache(owner, expandedProfileByName(owner, n), current)
    owner.save()
    return true
}

function collectChangedPaths(delta, path, output) {
    if (delta === undefined) return
    if (isObject(delta)) {
        var keys = Object.keys(delta)
        if (keys.length === 1 && keys[0] === REPLACE_MARKER) {
            output.push(path.slice())
            return
        }
        if (keys.length === 0) return
        for (var i = 0; i < keys.length; ++i)
            collectChangedPaths(delta[keys[i]], path.concat([keys[i]]), output)
        return
    }
    output.push(path.slice())
}

function changedPathsFromDelta(delta) {
    var output = []
    collectChangedPaths(delta, [], output)
    return output
}

// Save and Reset availability share SettingsScopeRegistry's canonical path
// ownership rules. Scoped persistence also uses the same registry matcher.
// The cached resetOverrides tree contains leaf-level changes and deletions.
function hasSaveChanges(owner, scope, argument) {
    if (!owner) return false
    var overrides = isObject(owner.resetOverrides) ? owner.resetOverrides : {}
    // Settings.qml materializes this once per resetOverrides update so a
    // Settings page with many row buttons does not repeatedly walk the full
    // sparse-diff tree from each visible binding.
    var paths = Array.isArray(owner.resetOverridePaths)
        ? owner.resetOverridePaths : changedPathsFromDelta(overrides)
    for (var i = 0; i < paths.length; ++i)
        if (profileSavePathMatches(owner, String(scope || ""), argument, paths[i])) return true
    return false
}

function startsWithAny(value, prefixes) {
    return ScopeRegistry.startsWithAny(value, prefixes)
}

function modulePathMatches(path, moduleName) {
    return ScopeRegistry.modulePathMatches(path, moduleName)
}

function profileSavePathMatches(owner, scope, argument, path) {
    return ScopeRegistry.pathMatches(owner, scope, argument, path)
}

function currentValueAtPath(value, path) {
    var current = value
    for (var i = 0; i < path.length; ++i) {
        if (current === null || current === undefined) return undefined
        current = current[path[i]]
    }
    return current
}

function assignValueAtPath(target, path, value) {
    if (!path.length) return
    var current = target
    for (var i = 0; i < path.length - 1; ++i) {
        var key = path[i]
        if (!isObject(current[key]) && !Array.isArray(current[key])) current[key] = {}
        current = current[key]
    }
    current[path[path.length - 1]] = clone(value)
}

function expandRootReplacementPaths(owner, scope, argument, path, current, output) {
    if (path.length !== 1) {
        if (profileSavePathMatches(owner, scope, argument, path)) output.push(path)
        return
    }
    var root = path[0]
    var currentMap = current[root]
    var mapRoots = ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"]

    if (root === "colors" && (scope === "colors" || scope === "settingsWindow")) {
        var names = scope === "settingsWindow" ? ["settingsBackground", "settingsBorder"] : (Array.isArray(argument) ? argument : [])
        for (var c = 0; c < names.length; ++c)
            if (currentMap && Object.prototype.hasOwnProperty.call(currentMap, names[c])) output.push(["colors", names[c]])
        return
    }
    if (root === "barSettings" && scope !== "bar") {
        var barBaseProfile = expandedProfileByName(owner, owner && owner.activeProfile ? owner.activeProfile : "") || profileBase(owner)
        var barBaseMap = barBaseProfile && barBaseProfile.barSettings ? barBaseProfile.barSettings : ({})
        var barCurrentMap = currentMap && typeof currentMap === "object" ? currentMap : ({})
        var barCandidates = Object.keys(barCurrentMap)
        var barPreviousKeys = Object.keys(barBaseMap)
        for (var barPreviousIndex = 0; barPreviousIndex < barPreviousKeys.length; ++barPreviousIndex)
            if (barCandidates.indexOf(barPreviousKeys[barPreviousIndex]) < 0) barCandidates.push(barPreviousKeys[barPreviousIndex])
        for (var barCandidateIndex = 0; barCandidateIndex < barCandidates.length; ++barCandidateIndex) {
            var barCandidateKey = barCandidates[barCandidateIndex]
            if (profileSavePathMatches(owner, scope, argument, [root, barCandidateKey]))
                output.push([root, barCandidateKey])
        }
        return
    }
    if (root === "textStyleOutlineSettings") {
        var baseProfile = expandedProfileByName(owner, owner && owner.activeProfile ? owner.activeProfile : "") || profileBase(owner)
        var baseMap = baseProfile && baseProfile.textStyleOutlineSettings ? baseProfile.textStyleOutlineSettings : ({})
        var roleCandidates = Object.keys(currentMap || ({}))
        var previousRoles = Object.keys(baseMap || ({}))
        for (var roleIndex = 0; roleIndex < previousRoles.length; ++roleIndex)
            if (roleCandidates.indexOf(previousRoles[roleIndex]) < 0) roleCandidates.push(previousRoles[roleIndex])
        for (var roleCandidate = 0; roleCandidate < roleCandidates.length; ++roleCandidate) {
            var outlineRole = roleCandidates[roleCandidate]
            if (profileSavePathMatches(owner, scope, argument, [root, outlineRole]))
                output.push([root, outlineRole])
        }
        return
    }
    if (mapRoots.indexOf(root) >= 0) {
        if (scope === "moduleRow") {
            var rowName = String(argument || "")
            var rowNames = Array.isArray(owner && owner.moduleOverviewNames)
                ? owner.moduleOverviewNames : (Array.isArray(owner && owner.moduleNames) ? owner.moduleNames.concat(["launcher", "bar"]) : ["launcher", "bar"])
            if (rowName === "bar") {
                if (rowNames.indexOf(rowName) >= 0
                        && ["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"].indexOf(root) >= 0)
                    output.push([root, "bar"])
                return
            }
            if (rowNames.indexOf(rowName) >= 0
                    && !(root === "modules" && rowName === "launcher")
                    && !(root === "moduleBlurEnabled" && rowName === "settings"))
                // Emit the path even when the map key was removed from the
                // current snapshot. Assigning undefined to the updated profile
                // clears a saved monitor/override instead of silently retaining it.
                output.push([root, rowName])
            return
        }
        if (scope === "dashboardModule" && currentMap
                && Object.prototype.hasOwnProperty.call(currentMap, "dashboard")) {
            output.push([root, "dashboard"])
            return
        }
        if (scope === "module" && currentMap && Object.prototype.hasOwnProperty.call(currentMap, String(argument))) {
            output.push([root, String(argument)])
            return
        }
        if ((scope === "launcher" || scope === "settingsWindow") && currentMap) {
            var specialKey = scope === "launcher" ? "launcher" : "settings"
            if (Object.prototype.hasOwnProperty.call(currentMap, specialKey)) output.push([root, specialKey])
            return
        }
        if (scope === "modules" && currentMap) {
            var overviewNames = Array.isArray(owner && owner.moduleOverviewNames)
                ? owner.moduleOverviewNames : (Array.isArray(owner && owner.moduleNames) ? owner.moduleNames.concat(["launcher", "bar"]) : ["launcher", "bar"])
            for (var m = 0; m < overviewNames.length; ++m) {
                var overviewName = String(overviewNames[m])
                if (root === "modules" && overviewName === "launcher") continue
                if (root !== "moduleBlurEnabled" || overviewName !== "settings")
                    output.push([root, overviewName])
            }
            return
        }
    }
    if (profileSavePathMatches(owner, scope, argument, path)) output.push(path)
}

// Save only the changed paths belonging to the selected module/section. Other
// unsaved differences remain in the active settings snapshot and stay visible
// through the sparse reset/save cache when owner.save() prepares the next write.
function saveProfileScope(owner, name, scope, argument) {
    var n = normalizedProfileName(name)
    if (!n || !hasProfile(owner, n)) return false
    var current = owner.snapshotObject()
    var base = expandedProfileByName(owner, n) || profileBase(owner)
    var delta = diffValue(base, current) || {}
    var changedPaths = []
    collectChangedPaths(delta, [], changedPaths)
    var selectedPaths = []
    for (var i = 0; i < changedPaths.length; ++i)
        expandRootReplacementPaths(owner, String(scope || ""), argument, changedPaths[i], current, selectedPaths)

    // A scoped Save action is intentionally a no-op when the section has no
    // changed paths; it must never silently save the entire profile as fallback.
    if (!selectedPaths.length) return false

    var updatedFullProfile = clone(base)
    for (var p = 0; p < selectedPaths.length; ++p) {
        var selectedPath = selectedPaths[p]
        assignValueAtPath(updatedFullProfile, selectedPath, currentValueAtPath(current, selectedPath))
    }

    var next = copyProfileMap(owner.profiles || {})
    setOwn(next, n, sparseProfile(owner, updatedFullProfile))
    owner.profiles = next
    owner.profileStorageFormat = SPARSE_FORMAT
    owner.activeProfile = n
    rebuildProfileList(owner)
    updateResetOverrideCache(owner, expandedProfileByName(owner, n), current)
    owner.save()
    return true
}

function loadProfile(owner, name) {
    var n = normalizedProfileName(name)
    var profile = hasProfile(owner, n) ? owner.profiles[n] : null
    if (!profile) return false
    var expanded = expandProfile(owner, profile)
    if (!expanded) return false
    owner.applyObject(clone(expanded))
    owner.activeProfile = n
    owner.profileStorageFormat = SPARSE_FORMAT
    rebuildProfileList(owner)
    owner.save()
    return true
}

function deleteProfile(owner, name) {
    var n = normalizedProfileName(name)
    if (!hasProfile(owner, n)) return false
    var next = copyProfileMap(owner.profiles)
    delete next[n]
    owner.profiles = next
    if (owner.activeProfile === n) owner.activeProfile = ""
    rebuildProfileList(owner)
    owner.save()
    return true
}


// Keep profiles valid when a referenced custom theme is renamed or deleted.
// Saved color values remain profile-scoped, while the custom theme catalog is
// global; a deleted theme therefore falls back to an exact matching palette
// when possible, or the default theme while retaining the saved colors.
function rewriteThemeReferences(owner, themes, oldName, newName) {
    var current = owner.profiles || {}
    var next = copyProfileMap(current)
    var changed = false
    var candidateNames = (themes && themes.builtinThemeNames ? themes.builtinThemeNames.slice() : [])
    Object.keys(owner.customThemes || {}).sort(function(a, b) { return a.localeCompare(b) }).forEach(function(name) {
        if (candidateNames.indexOf(name) < 0) candidateNames.push(name)
    })
    var colorNames = owner && Array.isArray(owner.themeManagedColorNames)
        ? owner.themeManagedColorNames
        : (owner.colorNames || []).filter(function(key) {
            return ["settingsBackground", "playerProgressTrack", "playerProgressFill",
                "topAppsCpuBarColor", "topAppsRamBarColor", "topAppsCpuBarTrackColor", "topAppsRamBarTrackColor"].indexOf(key) < 0
        })

    function matchingTheme(profile) {
        var colors = profile && profile.colors ? profile.colors : {}
        for (var i = 0; i < candidateNames.length; ++i) {
            var candidate = candidateNames[i]
            var palette = themes.palette(candidate, owner.customThemes)
            var matches = true
            for (var j = 0; j < colorNames.length; ++j) {
                var key = colorNames[j]
                if (colors[key] === undefined) continue
                if (String(colors[key]) !== String(palette[key] !== undefined ? palette[key] : "")) {
                    matches = false
                    break
                }
            }
            if (matches) return candidate
        }
        return candidateNames.indexOf("14 Theme") >= 0 ? "14 Theme" : (candidateNames[0] || "14 Theme")
    }

    Object.keys(current).forEach(function(name) {
        var full = expandProfile(owner, current[name])
        if (!full || String(full.activeTheme || "") !== String(oldName)) return
        full.activeTheme = newName ? String(newName) : matchingTheme(full)
        setOwn(next, name, owner.profileStorageFormat === SPARSE_FORMAT ? sparseProfile(owner, full) : full)
        changed = true
    })

    if (changed) owner.profiles = next
    return changed
}
