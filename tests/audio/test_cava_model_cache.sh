#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MODEL="$ROOT/js/cava/GraphValuesModel.js"
CAVA="$ROOT/components/Cava.qml"
QML_TEST="$ROOT/tests/qml/system-monitor/cpu_cava.qml"

qsw_assert_contains "$MODEL" 'function sync(model, samples, targetCount, previousValues)' 'CAVA model accepts cached JS values'
if grep -Eq 'model[.]get[[:space:]]*[(]' "$MODEL"; then
  printf 'FAIL: CAVA model hot path still reads ListModel rows individually\n' >&2
  exit 1
fi
qsw_assert_contains "$MODEL" 'return { peak: peak, changedCount: changedCount, values: nextValues }' 'CAVA model returns normalized cache'
qsw_assert_contains "$CAVA" 'property var cavaGraphValues: []' 'CAVA stores cached normalized values'
qsw_assert_contains "$CAVA" 'root.cavaGraphValues = update.values' 'CAVA refreshes cached normalized values'
qsw_assert_contains "$CAVA" 'root.syncGraphValues([])' 'CAVA restart clears the model through the normal diff path'
qsw_assert_contains "$QML_TEST" 'model.reads, 0' 'QML suite asserts no per-frame ListModel reads'
qsw_assert_contains "$QML_TEST" 'empty restart frame clears previously non-zero model rows' 'QML suite covers restart reset behavior'
printf 'CAVA model cache avoids per-bar ListModel reads: OK\n'
