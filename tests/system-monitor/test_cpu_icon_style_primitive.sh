#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SECTION="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"
WIDGET="$ROOT/components/CpuWidget.qml"
BAR="$ROOT/components/MetricBar.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$RESETS" "$SCOPES" "$SECTION" "$WIDGET" "$BAR"; do
    [[ -s "$file" ]] || { echo "CPU icon style source is missing: $file" >&2; exit 1; }
done

# Both module-owned glyphs expose the same six SettingsIconStyleEditor fields.
for role in cpuCoreIcon cpuRamIcon; do
    for suffix in "" Size Color X Y Enabled; do
        key="$role$suffix"
        case "$suffix" in
            "") qsw_assert_contains "$CONFIG" "property string $key:" "Config glyph property exists: $key" ;;
            Size|X|Y) qsw_assert_contains "$CONFIG" "property int $key:" "Config numeric property exists: $key" ;;
            Color) qsw_assert_contains "$CONFIG" "property string $key:" "Config color property exists: $key" ;;
            Enabled) qsw_assert_contains "$CONFIG" "property bool $key:" "Config visibility property exists: $key" ;;
        esac
        qsw_assert_contains "$DEFAULTS" "$key:" "default exists: $key"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "snapshot persists: $key"
        qsw_assert_contains "$APPLY" "$key" "profile apply handles: $key"
        qsw_assert_contains "$RESETS" "$key" "Reset restores: $key"
        qsw_assert_contains "$SCOPES" "$key" "subtab dirty scope tracks: $key"
    done
done

qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 2 'CPU and RAM each have a shared icon editor'
for token in \
    'iconProperty: "cpuCoreIcon"' 'sizeProperty: "cpuCoreIconSize"' \
    'colorProperty: "cpuCoreIconColor"' 'offsetXProperty: "cpuCoreIconX"' \
    'offsetYProperty: "cpuCoreIconY"' 'enabledProperty: "cpuCoreIconEnabled"' \
    'iconProperty: "cpuRamIcon"' 'sizeProperty: "cpuRamIconSize"' \
    'colorProperty: "cpuRamIconColor"' 'offsetXProperty: "cpuRamIconX"' \
    'offsetYProperty: "cpuRamIconY"' 'enabledProperty: "cpuRamIconEnabled"'; do
    qsw_assert_contains "$SECTION" "$token" "CPU/RAM editor configuration: $token"
done

# The same values reach both horizontal and vertical MetricBar labels while
# the track layout, polling and per-core sampling remain owned by CpuWidget.
qsw_assert_count "$WIDGET" 'labelFontSize:' 2 'custom CPU/RAM Glyph sizes are not shadowed by duplicate assignments'
qsw_assert_not_contains "$WIDGET" 'effectiveCpuLabelFontSize' 'legacy fixed label size no longer overrides icon settings'
for token in \
    'label: index === 8 ? Config.cpuRamIcon : Config.cpuCoreIcon' \
    'labelColor:' 'labelOffsetX: index === 8 ? Config.cpuRamIconX : Config.cpuCoreIconX' \
    'labelOffsetY: index === 8 ? Config.cpuRamIconY : Config.cpuCoreIconY' \
    'labelEnabled: index === 8 ? Config.cpuRamIconEnabled : Config.cpuCoreIconEnabled'; do
    qsw_assert_count "$WIDGET" "$token" 2 "horizontal and vertical CPU/RAM binding: $token"
done
for token in \
    'property color labelColor: Config.text' 'property int labelOffsetX: 0' \
    'property int labelOffsetY: 0' 'property bool labelEnabled: true' \
    'anchors.verticalCenterOffset: root.labelOffsetY' \
    'anchors.horizontalCenterOffset: root.labelOffsetX' \
    'font.pixelSize: Config.uiFontSize(root.labelFontSize)' \
    'visible: !root.verticalGauge && root.labelEnabled' \
    'visible: root.verticalGauge && root.labelEnabled'; do
    qsw_assert_contains "$BAR" "$token" "MetricBar icon styling: $token"
done

qsw_assert_contains "$APPLY" 'String(o[cisName]).replace(' 'Glyph inputs are normalized before storage'
qsw_assert_contains "$APPLY" 'slice(0, 32)' 'Glyph input length is limited'
qsw_assert_contains "$APPLY" '["cpuCoreIconSize", 6, 64]' 'CPU Glyph size is clamped'
qsw_assert_contains "$APPLY" '["cpuRamIconX", -20, 20]' 'RAM X offset is clamped'
qsw_assert_contains "$APPLY" 'if (o.cpuCoreIconEnabled !== undefined) Config.cpuCoreIconEnabled = !!o.cpuCoreIconEnabled' 'CPU icon visibility is applied'
qsw_assert_contains "$APPLY" 'if (o.cpuRamIconEnabled !== undefined) Config.cpuRamIconEnabled = !!o.cpuRamIconEnabled' 'RAM icon visibility is applied'
qsw_assert_contains "$RESETS" 'function resetCpuSettingsImplementation' 'CPU page Reset implementation exists'
qsw_assert_delimiter_balance "$SECTION" 'CPU/RAM icon settings QML delimiter balance'
qsw_assert_delimiter_balance "$WIDGET" 'CPU widget QML delimiter balance'
qsw_assert_delimiter_balance "$BAR" 'MetricBar QML delimiter balance'
registered="$(grep -Fxc 'run_test "$ROOT/tests/system-monitor/test_cpu_icon_style_primitive.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'CPU icon style test must be registered exactly once' >&2; exit 1; }

echo 'CPU/RAM icon style primitive: PASS'
