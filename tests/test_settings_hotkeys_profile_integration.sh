#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const registry = read('js/settings/SettingsPageRegistry.js');
const config = read('Config.qml');
const defaults = read('js/settings/SettingsDefaults.js');
const applyCore = read('js/settings/SettingsApplyCore.js');
const persistence = read('js/settings/SettingsPersistence.js');
const profiles = read('js/settings/SettingsProfiles.js');
const resets = read('js/settings/SettingsResets.js');
const settings = read('Settings.qml');
const navigation = read('components/settings/SettingsNavigationController.qml');
const pageContent = read('components/settings/SettingsPageContent.qml');
const section = read('components/settings/sections/SettingsHotkeysSection.qml');
const actionRows = read('components/settings/sections/HotkeyActionRows.qml');
const heading = read('components/settings/primitives/SettingsPageHeading.qml');
assert(registry.includes('{ id: "hotkeys", defaultLabel: "Горячие клавиши", groupId: "general"'));
assert(registry.includes('{ id: "hotkeys", saveScope: "hotkeys", subTabs: ["Лаунчер", "Окно настроек", "Dashboard"] }'));
assert(config.includes('hotkeyBindings: ({})') && config.includes('general: ["general", "hotkeys"]'));
assert(defaults.includes('hotkeyBindings: ({})') && defaults.includes('general: ["general", "hotkeys"]'));
assert(applyCore.includes('Config.hotkeyBindings = o.hotkeyBindings && typeof o.hotkeyBindings === \"object\"')
    && applyCore.includes('!Array.isArray(o.hotkeyBindings)'), 'profile application rejects non-object binding containers without coupling the pure Settings helper to QML imports');
assert(persistence.includes('hotkeyBindings: cloneValue(config.hotkeyBindings || {})'));
assert(profiles.includes('if (scope === "hotkeys") return root === "hotkeyBindings"'));
assert(resets.includes('function resetHotkeysSettings(owner, config)'));
assert(settings.includes('function resetHotkeysSettings() { SettingsResets.resetHotkeysSettings(root, Config) }'));
assert(navigation.includes('hotkeys: "hotkeys"') && navigation.includes('case "hotkeys": settings.resetHotkeysSettings(); break'));
assert(pageContent.includes('objectName: "settings-search-page:hotkeys"') && pageContent.includes('SettingsHotkeysSection {'));
assert((section.match(/settingsSearchSubTabIndex: [0-2]/g) || []).length === 9
    && (section.match(/showFrame: true/g) || []).length === 9
    && navigation.includes('"hotkeys": ['), 'three feature subtabs retain eight visual frames, including the optional DND global action');
assert(section.includes('HotkeyActionRows {') && fs.existsSync(path.join(root, 'components/settings/sections/HotkeyActionRows.qml')),
    'hotkey action rows share one reusable rendering component');
assert(navigation.includes('{ nested: { hotkeyBindings: ["shell.toggleLauncher", "launcher.tab.1"')
    && navigation.includes('{ nested: { hotkeyBindings: ["shell.openSettings", "settings.exitMoveMode"')
    && navigation.includes('{ nested: { hotkeyBindings: ["shell.openDashboard", "dashboard.openNotificationHistory", "dashboard.backOrClose", "dashboard.toggleCardEditMode", "shell.toggleDnd"] } }'), 'subtab dirty selectors keep the exact action IDs independent');
assert(section.includes('root.settings.save()'), 'settings changes refresh the sparse override cache and disk persistence');
assert(section.includes('function hasOverride(actionId)')
    && actionRows.includes('visible: root.controller && root.controller.hasOverride(modelData.id)'), 'per-row reset remains sparse and only appears for an explicit override');
assert(heading.includes('profileController.saveScope(root.resolvedSaveScope)'));
assert(config.includes('hotkeys: "Горячие клавиши"'));
console.log('hotkey Settings page, persistence, sparse profile scope and Reset integration: PASS');
NODE
