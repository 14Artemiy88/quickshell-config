#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
HEADING="$ROOT/components/settings/primitives/SettingsPageHeading.qml"

# The General component owns both General subtabs; Settings Window owns none.
grep -Fq 'visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 0' "$GENERAL"
grep -Fq 'visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 1' "$GENERAL"
! grep -Fq 'currentPageId === "general"' "$WINDOW"
! grep -Eq 'profileCombo|profileNameField|profileController|activeProfile|pendingDeleteProfileName' "$WINDOW"

grep -Fq '{ id: "general", saveScope: "", subTabs: ["Профили", "Хранилища"] }' "$REGISTRY"
grep -Fq 'settingsSearchSubTabIndex: 0' "$GENERAL"
grep -Fq 'settingsSearchSubTabIndex: 1' "$GENERAL"

# The profile group and its lifecycle remain connected to the centralized controller.
for marker in \
    'function syncProfileComboToActiveProfile()' \
    'target: root.settings' \
    'function onProfilesRevisionChanged()' \
    'function onActiveProfileChanged()' \
    'target: root.host' \
    'function onCurrentPageIdChanged()' \
    'function onCurrentPageSubTabIndexChanged()' \
    'root.syncProfileComboToActiveProfile' \
    'host.profileController.saveProfile(text)' \
    'host.profileController.loadProfile(profileCombo.currentText)' \
    'host.profileController.deleteProfile(deletingName)' \
    'host.profileController.profileNameError(text)' \
    'Подтвердить удаление профиля' \
    'Отменить удаление профиля'; do
    grep -Fq "$marker" "$GENERAL"
done
! grep -Fq 'settings.resetAllSettings()' "$GENERAL"
grep -Fq 'root.host.requestTotalResetConfirmation()' "$HEADING"
grep -Fq 'function requestTotalResetConfirmation()' "$WIDGET"
grep -Fq 'function performTotalReset()' "$WIDGET"

# General storage remains isolated from profile controls.
grep -Fq 'storagePathsProcess.running = true' "$GENERAL"
grep -Fq 'root.requestStoragePathMove(modelData.id, storagePathTargetField.text)' "$GENERAL"
grep -Fq 'host.currentPageId === "general" && host.currentPageSubTabIndex === 1' "$GENERAL"

# The section move must not change registry identity or backend persistence format.
grep -Fq 'function saveProfile(name)' "$ROOT/Settings.qml"
grep -Fq 'var SPARSE_FORMAT = "sparse-v1"' "$ROOT/js/settings/SettingsProfiles.js"

printf 'Settings General profile ownership: OK\n'
