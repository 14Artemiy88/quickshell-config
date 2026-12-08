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
OSD="$ROOT/components/osd/SystemOsd.qml"
EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"

for role in Summary AppName Body; do
    for axis in X Y; do
        key="notifications${role}${axis}"
        qsw_assert_contains "$CONFIG" "property int $key: SettingsDefaults.value(\"$key\")" "$key has a neutral Config default"
        qsw_assert_contains "$DEFAULTS" "$key: 0" "$key is included in new profiles"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted in profile snapshots"
        qsw_assert_contains "$APPLY" "o.$key !== undefined" "$key is restored from profiles"
        qsw_assert_contains "$SCHEMA" "p.$key" "$key is normalized for full and sparse profiles"
        qsw_assert_contains "$RESETS" "$key" "$key participates in module and page Reset"
        qsw_assert_contains "$SCOPES" "$key" "$key participates in Notifications dirty scope"
    done
done

qsw_assert_contains "$SECTION" 'import "../groups"' 'Notifications Settings imports the shared text group and editor'
qsw_assert_contains "$SECTION" 'heading: "Оформление текста уведомлений"' 'Notifications uses one shared framed text group'
qsw_assert_count "$SECTION" 'SettingsTextStyleEditor {' 3 'summary, app name, and body each use one shared five-column row'
qsw_assert_count "$SECTION" 'showColumnHeaders: true' 1 'the text table renders one shared column header row'
for role in Summary AppName Body; do
    qsw_assert_contains "$SECTION" "fontFamilyProperty: \"notifications${role}Font\"" "$role editor exposes Font"
    qsw_assert_contains "$SECTION" "fontSizeProperty: \"notifications${role}FontSize\"" "$role editor exposes Size"
    qsw_assert_contains "$SECTION" "colorProperty: \"notifications${role}Color\"" "$role editor exposes Color"
    qsw_assert_contains "$SECTION" "offsetXProperty: \"notifications${role}X\"" "$role editor exposes X"
    qsw_assert_contains "$SECTION" "offsetYProperty: \"notifications${role}Y\"" "$role editor exposes Y"
done
qsw_assert_not_contains "$EDITOR" 'SettingsResetButton {' 'Notifications text rows use the shared page-level Reset only'
qsw_assert_contains "$SECTION" 'text: "Полужирное название приложения"' 'the pre-existing app-name bold toggle is preserved outside the five common controls'
qsw_assert_contains "$SECTION" 'changeKeys: ({ keys: [' 'shared text group declares explicit dirty keys'
qsw_assert_not_contains "$SECTION" 'heading: "Основной текст уведомления"' 'the old standalone body typography group is removed'
qsw_assert_not_contains "$SECTION" 'settingsSearchId: "notifications-body-font"' 'the old one-off body font search control is removed'

for role in Summary AppName Body; do
    qsw_assert_contains "$NOTIFICATIONS" "Config.notifications${role}X; y: Config.notifications${role}Y" "$role coordinates move the rendered card text"
    qsw_assert_contains "$OSD" "Config.notifications${role}X; y: Config.notifications${role}Y" "$role coordinates also move integrated OSD text"
done
qsw_assert_contains "$NOTIFICATIONS" 'id: summaryMeasure' 'hidden summary measure remains separate from visual translation'
qsw_assert_contains "$NOTIFICATIONS" 'id: bodyMeasure' 'hidden body measure remains separate from visual translation'
qsw_assert_contains "$OSD" 'Layout.fillWidth: true' 'integrated OSD text retains its layout sizing'

for qml_file in "$SECTION" "$OSD" "$ROOT/tests/qml/settings/notifications_module.qml" "$ROOT/tests/qml/notifications/appearance.qml"; do
    qsw_assert_delimiter_balance "$qml_file" "notification typography QML delimiter balance: $(basename "$qml_file")"
done

printf 'Notifications shared text table and coordinate integration: PASS\n'
