#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsTimersSection.qml"
EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
SHELL="$ROOT/shell.qml"

qsw_assert_contains "$SECTION" 'label: "Цвет заголовка"' 'timer completion title has a dedicated color mode row'
qsw_assert_contains "$SECTION" 'model: ["Свой цвет", "Цвет таймера"]' 'title mode offers custom and per-timer colors'
qsw_assert_contains "$SECTION" 'Config.timerFinishedTitleTextColor = ""' 'timer mode clears the custom override'
qsw_assert_contains "$SECTION" 'Config.timerFinishedTitleUsesTimerColor = true' 'timer mode updates the legacy mode alias'
qsw_assert_contains "$SECTION" 'Config.timerFinishedTitleTextColor = customTitleColor' 'custom mode restores the saved custom title color'
qsw_assert_contains "$SECTION" 'colorValueEditedHandler: function(value)' 'manual color edits keep legacy aliases synchronized'
qsw_assert_contains "$EDITOR" 'property var colorValueEditedHandler: null' 'shared text editor exposes an optional color edit hook'
qsw_assert_contains "$EDITOR" 'root.colorValueEditedHandler(value)' 'shared text editor forwards color edits to the consumer'
qsw_assert_contains "$APPLY" 'Config.timerFinishedTitleUsesTimerColor = String(Config.timerFinishedTitleTextColor || "").trim().length === 0' 'profile application resolves mode from the explicit color value'
qsw_assert_contains "$SCHEMA" 'p.timerFinishedTitleUsesTimerColor = p.timerFinishedTitleTextColor.trim().length === 0' 'schema migration keeps title mode and color consistent'
qsw_assert_contains "$SCHEMA" 'p.timerFinishedTitleUsesTimerColor === false' 'schema migration preserves legacy custom colors when the shared field is empty'
qsw_assert_contains "$APPLY" 'o.timerFinishedTitleUsesTimerColor === false' 'profile application preserves legacy custom colors when the shared field is empty'
qsw_assert_contains "$SECTION" 'timerFinishedTitleUsesTimerColor", "timerFinishedTitleColor"] })' 'text style edits include legacy color aliases in the containing reset scope'
qsw_assert_contains "$SHELL" 'String(Config.timerFinishedTitleTextColor || "").trim().length > 0' 'completion title renders its own color or follows the timer color'
qsw_assert_delimiter_balance "$SECTION" 'Timer settings QML delimiters'
qsw_assert_delimiter_balance "$EDITOR" 'Shared text style editor QML delimiters'
qsw_assert_delimiter_balance "$APPLY" 'Timer settings apply helper delimiters'

echo 'Timer finished-title custom/timer color mode: OK'
