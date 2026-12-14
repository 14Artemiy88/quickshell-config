#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
GROUP="$ROOT/components/settings/primitives/SettingsGroup.qml"
NOTIFICATIONS="$ROOT/components/settings/sections/SettingsNotificationsSection.qml"
NETWORK="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
WEATHER="$ROOT/components/settings/sections/SettingsWeatherAnimationSection.qml"
PLAYER="$ROOT/components/settings/sections/SettingsPlayerAnimationSection.qml"

qsw_assert_contains "$GROUP" 'property bool hideWhenDescriptionsHidden: false' 'description-only groups opt into the shared collapse behavior'
qsw_assert_contains "$GROUP" 'root.hideWhenDescriptionsHidden && !Config.settingsShowDescriptions' 'the global descriptions preference drives the hidden state'
qsw_assert_contains "$GROUP" 'implicitHeight: root.hiddenByDescriptionPreference ? 0 :' 'collapsed groups reserve no blank vertical space'
qsw_assert_contains "$GROUP" 'visible: root.showFrame && !root.hiddenByDescriptionPreference' 'collapsed groups hide their frame'
qsw_assert_contains "$GROUP" 'visible: root.hasHeading && !root.hiddenByDescriptionPreference' 'collapsed groups hide their heading'
qsw_assert_contains "$GROUP" 'visible: !root.hiddenByDescriptionPreference' 'collapsed groups hide their content'
qsw_assert_contains "$GROUP" 'highlighted: root.settingsSearchHighlighted && !root.hiddenByDescriptionPreference' 'collapsed groups suppress search highlights without overriding the highlight component visibility binding'
highlightBlock=$(awk '/SettingsSearchHighlight \{/ { capture=1 } capture { print } capture && /^[[:space:]]*}/ { exit }' "$GROUP")
if grep -Fq 'visible:' <<<"$highlightBlock"; then
    printf 'FAIL: SettingsGroup overrides the reusable highlight visibility binding\n' >&2
    exit 1
fi
qsw_assert_contains "$NOTIFICATIONS" 'hideWhenDescriptionsHidden: true' 'NotificationServer guidance hides its empty frame'
qsw_assert_contains "$NETWORK" 'hideWhenDescriptionsHidden: true' 'Network animation guidance hides its empty frame'
qsw_assert_contains "$WEATHER" 'hideWhenDescriptionsHidden: true' 'Weather animation guidance hides its empty frame'
qsw_assert_contains "$PLAYER" 'hideWhenDescriptionsHidden: true' 'Player animation guidance hides its empty frame'

printf 'Description-only SettingsGroups collapse completely when explanatory text is disabled: PASS\n'
