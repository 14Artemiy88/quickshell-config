#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
PARSER="$ROOT/js/hotkeys/KdeStatusParser.js"
EDITOR="$ROOT/components/settings/primitives/SettingsHotkeyEditor.qml"
SECTION="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"

qsw_assert_contains "$PARSER" 'function settingsPresentationStatus(status, reportFailure)' 'Status presentation distinguishes background checks from user edits'
qsw_assert_contains "$PARSER" 'if (!reportFailure && (state === "error" || state === "conflict"))' 'Automatic error/conflict messages are suppressed'
qsw_assert_contains "$MANAGER" 'property bool kdePendingExplicitBindingChange: false' 'Explicit binding-change intent is retained while sync is deferred'
qsw_assert_contains "$MANAGER" 'property bool kdeReportFailuresUntilSuccess: false' 'A user-triggered failure remains visible until a later successful retry'
qsw_assert_contains "$MANAGER" 'property bool kdeSyncReportFailures: false' 'A registration request records whether its failure is user-actionable'
qsw_assert_contains "$MANAGER" 'root.setKdeActionBackendStatuses(({}))' 'Manager reload clears stale per-action UI errors'
qsw_assert_contains "$MANAGER" 'root.setKdeBackendStatus("", "")' 'Manager reload clears stale global UI errors'
qsw_assert_contains "$MANAGER" 'function onHotkeyBindingsChanged() { root.handleHotkeyBindingsChanged() }' 'Config change signals are filtered before requesting visible failure feedback'
qsw_assert_contains "$MANAGER" 'if (!Settings.loaded || !kdeInitialBindingsReady)' 'Initial persisted settings load is not treated as a user assignment'
qsw_assert_contains "$MANAGER" 'function onLoadedChanged() {' 'KDE registration waits for Settings to finish loading'
qsw_assert_contains "$MANAGER" 'root.initializeKdeBindingsAfterSettingsLoad()' 'The final persisted shortcut set is registered once after load'
qsw_assert_contains "$MANAGER" 'KdeStatusParser.hasExplicitBindingChange(previousSignature, nextSignature)' 'Only a changed global shortcut signature is treated as explicit'
qsw_assert_contains "$PARSER" 'function hasExplicitBindingChange(previousSignature, nextSignature)' 'Binding-change classifier is shared and testable'
qsw_assert_contains "$MANAGER" 'kdeReportFailuresUntilSuccess = true' 'A user edit opts into visible error feedback'
qsw_assert_contains "$MANAGER" 'kdeSyncReportFailures = kdeReportFailuresUntilSuccess' 'The visible-feedback flag survives automatic retries until success'
qsw_assert_contains "$MANAGER" 'KdeStatusParser.settingsPresentationStatus(status, false)' 'Background failure rows are neutralized before reaching Settings'
qsw_assert_contains "$MANAGER" 'if (kdeSyncReportFailures)' 'Global red status is gated by explicit binding changes'
qsw_assert_contains "$EDITOR" 'String(root.backendState.message || "").length > 0' 'Hotkey editor renders only non-empty presentation messages'
qsw_assert_contains "$SECTION" 'String(root.host.hotkeyBackendStatus || "").length > 0' 'Global Settings feedback renders only when explicitly populated'
qsw_assert_not_contains "$MANAGER" 'root.setKdeSignalMonitorIssue("Не удалось слушать глобальные сочетания KDE: " + message, "error")' 'Raw monitor stderr is not treated as a shortcut assignment error'
echo 'KDE hotkey Settings error visibility: PASS'
