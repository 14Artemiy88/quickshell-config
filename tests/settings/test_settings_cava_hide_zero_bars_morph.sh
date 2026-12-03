#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
QML="$ROOT/components/settings/sections/SettingsCavaSection.qml"

grep -Fq 'import "../../primitives"' "$QML"
grep -Fq 'id: cavaHideZeroBarsMorph' "$QML"
grep -Fq 'visible: Config.cavaHideWhenSilent || normalizedProgress > 0.001' "$QML"
grep -Fq 'fromGeometry: Qt.rect(0, 0, parent.width, 0)' "$QML"
grep -Fq 'toGeometry: Qt.rect(0, 0, parent.width, cavaHideZeroBarsContent.implicitHeight)' "$QML"
grep -Fq 'progress: Config.cavaHideWhenSilent ? 1 : 0' "$QML"
grep -Fq 'animationDuration: Config.animationDuration(180, "appearance")' "$QML"
grep -Fq 'animationEasing: Config.animationEasingType("ease-out", Config.cavaHideWhenSilent ? "enter" : "exit")' "$QML"

source "$ROOT/tests/lib/assertions.sh"
source_file="$QML"
start='id: cavaHideZeroBarsMorph'
end=$'\n        SettingsRow {\n            id: cavaFramerateField'
qsw_assert_section_count "$source_file" "$start" "$end" 'visible:' 1 'only MorphGeometry controls row visibility'
for token in 'id: cavaHideZeroBarsContent' 'id: cavaHideZeroBarsCheckBox' 'Config.cavaHideZeroBars = checked' 'settings.save()'; do
    qsw_assert_section_contains "$source_file" "$start" "$end" "$token" 'CAVA hide-zero-bars block'
done
printf 'CAVA hide-zero-bars MorphGeometry integration: OK\n'
