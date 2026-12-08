#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
config="$ROOT/Config.qml"
defaults="$ROOT/js/settings/SettingsDefaults.js"
persist="$ROOT/js/settings/SettingsPersistence.js"
apply="$ROOT/js/settings/SettingsApplySystemVisual.js"
resets="$ROOT/js/settings/SettingsResets.js"
profiles="$ROOT/js/settings/SettingsProfiles.js"
visibility="$ROOT/js/settings/SettingsResetVisibility.js"
section="$ROOT/components/settings/sections/SettingsDashboardSection.qml"
dashboard="$ROOT/components/Dashboard.qml"

roles=(dashboardHeader dashboardCardTitle dashboardTodayTime dashboardTodayDate dashboardCardPrimary dashboardCardSecondary dashboardCardMicro dashboardCardDetail dashboardCardMetric)
for role in "${roles[@]}"; do
    keys=("${role}Font" "${role}FontSize" "${role}Color" "${role}X" "${role}Y")
    for token in \
        "fontFamilyProperty: \"${role}Font\"" \
        "fontSizeProperty: \"${role}FontSize\"" \
        "colorProperty: \"${role}Color\"" \
        "offsetXProperty: \"${role}X\"" \
        "offsetYProperty: \"${role}Y\""; do
        qsw_assert_contains "$section" "$token" "shared editor maps $role: $token"
    done
    for key in "${keys[@]}"; do
        qsw_assert_contains "$config" "$key:" "Config exposes $key"
        qsw_assert_contains "$defaults" "$key:" "profile defaults include $key"
        qsw_assert_contains "$persist" "$key:" "profile persistence includes $key"
        qsw_assert_contains "$apply" "$key" "profile load validates/applies $key"
        qsw_assert_contains "$resets" "\"$key\"" "dashboard reset includes $key"
        qsw_assert_contains "$section" "\"$key\"" "dashboard editor and dirty scope include $key"
    done
done

for token in \
    'import "../groups"' \
    'heading: "Оформление текста Dashboard"' \
    'fontFamilyProperty: "dashboardHeaderFont"' \
    'fontSizeProperty: "dashboardHeaderFontSize"' \
    'colorProperty: "dashboardHeaderColor"' \
    'offsetXProperty: "dashboardHeaderX"' \
    'offsetYProperty: "dashboardHeaderY"' \
    'fontFamilyProperty: "dashboardTodayTimeFont"' \
    'fontFamilyProperty: "dashboardTodayDateFont"' \
    'fontFamilyProperty: "dashboardCardPrimaryFont"' \
    'fontFamilyProperty: "dashboardCardSecondaryFont"' \
    'fontFamilyProperty: "dashboardCardMetricFont"'; do
    qsw_assert_contains "$section" "$token"
done

# Runtime bindings cover the exact visible roles represented by the settings rows.
for token in \
    'Config.dashboardHeaderFont' 'Config.dashboardHeaderFontSize' 'Config.dashboardHeaderColor' \
    'Config.dashboardCardTitleFont' 'Config.dashboardCardTitleFontSize' 'Config.dashboardCardTitleColor' \
    'Config.dashboardTodayTimeFont' 'Config.dashboardTodayTimeFontSize' 'Config.dashboardTodayTimeColor' \
    'Config.dashboardTodayDateFont' 'Config.dashboardTodayDateFontSize' 'Config.dashboardTodayDateColor' \
    'Config.dashboardCardPrimaryFont' 'Config.dashboardCardPrimaryFontSize' 'Config.dashboardCardPrimaryColor' \
    'Config.dashboardCardSecondaryFont' 'Config.dashboardCardSecondaryFontSize' 'Config.dashboardCardSecondaryColor' \
    'Config.dashboardCardMicroFont' 'Config.dashboardCardMicroFontSize' 'Config.dashboardCardMicroColor' \
    'Config.dashboardCardDetailFont' 'Config.dashboardCardDetailFontSize' 'Config.dashboardCardDetailColor' \
    'Config.dashboardCardMetricFont' 'Config.dashboardCardMetricFontSize' 'Config.dashboardCardMetricColor' \
    'transform: Translate { x: Config.dashboardHeaderX; y: Config.dashboardHeaderY }' \
    'transform: Translate { x: Config.dashboardCardTitleX; y: Config.dashboardCardTitleY }' \
    'transform: Translate { x: Config.dashboardTodayTimeX; y: Config.dashboardTodayTimeY }' \
    'transform: Translate { x: Config.dashboardTodayDateX; y: Config.dashboardTodayDateY }' \
    'transform: Translate { x: Config.dashboardCardPrimaryX; y: Config.dashboardCardPrimaryY }' \
    'transform: Translate { x: Config.dashboardCardSecondaryX; y: Config.dashboardCardSecondaryY }' \
    'transform: Translate { x: Config.dashboardCardMicroX; y: Config.dashboardCardMicroY }' \
    'transform: Translate { x: Config.dashboardCardDetailX; y: Config.dashboardCardDetailY }' \
    'transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }'; do
    qsw_assert_contains "$dashboard" "$token" "Dashboard runtime uses $token"
