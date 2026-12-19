#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
OSD="$ROOT/components/osd/SystemOsd.qml"; SHELL_QML="$ROOT/shell.qml"; CONFIG="$ROOT/Config.qml"; SECTION="$ROOT/components/settings/sections/SettingsOsdSection.qml"; REG="$ROOT/js/settings/SettingsPageRegistry.js"; RESETS="$ROOT/js/settings/SettingsResets.js"; SETTINGS="$ROOT/Settings.qml"; RESET_VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"; P="$ROOT/js/settings/SettingsPersistence.js"; A="$ROOT/js/settings/SettingsApplyBehaviour.js"; CHECK="$ROOT/CHECK.sh"
for file in "$OSD" "$SHELL_QML" "$CONFIG" "$SECTION" "$REG" "$RESETS" "$SETTINGS" "$P" "$A" "$CHECK"; do [[ -f "$file" ]] || { echo "Volume OSD test: missing $file" >&2; exit 1; }; done
for token in 'import Quickshell.Services.Pipewire' 'PwObjectTracker' 'Pipewire.defaultAudioSink' 'objects: root.presentationMode === "volume" && Pipewire.ready && root.sink ? [root.sink] : []' 'function onVolumesChanged() { root.scheduleAudioSync() }' 'function onMutedChanged() { root.scheduleAudioSync() }' 'AudioOsdEvents.resolveSinkUpdate({' 'if (update.deviceChanged)' 'else if (update.audioChanged)' 'root.showVolumeOsd(false)' 'function onDefaultAudioSinkChanged()' 'Preserve trackedSinkId across PipeWire' 'focusable: false' 'mask: Region {}' 'WlrLayer.Overlay' 'Primitives.AnimatedVisibility' 'shown: root.osdVisible' 'unloadTimer.restart()' 'Config.volumeIcon' 'Config.volumeMutedIcon' 'Без звука' 'ProgressTrack'; do qsw_assert_contains "$OSD" "$token"; done
qsw_assert_not_contains "$OSD" 'Settings.volumes'
qsw_assert_contains "$SHELL_QML" 'SystemOsd { id: volumeOsd; presentationMode: "volume" }'
qsw_assert_contains "$SHELL_QML" 'SystemOsd { id: mediaOsd; presentationMode: "media" }'
qsw_assert_contains "$SHELL_QML" 'SystemOsd { id: dndOsd; presentationMode: "dnd" }'
qsw_assert_contains "$SHELL_QML" 'import "components/osd"'
for token in 'property bool volumeOsdEnabled: SettingsDefaults.value("volumeOsdEnabled")' 'property int volumeOsdHideDelay: SettingsDefaults.value("volumeOsdHideDelay")' 'property int volumeOsdAnimationDuration: SettingsDefaults.value("volumeOsdAnimationDuration")' 'property string animationVolumeOsdMorphProfile: SettingsDefaults.value("animationVolumeOsdMorphProfile")'; do qsw_assert_contains "$CONFIG" "$token"; done
qsw_assert_contains "$REG" '{ id: "osd", saveScope: "osd", subTabs: ["Громкость", "Плеер", "Не беспокоить"] }'
qsw_assert_contains "$SECTION" 'selectedMode === 0'
for token in 'volumeOsdEnabled' 'volumeOsdHideDelay' 'animationVolumeOsdMorphProfile' 'volumeOsdAnimationDuration'; do qsw_assert_contains "$SECTION" "$token"; done
qsw_assert_contains "$ROOT/components/settings/SettingsPageContent.qml" 'settings-search-page:osd'
for key in volumeOsdEnabled volumeOsdHideDelay volumeOsdAnimationDuration animationVolumeOsdMorphProfile; do qsw_assert_contains "$RESETS" "\"$key\""; done
qsw_assert_contains "$RESETS" 'function resetOsdSettings'
for token in 'volumeOsdEnabled: config.volumeOsdEnabled' 'volumeOsdHideDelay: config.volumeOsdHideDelay' 'volumeOsdAnimationDuration: config.volumeOsdAnimationDuration' 'animationVolumeOsdMorphProfile: config.animationVolumeOsdMorphProfile'; do qsw_assert_contains "$P" "$token"; done
for token in 'if (o.volumeOsdEnabled !== undefined)' 'if (o.volumeOsdHideDelay !== undefined)' 'applyMorphProfile(Config, o, "animationVolumeOsdMorphProfile")' '"volumeOsdAnimationDuration", 0, 5000'; do qsw_assert_contains "$A" "$token"; done
qsw_assert_contains "$RESET_VISIBILITY" 'ScopeRegistry.hasChanges(root, scope, argument)'
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (scope === "volume")'
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (scope === "osd")'
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" '"volumeOsd", "animationVolumeOsd"'
qsw_assert_contains "$CHECK" 'test_volume_osd_presentation.sh'
qsw_assert_not_contains "$OSD" 'Process {'
qsw_assert_contains "$OSD" 'Timer {'
echo 'Volume OSD presentation and settings contract: OK'
