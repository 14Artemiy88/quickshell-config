#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SETTINGS="$ROOT/Settings.qml"
RESET="$ROOT/components/settings/primitives/SettingsResetButton.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
HOST="$ROOT/components/settings/SettingsPageHost.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"
grep -Fq 'function hasResetChanges(scope, argument)' "$SETTINGS" || { echo 'Settings.qml lost its reset visibility wrapper' >&2; exit 1; }
grep -Fq 'onResetOverridesChanged: resetOverridesRevision++' "$SETTINGS" || { echo 'Reset visibility cache changes are not reactive in QML' >&2; exit 1; }
grep -Fq 'var revision = root.resetStateRevision' "$ROOT/components/settings/SettingsProfileController.qml" || { echo 'Save/Reset controller does not observe live reset-state revisions' >&2; exit 1; }
for token in 'function hasResetChanges(root, activeProfile, profiles, colorNames, scope, argument)' 'return ScopeRegistry.hasChanges(root, scope, argument)'; do
  grep -Fq "$token" "$VISIBILITY" || { echo "Reset change tracking missing: $token" >&2; exit 1; }
done
grep -Fq 'function profileSavePathMatches(owner, scope, argument, path)' "$ROOT/js/settings/SettingsScopeRegistry.js" || { echo 'Canonical scope matcher is missing' >&2; exit 1; }
grep -Fq 'onClicked: root.clicked()' "$RESET" || { echo 'Reset button still hides itself on click rather than following value changes' >&2; exit 1; }
grep -Fq 'actionAvailable: host.profileController.canResetScope("colors", modelData.colors)' "$ROOT/components/settings/sections/SettingsColorsSection.qml" || { echo 'Per-color-group reset button lacks change tracking' >&2; exit 1; }
grep -Fq 'actionAvailable: host.profileController.canResetScope("moduleRow", moduleRow.moduleName)' "$ROOT/components/settings/sections/SettingsModulesSection.qml" || { echo 'Per-module reset button is not scoped to its Modules overview row' >&2; exit 1; }
grep -Fq 'onClicked: settings.resetModuleRow(moduleRow.moduleName)' "$ROOT/components/settings/sections/SettingsModulesSection.qml" || { echo 'Per-module reset button does not restore only Modules overview values' >&2; exit 1; }
grep -Fq 'SettingsPageRegistry.saveScopeForPageId(' "$WIDGET" || { echo 'SettingsWidget lacks stable page save-scope resolution' >&2; exit 1; }
grep -Fq 'profileController.canResetScope(root.currentPageSaveScope)' "$WIDGET" || { echo 'Per-tab reset availability is not tied to the active sparse override scope' >&2; exit 1; }
grep -Fq 'showResetButton: root.host && root.host.currentPageResetAvailable' "$HOST" || { echo 'Page heading does not consume host-computed reset availability' >&2; exit 1; }
grep -Fq 'function resetCurrentSettingsPage()' "$ROOT/components/settings/SettingsNavigationController.qml" || { echo 'Per-tab reset dispatch must use stable page IDs' >&2; exit 1; }
grep -Fq 'saveScopeForPageId' "$REGISTRY" || { echo 'Stable page registry does not expose save scopes' >&2; exit 1; }
echo 'Reset buttons follow sparse settings.json profileOverrides presence: OK'
