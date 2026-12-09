#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
TAB="$ROOT/components/settings/primitives/SettingsTabBase.qml"
SECTION="$ROOT/components/settings/sections/SettingsWindowSection.qml"
COLOR_FIELD="$ROOT/components/settings/primitives/SettingsColorField.qml"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
SUBTABS="$ROOT/js/settings/SettingsSubTabScopes.js"
MODELS="$ROOT/tests/qml/settings/navigation_models.qml"

for path in "$CONFIG" "$DEFAULTS" "$TAB" "$SECTION" "$COLOR_FIELD" "$PERSIST" "$APPLY" "$SCHEMA" "$RESETS" "$SCOPE" "$SUBTABS" "$MODELS"; do
    [[ -s "$path" ]] || { printf 'Missing active-tab style source: %s\n' "$path" >&2; exit 1; }
done

qsw_assert_contains "$DEFAULTS" 'settingsSidebarActiveTabStyle: "border_text"' 'new profiles default the sidebar to frame and text'
qsw_assert_contains "$DEFAULTS" 'settingsSubTabActiveTabStyle: "border_text"' 'new profiles default horizontal subtabs to frame and text'
qsw_assert_contains "$DEFAULTS" 'settingsActiveTabColor: ""' 'empty active color follows the current theme accent'
qsw_assert_not_contains "$DEFAULTS" 'settingsActiveTabBackgroundOpacity' 'background alpha is no longer a separate default'
qsw_assert_contains "$CONFIG" 'property string settingsActiveTabColor: SettingsDefaults.value("settingsActiveTabColor")' 'Config reads the active color default'
qsw_assert_not_contains "$CONFIG" 'settingsActiveTabBackgroundOpacity' 'Config no longer exposes a separate opacity property'
qsw_assert_contains "$TAB" 'root.persistentSelectionKind === "sidebar"' 'shared tab primitive selects the correct navigation level'
qsw_assert_contains "$TAB" 'Config.settingsSidebarActiveTabStyle' 'sidebar tabs use their own style'
qsw_assert_contains "$TAB" 'Config.settingsSubTabActiveTabStyle' 'horizontal subtabs use their own style'
qsw_assert_contains "$TAB" 'Config.settingsActiveTabColor' 'all active styles use the independent custom color'
qsw_assert_contains "$TAB" 'root.persistentSelectionBackgroundColor' 'ARGB alpha drives the background fill'
qsw_assert_contains "$TAB" 'Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.18)' 'theme-following background preserves the previous 18 percent default'
qsw_assert_not_contains "$TAB" 'settingsActiveTabBackgroundOpacity' 'tab primitive has no separate opacity dependency'
qsw_assert_contains "$TAB" 'persistentSelectionStyle === "border_text"' 'frame and text style is supported'
qsw_assert_contains "$TAB" 'persistentSelectionStyle === "border"' 'frame-only style is supported'
qsw_assert_contains "$TAB" 'persistentSelectionStyle === "text"' 'text-only style is supported'
qsw_assert_contains "$SECTION" 'label: "Активная вкладка слева"' 'sidebar selector is visible'
qsw_assert_contains "$SECTION" 'label: "Активная подвкладка сверху"' 'horizontal subtab selector is visible'
qsw_assert_contains "$SECTION" 'model: ["Рамка и текст", "Рамка", "Текст", "Фон", "Подчёркивание"]' 'appearance choices include the three requested variants'
qsw_assert_contains "$SECTION" 'label: "Цвет активного элемента"' 'custom active color field is visible'
qsw_assert_contains "$SECTION" 'text: "Цвет темы"' 'theme accent can be restored without editing themes'
qsw_assert_contains "$SECTION" 'allowAlpha: true' 'color editor accepts AARRGGBB values'
qsw_assert_contains "$COLOR_FIELD" 'var hexValue = v.charAt(0) === "#" ? v.slice(1) : v' 'color editor accepts RGB/ARGB input without requiring a leading hash'
qsw_assert_contains "$COLOR_FIELD" '/^(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/' 'color editor accepts exactly RGB or AARRGGBB values'
qsw_assert_contains "$COLOR_FIELD" 'return "#" + hexValue' 'valid color input is normalized to canonical HEX' 
qsw_assert_contains "$SECTION" 'Формат #AARRGGBB: AA задаёт прозрачность фона' 'UI explains alpha-channel semantics'
qsw_assert_not_contains "$SECTION" 'Непрозрачность фона' 'separate opacity control has been removed'
qsw_assert_not_contains "$SECTION" 'settingsActiveTabBackgroundOpacity' 'settings UI no longer binds the legacy field'
qsw_assert_contains "$SECTION" 'width: 167' 'color field uses its actual compact content width'
qsw_assert_contains "$SECTION" 'controlSpacing: 8' 'theme button stays adjacent to the compact color field'
qsw_assert_contains "$PERSIST" 'settingsActiveTabColor: String(config.settingsActiveTabColor || "")' 'profile snapshots persist ARGB color'
qsw_assert_not_contains "$PERSIST" 'settingsActiveTabBackgroundOpacity' 'new snapshots omit the legacy opacity field'
qsw_assert_contains "$APPLY" '/^#[0-9a-fA-F]{8}$/.test(activeTabColor)' 'profile application accepts AARRGGBB'
qsw_assert_contains "$SCHEMA" 'var legacyBackgroundOpacity = p.settingsActiveTabBackgroundOpacity' 'old profiles capture their legacy opacity during migration'
qsw_assert_contains "$SCHEMA" 'var alphaByte = Math.round(Math.max(0, Math.min(100, legacyOpacity)) * 255 / 100)' 'legacy percentage migrates to an ARGB alpha byte'
qsw_assert_contains "$SCHEMA" 'delete p.settingsActiveTabBackgroundOpacity' 'legacy opacity is removed after migration'
qsw_assert_contains "$SCHEMA" 'var legacyThemeAccent = p.colors && p.colors.accent !== undefined' 'legacy theme color is preserved when opacity is folded into ARGB'
qsw_assert_contains "$RESETS" '"settingsSidebarActiveTabStyle", "settingsSubTabActiveTabStyle", "settingsActiveTabColor", "settingsPadding"' 'Settings Window Reset owns the unified color setting'
qsw_assert_not_contains "$RESETS" 'settingsActiveTabBackgroundOpacity' 'reset no longer references the removed property'
qsw_assert_contains "$SCOPE" '"settingsSidebarActiveTabStyle", "settingsSubTabActiveTabStyle", "settingsActiveTabColor", "settingsPadding"' 'scope registry tracks unified active color'
qsw_assert_not_contains "$SCOPE" 'settingsActiveTabBackgroundOpacity' 'scope registry has no legacy opacity field'
qsw_assert_contains "$SUBTABS" '"settingsSidebarActiveTabStyle", "settingsSubTabActiveTabStyle", "settingsActiveTabColor", "settingsPadding"' 'dirty state belongs to the interface subtab'
qsw_assert_not_contains "$SUBTABS" 'settingsActiveTabBackgroundOpacity' 'subtab scope has no legacy opacity field'
qsw_assert_contains "$MODELS" 'active tab appearance is split between sidebar and horizontal subtabs' 'QML navigation-model suite exercises the settings'

bash -n "$ROOT/tests/infrastructure/test_settings_navigation_order_qml_suites.sh"
printf 'Split sidebar/subtab active styles, ARGB color, legacy opacity migration, profiles, Save/Reset and compatibility contracts: OK\n'
