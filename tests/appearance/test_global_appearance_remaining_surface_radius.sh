#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

# Custom Settings controls own their backgrounds and must use the shared radius helper.
qsw_assert_contains "$ROOT/components/settings/sections/SettingsWeatherSection.qml" 'radius: Config.scaledCornerRadius(Config.radius)' 'weather token field radius follows global scale'
qsw_assert_contains "$ROOT/components/settings/sections/SettingsColorsSection.qml" $'height: 42\n                                radius: Config.scaledCornerRadius(5)' 'selectable theme rows follow global scale'

# Modal editors are independent surfaces and need the same corner contract.
qsw_assert_contains "$ROOT/components/CalendarWidget.qml" $'border.width: 1\n                    radius: Config.scaledCornerRadius(4)' 'calendar note editor input follows global scale'
qsw_assert_contains "$ROOT/components/Dashboard.qml" $'height: 24\n        radius: Config.scaledCornerRadius(6)' 'Dashboard card-reorder handle follows global scale'

qsw_assert_contains "$ROOT/components/mopidy/MopidyTopPanel.qml" 'radius: Config.scaledCornerRadius(4)' 'volume hover surface'
qsw_assert_contains "$ROOT/components/mopidy/MopidyFileBrowser.qml" 'radius: Config.scaledCornerRadius(4)' 'browse row and hover frame'
qsw_assert_count "$ROOT/components/mopidy/MopidyFileBrowser.qml" 'radius: Config.scaledCornerRadius(4)' 2 'both browse row and hover-frame surfaces use the shared radius helper'
qsw_assert_contains "$ROOT/components/mopidy/MopidyFileBrowser.qml" 'radius: Config.scaledCornerRadius(3)' 'browse add action'
qsw_assert_contains "$ROOT/components/mopidy/MopidyLibraryView.qml" 'radius: Config.scaledCornerRadius(4)' 'playlist, empty-state and search surfaces'
qsw_assert_count "$ROOT/components/mopidy/MopidyLibraryView.qml" 'radius: Config.scaledCornerRadius(4)' 4 'all four custom Library view surfaces use the shared radius helper'
qsw_assert_contains "$ROOT/components/mopidy/MopidyPlaylistContents.qml" 'radius: Config.scaledCornerRadius(4)' 'playlist row surface'
qsw_assert_contains "$ROOT/components/mopidy/MopidyQueueTrackRow.qml" 'radius: Config.scaledCornerRadius(4)' 'queue row surface'
qsw_assert_contains "$ROOT/components/mopidy/MopidyAlbumHeader.qml" '? Config.scaledCornerRadius(3) : 0' 'album hover/frame surface'
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'radius: Config.scaledCornerRadius(4)' 'transient add-notice popup'

launcher="$ROOT/components/launcher/Launcher.qml"
qsw_assert_count "$launcher" 'Accessible.name: "Область обоев:' 3 'all wallpaper scope controls remain present'
for label in 'Все' 'Избранное' 'Недавние'; do
    qsw_assert_window_contains "$launcher" "Accessible.name: \"Область обоев: $label\"" 510 'radius: Config.scaledCornerRadius(7)' "wallpaper scope $label follows global radius scale"
done
qsw_assert_contains "$launcher" $'height: 30\n                            radius: Config.scaledCornerRadius(8)\n                            color: theme.surfaceAlt' 'wallpaper favorite action follows global radius scale'
echo 'PASS: remaining Settings, Calendar, Dashboard, Launcher and Mopidy interactive surfaces use global corner-radius scaling.'
