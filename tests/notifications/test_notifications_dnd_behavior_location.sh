#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsNotificationsSection.qml"; DND="$ROOT/components/settings/sections/SettingsNotificationsDndSection.qml"; REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"; NAV="$ROOT/js/settings/SettingsSubTabScopes.js"; DIRTY="$ROOT/js/settings/SettingsDirtyState.js"
for fragment in 'notificationsDoNotDisturbCheck' 'settingsSearchSubTabIndex: 0' 'notificationsDoNotDisturb = checked' 'root.settings.save()'; do qsw_assert_section_contains "$SECTION" 'heading: "Режим Не беспокоить"' 'SettingsGroup {' "$fragment"; done
qsw_assert_not_contains "$DND" 'notificationsDoNotDisturbCheck'
for fragment in 'root.dndSubTab === 0' 'Правила приложений' 'root.dndSubTab === 1' 'История уведомлений'; do qsw_assert_contains "$DND" "$fragment"; done
qsw_assert_contains "$SECTION" 'SettingsNotificationsDndSection {'; qsw_assert_contains "$DND" 'property string pageId: "notificationsDnd"'; qsw_assert_contains "$REGISTRY" 'defaultLabel: "Правила и история"'; qsw_assert_contains "$REGISTRY" 'subTabs: ["Приложения", "История"]'; qsw_assert_contains "$NAV" 'notificationsDoNotDisturb'; qsw_assert_contains "$DIRTY" 'notificationSubTabCount = pageId === "notificationsDnd" ? 2 : 4'
printf 'DND master toggle remains in Notifications > Behavior; rules/history stay independent: OK\n'
