#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SECTION="$ROOT/components/settings/sections/SettingsNotificationsDndSection.qml"
NAV="$ROOT/js/settings/SettingsSubTabScopes.js"

qsw_assert_contains "$CONFIG" 'property int notificationsHistoryLimit: SettingsDefaults.value("notificationsHistoryLimit")'
qsw_assert_contains "$DEFAULTS" 'notificationsHistoryLimit: 30'
qsw_assert_contains "$PERSIST" 'notificationsHistoryLimit: config.notificationsHistoryLimit'
qsw_assert_contains "$APPLY" 'o.notificationsHistoryLimit !== undefined'
qsw_assert_contains "$APPLY" 'Math.max(1, Math.min(200'
qsw_assert_contains "$SCHEMA" 'p.notificationsHistoryLimit'
qsw_assert_contains "$SCHEMA" 'Math.max(1, Math.min(200'
qsw_assert_contains "$RESETS" 'notificationsHistoryLimit'
qsw_assert_contains "$SECTION" 'label: "Размер истории"'
qsw_assert_contains "$SECTION" 'maximum: 200'
qsw_assert_contains "$SECTION" 'minimum: 1'
qsw_assert_contains "$NAV" 'notificationsHistoryLimit'
qsw_assert_contains "$CONFIG" 'property int notificationsHistoryRetentionDays: SettingsDefaults.value("notificationsHistoryRetentionDays")'
qsw_assert_contains "$DEFAULTS" 'notificationsHistoryRetentionDays: 0'
qsw_assert_contains "$PERSIST" 'notificationsHistoryRetentionDays: config.notificationsHistoryRetentionDays'
qsw_assert_contains "$APPLY" 'o.notificationsHistoryRetentionDays !== undefined'
qsw_assert_contains "$SCHEMA" 'p.notificationsHistoryRetentionDays'
qsw_assert_contains "$SCHEMA" 'Math.max(0, Math.min(365'
qsw_assert_contains "$RESETS" 'profile.notificationsHistoryRetentionDays === undefined'
qsw_assert_contains "$SECTION" 'label: "Срок хранения, дни"'
qsw_assert_contains "$SECTION" 'maximum: 365'
qsw_assert_contains "$SECTION" 'minimum: 0'
qsw_assert_contains "$NAV" 'notificationsHistoryRetentionDays'
echo 'Notification history size/age settings, profile persistence, validation and reset: OK'
