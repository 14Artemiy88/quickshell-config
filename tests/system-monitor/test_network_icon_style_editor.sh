#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 2 'Upload and Download each use one full shared icon editor'
qsw_assert_not_contains "$SECTION" 'colorWidth:' 'Network uses the shared color-column width'
qsw_assert_not_contains "$SECTION" 'colorFieldWidth:' 'Network uses the shared color-field width'
for fragment in \
  'iconProperty: "networkUploadIcon"' \
  'sizeProperty: "networkUploadIconSize"' \
  'colorProperty: "networkUploadIconColor"' \
  'offsetXProperty: "networkUploadIconX"' \
  'offsetYProperty: "networkUploadIconY"' \
  'enabledProperty: "networkUploadIconEnabled"' \
  'colorFallback: Config.networkUpload' \
  'iconProperty: "networkDownloadIcon"' \
  'sizeProperty: "networkDownloadIconSize"' \
  'colorProperty: "networkDownloadIconColor"' \
  'offsetXProperty: "networkDownloadIconX"' \
  'offsetYProperty: "networkDownloadIconY"' \
  'enabledProperty: "networkDownloadIconEnabled"' \
  'colorFallback: Config.networkDownload' \
  'networkShowUpload' \
  'networkShowDownload'; do
  qsw_assert_contains "$SECTION" "$fragment" "Network full icon style: $fragment"
done
qsw_assert_not_contains "$SECTION" 'networkIconSize' 'shared legacy size is no longer an active UI control'
qsw_assert_not_contains "$SECTION" 'networkUploadIconOffsetY' 'legacy Upload Y key is not exposed in the UI'
qsw_assert_not_contains "$SECTION" 'networkDownloadIconOffsetY' 'legacy Download Y key is not exposed in the UI'
qsw_assert_contains "$ROOT/components/settings/groups/SettingsIconStyleEditor.qml" 'property int colorWidth: 104' 'Network inherits the shared color column'
qsw_assert_delimiter_balance "$SECTION" 'Network section delimiter balance after full icon migration'

echo 'Network Upload/Download expose all six shared icon parameters: PASS'

node - "$ROOT" <<'NODE'
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const root = process.argv[2];
function load(relativePath, extra = {}) {
  const source = fs.readFileSync(path.join(root, relativePath), 'utf8')
    .replace(/^\.pragma library\s*/m, '')
    .replace(/^\.import .*$/gm, '');
  if (relativePath === 'js/settings/SettingsSchema.js' && !extra.BarSettings) {
    const barSource = fs.readFileSync(path.join(root, 'js/bar/BarSettings.js'), 'utf8')
      .replace(/^\.pragma library\s*/m, '');
    const barApi = {};
    vm.runInNewContext(barSource, barApi, { filename: 'js/bar/BarSettings.js' });
    extra = { ...extra, BarSettings: barApi };
  }
  const sandbox = {
    SettingsDefaults: { value: key => ({
      animationPowerWindowVisibilityStyle: "auto",
      animationPowerWindowVisibilityProfile: "ease-in-out",
      animationPowerWindowVisibilityDuration: 180,
      cavaBarOutlineColor: "#ffffff",
      cavaBarOutlineWidth: 0,
      accent: "#ffffff"
    }[key]) },
    ...extra
  };
  vm.runInNewContext(source, sandbox, { filename: relativePath });
  return sandbox;
}
const schema = load('js/settings/SettingsSchema.js');
const legacy = schema.normalizeProfile({
  networkIconSize: 27,
  networkUploadIconOffsetY: -9,
  networkDownloadIconOffsetY: 13
}, false);
assert.equal(legacy.networkUploadIconSize, 27, 'legacy shared size migrates to Upload');
assert.equal(legacy.networkDownloadIconSize, 27, 'legacy shared size migrates to Download');
assert.equal(legacy.networkUploadIconY, -9, 'legacy Upload Y offset migrates');
assert.equal(legacy.networkDownloadIconY, 13, 'legacy Download Y offset migrates');
assert.equal(legacy.networkUploadIconEnabled, true, 'full profiles enable Upload icon by default');
assert.equal(legacy.networkDownloadIconEnabled, true, 'full profiles enable Download icon by default');
assert.equal(legacy.networkUploadIconColor, '', 'full profiles inherit Upload theme color by default');
assert.equal(Object.hasOwn(legacy, 'networkIconSize'), false, 'legacy shared size is removed');
assert.equal(Object.hasOwn(legacy, 'networkUploadIconOffsetY'), false, 'legacy Upload Y is removed');
assert.equal(Object.hasOwn(legacy, 'networkDownloadIconOffsetY'), false, 'legacy Download Y is removed');

