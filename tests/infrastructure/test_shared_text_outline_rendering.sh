#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

styled="$ROOT/components/primitives/StyledText.qml"
outline="$ROOT/components/primitives/OutlinedText.qml"
editor="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"

qsw_assert_contains "$styled" 'Config.textStyleOutlineSettings' 'shared renderer reads the per-role outline map'
qsw_assert_contains "$styled" 'root.outlineVisible' 'shared renderer derives visible outline state from the role setting'
qsw_assert_contains "$styled" 'style: Text.Outline' 'shared renderer uses Qt native contour for a clearly visible one-pixel outline'
qsw_assert_contains "$styled" 'var radius = root.outlineWidth - 1' 'shared renderer expands contour for widths above one pixel'
qsw_assert_contains "$styled" 'property alias font: fillText.font' 'shared renderer preserves native Text font API'
qsw_assert_contains "$editor" 'Config.textStyleOutlineSettings = next' 'text editor writes shared role settings'
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'Primitives.StyledText {' 'Mopidy empty/unavailable status is rendered by the shared text primitive'
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'styleId: "mopidyStatusFont"' 'Mopidy empty/unavailable status uses its shared text-style role'
qsw_assert_contains "$ROOT/components/bar/SystemTrayMenu.qml" 'styleId: "systemTrayMenuFont"' 'System Tray DBusMenu labels use their configurable shared text-style role'
qsw_assert_contains "$ROOT/components/launcher/Launcher.qml" 'styleId: "launcherSearchFont"' 'Launcher search field has a shared text outline overlay'
qsw_assert_contains "$ROOT/components/notifications/Notifications.qml" 'styleId: "notificationsSummaryFont"' 'notification summary TextEdit has a shared outline overlay'
qsw_assert_contains "$ROOT/components/notifications/Notifications.qml" 'styleId: "notificationsBodyFont"' 'notification body TextEdit has a shared outline overlay'
qsw_assert_contains "$ROOT/components/primitives/StyledTextButton.qml" 'styleId: root.textStyleId' 'styled buttons forward shared text roles'
qsw_assert_contains "$ROOT/components/WeatherPlaceholder.qml" 'textStyleId: "weatherPlaceholderButtonFont"' 'weather placeholder button forwards its text style role'

mapfile -t roles < <(grep -RhoE 'fontFamilyProperty:[[:space:]]*"[^"]+"' "$ROOT/components/settings/sections" --include='*.qml' \
    | sed -E 's/.*"([^"]+)"/\1/' | sort -u)
for role in "${roles[@]}"; do
    if grep -REq --include='*.qml' --exclude-dir=settings "styleId:.*\"$role\"" "$ROOT/components" "$ROOT/shell.qml"; then
        continue
    fi
    if grep -REq --include='*.qml' --exclude-dir=settings "textStyleId:.*\"$role\"" "$ROOT/components" "$ROOT/shell.qml"; then
        continue
    fi
    if grep -REq --include='*.qml' --exclude-dir=settings "rowStyleId:.*\"$role\"" "$ROOT/components"; then
        continue
    fi
    echo "missing shared outline renderer for text role: $role" >&2
    exit 1
done

printf 'Shared text outline renderer coverage (%s text roles): PASS\n' "${#roles[@]}"
