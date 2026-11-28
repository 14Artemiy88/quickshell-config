#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'NODE'
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const assert = require('assert');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
function load(p, extra = {}) {
  const source = read(p).replace(/^\s*\.pragma library\s*/m, '').replace(/^\s*\.import .*$/gm, '');
  const context = { ...extra };
  vm.runInNewContext(source, context, { filename: p });
  return context;
}

const section = read('components/settings/sections/SettingsNetworkSection.qml');
const widget = read('components/NetworkStat.qml');
const row = read('components/NetworkStatRow.qml');
const configQml = read('Config.qml');
const defaults = read('js/settings/SettingsDefaults.js');
const persist = read('js/settings/SettingsPersistence.js');
const navigation = read('components/settings/SettingsNavigationController.qml');
const settings = read('Settings.qml');

for (const heading of ['Порядок строк', 'Upload', 'Download'])
  assert.ok(section.includes(`heading: "${heading}"`), `missing independent ${heading} settings group`);
for (const id of ['network-row-order', 'network-upload-icon', 'network-upload-icon-y', 'network-upload-color', 'network-download-icon', 'network-download-icon-y', 'network-download-color'])
  assert.ok(section.includes(`settingsSearchId: "${id}"`), `${id} must be searchable`);
for (const key of ['networkUploadFirst', 'networkUploadIcon', 'networkDownloadIcon', 'networkUploadIconOffsetY', 'networkDownloadIconOffsetY']) {
  assert.ok(configQml.includes(key), `${key} needs Config storage`);
  assert.ok(defaults.includes(key), `${key} needs a default`);
  assert.ok(persist.includes(`${key}: config.${key}`), `${key} needs profile snapshot persistence`);
  assert.ok(read('js/settings/SettingsApplySystemVisual.js').includes(key), `${key} needs load normalization`);
  assert.ok(read('js/settings/SettingsResets.js').includes(key), `${key} needs reset coverage`);
}
for (const token of [
  'glyph: Config.networkUploadIcon', 'glyph: Config.networkDownloadIcon',
  'iconOffsetY: Config.networkUploadIconOffsetY', 'iconOffsetY: Config.networkDownloadIconOffsetY',
  'accentColor: Config.networkUpload', 'accentColor: Config.networkDownload',
  'y: Config.networkUploadFirst ? 0 : downloadRowMorph.geometryHeight + root.networkStatRowGap',
  'y: Config.networkUploadFirst ? uploadRowMorph.geometryHeight + root.networkStatRowGap : 0'
]) assert.ok(widget.includes(token), `missing runtime binding: ${token}`);
assert.ok(row.includes('anchors.verticalCenterOffset: root.iconOffsetY'), 'each icon must use its own Y offset');
assert.ok(row.includes('Math.max(root.effectiveNetworkSpacing, Math.abs(root.iconOffsetY))'), 'row must reserve safe padding for its icon offset');
assert.ok(widget.includes('height: Math.max(55, root.effectiveTopPadding'), 'module must expand when offset settings require more room');

const apply = load('js/settings/SettingsApplySystemVisual.js', {
  Schema: { normalizeSavedColor: value => String(value || '') }
});
const config = {};
apply.apply(config, {
  networkUploadFirst: false,
  networkUploadIcon: '  U\nP ',
  networkDownloadIcon: 'D\tN',
  networkUploadIconOffsetY: 200,
  networkDownloadIconOffsetY: -200,
  networkShowUpload: false,
  networkShowDownload: true
});
assert.strictEqual(config.networkUploadFirst, false, 'Download-first order must survive apply');
assert.strictEqual(config.networkUploadIcon, '  U P ', 'icon glyph must be normalized to one line');
assert.strictEqual(config.networkDownloadIcon, 'D N', 'download glyph must be normalized to one line');
assert.strictEqual(config.networkUploadIconOffsetY, 24, 'upload Y must be clamped');
assert.strictEqual(config.networkDownloadIconOffsetY, -24, 'download Y must be clamped');
assert.strictEqual(config.networkShowUpload, false);
assert.strictEqual(config.networkShowDownload, true);

