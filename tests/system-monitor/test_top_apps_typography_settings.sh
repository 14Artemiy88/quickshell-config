#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "Top Apps typography settings: FAIL: $*" >&2; exit 1; }
config="$ROOT/Config.qml"
defaults="$ROOT/js/settings/SettingsDefaults.js"
apply="$ROOT/js/settings/SettingsApplySystemVisual.js"
persist="$ROOT/js/settings/SettingsPersistence.js"
resets="$ROOT/js/settings/SettingsResets.js"
ui="$ROOT/components/TopApps.qml"
settings="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"

for spec in 'topAppsFont: string' 'topAppsFontSize: int' 'topAppsRowSpacing: int' 'topAppsTopOffset: int'; do
    key="${spec%%:*}"
    type="${spec#*: }"
    grep -Fq "property $type $key" "$config" || fail "$key Config property is missing"
    grep -Fq "$key:" "$defaults" || fail "$key default is missing"
    grep -Fq "$key: config.$key" "$persist" || fail "$key is not persisted"
    grep -Fq "$key" "$resets" || fail "$key is missing from reset handling"
done

grep -Fq 'if (o.topAppsFont !== undefined) Config.topAppsFont = String(o.topAppsFont).slice(0, 128)' "$apply" || fail "font family is not restored"
grep -Fq '["topAppsFontSize", 1, Infinity]' "$apply" || fail "font size should have no artificial upper bound"
grep -Fq '["topAppsRowSpacing", 0, Infinity]' "$apply" || fail "line spacing should have no artificial upper bound"
grep -Fq '["topAppsTopOffset", 0, Infinity]' "$apply" || fail "top offset setting is not applied without an artificial upper bound"

grep -Fq 'SettingsTextStyleEditor {' "$settings" || fail "shared five-column text editor is missing"
grep -Fq 'sectionLabel: "Название процесса"' "$settings" || fail "list text role is missing"
for key in topAppsProcessNameFont topAppsProcessValueFont topAppsProcessNameFontSize topAppsProcessValueFontSize topAppsProcessNameColor topAppsProcessValueColor topAppsProcessNameX topAppsProcessNameY topAppsProcessValueX topAppsProcessValueY; do grep -Fq "$key" "$settings" || fail "$key is not bound to an editor"; done
grep -Fq 'fontSizeMaximum: Infinity' "$settings" || fail "the previous unbounded font-size range is not preserved"
grep -Fq 'label: "Межстрочный интервал"' "$settings" || fail "line spacing setting is missing"
grep -Fq 'label: "Отступ от верхнего края"' "$settings" || fail "top offset setting is missing"
grep -Fq 'fontSizeProperty: "topAppsProcessNameFontSize"' "$settings" || fail "process name size field is not bound to Config"
grep -Fq 'targetProperty: "topAppsRowSpacing"' "$settings" || fail "line spacing field is not bound to Config"
grep -Fq 'targetProperty: "topAppsTopOffset"' "$settings" || fail "top offset field is not bound to Config"

grep -Fq 'height: Config.topAppsShowHeaders ? 12 : 0' "$ui" || fail "hidden headers still reserve vertical space"
grep -Fq 'clip: false' "$ui" || fail "Top Apps text rows must allow independent X/Y offsets"
grep -Fq 'readonly property int processNameFontSize: Config.uiFontSize(Config.topAppsProcessNameFontSize)' "$ui" || fail "process name font size does not follow shared UI scale"
grep -Fq 'readonly property int processValueFontSize: Config.uiFontSize(Config.topAppsProcessValueFontSize)' "$ui" || fail "process value font size does not follow shared UI scale"
grep -Fq 'y: Math.min(Math.max(0, Config.topAppsTopOffset)' "$ui" || fail "configurable top offset is not applied safely"
grep -Fq 'font.family: root.processNameFontFamily' "$ui" || fail "configurable process name font family is not applied"
grep -Fq 'font.family: root.processValueFontFamily' "$ui" || fail "configurable process value font family is not applied"
! grep -Fq 'Qt.application.font.family' "$ui" || fail "display must not inherit an arbitrary application font"
grep -Fq 'spacing: Config.topAppsRowSpacing' "$ui" || fail "configurable row spacing is not applied"
grep -Fq 'readonly property int displayRowHeight: Math.max(1, Math.max(root.effectiveProcessNameFontSize, root.effectiveProcessValueFontSize) + 2)' "$ui" || fail "row height does not follow both responsive text sizes"
grep -Fq 'height: root.displayRowHeight' "$ui" || fail "rows do not use the calculated row height"

grep -Fq 'moduleName === "topAppsCpu" || moduleName === "topAppsRam"' "$resets" || fail "Top Apps CPU/RAM module reset branch is missing"
for key in topAppsShowHeaders topAppsShowBars topAppsShowSystemRemainder topAppsSystemRemainderLabel topAppsFont topAppsFontSize topAppsRowSpacing topAppsTopOffset; do grep -Fq '"'$key'"' "$resets" || fail "Top Apps module reset misses $key"; done
for key in cpuShowRam topAppsShowHeaders topAppsShowBars topAppsShowSystemRemainder topAppsSystemRemainderLabel topAppsFont topAppsFontSize topAppsRowSpacing topAppsTopOffset; do grep -Fq '"'$key'"' "$resets" || fail "CPU/RAM reset misses $key"; done

echo "Top Apps typography settings: OK"
