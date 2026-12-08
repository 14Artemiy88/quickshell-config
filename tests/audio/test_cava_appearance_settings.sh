#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SETTINGS="$ROOT/components/settings/sections/SettingsCavaSection.qml"
CAVA="$ROOT/components/Cava.qml"
GRAPH="$ROOT/components/primitives/SegmentBarGraph.qml"

# One canonical default for each appearance control.
qsw_assert_delimiter_balance "$SETTINGS" 'CAVA settings QML delimiters'
qsw_assert_delimiter_balance "$CAVA" 'CAVA renderer QML delimiters'
qsw_assert_delimiter_balance "$GRAPH" 'shared graph QML delimiters'
qsw_assert_contains "$DEFAULTS" 'cavaBarColor: ""' 'bar fill inherits the active palette by default'
qsw_assert_contains "$DEFAULTS" 'cavaBarOutlineColor: "#ffffff"' 'outline has a normal color value even while disabled'
qsw_assert_contains "$DEFAULTS" 'cavaBarOutlineWidth: 0' 'outline width stays zero by default'
for token in \
    'property string cavaBarColor: SettingsDefaults.value("cavaBarColor")' \
    'property string cavaBarOutlineColor: SettingsDefaults.value("cavaBarOutlineColor")' \
    'property int cavaBarOutlineWidth: SettingsDefaults.value("cavaBarOutlineWidth")'; do
    qsw_assert_contains "$CONFIG" "$token" "Config exposes $token"
done

# Saved profiles are validated, restored and serialized without losing values.
qsw_assert_contains "$APPLY" 'if (o.cavaBarColor !== undefined)' 'profile restore handles bar fill color'
qsw_assert_contains "$APPLY" 'if (o.cavaBarOutlineColor !== undefined)' 'profile restore handles outline color'
qsw_assert_contains "$APPLY" 'legacyTransparentCavaOutline' 'legacy transparent outline migrates to width zero'
qsw_assert_contains "$APPLY" 'Config.cavaBarOutlineWidth = 0' 'legacy transparent outline remains visually disabled' 
qsw_assert_contains "$APPLY" 'if (o.cavaBarOutlineWidth !== undefined)' 'profile restore handles outline width'
qsw_assert_contains "$APPLY" 'Math.max(0, Math.min(4, Math.round(cavaBarOutlineWidth)))' 'outline width is clamped to 0..4'
for token in 'cavaBarColor: config.cavaBarColor' 'cavaBarOutlineColor: config.cavaBarOutlineColor' 'cavaBarOutlineWidth: config.cavaBarOutlineWidth'; do
    qsw_assert_contains "$PERSIST" "$token" "profile save includes $token"
done
qsw_assert_count "$RESETS" '"cavaBarColor"' 2 'module and page Reset include bar color'
qsw_assert_count "$RESETS" '"cavaBarOutlineColor"' 2 'module and page Reset include outline color'
qsw_assert_count "$RESETS" '"cavaBarOutlineWidth"' 2 'module and page Reset include outline width'
qsw_assert_contains "$SCOPES" '"cavaBarColor", "cavaBarOutlineColor", "cavaBarOutlineWidth"' 'CAVA bar appearance belongs to the Bars subtab dirty scope'

# All four mirrored/single-sided graph branches use the same independently configurable style.
qsw_assert_count "$CAVA" 'barColor: Config.cavaBarColor !== "" ? Config.cavaBarColor : Config.baseColor' 4 'all CAVA display modes use custom fill with palette fallback'
qsw_assert_count "$CAVA" 'barBorderColor: Config.cavaBarOutlineColor' 4 'all CAVA display modes use outline color'
qsw_assert_count "$CAVA" 'barBorderWidth: Config.cavaBarOutlineWidth' 4 'all CAVA display modes use outline width'
qsw_assert_contains "$GRAPH" 'property color barBorderColor: barColor' 'shared graph primitive exposes outline color'
qsw_assert_contains "$GRAPH" 'property int barBorderWidth: 0' 'shared graph primitive exposes outline width'
qsw_assert_contains "$GRAPH" 'border.color: root.barBorderColor' 'outline color is rendered'
qsw_assert_contains "$GRAPH" 'border.width: parent.outlineExpansion' 'outline width is rendered outside the fill geometry'
qsw_assert_contains "$SCOPES" 'cavaBarOutlineColor' 'outline color remains profile-managed' 

# UI writes settings immediately and registers them in the Bars subtab.
for token in 'label: "Цвет полос"' 'label: "Цвет обводки"' 'label: "Толщина обводки"' \
    'settingsSearchId: "cava-bars-fill-color"' 'settingsSearchId: "cava-bars-outline-color"' \
    'targetProperty: "cavaBarColor"' 'targetProperty: "cavaBarOutlineColor"' 'targetProperty: "cavaBarOutlineWidth"' 'settings.save()'; do
    qsw_assert_contains "$SETTINGS" "$token" "CAVA appearance control exists: $token"
done
qsw_assert_contains "$SETTINGS" 'settingsSearchId: "cava-bars-outline-width"' 'outline thickness can be found through Settings Search'
qsw_assert_contains "$SETTINGS" 'allowTransparent: false' 'CAVA outline color no longer accepts the transparent token'
qsw_assert_contains "$SETTINGS" 'SettingsColorField {' 'CAVA outline color uses the shared color-field primitive'
qsw_assert_contains "$SCOPES" '"cavaBarOutlineColor", "cavaBarOutlineWidth"' 'outline color and width remain in the same Save/Reset scope' 

echo 'CAVA bar fill and outline appearance settings: OK'
