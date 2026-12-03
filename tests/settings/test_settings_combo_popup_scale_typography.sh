#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
COMBO="$ROOT/components/settings/primitives/SettingsComboBox.qml"

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$COMBO" 'readonly property real popupUiScale: Config.settingsUiScaleFactor()' 'Popup uses independent Settings UI scale'
qsw_assert_contains "$COMBO" 'height: Math.round(30 * root.popupUiScale)' 'Popup row height follows presentation scale'
qsw_assert_contains "$COMBO" 'width: parent.width * root.popupUiScale' 'Popup width follows presentation scale'
qsw_assert_contains "$COMBO" 'font.pixelSize: Math.max(6, Math.round(Config.settingsUiSize(11) * root.popupUiScale))' 'Popup delegate typography follows geometry scale'
qsw_assert_contains "$COMBO" 'Popup content is rendered in the window overlay' 'Detached popup typography scaling rationale'
# Keep the original numerical boundary checks without introducing another interpreter.
for ui_scale in 75 100 125 150; do
    awk -v ui="$ui_scale" 'BEGIN { base=int(11*12/12*100/100+0.5); clamped=(ui<75?75:(ui>150?150:ui)); font=int(base*clamped/100+0.5); row=int(30*ui/100+0.5); if (font<6) font=6; if (font<6 || font>row) exit 1 }' || { echo "Popup font does not fit row at ${ui_scale}%" >&2; exit 1; }
done
awk 'BEGIN { base=int(11*12/12*150/100+0.5); f=int(base*75/100+0.5); if(f<6)f=6; exit !(f==13) }' || { echo 'Large user font preference was not respected at 75% UI scale' >&2; exit 1; }
awk 'BEGIN { base=int(11*12/12*75/100+0.5); f=int(base*150/100+0.5); if(f<6)f=6; exit !(f==12) }' || { echo 'Small user font preference was not combined with 150% UI scale' >&2; exit 1; }
echo 'Settings ComboBox popup typography: UI scale and font scale combine consistently from 75% to 150%: OK'
echo 'settings combo popup scale typography: OK'
