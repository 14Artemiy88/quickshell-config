#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
CONTROLLER="$ROOT/components/settings/SettingsProfileController.qml"
HOST="$ROOT/components/settings/SettingsPageHost.qml"
CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"
COLORS="$ROOT/components/settings/sections/SettingsColorsSection.qml"
HEADING="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
SETTINGS="$ROOT/Settings.qml"

grep -Fq 'SettingsProfileController {' "$WIDGET"
grep -Fq 'property alias profileController: settingsProfileController' "$WIDGET"
grep -Fq 'settings: root.settings' "$WIDGET"
grep -Fq 'property alias profileModel: profileEntries' "$CONTROLLER"
grep -Fq 'function refreshProfileModel()' "$CONTROLLER"
grep -Fq 'function indexOfProfile(name)' "$CONTROLLER"
grep -Fq 'function canSaveScope(scope, argument)' "$CONTROLLER"
grep -Fq 'function canResetScope(scope, argument)' "$CONTROLLER"
grep -Fq 'function saveAll()' "$CONTROLLER"
grep -Fq 'function saveScope(scope, argument)' "$CONTROLLER"
grep -Fq 'function loadProfile(name)' "$CONTROLLER"
grep -Fq 'function deleteProfile(name)' "$CONTROLLER"
grep -Fq 'onProfilesRevisionChanged() { root.refreshProfileModel() }' "$CONTROLLER"
! grep -Fq 'id: profileModel' "$WIDGET"
! grep -Fq 'function refreshProfileModel()' "$WIDGET"
grep -Fq 'SettingsPageHeading {' "$HOST"
grep -Fq 'root.host.profileController.saveAll()' "$HEADING"
grep -Fq 'root.host.profileController.saveScope(root.resolvedSaveScope)' "$HEADING"
grep -Fq 'model: host && host.profileController ? host.profileController.profileModel : []' "$GENERAL"
grep -Fq 'root.host.profileController.indexOfProfile' "$GENERAL"
grep -Fq 'host.profileController.saveProfile(text)' "$GENERAL"
grep -Fq 'host.profileController.loadProfile(profileCombo.currentText)' "$GENERAL"
grep -Fq 'host.profileController.deleteProfile(deletingName)' "$GENERAL"
! grep -Eq 'profileCombo|profileNameField|profileController|activeProfile' "$WINDOW"
grep -Fq 'saveScope: "modules"' "$MODULES"
grep -Fq 'host.profileController.saveScope(moduleRow.moduleName === "dashboard" ? "dashboardModule" : "module", moduleRow.moduleName)' "$MODULES"
grep -Fq 'saveScope: "themes"' "$COLORS"
grep -Fq 'host.profileController.saveScope("colors", modelData.colors)' "$COLORS"
# Sparse-profile storage and mutation remain in the existing backend; the UI
# controller is only an adapter and must not duplicate the persistence format.
grep -Fq 'var SPARSE_FORMAT = "sparse-v1"' "$PROFILES"
grep -Fq 'function saveProfile(name)' "$SETTINGS"
grep -Fq 'return SettingsProfiles.saveProfile(root, name)' "$SETTINGS"
grep -Fq 'function saveProfileScope(name, scope, argument)' "$SETTINGS"
grep -Fq 'return SettingsProfiles.saveProfileScope(root, name, scope, argument)' "$SETTINGS"


source "$ROOT/tests/lib/assertions.sh"
for file in "$WIDGET" "$CONTROLLER" "$HOST" "$WINDOW" "$GENERAL" "$MODULES" "$COLORS" "$HEADING"; do
    qsw_assert_delimiter_balance "$file" "Settings profile-controller QML delimiters: ${file#$ROOT/}"
done

echo 'Settings profile controller extraction: centralized UI model/actions, explicit profile-model wiring, sparse persistence backend preserved, QML delimiters balanced: OK'
