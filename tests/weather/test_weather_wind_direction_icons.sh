#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WEATHER="$ROOT/components/WeatherNow.qml"
STYLED_TEXT="$ROOT/components/primitives/StyledText.qml"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"
VARIANT_ROW="$ROOT/components/settings/groups/SettingsIconVariantRow.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
CONFIG="$ROOT/Config.qml"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
for file in "$WEATHER" "$SECTION" "$EDITOR" "$VARIANT_ROW" "$DEFAULTS" "$CONFIG" "$APPLY" "$PERSIST" "$RESETS" "$SCOPES" "$SCHEMA"; do test -f "$file"; done
[[ ! -e "$ROOT/components/settings/sections/WeatherWindDirectionSettingsRow.qml" ]] || { echo 'Legacy per-direction row component should be removed' >&2; exit 1; }

source "$ROOT/tests/lib/assertions.sh"
directions=(
  'Calm|Без направления (0)|weatherWindCalmIcon|weatherWindCalmFont'
  'N|Север (1)|weatherWindNIcon|weatherWindNFont'
  'NE|Северо-восток (2)|weatherWindNEIcon|weatherWindNEFont'
  'E|Восток (3)|weatherWindEIcon|weatherWindEFont'
  'SE|Юго-восток (4)|weatherWindSEIcon|weatherWindSEFont'
  'S|Юг (5)|weatherWindSIcon|weatherWindSFont'
  'SW|Юго-запад (6)|weatherWindSWIcon|weatherWindSWFont'
  'W|Запад (7)|weatherWindWIcon|weatherWindWFont'
  'NW|Северо-запад (8)|weatherWindNWIcon|weatherWindNWFont'
)
for entry in "${directions[@]}"; do
    IFS='|' read -r key label iconProp fontProp <<< "$entry"
    for prop in "$iconProp" "$fontProp"; do
        qsw_assert_contains "$CONFIG" "property string $prop:" "Config defines $prop"
        qsw_assert_contains "$DEFAULTS" "$prop:" "defaults define $prop"
        qsw_assert_contains "$PERSIST" "$prop: config.$prop" "persistence stores $prop"
        qsw_assert_contains "$RESETS" "\"$prop\"" "reset includes $prop"
        qsw_assert_contains "$SECTION" "iconProperty: \"$iconProp\"" "variant list wires $label Glyph independently"
        qsw_assert_contains "$SECTION" "fontProperty: \"$fontProp\"" "variant list wires $label font independently"
    done
    qsw_assert_contains "$SECTION" "$label" "all nine directions remain visible in the settings model"
done
qsw_assert_contains "$SECTION" 'iconVariants: weatherSection.windDirectionIconVariants' 'the shared primitive receives all nine glyph/font variants'
qsw_assert_contains "$EDITOR" 'property var iconVariants: []' 'shared primitive supports dynamic icon families'
qsw_assert_contains "$EDITOR" 'SettingsIconVariantRow {' 'shared primitive renders each direction as an editable row'
qsw_assert_contains "$VARIANT_ROW" 'targetProperty: root.fontProperty' 'each direction keeps its own font family'
qsw_assert_contains "$VARIANT_ROW" 'root.targetObject[root.iconProperty] = next' 'each direction writes its own Glyph key'
qsw_assert_not_contains "$SECTION" 'windDirectionEditorIndex' 'one-direction selector is removed'
qsw_assert_not_contains "$SECTION" 'windDirectionVariantCombo' 'single selected-direction ComboBox is removed'
qsw_assert_contains "$SECTION" 'sizeProperty: "weatherArrowSize"' 'wind arrow size uses the shared icon primitive'
qsw_assert_contains "$SECTION" 'colorProperty: "weatherArrowColor"' 'wind arrow color uses the shared icon primitive'
qsw_assert_contains "$SECTION" 'offsetXProperty: "weatherArrowOffsetX"' 'wind arrow X offset uses its explicit position property'
qsw_assert_contains "$SECTION" 'offsetYProperty: "weatherArrowYOffset"' 'legacy vertical position remains the Y offset'
qsw_assert_contains "$SECTION" 'offsetMinimum: -40' 'wind arrow X can be moved left from the visible speed edge'
qsw_assert_contains "$SECTION" 'offsetMaximum: 2' 'wind arrow X keeps a small non-overlap gap at its right limit'
qsw_assert_contains "$APPLY" '["weatherArrowOffsetX", -40, 2]' 'profile normalization uses the same wind-arrow X range'
qsw_assert_contains "$SCHEMA" 'delete p.weatherWindArrowGap' 'broken legacy wind-arrow gap is removed during profile normalization'
qsw_assert_contains "$SCHEMA" 'p.weatherArrowOffsetX = 2' 'legacy profiles receive the safe two-pixel arrow X baseline'
qsw_assert_contains "$DEFAULTS" 'weatherArrowOffsetX: 2' 'new arrow X offset starts at the safe two-pixel baseline'

