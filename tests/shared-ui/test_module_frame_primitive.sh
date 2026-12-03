#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FRAME="$ROOT/components/primitives/ModuleFrame.qml"
test -f "$FRAME"
test ! -e "$ROOT/components/Frame.qml"
grep -Fq 'property string moduleName' "$FRAME"
grep -Fq 'Settings.moduleFrames[moduleName] !== false' "$FRAME"
grep -Fq 'Settings.moduleBackgrounds[moduleName] !== false' "$FRAME"
grep -Fq 'border.width: moduleFrameVisible && Config.cardBordersEnabled ? Config.frameBorderWidth : 0' "$FRAME"
modules=(CalendarWidget Cava CpuGraph CpuWidget NetworkStat Networks Player TimeWidget TimerWidget Volumes WeatherList WeatherNow TopApps)
for module in "${modules[@]}"; do
    file="$ROOT/components/$module.qml"
    test -f "$file"
    grep -Fq 'import "primitives" as Primitives' "$file"
    grep -Fq 'Primitives.ModuleFrame {' "$file"
done
mopidy="$ROOT/components/mopidy/Mopidy.qml"
grep -Fq 'import "../primitives" as Primitives' "$mopidy"
grep -Fq 'Primitives.ModuleFrame {' "$mopidy"
if grep -R -E 'Widgets\.Frame|Components\.Frame|components/Frame\.qml' "$ROOT/components" --include='*.qml'; then
    echo 'Old Frame path/reference remains' >&2
    exit 1
fi
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$FRAME" "ModuleFrame QML delimiters"
echo 'Module frame primitive: OK'
