#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
source "$ROOT/tests/lib/assertions.sh"
component="$ROOT/components/mopidy/Mopidy.qml"
shell="$ROOT/shell.qml"
for token in 'signal topPanelHideRequested()' 'root.topPanelHideRequested()' 'if (mouseY > 24)'; do
    qsw_assert_contains "$component" "$token" 'Mopidy hide request'
done
qsw_assert_section_contains "$shell" 'MopidyComponents.Mopidy {' $'\n            }' 'onTopPanelHideRequested: shell.mopidyTopReveal = false' 'Mopidy shell signal connection'