qsw_assert_contains "$SECTION" 'enabledProperty: "weatherArrowEnabled"' 'wind arrow visibility uses the shared icon primitive'
qsw_assert_contains "$EDITOR" 'text: "Glyph"' 'direction Glyph column heading are displayed'
qsw_assert_contains "$EDITOR" 'text: "Размер"' 'size heading is displayed'
qsw_assert_contains "$EDITOR" 'text: "Цвет"' 'color heading is displayed'
qsw_assert_contains "$EDITOR" 'text: "Вкл."' 'visibility heading is displayed'
qsw_assert_contains "$WEATHER" 'function windDirectionKey(scale)' 'weather renderer resolves all direction keys'
qsw_assert_contains "$WEATHER" 'text: root.windIcon(root.weather.wind?.direction?.scale_8)' 'rendered glyph follows live direction'
qsw_assert_contains "$WEATHER" 'font.family: root.windFont(root.weather.wind?.direction?.scale_8)' 'rendered glyph retains direction-specific font'
qsw_assert_contains "$WEATHER" '&& Config.weatherArrowEnabled' 'shared visibility controls rendered arrow'
qsw_assert_contains "$WEATHER" 'Config.weatherArrowColor' 'shared color controls rendered arrow'
qsw_assert_not_contains "$WEATHER" 'rotation:' 'wind glyphs are not rotated'

qsw_assert_contains "$SCOPES" 'prefixes: ["weatherIcon", "weatherWind", "weatherArrow"' 'weather wind icon style keys are included in the Weather profile-save scope'
for key in weatherArrowSize weatherArrowColor weatherArrowYOffset weatherArrowOffsetX weatherArrowEnabled; do
    grep -Fq " $key:" "$CONFIG" || { echo "FAIL: Config defines shared $key" >&2; exit 1; }
    qsw_assert_contains "$DEFAULTS" "$key:" "defaults define shared $key"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "persistence stores shared $key"
    qsw_assert_contains "$RESETS" "\"$key\"" "reset includes shared $key"
done
qsw_assert_contains "$APPLY" 'Config.weatherArrowColor = weatherArrowColor' 'profile apply restores shared color'
qsw_assert_contains "$APPLY" 'Config.weatherArrowEnabled = o.weatherArrowEnabled === true' 'profile apply restores visibility'
node - "$APPLY" <<'NODE'
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\.pragma library\s*/m, '');
const api = {};
vm.runInNewContext(source, api, { filename: 'SettingsApplyWeather.js' });
const config = { weatherArrowColor: '', weatherArrowEnabled: true, weatherArrowOffsetX: 0 };
api.apply(config, { weatherArrowColor: '#12345678', weatherArrowEnabled: false, weatherArrowOffsetX: 2 });
if (config.weatherArrowColor !== '#12345678' || config.weatherArrowEnabled !== false || config.weatherArrowOffsetX !== 2)
  throw new Error('Weather wind-arrow color/visibility/offset profile values were not applied');
api.apply(config, { weatherArrowOffsetX: -60 });
if (config.weatherArrowOffsetX !== -40) throw new Error('Weather wind-arrow X lower bound was not clamped');
api.apply(config, { weatherArrowOffsetX: 50 });
if (config.weatherArrowOffsetX !== 2) throw new Error('Weather wind-arrow X upper bound was not clamped');
api.apply(config, { weatherArrowColor: 'not-a-color', weatherArrowEnabled: 'false' });
if (config.weatherArrowColor !== '#12345678' || config.weatherArrowEnabled !== false)
  throw new Error('Weather wind-arrow validation accepted an invalid color or non-boolean visibility');
console.log('Weather wind-arrow profile apply validation: color/visibility, X persistence and bounds: OK');
NODE

