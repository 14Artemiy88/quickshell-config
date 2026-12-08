.pragma library

.import "SettingsScopeRegistry.js" as ScopeRegistry

// Reset-button availability uses the exact same scope ownership catalog as
// Save availability and scoped profile persistence. Only the operation differs.
function hasResetChanges(root, activeProfile, profiles, colorNames, scope, argument) {
    var name = String(activeProfile || "")
    if (!name || !profiles || !Object.prototype.hasOwnProperty.call(profiles, name)) return false
    return ScopeRegistry.hasChanges(root, scope, argument)
}
