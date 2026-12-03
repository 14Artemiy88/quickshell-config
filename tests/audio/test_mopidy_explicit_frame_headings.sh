#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MAIN="$ROOT/components/settings/sections/mopidy/SettingsMopidySection.qml"
TIME="$ROOT/components/settings/sections/mopidy/SettingsMopidyTimeSection.qml"
ANIMATION="$ROOT/components/settings/sections/mopidy/SettingsMopidyAnimationSection.qml"
PRIMITIVE="$ROOT/components/settings/primitives/SettingsAnimationGroup.qml"
for entry in \
  "$MAIN|Поведение|id: toggleWithPlayerCheckBox" \
  "$MAIN|Внешний вид|targetProperty: \"mopidyBackground\"" \
  "$MAIN|Очередь|id: trackNumbersCheckBox" \
  "$MAIN|Громкость|id: volumePercentCheckBox" \
  "$TIME|Время очереди|id: showQueueTimeCheckBox" \
  "$TIME|Время треков и альбомов|id: showTrackRemainingCheckBox" \
  "$TIME|Название и исполнитель|id: trackArtistDisplayModeCombo" \
  "$TIME|Шрифты очереди|SettingsFontField {" \
  "$ANIMATION|Появление модуля|id: animationMopidyVisibilityBox"; do
    file=${entry%%|*}; rest=${entry#*|}; heading=${rest%%|*}; control=${rest#*|}; marker="heading: \"$heading\""
    qsw_assert_count "$file" "$marker" 1 "one Mopidy frame heading: $heading"
    qsw_assert_ancestor_object_contains "$file" 'SettingsGroup {' "$marker" 'showFrame: true' "framed Mopidy group: $heading"
    qsw_assert_ancestor_object_contains "$file" 'SettingsGroup {' "$marker" "$control" "Mopidy control: $heading"
    qsw_assert_ancestor_object_not_contains "$file" 'SettingsGroup {' "$marker" "text: \"$heading\"" "no duplicate Mopidy title: $heading"
    guard='visible: host && host.currentPageId === "mopidy"'
    [[ "$file" == "$ANIMATION" ]] && guard='visible: root.host && root.host.currentPageId === "mopidy" && root.host.currentPageSubTabIndex === 4'
    qsw_assert_ancestor_object_contains "$file" 'SettingsGroup {' "$marker" "$guard" "Mopidy tab visibility: $heading"
done
for key in mopidyAlbumFont mopidyTrackFont mopidyArtistFont mopidyDurationFont; do
    qsw_assert_ancestor_object_contains "$TIME" 'SettingsGroup {' 'heading: "Шрифты очереди"' "targetProperty: \"$key\"" "queue font binding: $key"
done
qsw_assert_contains "$ANIMATION" 'SettingsAnimationGroup {' 'shared animation group is used'
qsw_assert_contains "$ANIMATION" 'heading: "Внутренние переходы"' 'shared animation group owns internal heading'
qsw_assert_contains "$PRIMITIVE" 'heading: root.heading' 'shared animation primitive receives heading'
qsw_assert_contains "$PRIMITIVE" 'SettingsNumberField {' 'shared animation primitive keeps numeric field'
qsw_assert_not_contains "$PRIMITIVE" 'SettingsCheckBox {' 'shared animation primitive no longer owns the old enable checkbox'
qsw_assert_not_contains "$PRIMITIVE" 'id: enabledCheckBox' 'shared animation primitive removed old enable checkbox id'
qsw_assert_contains "$PRIMITIVE" 'id: profileComboBox' 'shared animation primitive keeps profile selector'
for file in "$MAIN" "$TIME" "$ANIMATION"; do qsw_assert_delimiter_balance "$file" 'Mopidy settings QML delimiter balance'; done
printf 'Mopidy explicit settings frame headings: OK (9 local headings plus shared animation group; controls and visibility retained)\n'
