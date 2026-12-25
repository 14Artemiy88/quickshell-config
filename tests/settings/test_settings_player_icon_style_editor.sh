#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SECTION="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
PLAYER="$ROOT/components/Player.qml"
CHECK="$ROOT/CHECK.sh"

qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 3 'Playing, Paused and Next use the shared icon editor'
qsw_assert_section_not_contains "$SECTION" 'visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 4' 'visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 5' 'SettingsTextField {' 'legacy hand-built Player icon glyph inputs are removed'
qsw_assert_section_not_contains "$SECTION" 'visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 4' 'visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 5' 'playerPlayingIconYField' 'legacy dedicated Y fields are removed'
qsw_assert_contains "$SECTION" '"playerPlayingIconEnabled"' 'module Reset tracks the Playing visibility setting'
qsw_assert_contains "$SECTION" '"playerPausedIconEnabled"' 'module Reset tracks the Paused visibility setting'
qsw_assert_contains "$SECTION" '"playerNextIconEnabled"' 'module Reset tracks the Next visibility setting'

for role in playerPlayingIcon playerPausedIcon playerNextIcon; do
    for suffix in Size Color X Y Enabled; do
        key="${role}${suffix}"
        case "$suffix" in
            Size|X|Y) qsw_assert_contains "$CONFIG" "property int $key:" "$key has a Config property" ;;
            Color) qsw_assert_contains "$CONFIG" "property string $key:" "$key has a Config property" ;;
            Enabled) qsw_assert_contains "$CONFIG" "property bool $key:" "$key has a Config property" ;;
        esac
        qsw_assert_contains "$DEFAULTS" "$key:" "$key has a profile default"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
        if [[ "$suffix" == "Enabled" ]]; then
            qsw_assert_contains "$APPLY" "o.$key !== undefined" "$key is applied"
        else
            qsw_assert_contains "$APPLY" "\"$key\"" "$key is applied/normalized"
        fi
        qsw_assert_contains "$RESETS" "\"$key\"" "$key is included in Player Reset"
    done
    qsw_assert_contains "$SECTION" "iconProperty: \"$role\"" "$role uses the shared glyph field"
    qsw_assert_contains "$SECTION" "sizeProperty: \"${role}Size\"" "$role exposes size"
    qsw_assert_contains "$SECTION" "colorProperty: \"${role}Color\"" "$role exposes color"
    qsw_assert_contains "$SECTION" "offsetXProperty: \"${role}X\"" "$role exposes X"
    qsw_assert_contains "$SECTION" "offsetYProperty: \"${role}Y\"" "$role exposes Y"
    qsw_assert_contains "$SECTION" "enabledProperty: \"${role}Enabled\"" "$role exposes visibility"
done

qsw_assert_contains "$SCOPES" '"playerNextIcon", "playerPausedIcon", "playerPlayingIcon"' 'all Player icon style values stay in the Player dirty scope'
qsw_assert_contains "$SCHEMA" 'var playerIconRoles = ["playerPlayingIcon", "playerPausedIcon", "playerNextIcon"]' 'legacy/full and sparse profile normalization covers Player icon styles'
qsw_assert_contains "$PLAYER" 'root.effectivePlayerPlayingIconX' 'Playing X offset affects Player geometry'
qsw_assert_contains "$PLAYER" 'root.effectivePlayerPausedIconX' 'Paused X offset affects Player geometry'
qsw_assert_contains "$PLAYER" 'root.effectivePlayerNextIconX' 'Next X offset affects morph geometry'
qsw_assert_contains "$PLAYER" 'Config.playerPlayingIconColor' 'Playing color is used at runtime'
qsw_assert_contains "$PLAYER" 'Config.playerPausedIconColor' 'Paused color is used at runtime'
qsw_assert_contains "$PLAYER" 'Config.playerNextIconColor' 'Next color is used at runtime'
qsw_assert_contains "$PLAYER" 'Config.playerPlayingIconEnabled' 'Playing visibility is used at runtime'
qsw_assert_contains "$PLAYER" 'Config.playerPausedIconEnabled' 'Paused visibility is used at runtime'
qsw_assert_contains "$PLAYER" 'root.playerNextControlVisible' 'Next visibility gates its morph and interaction'
qsw_assert_contains "$CHECK" 'test_settings_player_icon_style_editor.sh' 'Player icon style test is registered'