done
qsw_assert_count "$dashboard" 'transform: Translate { x: Config.dashboardTodayTimeX; y: Config.dashboardTodayTimeY }' 2 'both Today layouts apply the same time offsets'
qsw_assert_count "$dashboard" 'transform: Translate { x: Config.dashboardTodayDateX; y: Config.dashboardTodayDateY }' 2 'both Today layouts apply the same date offsets'

# Dashboard profile scope and legacy reset must include the newly introduced keys.
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (scope === "dashboard") return startsWithAny(root, ["dashboard"])' 'Dashboard Save/Reset scope includes new typography properties'
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (scope === "dashboard") return startsWithAny(root, ["dashboard"])' 'Dashboard Reset shares the Save ownership rule'
qsw_assert_contains "$resets" 'resetConfigKeys(owner, config, dashboardTextKeys)' 'legacy profiles reset missing typography to defaults'
qsw_assert_contains "$resets" 'applyConfigKeysFromProfile(owner, config, profile, dashboardTextKeys)' 'Dashboard reset restores selected profile typography'

# Every supporting text node and every dedicated large metric role uses the shared five-field styles; only the footer remains separate.
qsw_assert_count "$dashboard" 'Config.dashboardCardMicroFontSize * (infoCard.narrow ? 7 / 8 : 1)' 6 'all six micro-label nodes retain the narrow-card scale'
qsw_assert_count "$dashboard" 'Config.dashboardCardMicroFont.trim()' 6 'all six micro-label nodes bind the selected font'
qsw_assert_count "$dashboard" 'Config.dashboardCardMicroColor.trim()' 6 'all six micro-label nodes bind the selected color' 
qsw_assert_count "$dashboard" 'Config.dashboardCardMicroX; y: Config.dashboardCardMicroY' 6 'all six micro-label nodes bind independent X/Y'
qsw_assert_count "$dashboard" 'Config.dashboardCardDetailX; y: Config.dashboardCardDetailY' 44 'all explanatory/detail text nodes use independent X/Y'
qsw_assert_count "$dashboard" 'Config.dashboardCardDetailFont.trim()' 44 'all detail nodes bind the selected font'
qsw_assert_count "$dashboard" 'Config.dashboardCardDetailColor.trim()' 44 'all detail nodes bind the selected color'
qsw_assert_count "$dashboard" 'Config.dashboardCardDetailFontSize * (infoCard.narrow ? 9 / 10 : 1)' 43 'card detail nodes retain responsive scaling'
qsw_assert_contains "$dashboard" 'text: usageMeter.value >= 0 ? usageMeter.value + "%" : "—"' 'meter percentages remain explicit large metric values'
qsw_assert_contains "$dashboard" 'usageMeter.dense ? 9 / 17 : 10 / 17' 'CPU/RAM percentages retain compact and regular baseline size ratios'
qsw_assert_contains "$dashboard" 'infoCard.narrow ? 14 / 17 : 16 / 17' 'expanded network rates retain narrow and regular baseline size ratios'
qsw_assert_contains "$dashboard" 'infoCard.narrow ? 24 / 17 : 27 / 17' 'expanded weather temperature retains its LED-scale hierarchy'
qsw_assert_count "$dashboard" 'Config.dashboardCardMetricFont.trim()' 7 'all seven large metric nodes bind the shared font'
qsw_assert_count "$dashboard" 'Config.dashboardCardMetricColor.trim()' 7 'all seven large metric nodes bind the shared color'
qsw_assert_count "$dashboard" 'Config.dashboardCardMetricFontSize' 7 'all seven large metric nodes bind the shared size'
qsw_assert_count "$dashboard" 'transform: Translate { x: Config.dashboardCardMetricX; y: Config.dashboardCardMetricY }' 7 'all seven large metric nodes bind independent X/Y'
qsw_assert_contains "$dashboard" 'font.family: Config.dashboardCardMetricFont.trim() !== "" ? Config.resolveFontFamily(Config.dashboardCardMetricFont) : Config.ledFont' 'weather metrics preserve LED font inheritance unless explicitly overridden'
qsw_assert_contains "$dashboard" 'DashboardCards.CARD_FOOTER_TEXT_NARROW_SIZE' 'card footer remains independently styled'
qsw_assert_not_contains "$dashboard" 'DashboardCards.CARD_MICRO_LABEL_SIZE' 'micro-label legacy size constants are no longer used by Dashboard text nodes'
qsw_assert_not_contains "$dashboard" 'DashboardCards.CARD_USAGE_VALUE_NARROW_SIZE' 'usage-meter values no longer bypass the shared metric style'
qsw_assert_not_contains "$dashboard" 'DashboardCards.CARD_METRIC_VALUE_NARROW_SIZE' 'network values no longer bypass the shared metric style'
qsw_assert_not_contains "$dashboard" 'DashboardCards.CARD_DETAIL_TEXT' 'obsolete fixed detail-size constants are no longer used'

printf 'Dashboard headings, summaries, micro-labels, explanatory details and large metrics share the five-column text settings contract while the footer remains distinct: OK\n'

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
QML_SUITE="$ROOT/tests/qml/dashboard/text_style_unification.qml"
if resolved="$($RUNNER --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$resolved"
    "$RUNNER" "$QML_SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure: %s\n' "$resolved" >&2; exit "$status"; }
    printf 'SKIP: Dashboard text-style QML suite not executed because Quickshell is unavailable: %s\n' "$resolved"
fi
