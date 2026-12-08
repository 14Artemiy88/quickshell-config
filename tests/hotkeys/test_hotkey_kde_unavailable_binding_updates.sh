#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
qsw_assert_section_contains "$MANAGER" 'function deferKdeGlobalBindingsSync(message)' '    function ' 'kdeSyncRequestId += 1' 'Defer invalidates request generation'
qsw_assert_section_contains "$MANAGER" 'function deferKdeGlobalBindingsSync(message)' '    function ' 'kdeSyncPending = false' 'Defer clears pending state'
qsw_assert_section_contains "$MANAGER" 'function deferKdeGlobalBindingsSync(message)' '    function ' 'kdeSyncTimeout.stop()' 'Defer stops timeout'
qsw_assert_section_contains "$MANAGER" 'function deferKdeGlobalBindingsSync(message)' '    function ' 'if (kdeSyncProcess.running)' 'Defer checks active helper process'
qsw_assert_section_contains "$MANAGER" 'function deferKdeGlobalBindingsSync(message)' '    function ' 'kdeSyncProcess.running = false' 'Defer stops obsolete helper process'
qsw_assert_section_contains "$MANAGER" 'function deferKdeGlobalBindingsSync(message)' '    function ' 'kdeSignalMonitorSyncPending = true' 'Deferred bindings remain queued'
qsw_assert_section_contains "$MANAGER" 'function deferKdeGlobalBindingsSync(message)' '    function ' 'currentGlobalBindingSequences()' 'Deferred diagnostics use current profile bindings'
qsw_assert_section_contains "$MANAGER" 'function deferKdeGlobalBindingsSync(message)' '    function ' 'KdeStatusParser.waitingStatuses' 'Deferred statuses are regenerated'
qsw_assert_contains "$MANAGER" 'if (kdeBackendRestarting)' 'Restart path exists'
qsw_assert_section_contains "$MANAGER" 'if (kdeBackendRestarting)' 'deferKdeGlobalBindingsSync' 'deferKdeGlobalBindingsSync' 'Owner loss invalidates old registrations'
qsw_assert_section_contains "$MANAGER" 'if (!kdeSignalMonitorReady)' 'deferKdeGlobalBindingsSync' 'deferKdeGlobalBindingsSync' 'Unavailable signal channel defers sync'
qsw_assert_section_contains "$MANAGER" 'onRunningChanged: {' '        stdout: SplitParser {' 'if (!running && root.kdeSession && !root.kdeSignalMonitorStopping)' 'Unexpected monitor exit checks session and stopping state'
qsw_assert_section_contains "$MANAGER" 'onRunningChanged: {' '        stdout: SplitParser {' 'root.deferKdeGlobalBindingsSync(' 'Unexpected monitor exit invalidates pending registrations'
qsw_assert_contains "$MANAGER" 'function onHotkeyBindingsChanged() { root.handleHotkeyBindingsChanged() }' 'Profile binding changes are filtered and then apply/defer current desired values'
qsw_assert_contains "$MANAGER" 'kdeSignalMonitorSyncPending || kdeSignalMonitorWasStarted' 'Recovered signal channel checks queued sync'
qsw_assert_contains "$MANAGER" 'queueKdeGlobalBindingsSync()' 'Recovered signal channel queues latest registration'
qsw_assert_contains "$MANAGER" 'parsed.requestId !== String(kdeSyncRequestId)' 'Stale registration responses are rejected'