node - "$APPLY" <<'NODE'
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\s*\.(?:pragma|import)\s+.*$/gm, '');
const api = {};
vm.runInNewContext(source, api, { filename: 'SettingsApplyTimerPlayer.js' });
const config = {
  playerPlayingIconX: 0, playerPausedIconX: 0, playerNextIconX: 0,
  playerPlayingIconY: 0, playerPausedIconY: 0, playerNextIconY: 0,
  playerPlayingIconColor: '', playerPausedIconColor: '', playerNextIconColor: '',
  playerPlayingIconEnabled: true, playerPausedIconEnabled: true, playerNextIconEnabled: true,
  playerTimeFont: 'Ubuntu Mono Nerd Font', playerTimeX: 0, backgroundBlurRadius: 10,
  playerBlurRadius: 10, playerBoldArtist: true, playerShowProgress: true
};
api.apply(config, {
  playerPlayingIconX: 160, playerPausedIconX: -160, playerNextIconX: 12,
  playerPlayingIconY: 7, playerPausedIconY: -9, playerNextIconY: 4,
  playerPlayingIconColor: '#123456', playerPausedIconColor: 'invalid', playerNextIconColor: '',
  playerPlayingIconEnabled: false, playerPausedIconEnabled: true, playerNextIconEnabled: false
}, false);
if (config.playerPlayingIconX !== 100 || config.playerPausedIconX !== -100 || config.playerNextIconX !== 12) throw new Error('Player icon X offsets were not clamped independently');
if (config.playerPlayingIconY !== 7 || config.playerPausedIconY !== -9 || config.playerNextIconY !== 4) throw new Error('Player icon Y offsets did not remain independent');
if (config.playerPlayingIconColor !== '#123456' || config.playerPausedIconColor !== '' || config.playerNextIconColor !== '') throw new Error('Player icon colors were not normalized/inherited');
if (config.playerPlayingIconEnabled !== false || config.playerPausedIconEnabled !== true || config.playerNextIconEnabled !== false) throw new Error('Player icon visibility toggles were not applied');
NODE

node - "$SCHEMA" <<'NODE'
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const schemaPath = process.argv[2];
const defaultsPath = path.join(path.dirname(schemaPath), 'SettingsDefaults.js');
const defaultsSource = fs.readFileSync(defaultsPath, 'utf8')
  .replace(/^\s*\.(?:pragma|import)\s+.*$/gm, '')
  .replace(/^\.import .*\s*$/gm, '');
const defaultsApi = {
  LauncherProjects: { defaults: () => [] },
  LauncherActions: { normalize: () => [] }
};
vm.runInNewContext(defaultsSource, defaultsApi, { filename: 'SettingsDefaults.js' });
const source = fs.readFileSync(schemaPath, 'utf8')
  .replace(/^\s*\.(?:pragma|import)\s+.*$/gm, '')
  .replace(/^\.import .*\s*$/gm, '');
const barSettingsPath = path.join(path.dirname(schemaPath), '../bar/BarSettings.js');
const barSettingsSource = fs.readFileSync(barSettingsPath, 'utf8').replace(/^\.pragma library\s*/m, '');
const barSettingsApi = {};
vm.runInNewContext(barSettingsSource, barSettingsApi, { filename: 'BarSettings.js' });
const api = { SettingsDefaults: { value: key => defaultsApi.value(key) }, BarSettings: barSettingsApi };
vm.runInNewContext(source, api, { filename: 'SettingsSchema.js' });
const full = api.normalizeProfiles({ legacy: { playerPlayingIconX: 240, playerPausedIconColor: '#AABBCC', playerNextIconEnabled: false } }, false).legacy;
if (full.playerPlayingIconX !== 100 || full.playerPlayingIconY !== 0) throw new Error('full legacy profile icon offsets/defaults were not normalized');
if (full.playerPlayingIconEnabled !== true || full.playerPausedIconEnabled !== true || full.playerNextIconEnabled !== false) throw new Error('full legacy profile visibility defaults were not normalized');
if (full.playerPlayingIconColor !== '' || full.playerPausedIconColor !== '#aabbcc' || full.playerNextIconColor !== '') throw new Error('full legacy profile icon colors were not normalized');
const sparse = api.normalizeProfiles({ sparse: { playerPausedIconX: -25 } }, true).sparse;
if (sparse.playerPausedIconX !== -25 || Object.prototype.hasOwnProperty.call(sparse, 'playerPlayingIconX') || Object.prototype.hasOwnProperty.call(sparse, 'playerPlayingIconEnabled')) throw new Error('sparse profile did not preserve inheritance for omitted icon style values');
const legacyRgb = api.normalizeProfiles({ active: { settingsActiveTabColor: '#aabbcc', settingsActiveTabBackgroundOpacity: 50 } }, true).active;
if (legacyRgb.settingsActiveTabColor !== '#80AABBCC' || Object.prototype.hasOwnProperty.call(legacyRgb, 'settingsActiveTabBackgroundOpacity')) throw new Error('legacy RGB + opacity did not migrate to one AARRGGBB value');
const legacyTheme = api.normalizeProfiles({ active: { settingsActiveTabBackgroundOpacity: 50, colors: { accent: '#123456' } } }, false).active;
if (legacyTheme.settingsActiveTabColor !== '#80123456' || Object.prototype.hasOwnProperty.call(legacyTheme, 'settingsActiveTabBackgroundOpacity')) throw new Error('legacy theme color + opacity did not migrate while preserving appearance');
NODE

for file in "$SECTION" "$PLAYER" "$CONFIG"; do
    qsw_assert_delimiter_balance "$file" "Player icon style delimiter balance: ${file##*/}"
done

echo 'Player Playing/Paused/Next icons use complete shared six-field style editors: PASS'
