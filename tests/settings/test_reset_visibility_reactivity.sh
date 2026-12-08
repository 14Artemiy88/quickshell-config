#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SETTINGS="$ROOT/Settings.qml"
CONTROLLER="$ROOT/components/settings/SettingsProfileController.qml"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"
HEADING="$ROOT/components/settings/primitives/SettingsPageHeading.qml"

# The sparse cache is refreshed by both persistence and the live snapshot
# tracker. Its change signal fans out through a scalar QML revision so shared
# Save/Reset bindings reevaluate even when an editor does not save immediately.
grep -Fq 'property var resetOverrides: ({})' "$SETTINGS" || { echo 'Settings sparse reset cache missing' >&2; exit 1; }
grep -Fq 'property int resetOverridesRevision: 0' "$SETTINGS" || { echo 'Settings reset-state revision missing' >&2; exit 1; }
grep -Fq 'onResetOverridesChanged: resetOverridesRevision++' "$SETTINGS" || { echo 'Sparse reset-cache changes do not increment the reactive revision' >&2; exit 1; }
grep -Fq 'updateResetOverridesCache(owner, resetVisibilityOverrides(owner, config, current))' "$PERSISTENCE" || { echo 'Settings save no longer refreshes sparse reset state' >&2; exit 1; }
grep -Fq 'readonly property int resetStateRevision:' "$CONTROLLER" || { echo 'Profile controller does not observe reset-state revision' >&2; exit 1; }
grep -Fq 'Number(settings.resetOverridesRevision || 0)' "$CONTROLLER" || { echo 'Profile controller revision is not connected to Settings' >&2; exit 1; }
grep -Fq 'var revision = root.resetStateRevision' "$CONTROLLER" || { echo 'Save/Reset scope methods do not consume the reactive revision' >&2; exit 1; }
grep -Fq 'root.host.profileController.canSaveScope("all")' "$HEADING" || { echo 'Shared Save All action is disconnected from profile controller' >&2; exit 1; }
grep -Fq 'root.host.profileController.canResetScope(root.resolvedSaveScope)' "$HEADING" || { echo 'Shared Reset action is disconnected from profile controller' >&2; exit 1; }

# The revision is a real QML-notified property, not merely a static source marker.
# Replacing the sparse cache increments it even when external JS performs the diff.
grep -Fq 'onResetOverridesChanged: resetOverridesRevision++' "$SETTINGS"


grep -Fq 'property var resetOverridesSnapshotProbe: root.loaded' "$SETTINGS" || { echo 'Live profile-diff snapshot probe is missing' >&2; exit 1; }
grep -Fq 'SettingsPersistence.snapshotObject(root, Config)' "$SETTINGS" || { echo 'Live dirty tracking does not depend on the complete persisted settings snapshot' >&2; exit 1; }
grep -Fq 'onResetOverridesSnapshotProbeChanged: root.scheduleResetOverridesRefresh()' "$SETTINGS" || { echo 'Settings edits are not connected to shared dirty-state refresh' >&2; exit 1; }
grep -Fq 'property int textStyleResetRevision: 0' "$SETTINGS" && grep -Fq 'root.markTextStyleReset()' "$SETTINGS" || { echo 'Explicit text-style Reset/profile invalidation is missing' >&2; exit 1; }
if grep -Fq 'textStyleValuesRevision' "$SETTINGS"; then echo 'Full snapshot edits must not invalidate every text editor' >&2; exit 1; fi
grep -Fq 'SettingsPersistence.refreshResetOverridesCache(root, Config)' "$SETTINGS" || { echo 'Live dirty-state refresh does not rebuild sparse profile overrides' >&2; exit 1; }
grep -Fq 'function refreshResetOverridesCache(owner, config)' "$PERSISTENCE" || { echo 'Persistence has no non-writing sparse override refresh path' >&2; exit 1; }

echo 'Shared Save/Reset bindings observe live edits from the complete settings snapshot: OK'