const modern = schema.normalizeProfile({
  networkIconSize: 22,
  networkUploadIconSize: 31,
  networkUploadIconY: 4,
  networkUploadIconX: -6,
  networkUploadIconColor: '#123456',
  networkUploadIconEnabled: false
}, true);
assert.equal(modern.networkUploadIconSize, 31, 'explicit Upload size beats legacy shared size');
assert.equal(modern.networkUploadIconY, 4, 'explicit Upload Y beats legacy offset');
assert.equal(modern.networkUploadIconX, -6, 'sparse X value remains intact');
assert.equal(modern.networkUploadIconColor, '#123456', 'sparse icon color remains intact');
assert.equal(modern.networkUploadIconEnabled, false, 'sparse visibility remains intact');
assert.equal(Object.hasOwn(modern, 'networkDownloadIconX'), false, 'sparse profiles do not invent Download X');

const apply = load('js/settings/SettingsApplySystemVisual.js', {
  Schema: schema,
  LauncherProjects: {},
  LauncherActions: {},
  LauncherAppPreferences: {},
  LauncherBuiltinActions: {},
  LauncherSchemeVariantPicker: {}
});
const config = { networkUpload: '#aa0000', networkDownload: '#00aa00' };
apply.apply(config, {
  networkIconSize: 25,
  networkUploadIconOffsetY: -11,
  networkDownloadIconOffsetY: 16,
  networkUploadIconSize: 34,
  networkUploadIconY: 3,
  networkUploadIconX: 7,
  networkUploadIconColor: '#abcdef',
  networkUploadIconEnabled: false,
  networkDownloadIconColor: 'invalid'
});
assert.equal(config.networkUploadIconSize, 34, 'apply prefers explicit Upload size');
assert.equal(config.networkDownloadIconSize, 25, 'apply migrates shared legacy size to Download');
assert.equal(config.networkUploadIconY, 3, 'apply prefers explicit Upload Y');
assert.equal(config.networkDownloadIconY, 16, 'apply migrates legacy Download Y');
assert.equal(config.networkUploadIconX, 7, 'apply restores independent Upload X');
assert.equal(config.networkUploadIconColor, '#abcdef', 'apply restores independent Upload color');
assert.equal(config.networkUploadIconEnabled, false, 'apply restores independent Upload visibility');
assert.equal(config.networkDownloadIconColor, '', 'invalid icon color falls back to theme inheritance');
assert.equal(config.networkUpload, '#aa0000', 'icon color does not alter Upload row accent');
assert.equal(config.networkDownload, '#00aa00', 'icon color does not alter Download row accent');
console.log('Network icon profile migration and apply behavior: PASS');
NODE

node - "$ROOT" <<'NODE'
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2] + '/js/settings/SettingsProfiles.js', 'utf8')
  .replace(/^\s*\.(?:pragma|import)\s+.*$/gm, '');
const scopeSource = fs.readFileSync(process.argv[2] + '/js/settings/SettingsScopeRegistry.js', 'utf8')
  .replace(/^\s*\.(?:pragma|import)\s+.*$/gm, '');
const scopeRegistry = {};
vm.runInNewContext(scopeSource, scopeRegistry, { filename: 'SettingsScopeRegistry.js' });
const profiles = { ScopeRegistry: scopeRegistry };
vm.runInNewContext(source, profiles, { filename: 'SettingsProfiles.js' });
const iconStyleProfileKeys = [
  'networkUploadIcon', 'networkUploadIconSize', 'networkUploadIconColor', 'networkUploadIconX', 'networkUploadIconY', 'networkUploadIconEnabled',
  'networkDownloadIcon', 'networkDownloadIconSize', 'networkDownloadIconColor', 'networkDownloadIconX', 'networkDownloadIconY', 'networkDownloadIconEnabled'
];
for (const key of iconStyleProfileKeys)
  assert.equal(profiles.profileSavePathMatches({}, 'network', null, [key]), true, 'Network profile scope saves ' + key);
