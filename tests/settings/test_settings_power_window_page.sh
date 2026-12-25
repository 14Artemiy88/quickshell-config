#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsPowerWindowSection.qml"
WINDOW="$ROOT/components/PowerWindow.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
NAV="$ROOT/components/settings/SettingsNavigationController.qml"
CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
qsw_assert_contains "$REGISTRY" '{ id: "powerWindow", defaultLabel: "Окно питания", groupId: "general"' 'Power Window has a separate sidebar tab'
qsw_assert_contains "$REGISTRY" '{ id: "powerWindow", saveScope: "powerWindow", subTabs: [] }' 'Power Window has a dedicated profile scope and no unnecessary subtabs'
qsw_assert_contains "$SECTION" 'visible: host && host.currentPageId === "powerWindow"' 'Power Window settings render only on the new page'
qsw_assert_contains "$SECTION" 'heading: "Фон рабочего стола"' 'Screen-backdrop settings have a separate group'
qsw_assert_contains "$SECTION" 'powerWindowBackdropEnabled' 'Screen-backdrop toggle is wired to its own profile setting'
qsw_assert_contains "$SECTION" 'heading: "Кнопки окна питания"' 'Action visibility and ordering group is present'
qsw_assert_contains "$SECTION" 'heading: "Иконки действий"' 'Power action icons use the shared icon-style editor'
qsw_assert_contains "$SECTION" 'SettingsIconStyleEditor {' 'Each action icon uses the common icon settings primitive'
icon_editor_count="$(grep -c 'SettingsIconStyleEditor {' "$SECTION")"
[[ "$icon_editor_count" == "5" ]] || fail "Expected five shared icon editors, found $icon_editor_count"
for role in Lock Suspend Hibernate Reboot Poweroff; do
  qsw_assert_contains "$SECTION" "iconProperty: \"powerWindow${role}Icon\"" "${role} icon has its own Glyph setting"
  qsw_assert_contains "$SECTION" "enabledProperty: \"powerWindow${role}IconEnabled\"" "${role} icon visibility is configurable"
done
qsw_assert_contains "$SECTION" 'powerWindowHibernateIconEnabled' 'Hibernate icon visibility is configurable'
qsw_assert_contains "$WINDOW" 'actionButton.modelData.iconEnabled !== false' 'Action icon visibility follows per-action settings'
qsw_assert_contains "$WINDOW" 'Config.uiFontOffset(Number(actionButton.modelData.iconX || 0))' 'Power Window X offsets preserve negative values and zero'
qsw_assert_contains "$WINDOW" 'Config.uiFontOffset(Number(actionButton.modelData.iconY || 0))' 'Power Window Y offsets preserve negative values and zero'
qsw_assert_contains "$ROOT/Config.qml" 'function uiFontOffset(baseOffset)' 'Signed icon offsets have a dedicated scaling helper'
qsw_assert_contains "$ROOT/Config.qml" 'if (!isFinite(offset) || offset === 0) return 0' 'Zero offsets remain exactly zero'
qsw_assert_contains "$ROOT/Config.qml" 'return Math.round(offset * size / 12 * scale / 100)' 'Signed offsets keep their direction through UI scaling'
qsw_assert_contains "$SECTION" 'showResetButton: true' 'Each Power Window icon exposes an individual profile Reset button'
qsw_assert_count "$SECTION" 'showResetButton: true' 5 'All five Power Window icons have their own Reset control'
qsw_assert_contains "$SECTION" 'offsetMinimum: -Infinity; offsetMaximum: Infinity' 'Power Window icon offsets have no numeric bounds'
qsw_assert_contains "$ROOT/js/settings/SettingsSchema.js" 'profile[xKey] = Math.round(offsetX)' 'Power Window profile normalization preserves arbitrary signed X offsets'
qsw_assert_contains "$ROOT/js/settings/SettingsSchema.js" 'profile[yKey] = Math.round(offsetY)' 'Power Window profile normalization preserves arbitrary signed Y offsets'
qsw_assert_contains "$ROOT/js/settings/SettingsApplyCore.js" 'Config[powerIconPrefix + "X"] = Math.round(powerIconX)' 'Power Window profile loading preserves arbitrary signed X offsets'
qsw_assert_contains "$ROOT/js/settings/SettingsApplyCore.js" 'Config[powerIconPrefix + "Y"] = Math.round(powerIconY)' 'Power Window profile loading preserves arbitrary signed Y offsets'
qsw_assert_not_contains "$WINDOW" '#3d2828' 'Power action cards no longer use a red confirmation background'
qsw_assert_not_contains "$WINDOW" 'actionButton.modelData.confirm ?' 'Confirmation state no longer changes the action-card background or icon color'
qsw_assert_contains "$WINDOW" 'color: actionButton.hovered' 'Every action card uses the same accent hover treatment'
qsw_assert_contains "$SECTION" 'function setPowerActionEnabled(actionId, enabled)' 'Action visibility is editable'
qsw_assert_contains "$SECTION" 'function setPowerActionOrder(nextOrder)' 'Action ordering is editable'
qsw_assert_contains "$SCOPE" 'if (scope === "powerWindow") return startsWithAny(root, ["powerWindow", "animationPowerWindowVisibility"])' 'Power Window actions and window animation belong to its page scope'
qsw_assert_contains "$SECTION" 'heading: "Появление и исчезновение окна"' 'The Power Window page exposes whole-window visibility animation controls'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityStyle' 'Window direction is independently configurable'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityDuration' 'Window duration is configurable' 
qsw_assert_contains "$RESETS" 'function resetPowerWindowSettingsImplementation(owner, config)' 'Power Window Reset restores page preferences'
qsw_assert_contains "$RESETS" 'config.powerWindowBackdropEnabled = profile.powerWindowBackdropEnabled === undefined' 'Page Reset restores the backdrop toggle'
qsw_assert_contains "$ROOT/js/settings/SettingsPersistence.js" 'powerWindowBackdropEnabled: config.powerWindowBackdropEnabled !== false' 'The backdrop preference is persisted in profiles'
qsw_assert_contains "$ROOT/js/settings/SettingsApplyCore.js" 'Config.powerWindowBackdropEnabled = o.powerWindowBackdropEnabled !== false' 'Legacy profile loading defaults the backdrop to enabled'
qsw_assert_contains "$ROOT/components/PowerWindow.qml" 'visible: Config.powerWindowBackdropEnabled !== false' 'Runtime backdrop visibility follows the dedicated toggle'
qsw_assert_contains "$ROOT/components/PowerWindow.qml" 'color: Settings.moduleBackgrounds.powerWindow !== false ? Config.settingsBackground : Config.transparent' 'The panel card background remains controlled independently'
qsw_assert_contains "$NAV" 'case "powerWindow": settings.resetPowerWindowSettings(); break' 'Page reset dispatches to the Power Window scope'
qsw_assert_contains "$CONTENT" 'SettingsPowerWindowSection {' 'Power Window page is mounted in the page host'
echo 'Power Window standalone page, profile scope, Save/Reset and controls: PASS'
