#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MODEL="$ROOT/js/bar/BarModel.js"
BAR="$ROOT/components/Bar.qml"
SUITE="$ROOT/tests/qml/bar/running_apps.qml"
EDITOR="$ROOT/components/settings/sections/SettingsBarSection.qml"

qsw_assert_contains "$MODEL" 'function gmailBadgeLayout(iconWidth, gapWidth, countWidth, offsetX)' 'Gmail badge geometry is calculated in the shared testable Bar model'
qsw_assert_contains "$MODEL" 'var countOrigin = icon + gap + offset' 'the configured signed X offset changes the badge position relative to the icon'
qsw_assert_contains "$MODEL" 'var left = count > 0 ? Math.min(0, countOrigin) : 0' 'the layout reserves only the leading overflow needed to keep the badge visible'
qsw_assert_contains "$MODEL" 'countX: countOrigin - left' 'the count position is normalized into the visible union bounds'
qsw_assert_contains "$BAR" 'BarModel.gmailBadgeLayout(' 'Gmail uses the shared badge overlap layout for its live geometry'
qsw_assert_contains "$BAR" 'x: gmailContent.badgeLayout.iconX' 'the icon is shifted only when needed to keep a far-left badge visible'
qsw_assert_contains "$BAR" 'x: gmailContent.badgeLayout.countX' 'the Gmail count is positioned relative to the icon using its signed X offset'
qsw_assert_contains "$BAR" 'readonly property real textOffsetX: Number(root.barOptions.gmailCountTextX) || 0' 'the configured Gmail count X offset remains profile-backed'
qsw_assert_not_contains "$BAR" 'Math.abs(parent.textOffsetX) + parent.textOffsetX' 'negative Gmail count X is no longer neutralized by its own padding'
qsw_assert_contains "$EDITOR" 'offsetXProperty: "gmailCountTextX"' 'the existing Gmail count text editor still controls the live offset'
qsw_assert_contains "$EDITOR" 'offsetMinimum: -20' 'the editor still allows moving the unread count left of its natural position'
qsw_assert_contains "$SUITE" 'Gmail unread badge X offset can overlap the icon without clipping' 'QML model coverage exercises icon overlap and both offset directions'
qsw_assert_delimiter_balance "$BAR" 'Gmail badge layout QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Gmail badge geometry QML test delimiters'

printf 'Bar Gmail badge positioning: signed X offset, icon overlap, and non-clipping bounds: OK\n'