const profiles = load('js/settings/SettingsProfiles.js');
assert.strictEqual(profiles.profileSavePathMatches({}, 'network', null, ['networkUploadFirst']), true);
assert.strictEqual(profiles.profileSavePathMatches({}, 'network', null, ['networkUploadIcon']), true);
assert.strictEqual(profiles.profileSavePathMatches({}, 'network', null, ['colors', 'networkUpload']), true);
assert.strictEqual(profiles.profileSavePathMatches({}, 'network', null, ['colors', 'networkDownload']), true);
assert.strictEqual(profiles.profileSavePathMatches({}, 'network', null, ['colors', 'clockTimeColor']), false);
assert.ok(navigation.includes('colors: ["networkUpload", "networkDownload"]'), 'network color overrides must be part of the Networks subtab Save scope');
assert.ok(settings.includes('hasNested("colors", "networkUpload")') && settings.includes('hasNested("colors", "networkDownload")'), 'Reset visibility must account for both direction colors');

const resets = load('js/settings/SettingsResets.js');
const resetConfig = {
  systemMonitorInterval: 900, networkShowUpload: false, networkShowDownload: false,
  networkUploadFirst: false, networkUploadIcon: 'X', networkDownloadIcon: 'Y',
  networkUploadIconOffsetY: 12, networkDownloadIconOffsetY: -12,
  networkSpacing: 9, networkTopPadding: 12, networkIconSize: 20,
  networkValueFontSize: 18, networkRightPadding: 12, networkIconLeftPadding: 9,
  networkFont: 'Custom', networkUpload: '#111111', networkDownload: '#222222',
  animationNetworkVisibilityStyle: 'fade', animationNetworkVisibilityProfile: 'linear',
  animationNetworkVisibilityDuration: 400, animationNetworkMorphDuration: 500,
  animationNetworkMorphProfile: 'linear'
};
const profile = {
  activeTheme: 'Test',
  systemMonitorInterval: 1000, networkShowUpload: true, networkShowDownload: true,
  networkUploadFirst: true, networkUploadIcon: 'up', networkDownloadIcon: 'down',
  networkUploadIconOffsetY: -4, networkDownloadIconOffsetY: 6,
  networkSpacing: 2, networkTopPadding: 5, networkIconSize: 16,
  networkValueFontSize: 13, networkRightPadding: 5, networkIconLeftPadding: 10,
  networkFont: '', networkUpload: '#aabbcc', networkDownload: '#ddeeff',
  animationNetworkVisibilityStyle: 'morph', animationNetworkVisibilityProfile: 'ease-out',
  animationNetworkVisibilityDuration: 180, animationNetworkMorphDuration: 200,
  animationNetworkMorphProfile: 'ease-in-out',
  colors: { networkUpload: '#aabbcc', networkDownload: '#ddeeff' }
};
let saves = 0;
const owner = {
  activeProfile: 'Default', profiles: { Default: profile },
  expandedProfileData: () => profile, save: () => { saves++; },
  resetUnavailable: message => { throw new Error(message); },
  customThemes: {}, themeDraftRevision: 0, themeStateRevision: 0,
  themeManagedColorNames: ['networkUpload', 'networkDownload']
};
const themes = {
  builtinThemeNames: ['Test'],
  palette: () => ({ networkUpload: '#aabbcc', networkDownload: '#ddeeff' })
};
resets.resetNetworkSettings(owner, resetConfig, themes, ['networkUpload', 'networkDownload']);
for (const key of ['networkUploadFirst', 'networkUploadIcon', 'networkDownloadIcon', 'networkUploadIconOffsetY', 'networkDownloadIconOffsetY']) {
  assert.strictEqual(resetConfig[key], profile[key], `${key} must reset to active profile`);
}
assert.strictEqual(resetConfig.networkUpload, '#aabbcc');
assert.strictEqual(resetConfig.networkDownload, '#ddeeff');
assert.strictEqual(owner.activeTheme, 'Test');
assert.strictEqual(saves, 1, 'network Reset must save once after restoring direction-specific colors');
console.log('PASS: independent Network direction controls, runtime layout, profile persistence, scoped Save/Reset and sanitization');
NODE
