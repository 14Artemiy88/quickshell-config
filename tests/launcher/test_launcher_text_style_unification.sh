#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
config="$ROOT/Config.qml"
defaults="$ROOT/js/settings/SettingsDefaults.js"
persist="$ROOT/js/settings/SettingsPersistence.js"
apply="$ROOT/js/settings/SettingsApplySystemVisual.js"
resets="$ROOT/js/settings/SettingsResets.js"
scopes="$ROOT/js/settings/SettingsSubTabScopes.js"
section="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
launcher="$ROOT/components/launcher/Launcher.qml"

# Every Launcher text role uses the same five-column editor contract.
for role in launcherTitle launcherSearchText launcherNavigationHints; do
    case "$role" in
        launcherTitle)
            fields=(Font FontSize Color X Y)
            keys=(launcherTitleFont launcherTitleFontSize launcherTitleColor launcherTitleX launcherTitleY)
            ;;
        launcherSearchText)
            fields=(Font FontSize TextColor TextX TextY)
            keys=(launcherSearchFont launcherSearchFontSize launcherSearchTextColor launcherSearchTextX launcherSearchTextY)
            ;;
        launcherNavigationHints)
            fields=(Font FontSize Color TextX TextY)
            keys=(launcherNavigationHintsFont launcherNavigationHintsFontSize launcherNavigationHintsColor launcherNavigationHintsTextX launcherNavigationHintsTextY)
            ;;
    esac
    for key in "${keys[@]}"; do
        qsw_assert_contains "$config" "$key" "Config exposes $key"
        qsw_assert_contains "$defaults" "$key:" "default profile includes $key"
        qsw_assert_contains "$persist" "$key:" "profile persistence includes $key"
        qsw_assert_contains "$apply" "$key" "profile application includes $key"
        qsw_assert_contains "$resets" "\"$key\"" "module reset includes $key"
        qsw_assert_contains "$section" "\"$key\"" "settings editor maps $key"
        qsw_assert_contains "$scopes" "$key" "subtab dirty scope maps $key"
    done
done

for token in \
    'import "../groups"' \
    'heading: "Оформление текста заголовка"' \
    'heading: "Оформление текста поиска"' \
    'heading: "Оформление текста подсказок"' \
    'fontFamilyProperty: "launcherTitleFont"' \
    'fontSizeProperty: "launcherTitleFontSize"' \
    'colorProperty: "launcherTitleColor"' \
    'offsetXProperty: "launcherTitleX"' \
    'offsetYProperty: "launcherTitleY"' \
    'fontFamilyProperty: "launcherSearchFont"' \
    'fontSizeProperty: "launcherSearchFontSize"' \
    'colorProperty: "launcherSearchTextColor"' \
    'offsetXProperty: "launcherSearchTextX"' \
    'offsetYProperty: "launcherSearchTextY"' \
    'fontFamilyProperty: "launcherNavigationHintsFont"' \
    'fontSizeProperty: "launcherNavigationHintsFontSize"' \
    'colorProperty: "launcherNavigationHintsColor"' \
    'offsetXProperty: "launcherNavigationHintsTextX"' \
    'offsetYProperty: "launcherNavigationHintsTextY"'; do
    qsw_assert_contains "$section" "$token"
done

qsw_assert_contains "$launcher" 'transform: Translate { x: Config.launcherTitleX; y: Config.launcherTitleY }' 'title uses independent X/Y text translation'
qsw_assert_contains "$launcher" 'color: Config.launcherSearchTextColor.trim() !== ""' 'search text color retains theme fallback'
qsw_assert_contains "$launcher" 'leftPadding: 6 + Config.launcherSearchTextX' 'search X moves text content, not the outer search frame'
qsw_assert_contains "$launcher" 'topPadding: 6 + Config.launcherSearchTextY' 'search Y moves text content'
qsw_assert_contains "$launcher" 'bottomPadding: 6 - Config.launcherSearchTextY' 'search Y preserves the text field content area'
qsw_assert_contains "$launcher" 'font.family: Config.resolveFontFamily(Config.launcherNavigationHintsFont)' 'hint font uses shared font resolver'
qsw_assert_contains "$launcher" 'Config.launcherNavigationHintsColor : theme.textVeryDim' 'hint color falls back to theme'
qsw_assert_count "$launcher" 'transform: Translate { x: Config.launcherNavigationHintsTextX; y: Config.launcherNavigationHintsTextY }' '7' 'all footer hint labels share X/Y offsets'

# Existing profiles must reset newly-added fields to neutral/theme-inherited defaults.
for token in \
    'if (profile.launcherTitleX === undefined) config.launcherTitleX = 0' \
    'if (profile.launcherTitleY === undefined) config.launcherTitleY = 0' \
    'if (profile.launcherTitleColor === undefined) config.launcherTitleColor = "#ffffff"' \
    'if (profile.launcherSearchTextColor === undefined) config.launcherSearchTextColor = ""' \
    'if (profile.launcherSearchTextX === undefined) config.launcherSearchTextX = 0' \
    'if (profile.launcherSearchTextY === undefined) config.launcherSearchTextY = 0' \
    'if (profile.launcherNavigationHintsFont === undefined) config.launcherNavigationHintsFont = ""' \
    'if (profile.launcherNavigationHintsColor === undefined) config.launcherNavigationHintsColor = ""' \
    'if (profile.launcherNavigationHintsTextX === undefined) config.launcherNavigationHintsTextX = 0' \
    'profile.launcherNavigationHintsTextY === undefined'; do
    qsw_assert_contains "$resets" "$token" "legacy-profile fallback: $token"
done

# Layout geometry is still available, but it is not misrepresented as text position.
for token in 'targetProperty: "launcherSearchHeight"' 'targetProperty: "launcherSearchRadius"' 'targetProperty: "launcherNavigationHintsHeight"'; do
    qsw_assert_contains "$section" "$token"
done
qsw_assert_not_contains "$section" 'label: "Положение Y заголовка"' 'old standalone typography rows are removed'
qsw_assert_not_contains "$section" 'label: "Размер шрифта поиска"' 'old standalone typography rows are removed'

printf 'Launcher title, search input and navigation hints share the five-column text settings contract: OK\n'
