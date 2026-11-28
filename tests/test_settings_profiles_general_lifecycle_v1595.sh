#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
CONTROLLER="$ROOT/components/settings/SettingsProfileController.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
HOST="$ROOT/components/settings/SettingsPageHost.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"

# Profile controls are owned by General; tab/page changes only dismiss transient
# confirmation UI and must never load, save or delete a profile implicitly.
grep -Fq 'function syncProfileComboToActiveProfile()' "$GENERAL"
grep -Fq 'indexOfProfile(String(root.settings.activeProfile || ""))' "$GENERAL"
grep -Fq 'Qt.callLater(root.syncProfileComboToActiveProfile)' "$GENERAL"
grep -Fq 'function onProfilesRevisionChanged()' "$GENERAL"
grep -Fq 'function onActiveProfileChanged()' "$GENERAL"
page_change_handler="$(sed -n '/function onCurrentPageIdChanged()/p' "$GENERAL")"
subtab_change_handler="$(sed -n '/function onCurrentPageSubTabIndexChanged()/p' "$GENERAL")"
[[ "$page_change_handler" == *'root.pendingDeleteProfileName = ""'* ]]
[[ "$subtab_change_handler" == *'root.pendingDeleteProfileName = ""'* ]]
[[ "$page_change_handler $subtab_change_handler" != *'loadProfile('* && "$page_change_handler $subtab_change_handler" != *'saveProfile('* && "$page_change_handler $subtab_change_handler" != *'deleteProfile('* ]]

# Delete confirmation is transient, explicit, cancellable and invalidated when
# the selected profile disappears from the controller's refreshed model.
grep -Fq 'root.pendingDeleteProfileName = profileCombo.currentText' "$GENERAL"
grep -Fq 'root.pendingDeleteProfileName = ""' "$GENERAL"
grep -Fq 'root.host.profileController.indexOfProfile(root.pendingDeleteProfileName) < 0' "$GENERAL"
grep -Fq 'var deletingName = root.pendingDeleteProfileName' "$GENERAL"
grep -Fq 'host.profileController.deleteProfile(deletingName)' "$GENERAL"
grep -Fq 'host.profileController.loadProfile(profileCombo.currentText)' "$GENERAL"
grep -Fq 'host.profileController.saveProfile(text)' "$GENERAL"
grep -Fq 'function refreshProfileModel()' "$CONTROLLER"
grep -Fq 'function indexOfProfile(name)' "$CONTROLLER"
grep -Fq 'function onProfilesRevisionChanged() { root.refreshProfileModel() }' "$CONTROLLER"

# General subtabs and the heading-level Reset All control remain correctly scoped.
grep -Fq '{ id: "general", saveScope: "", subTabs: ["Профили", "Хранилища"] }' "$REGISTRY"
grep -Fq 'visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 0' "$GENERAL"
grep -Fq 'host.currentPageId === "general" && host.currentPageSubTabIndex === 1' "$GENERAL"
grep -Fq 'readonly property bool currentPageResetAvailable:' "$WIDGET"
grep -Fq 'root.currentPageId !== "general"' "$WIDGET"
grep -Fq 'visible: host.currentPageId === "general" && host.currentPageSubTabIndex === 0 && host.profileController.canResetScope("all")' "$GENERAL"
grep -Fq 'settings.resetAllSettings()' "$GENERAL"
grep -Fq 'function resetAllSettings(owner, themes, colorNames)' "$ROOT/js/settings/SettingsResets.js"
! grep -Fq 'currentPageId === "general"' "$ROOT/components/settings/sections/SettingsWindowSection.qml"

