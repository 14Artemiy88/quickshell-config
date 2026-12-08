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
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SECTION="$ROOT/components/settings/sections/SettingsNotificationsSection.qml"
NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"
EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"

for spec in \
    'notificationsCloseIcon|string|×' \
    'notificationsCloseIconSize|int|20' \
    'notificationsCloseIconColor|string|' \
    'notificationsCloseIconX|int|0' \
    'notificationsCloseIconY|int|0' \
    'notificationsCloseIconEnabled|bool|true'; do
    IFS='|' read -r key type value <<< "$spec"
    qsw_assert_contains "$CONFIG" "property $type $key:" "$key is declared in Config"
    qsw_assert_contains "$DEFAULTS" "$key:" "$key has a new-profile default"
    qsw_assert_contains "$PERSIST" "$key:" "$key is included in snapshots"
    qsw_assert_contains "$APPLY" "o.$key !== undefined" "$key is restored from profile snapshots"
    qsw_assert_contains "$SCHEMA" "p.$key" "$key is normalized for full and sparse profiles"
    qsw_assert_contains "$RESETS" "$key" "$key participates in module and page Reset"
    qsw_assert_contains "$SCOPES" "$key" "$key participates in Notifications dirty-state scope"
done

qsw_assert_contains "$SECTION" 'heading: "Иконка закрытия уведомления"' 'Notifications exposes the close Glyph settings group'
qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 1 'close action uses exactly one shared icon editor'
for pair in \
    'iconProperty notificationsCloseIcon' \
    'sizeProperty notificationsCloseIconSize' \
    'colorProperty notificationsCloseIconColor' \
    'offsetXProperty notificationsCloseIconX' \
    'offsetYProperty notificationsCloseIconY' \
    'enabledProperty notificationsCloseIconEnabled'; do
    read -r property key <<< "$pair"
    qsw_assert_contains "$SECTION" "$property: \"$key\"" "close editor exposes $property"
done
qsw_assert_contains "$NOTIFICATIONS" 'id: closeButton' 'notification close target remains in card layout'
qsw_assert_contains "$NOTIFICATIONS" 'text: Config.notificationsCloseIcon' 'rendered close Glyph reads Config'
qsw_assert_contains "$NOTIFICATIONS" 'Config.notificationsCloseIconColor || Config.text' 'empty close color inherits theme text color'
qsw_assert_contains "$NOTIFICATIONS" 'font.pixelSize: Config.uiFontSize(Config.notificationsCloseIconSize)' 'close Glyph uses configured size'
qsw_assert_contains "$NOTIFICATIONS" 'x: Config.notificationsCloseIconX' 'close Glyph applies X offset'
qsw_assert_contains "$NOTIFICATIONS" 'y: Config.notificationsCloseIconY' 'close Glyph applies Y offset'
qsw_assert_contains "$NOTIFICATIONS" 'visible: Config.notificationsCloseIconEnabled' 'visibility controls the Glyph'
qsw_assert_contains "$NOTIFICATIONS" 'enabled: Config.notificationsCloseIconEnabled && !card.removalPending' 'hidden close control stops intercepting clicks'
qsw_assert_contains "$NOTIFICATIONS" 'acceptedButtons: Qt.RightButton' 'card retains right-click dismissal when close control is hidden'
qsw_assert_not_contains "$NOTIFICATIONS" 'text: "×"' 'hard-coded close Glyph is removed from the renderer'

qsw_assert_delimiter_balance "$SECTION" 'Notifications settings QML delimiters'
qsw_assert_delimiter_balance "$EDITOR" 'shared icon editor QML delimiters'
echo 'Notifications close icon shared style: PASS'
