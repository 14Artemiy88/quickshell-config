#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SECTION="$ROOT/components/settings/sections/SettingsTimersSection.qml"
SHELL="$ROOT/shell.qml"
for property in timerFinishedTitleTextColor timerFinishedTitleTextX timerFinishedTitleTextY; do
  qsw_assert_contains "$CONFIG" "$property"
  qsw_assert_contains "$DEFAULTS" "$property:"
  qsw_assert_contains "$PERSIST" "$property: config.$property"
  qsw_assert_contains "$RESETS" "$property"
done
qsw_assert_contains "$APPLY" 'Schema.normalizeSavedColor(o.timerFinishedTitleTextColor, "")'
qsw_assert_contains "$APPLY" 'Config.timerFinishedTitleUsesTimerColor ? "" : String(Config.timerFinishedTitleColor)'
qsw_assert_contains "$APPLY" 'Math.max(-100, Math.min(100, Math.round(timerTitleOffsetX)))'
qsw_assert_contains "$APPLY" 'Math.max(-100, Math.min(100, Math.round(timerTitleOffsetY)))'
qsw_assert_contains "$SCHEMA" 'The finished-image title now uses the shared five-field text style'
qsw_assert_contains "$SCHEMA" 'p.timerFinishedTitleTextColor = normalizeSavedColor(p.timerFinishedTitleColor, "#ffffff")'
qsw_assert_contains "$SECTION" 'heading: "Оформление текста заголовка"'
for property in timerFinishedTitleFont timerFinishedTitleFontSize timerFinishedTitleTextColor timerFinishedTitleTextX timerFinishedTitleTextY; do
  qsw_assert_contains "$SECTION" "\"$property\""
done
qsw_assert_contains "$SHELL" 'transform: Translate { x: Config.timerFinishedTitleTextX; y: Config.timerFinishedTitleTextY }'
qsw_assert_contains "$SHELL" 'Config.timerFinishedTitleTextColor'
qsw_assert_delimiter_balance "$SECTION"
qsw_assert_delimiter_balance "$SHELL"
echo 'Timer finished-title shared text style: OK'