const profileDefaults = {
  networkUploadIconSize: 16, networkDownloadIconSize: 16,
  networkUploadIconY: 0, networkDownloadIconY: 0
};
const rootOwner = { profileDefaults, profileMigrationPending: false };
const expandedRoot = profiles.expandStoredSettings(rootOwner, {
  settingsPersistenceFormat: 'profile-overrides-v1', profileStorageFormat: 'sparse-v1',
  settingsSchemaVersion: 1, activeProfile: 'Work', profiles: { Work: {} },
  profileOverrides: {}, networkIconSize: 30,
  networkUploadIconOffsetY: -7, networkDownloadIconOffsetY: 8, customThemes: {}
});
assert.equal(expandedRoot.networkUploadIconSize, 30, 'legacy root shared size migrates into Upload override');
assert.equal(expandedRoot.networkDownloadIconSize, 30, 'legacy root shared size migrates into Download override');
assert.equal(expandedRoot.networkUploadIconY, -7, 'legacy root Upload Y migrates');
assert.equal(expandedRoot.networkDownloadIconY, 8, 'legacy root Download Y migrates');
assert.equal(rootOwner.profileMigrationPending, true, 'root migration schedules persistence');
assert.equal(Object.hasOwn(rootOwner.resetOverrides, 'networkIconSize'), false, 'reset override cache drops legacy root size');

const mixedOwner = { profileDefaults, profileMigrationPending: false };
const mixed = profiles.expandStoredSettings(mixedOwner, {
  settingsPersistenceFormat: 'profile-overrides-v1', profileStorageFormat: 'sparse-v1',
  settingsSchemaVersion: 1, activeProfile: 'Work',
  profiles: { Work: { networkUploadIconSize: 22, networkUploadIconY: 5 } },
  profileOverrides: {}, networkIconSize: 30,
  networkUploadIconOffsetY: -7, networkDownloadIconOffsetY: 8, customThemes: {}
});
assert.equal(mixed.networkUploadIconSize, 22, 'modern profile Upload size beats legacy root shared size');
assert.equal(mixed.networkDownloadIconSize, 30, 'legacy root size fills only the missing Download profile value');
assert.equal(mixed.networkUploadIconY, 5, 'modern profile Upload Y beats legacy root offset');
assert.equal(mixed.networkDownloadIconY, 8, 'legacy root Download Y fills the missing profile value');

const overrideOwner = { profileDefaults, profileMigrationPending: false };
const legacyOverrides = profiles.expandStoredSettings(overrideOwner, {
  settingsPersistenceFormat: 'profile-overrides-v1', profileStorageFormat: 'sparse-v1',
  settingsSchemaVersion: 1, activeProfile: 'Work', profiles: { Work: { networkUploadIconSize: 22 } },
  profileOverrides: { networkIconSize: 29, networkUploadIconOffsetY: -9 }, customThemes: {}
});
assert.equal(legacyOverrides.networkUploadIconSize, 29, 'legacy shared size override retains precedence over active profile');
assert.equal(legacyOverrides.networkDownloadIconSize, 29, 'legacy shared size override applies to both directions');
assert.equal(legacyOverrides.networkUploadIconY, -9, 'legacy Y override migrates into Upload override');

const flatOwner = { profileDefaults, profileMigrationPending: false };
const flat = profiles.expandStoredSettings(flatOwner, { networkIconSize: 19, networkUploadIconOffsetY: 2 });
assert.equal(flat.networkUploadIconSize, 19, 'legacy flat snapshot migrates shared size');
assert.equal(flat.networkDownloadIconSize, 19, 'legacy flat snapshot migrates both directions');
assert.equal(flat.networkUploadIconY, 2, 'legacy flat snapshot migrates Upload Y');
console.log('Network icon root, profile and override migration behavior: PASS');
NODE
