#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CAVA="$ROOT/components/Cava.qml"

qsw_assert_contains "$CAVA" 'property bool cavaRestartPending: false' 'CAVA tracks a pending restart'
qsw_assert_contains "$CAVA" 'property int cavaRestartGeneration: 0' 'CAVA invalidates deferred restart callbacks'
qsw_assert_contains "$CAVA" 'property bool cavaWaitingForExit: false' 'CAVA waits for the stopped process to exit before relaunching'
qsw_assert_section_contains "$CAVA" 'Process {' 'function syncGraphValues(samples)' 'running: false' 'CAVA Process does not own a binding that imperative restarts can break'
qsw_assert_section_contains "$CAVA" 'stdout: SplitParser {' 'onExited: {' 'if (!Settings.loaded || Settings.applying || !Settings.cava)' 'buffered frames are ignored during settings application'
qsw_assert_section_contains "$CAVA" 'onExited: {' '// Update a stable model in place.' 'root.cavaWaitingForExit = false' 'restart waits for the old process exit notification'
qsw_assert_section_contains "$CAVA" 'function scheduleCavaRestart()' 'function stopCavaProcess()' 'if (cavaProc.running || root.cavaWaitingForExit)' 'deferred CAVA restarts cannot overlap the old process'
qsw_assert_section_contains "$CAVA" 'function scheduleCavaRestart()' 'function stopCavaProcess()' 'generation !== root.cavaRestartGeneration' 'stale deferred restart callbacks are discarded'
qsw_assert_section_contains "$CAVA" 'function syncCavaProcess()' 'function restartCava()' 'if (Settings.applying)' 'CAVA waits for the settings transaction boundary'
qsw_assert_section_contains "$CAVA" 'target: Settings' 'target: Config' 'function onApplyingChanged()' 'CAVA reconciles after Settings.apply completes'
qsw_assert_section_contains "$CAVA" 'target: Settings' 'target: Config' 'function onCavaChanged()' 'CAVA enable/disable changes reconcile process state'
qsw_assert_section_contains "$CAVA" 'target: Config' 'Primitives.MorphGeometry {' 'function onCavaBarsChanged() { root.restartCava() }' 'bar-count changes request a process restart'
qsw_assert_section_contains "$CAVA" 'target: Config' 'Primitives.MorphGeometry {' 'function onCavaFramerateChanged() { root.restartCava() }' 'framerate changes request a process restart'
qsw_assert_section_contains "$CAVA" 'function restartCava()' 'target: Settings' 'root.stopCavaProcess()' 'restart logic stops the process through the exit-aware helper'
qsw_assert_section_not_contains "$CAVA" 'function restartCava()' 'target: Settings' 'cavaProc.running = false' 'restartCava does not directly bypass the stop/exit handshake'

printf 'CAVA settings transaction and process lifecycle: PASS\n'
