#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/mopidy/SettingsMopidyIconsSection.qml"
qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 16 'all Mopidy icon roles use the shared icon editor'
for key in \
  mopidyStopIcon mopidyRefreshIcon mopidyOpenAddIcon mopidyAddIcon \
  mopidyShuffleIcon mopidyRepeatIcon mopidySwitchPlaylistIcon \
  mopidyPlaylistDeleteIcon mopidyVolumeIcon mopidyMutedIcon mopidyClearIcon; do
  qsw_assert_contains "$SECTION" "iconProperty: \"$key\"" "Mopidy icon editor retains Config key $key"
done
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
TOP="$ROOT/components/mopidy/MopidyTopPanel.qml"

for role in mopidyStopIcon mopidyRefreshIcon mopidyOpenAddIcon mopidyAddIcon mopidyShuffleIcon mopidyRepeatIcon mopidySwitchPlaylistIcon mopidyPlaylistDeleteIcon mopidyVolumeIcon mopidyMutedIcon mopidyClearIcon; do
  for suffix in Size Color X Y; do
    key="${role}${suffix}"
    case "$suffix" in
      Size|X|Y) qsw_assert_contains "$CONFIG" "property int $key:" "$key has a Config property" ;;
      Color) qsw_assert_contains "$CONFIG" "property string $key:" "$key has a Config property" ;;
    esac
    qsw_assert_contains "$DEFAULTS" "$key:" "$key has a profile default"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
    qsw_assert_contains "$RESETS" "\"$key\"" "$key is included in Mopidy Reset"
    if [[ "$suffix" == "Color" ]]; then
      qsw_assert_contains "$APPLY" "\"$key\"" "$key is normalized/applied"
    else
      qsw_assert_contains "$APPLY" "o.$key !== undefined" "$key is normalized/applied"
    fi
  done
  qsw_assert_contains "$SECTION" "iconProperty: \"$role\"" "$role has a Glyph field"
  qsw_assert_contains "$SECTION" "sizeProperty: \"${role}Size\"" "$role has a size field"
  qsw_assert_contains "$SECTION" "colorProperty: \"${role}Color\"" "$role has a color field"
  qsw_assert_contains "$SECTION" "offsetXProperty: \"${role}X\"" "$role has an X field"
  qsw_assert_contains "$SECTION" "offsetYProperty: \"${role}Y\"" "$role has a Y field"
done
visibility=(
  mopidyShowStopIcon mopidyShowRefreshIcon mopidyShowOpenAddIcon mopidyShowAddIcon
  mopidyShowShuffleIcon mopidyShowRepeatIcon mopidyShowSwitchPlaylistIcon
  mopidyShowPlaylistDeleteIcon mopidyShowVolumeIcon mopidyShowMutedIcon mopidyShowClearIcon
)
for enabledKey in "${visibility[@]}"; do
  qsw_assert_contains "$CONFIG" "property bool $enabledKey:" "$enabledKey has a Config property"
  qsw_assert_contains "$DEFAULTS" "$enabledKey:" "$enabledKey has a profile default"
  qsw_assert_contains "$PERSIST" "$enabledKey: config.$enabledKey" "$enabledKey is persisted"
  qsw_assert_contains "$APPLY" "o.$enabledKey !== undefined" "$enabledKey is applied"
  qsw_assert_contains "$RESETS" "\"$enabledKey\"" "$enabledKey is included in Mopidy Reset"
  qsw_assert_contains "$SECTION" "enabledProperty: \"$enabledKey\"" "$enabledKey is connected to the shared editor"
done
qsw_assert_contains "$SECTION" 'mopidyControlIconColor' 'legacy shared Mopidy icon color remains as the inherited fallback'
qsw_assert_not_contains "$SECTION" 'SettingsTextField {' 'Mopidy icon glyph fields no longer duplicate local text input setup'
for token in 'Config.mopidyAddIconX' 'Config.mopidyAddIconY' 'Config.mopidyAddIconColor' 'Config.mopidyShowAddIcon'; do
  qsw_assert_contains "$ROOT/components/mopidy/MopidyLibraryView.qml" "$token" "Library Add action applies $token"
done
qsw_assert_contains "$ROOT/components/mopidy/MopidyPlaylistContents.qml" 'visible: Config.mopidyShowAddIcon' 'Playlist Add action honors visibility'
qsw_assert_contains "$TOP" 'Config.mopidyShowMutedIcon ? Config.mopidyMutedIcon' 'mute style remains an independent alternate glyph'
qsw_assert_delimiter_balance "$SECTION" 'Mopidy icon settings section delimiter balance'
qsw_assert_delimiter_balance "$TOP" 'Mopidy top panel delimiter balance'

echo 'Mopidy icon roles use complete shared six-field SettingsIconStyleEditor: PASS'