node - "$SCHEMA" <<'NODE'
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2], 'utf8')
  .replace(/^\.pragma library\s*/m, '')
  .replace(/^\.import .*$/gm, '');
const barSettingsSource = fs.readFileSync(require('node:path').join(require('node:path').dirname(process.argv[2]), '../bar/BarSettings.js'), 'utf8')
  .replace(/^\.pragma library\s*/m, '');
const barSettingsApi = {};
vm.runInNewContext(barSettingsSource, barSettingsApi, { filename: 'BarSettings.js' });
const api = { SettingsDefaults: { value: () => 0 }, BarSettings: barSettingsApi };
vm.runInNewContext(source, api, { filename: 'SettingsSchema.js' });
const legacy = api.normalizeProfile({ weatherWindArrowGap: 40 }, false);
if (legacy.weatherArrowOffsetX !== 2 || Object.prototype.hasOwnProperty.call(legacy, 'weatherWindArrowGap'))
  throw new Error('Legacy wind-arrow profile was not migrated to the safe X baseline');
const custom = api.normalizeProfile({ weatherArrowOffsetX: -17 }, false);
if (custom.weatherArrowOffsetX !== -17 || Object.prototype.hasOwnProperty.call(custom, 'weatherWindArrowGap'))
  throw new Error('Explicit wind-arrow X offset was not preserved');
const sparse = api.normalizeProfile({ weatherWindArrowGap: -20 }, true);
if (Object.prototype.hasOwnProperty.call(sparse, 'weatherWindArrowGap') || sparse.weatherArrowOffsetX !== undefined)
  throw new Error('Sparse legacy profile did not inherit the active arrow X setting');
console.log('Weather wind-arrow profile migration: legacy gap reset, explicit X preserved, sparse inheritance: PASS');
NODE

node - "$WEATHER" <<'NODE'
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2], 'utf8');
function extractFunction(name) {
  const marker = `function ${name}(`;
  const start = source.indexOf(marker);
  if (start < 0) throw new Error(`Missing ${name}`);
  const open = source.indexOf('{', start);
  let depth = 0, quote = '', escaped = false;
  for (let i = open; i < source.length; i++) {
    const c = source[i];
    if (quote) {
      if (escaped) escaped = false;
      else if (c === '\\') escaped = true;
      else if (c === quote) quote = '';
      continue;
    }
    if (c === '"' || c === "'") { quote = c; continue; }
    if (c === '{') depth++;
    else if (c === '}' && --depth === 0) return source.slice(start, i + 1);
  }
  throw new Error(`Unbalanced ${name}`);
}
const api = {
  DashboardCards: { normalizeWeatherWindScale: value => Number.isInteger(Number(value)) && Number(value) >= 0 && Number(value) <= 8 ? Number(value) : -1 },
  Config: {}
};
const functions = ['windDirectionKey', 'windIcon', 'windFont'].map(extractFunction).join('\n');
vm.runInNewContext(`${functions}\nthis.api = { windDirectionKey, windIcon, windFont };`, api);
const keys = ['Calm', 'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
keys.forEach((key, index) => {
  api.Config[`weatherWind${key}Icon`] = `glyph-${key}`;
  api.Config[`weatherWind${key}Font`] = `font-${key}`;
  if (api.api.windDirectionKey(index) !== key) throw new Error(`Scale ${index} resolved to the wrong direction`);
  if (api.api.windIcon(index) !== `glyph-${key}`) throw new Error(`Scale ${index} did not render its own Glyph`);
  if (api.api.windFont(index) !== `font-${key}`) throw new Error(`Scale ${index} did not render its own font`);
});
console.log('Weather runtime direction mapping: all nine Glyph/font variants remain distinct');
NODE

for file in "$WEATHER" "$SECTION" "$EDITOR" "$VARIANT_ROW" "$DEFAULTS" "$CONFIG" "$APPLY" "$PERSIST" "$RESETS" "$SCOPES"; do
    qsw_assert_delimiter_balance "$file" 'Weather wind direction source delimiter balance'
done
for qml_file in "$WEATHER" "$STYLED_TEXT" "$SECTION"; do
    qsw_assert_delimiter_balance "$qml_file" "Wind arrow QML delimiter balance: $(basename "$qml_file")"
done
printf 'Weather wind arrow shared six-parameter style, nine directional glyph/font variants, persistence and profile/reset: OK\n'
