#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PLAYER="$ROOT/components/Player.qml"; OSD="$ROOT/components/osd/SystemOsd.qml"; SHELL_QML="$ROOT/shell.qml"; CONFIG="$ROOT/Config.qml"; PAGE="$ROOT/components/settings/pages/SettingsPlayerPage.qml"; SECTION="$ROOT/components/settings/sections/SettingsOsdSection.qml"; REG="$ROOT/js/settings/SettingsPageRegistry.js"; NAV="$ROOT/js/settings/SettingsSubTabScopes.js"; SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"; RESETS="$ROOT/js/settings/SettingsResets.js"; P="$ROOT/js/settings/SettingsPersistence.js"; A="$ROOT/js/settings/SettingsApplyBehaviour.js"; PRO="$ROOT/js/settings/SettingsProfiles.js"; CHECK="$ROOT/CHECK.sh"
for file in "$PLAYER" "$OSD" "$SHELL_QML" "$CONFIG" "$PAGE" "$SECTION" "$REG" "$NAV" "$SCOPE" "$RESETS" "$P" "$A" "$PRO" "$CHECK"; do [[ -f "$file" ]] || { echo "Player media OSD test: missing $file" >&2; exit 1; }; done
for token in 'signal mediaTrackChanged(var snapshot)' 'root.acceptPlayerSnapshot(JSON.parse(this.text))' 'return [backend, title, artist, album].join("\u001f")' 'root.mediaOsdTrackSignature' 'var wasInitialized = root.mediaOsdSnapshotInitialized' 'if (wasInitialized && nextSignature !== previousSignature)'; do qsw_assert_contains "$PLAYER" "$token"; done
qsw_assert_contains "$SHELL_QML" 'SystemOsd { id: mediaOsd; presentationMode: "media" }'
qsw_assert_contains "$SHELL_QML" 'onMediaTrackChanged: function(snapshot) { mediaOsd.showMediaOsd(snapshot) }'
for token in 'extractMediaTitle' 'extractMediaArtist' 'PlayerImage.imageSourceForPath' 'backend === "deadbeef" ? (data.third_line || data.first_line || "")' 'backend === "deadbeef" || backend === "mopidy"' 'PanelWindow {' 'focusable: false' 'mask: Region {}' 'presentationMode === "media"' 'root.mediaImagePath' 'root.mediaTitle' 'root.mediaArtist' 'root.mediaBackend' 'function showVolumeOsd(outputDeviceChanged)'  'if (mode !== root.presentationMode || !root.presentationEnabled(mode))' 'root.requestPresentation("media", payload)' 'function showMediaOsd(snapshot)' 'ProgressTrack'; do qsw_assert_contains "$OSD" "$token"; done
for token in 'property bool playerOsdEnabled: SettingsDefaults.value("playerOsdEnabled")' 'property int playerOsdHideDelay: SettingsDefaults.value("playerOsdHideDelay")' 'property int playerOsdAnimationDuration: SettingsDefaults.value("playerOsdAnimationDuration")' 'property string animationPlayerOsdMorphProfile: SettingsDefaults.value("animationPlayerOsdMorphProfile")'; do qsw_assert_contains "$CONFIG" "$token"; done
qsw_assert_contains "$REG" '{ id: "osd", saveScope: "osd", subTabs: ["Громкость", "Плеер", "Не беспокоить"] }'
qsw_assert_contains "$REG" 'экранный индикатор'
qsw_assert_contains "$SECTION" 'selectedMode === 1'
qsw_assert_contains "$ROOT/components/settings/SettingsPageContent.qml" 'SettingsOsdSection'
qsw_assert_not_contains "$PAGE" 'SettingsPlayerOsdSection'
qsw_assert_contains "$NAV" '"osd": ['
for key in playerOsdEnabled playerOsdHideDelay playerOsdAnimationDuration animationPlayerOsdMorphProfile; do qsw_assert_contains "$RESETS" "\"$key\""; done
qsw_assert_contains "$RESETS" 'function resetOsdSettings'
qsw_assert_section_not_contains "$RESETS" '} else if (moduleName === "player")' '} else if (moduleName === "cava")' '"playerOsdEnabled"'
qsw_assert_section_not_contains "$RESETS" 'function resetPlayerSettings' 'function resetMopidySettings' '"playerOsdEnabled"'
for token in 'playerOsdEnabled: config.playerOsdEnabled' 'playerOsdHideDelay: config.playerOsdHideDelay' 'playerOsdAnimationDuration: config.playerOsdAnimationDuration' 'animationPlayerOsdMorphProfile: config.animationPlayerOsdMorphProfile'; do qsw_assert_contains "$P" "$token"; done
for token in 'if (o.playerOsdEnabled !== undefined)' 'if (o.playerOsdHideDelay !== undefined)' 'applyMorphProfile(Config, o, "animationPlayerOsdMorphProfile")' '["playerOsdAnimationDuration", 0, 5000]'; do qsw_assert_contains "$A" "$token"; done
qsw_assert_contains "$SCOPE" 'if (scope === "player")'
qsw_assert_contains "$SCOPE" 'playerOsd'
qsw_assert_contains "$SCOPE" 'animationPlayerOsd'
qsw_assert_contains "$CHECK" 'test_player_osd_media.sh'
echo 'Player media OSD integration and settings contract: OK'
