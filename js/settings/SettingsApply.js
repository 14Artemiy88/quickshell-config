.pragma library

.import "SettingsApplyCore.js" as Core
.import "SettingsApplyBehaviour.js" as Behaviour
.import "SettingsApplySystemVisual.js" as SystemVisual
.import "SettingsApplyTimerPlayer.js" as TimerPlayer
.import "SettingsApplyWeather.js" as Weather
.import "SettingsApplyState.js" as State
.import "SettingsProfiles.js" as Profiles

function applyObject(owner, Config, o, moduleNames, defaultModuleFrames, defaultModuleBackgrounds, colorNames, defaultModuleBlurEnabled) {
    if (!o) return

    // Legacy non-compact snapshots bypass SettingsProfiles.expandStoredSettings.
    // Apply the same one-time schema-v5 migration to the root, named profiles
    // and override cache before any runtime properties are read.
    if (Number(o.settingsSchemaVersion || 0) < 5) {
        var powerWindowMigrated = Profiles.migratePowerWindowVisibilityFromDashboard(o)
        if (o.profileOverrides && Profiles.migratePowerWindowVisibilityFromDashboard(o.profileOverrides))
            powerWindowMigrated = true
        if (owner && owner.resetOverrides
                && Profiles.migratePowerWindowVisibilityFromDashboard(owner.resetOverrides))
            powerWindowMigrated = true
        if (o.profiles && typeof o.profiles === "object") {
            for (var profileName in o.profiles) {
                if (!Object.prototype.hasOwnProperty.call(o.profiles, profileName)) continue
                if (Profiles.migratePowerWindowVisibilityFromDashboard(o.profiles[profileName]))
                    powerWindowMigrated = true
            }
        }
        if (powerWindowMigrated && owner) owner.profileMigrationPending = true
    }

    var legacyTimerIconOrder = Core.apply(owner, Config, o)
    Behaviour.apply(Config, o)
    SystemVisual.apply(Config, o)
    TimerPlayer.apply(Config, o, legacyTimerIconOrder)
    Weather.apply(Config, o)
    State.apply(owner, Config, o, moduleNames, defaultModuleFrames, defaultModuleBackgrounds, colorNames, defaultModuleBlurEnabled)

    // Keep the historical Player renderer fields as a compatibility bridge
    // while the shared text-style map becomes the settings source of truth.
    var outlineMap = Config.textStyleOutlineSettings || ({})
    var playerOutline = outlineMap.playerMetaFont
    if (playerOutline && typeof playerOutline === "object") {
        Config.playerTextOutlineEnabled = playerOutline.enabled === true
        Config.playerTextOutlineColor = String(playerOutline.color || "#000000")
        var outlineWidth = Number(playerOutline.width)
        Config.playerTextOutlineWidth = isFinite(outlineWidth) ? Math.max(0, Math.min(4, Math.round(outlineWidth))) : 1
    }
}