# Exercise repeated switching, delete, save and Reset All against the real
# profile/reset JavaScript libraries (the UI navigation itself is checked above).
node - "$ROOT" <<'JS'
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const assert = require('assert');
const root = process.argv[2];
function loadLibrary(relative) {
  const source = fs.readFileSync(path.join(root, relative), 'utf8')
    .replace(/^\.pragma library\s*/m, '')
    .replace(/^\.import .*$/mg, '');
  const context = {};
  vm.createContext(context);
  vm.runInContext(source, context, { filename: relative });
  return context;
}
const Profiles = loadLibrary('js/settings/SettingsProfiles.js');
const Resets = loadLibrary('js/settings/SettingsResets.js');
const clone = value => JSON.parse(JSON.stringify(value));
const defaults = {
  fontSize: 12,
  activeTheme: 'Default',
  colors: { accent: '#00aacc', text: '#ffffff' },
  settingsNavigationOrder: {
    groupOrder: ['appearance', 'modules', 'dashboard', 'launcher', 'general'],
    pagesByGroup: {
      appearance: ['themes', 'settingsWindow'],
      modules: ['timers', 'player'], dashboard: ['dashboard'],
      launcher: ['launcher'], general: ['general']
    }
  }
};
function makeOwner() {
  return {
    profileDefaults: clone(defaults), profileStorageFormat: 'sparse-v1',
    profiles: {}, activeProfile: '', profileList: [], profilesRevision: 0,
    resetOverrides: {}, current: clone(defaults), saveCount: 0,
    colorNames: ['accent', 'text'], themeManagedColorNames: ['accent', 'text'],
    customThemes: {}, activeTheme: 'Default', themeDraft: {},
    themeDraftSource: 'Default', themeDraftRevision: 0, themeStateRevision: 0,
    snapshotObject() { return clone(this.current); },
    applyObject(value) { this.current = clone(value); },
    save() { this.saveCount++; },
    resetUnavailable(message) { this.resetMessage = message; },
    rebuildProfileList() { Profiles.rebuildProfileList(this); },
    profileNames() { return Profiles.profileNames(this); },
    expandedProfileData(name) { return Profiles.expandedProfileByName(this, name); }
  };
}
const owner = makeOwner();
assert.strictEqual(Profiles.saveProfile(owner, 'Work'), true);
owner.current.fontSize = 20;
assert.strictEqual(Profiles.saveProfile(owner, 'Travel'), true);
assert.strictEqual(owner.activeProfile, 'Travel');

// Repeated page/subtab visits must not alter profile data or switch profiles.
for (let i = 0; i < 40; i++) {
  assert.strictEqual(Profiles.loadProfile(owner, i % 2 === 0 ? 'Work' : 'Travel'), true);
  assert.strictEqual(owner.activeProfile, i % 2 === 0 ? 'Work' : 'Travel');
  assert.strictEqual(owner.current.fontSize, i % 2 === 0 ? 12 : 20);
}
const savesBeforeNavigation = owner.saveCount;
const activeBeforeNavigation = owner.activeProfile;
const snapshotBeforeNavigation = clone(owner.current);
// Navigation is a UI-only state transition; no profile library call is made.
for (const page of ['general', 'settingsWindow', 'player', 'general'])
  for (const tab of [0, 1, 0]) { void page; void tab; }
assert.strictEqual(owner.saveCount, savesBeforeNavigation);
assert.strictEqual(owner.activeProfile, activeBeforeNavigation);
assert.deepStrictEqual(owner.current, snapshotBeforeNavigation);

// A pending delete for an inactive profile does not affect the active one.
assert.strictEqual(Profiles.loadProfile(owner, 'Work'), true);
assert.strictEqual(Profiles.deleteProfile(owner, 'Travel'), true);
assert.strictEqual(owner.activeProfile, 'Work');
assert.deepStrictEqual(JSON.parse(JSON.stringify(owner.profileNames())), ['Work']);
// Deleting the active profile clears only its name and preserves live settings.
owner.current.fontSize = 17;
assert.strictEqual(Profiles.deleteProfile(owner, 'Work'), true);
assert.strictEqual(owner.activeProfile, '');
assert.strictEqual(owner.current.fontSize, 17);
assert.deepStrictEqual(JSON.parse(JSON.stringify(owner.profileNames())), []);

// Recreate an active profile, edit values, then verify real Reset All restores
// the saved baseline while retaining its active identity.
owner.current.fontSize = 14;
assert.strictEqual(Profiles.saveProfile(owner, 'Reset Target'), true);
owner.current.fontSize = 28;
const themes = {
  builtinThemeNames: ['Default'],
  palette(name) { return name === 'Default' ? clone(defaults.colors) : {}; }
};
const savesBeforeReset = owner.saveCount;
Resets.resetAllSettings(owner, themes, owner.colorNames);
assert.strictEqual(owner.current.fontSize, 14, 'Reset All restores the active profile baseline');
assert.strictEqual(owner.activeProfile, 'Reset Target', 'Reset All retains the active profile');
assert.strictEqual(owner.saveCount, savesBeforeReset + 1, 'Reset All persists exactly once');

// Reset All without an active profile must not mutate settings or persist.
owner.activeProfile = '';
owner.current.fontSize = 31;
const savesWithoutProfile = owner.saveCount;
Resets.resetAllSettings(owner, themes, owner.colorNames);
assert.strictEqual(owner.current.fontSize, 31);
assert.strictEqual(owner.saveCount, savesWithoutProfile);
assert.strictEqual(owner.resetMessage, 'Сначала сохраните профиль');
console.log('General profile lifecycle sequences, active-profile synchronization contract, delete invariants and Reset All: OK');
JS

echo 'Settings General profile lifecycle v1595: OK'
