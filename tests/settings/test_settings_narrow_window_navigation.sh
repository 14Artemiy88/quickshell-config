#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
TAB="$ROOT/components/settings/primitives/SettingsTabBase.qml"
FOLDER="$ROOT/components/settings/primitives/SettingsNavigationFolder.qml"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$WIDGET" 'spacing: width < 440 ? 10 : 16' 'Narrow Settings body reduces inter-column gap'
qsw_assert_contains "$WIDGET" 'Math.min(176, Math.max(112, Math.round(settingsBody.width * 0.33)))' 'Sidebar width uses bounded proportional layout'
qsw_assert_contains "$WIDGET" 'Math.max(0, parent.width - settingsNavigation.width - settingsBody.spacing)' 'Page content uses exact remaining width'
qsw_assert_contains "$NAV" 'readonly property bool compactNavigation: width < 148' 'Navigation compact breakpoint'
qsw_assert_contains "$NAV" 'mainSettingsTabs.width - (root.compactNavigation ? 4 : 10)' 'Compact mode reclaims sidebar width'
qsw_assert_contains "$FOLDER" 'root.compactNavigation ? 5 : 8' 'Folder margins tighten in compact mode'
qsw_assert_contains "$FOLDER" 'groupLabelText.implicitWidth > groupLabelText.width + 1' 'Clipped group labels provide tooltip'
qsw_assert_contains "$FOLDER" 'currentPageHint.implicitWidth > currentPageHint.width + 1' 'Clipped page hints provide tooltip'
qsw_assert_contains "$TAB" 'tabLabel.implicitWidth > tabLabel.width + 1' 'Clipped page labels provide tooltip'
qsw_assert_contains "$TAB" 'SettingsToolTip {' 'Clipped Settings tab labels use the shared tooltip primitive'
qsw_assert_contains "$TAB" 'text: root.settingsSearchMatched && root.settingsSearchMatchHint.length > 0' 'Search hint keeps tooltip precedence'
qsw_assert_contains "$WINDOW" 'readonly property int orderSpacing: width < 220 ? 3 : 5' 'Editor order row spacing adapts'
qsw_assert_contains "$WINDOW" 'readonly property int indexWidth: width < 220 ? 14 : 19' 'Editor order index width adapts'
qsw_assert_contains "$WINDOW" 'readonly property int handleWidth: width < 220 ? 24 : 26' 'Editor drag handle width adapts'
qsw_assert_contains "$WINDOW" 'Math.max(42, parent.width - settingsNavigationPageOrderRow.indexWidth' 'Page label editor has controlled minimum width'
qsw_assert_contains "$WINDOW" 'minimum: fieldIndex === 2 ? 320' 'Responsive layout retains 320px minimum Settings window'
qsw_assert_count "$NAV" 'height: root.compactNavigation ? 32 : 30' 3 'Compact height applies to three navigation row types'
qsw_assert_contains "$NAV" 'fontPixelSize: root.compactNavigation ? 9 : 10' 'Compact typography remains readable'

# Recompute the exact layout with the same rounding/clamps used by QML.
for width in 300 340 380 420 460 500 540; do
    read -r nav gap page < <(awk -v w="$width" 'BEGIN { n=int(w*0.33+0.5); if(n<112)n=112; if(n>176)n=176; g=(w<440?10:16); p=w-n-g; print n,g,p }')
    (( nav >= 112 && nav <= 176 && page > 0 && nav + gap + page == width )) || { echo "Invalid narrow Settings layout at ${width}px" >&2; exit 1; }
done
read -r nav gap page < <(awk 'BEGIN {w=300;n=int(w*0.33+0.5);if(n<112)n=112;if(n>176)n=176;g=(w<440?10:16);print n,g,w-n-g}')
[[ "$nav $gap $page" == '112 10 178' ]]
read -r nav gap page < <(awk 'BEGIN {w=540;n=int(w*0.33+0.5);if(n<112)n=112;if(n>176)n=176;g=(w<440?10:16);print n,g,w-n-g}')
[[ "$nav $gap $page" == '176 16 348' ]]
for width in 150 166 180 210 220 300; do
    awk -v w="$width" 'BEGIN {s=(w<220?3:5);i=(w<220?14:19);h=(w<220?24:26);l=(w-i-h-2*s);if(l<42)l=42;t=2*s+i+h+l;exit !(t<=w || l==42)}' || { echo "Invalid compact editor row at ${width}px" >&2; exit 1; }
done
echo 'Settings narrow-window navigation: responsive sidebar, readable clipped labels and compact framed-editor rows: OK'

echo 'settings narrow-window navigation: OK'
