#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"; METADATA="$ROOT/js/settings/SettingsMetadata.js"
CONFIG="$ROOT/Config.qml"; DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
SETTINGS_DIR="$ROOT/components/settings"; APPLY_DIR="$ROOT/js/settings"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
qsw_extract_brace_block "$PERSISTENCE" 'function snapshotObject(owner, config)' > "$TMP/snapshot.js"
qsw_extract_brace_block "$PERSISTENCE" 'function payloadObject(owner, config, currentSnapshot)' > "$TMP/payload.js"
sed -n '/var colorNames[[:space:]]*=/,/]/p' "$METADATA" > "$TMP/colors.js"
cat "$APPLY_DIR"/SettingsApply*.js > "$TMP/apply.js"
# Keep the original audit's exact field families: direct config reads in the
# snapshot/payload, UI Config assignments, color-map names, and loader keys.
grep -oE 'config\.[A-Za-z_][A-Za-z_0-9]*' "$TMP/snapshot.js" | sed 's/^config\.//' | sort -u > "$TMP/persisted"
grep -oE 'config\.[A-Za-z_][A-Za-z_0-9]*' "$TMP/payload.js" | sed 's/^config\.//' | sort -u > "$TMP/standalone"
grep -oE '"[A-Za-z_][A-Za-z_0-9]*"' "$TMP/colors.js" | tr -d '"' | sort -u > "$TMP/colors"
grep -RhoE 'Config\.[A-Za-z_][A-Za-z_0-9]*[[:space:]]*=' "$SETTINGS_DIR" --include='*.qml' \
  | sed -E 's/.*Config\.([A-Za-z_][A-Za-z_0-9]*)[[:space:]]*=.*/\1/' | sort -u > "$TMP/mutated"
{
  grep -oE 'o\.[A-Za-z_][A-Za-z_0-9]*' "$TMP/apply.js" | sed 's/^o\.//'
  grep -oE '"[A-Za-z_][A-Za-z_0-9]*"' "$TMP/apply.js" | tr -d '"'
  if grep -Fq 'weatherWindDirectionKeys' "$TMP/apply.js"; then
    for direction in Calm N NE E SE S SW W NW; do
      for suffix in Icon Font; do printf 'weatherWind%s%s\n' "$direction" "$suffix"; done
    done
  fi
  if grep -Fq 'mopidyTextStyleRoles' "$TMP/apply.js"; then
    for role in mopidyAlbum mopidyTrack mopidyArtist mopidyDuration mopidyStatus mopidyVolumePercent mopidyDropAdd mopidyDropReplace; do
      for suffix in Color X Y; do printf '%s%s\n' "$role" "$suffix"; done
    done
  fi
  if grep -Fq 'mopidyBrowserAndPlaylistIconRoles' "$TMP/apply.js"; then
    for role in mopidyBrowseParentIcon mopidyBrowseFolderIcon mopidyBrowseTrackIcon mopidyPlaylistRenameIcon mopidyPlaylistHeaderDeleteIcon; do
      for suffix in Size X Y; do printf '%s%s\n' "$role" "$suffix"; done
      printf 'mopidyShow%s\n' "${role#mopidy}"
    done
  fi
  if grep -Fq 'weatherTextRoles' "$TMP/apply.js"; then
    for role in Temperature Comfort WindSpeed WindUnit Pressure PressureUnit Description; do
      for suffix in Font Color; do printf 'weatherNow%s%s\n' "$role" "$suffix"; done
    done
  fi
  if grep -Fq 'weatherForecastTextRoles' "$TMP/apply.js"; then
    for role in weatherHourlyDay weatherHourlyTemp weatherDailyDay weatherDailyHighTemp weatherDailyLowTemp; do
      for suffix in Font Color; do printf '%s%s\n' "$role" "$suffix"; done
    done
  fi
  if grep -Fq 'weatherPlaceholderRoles' "$TMP/apply.js"; then
    for role in weatherPlaceholderMessage weatherPlaceholderButton; do
      for suffix in Font Color; do printf '%s%s\n' "$role" "$suffix"; done
    done
  fi
  if grep -Fq 'networkTextRoles' "$TMP/apply.js"; then
    for role in networkUploadText networkDownloadText; do
      for suffix in Font FontSize Color X Y; do printf '%s%s\n' "$role" "$suffix"; done
    done
  fi
  if grep -Fq 'var moduleMouseActions' "$TMP/apply.js"; then
    for module in cava volume weather clock player mopidyQueue mopidyAlbum mopidyPlaylistItem mopidyBrowseItem mopidyPlaylist mopidySearchResult mopidyVolume mopidyUnavailable; do
      for button in Left Middle Right; do printf '%sMouse%sAction\n' "$module" "$button"; done
    done
  fi
  if grep -Fq 'var powerWindowIconRoles' "$TMP/apply.js"; then
    for role in Lock Suspend Hibernate Reboot Poweroff; do
      prefix="powerWindow${role}Icon"
      for suffix in Size Color X Y Enabled; do printf '%s%s\n' "$prefix" "$suffix"; done
      printf '%s\n' "$prefix"
    done
  fi
  if grep -Fq 'var compactModePrefixes' "$TMP/apply.js"; then
    for prefix in volumeOsd playerOsd notificationsDndOsd; do
      printf '%sCompactMode\n' "$prefix"
    done
  fi
  if grep -Fq 'var osdIndicatorPrefixes' "$TMP/apply.js"; then
    for prefix in volumeOsd playerOsd notificationsDndOsd; do
      for suffix in ShowTimeoutIndicator TimeoutIndicatorColor TimeoutIndicatorStyle TimeoutIndicatorDirection TimeoutBackgroundMode TimeoutBackgroundDirection; do
        printf '%s%s\n' "$prefix" "$suffix"
      done
    done
  fi
  if grep -Fq 'var osdTransitionPrefixes' "$TMP/apply.js"; then
    for prefix in volumeOsd playerOsd notificationsDndOsd; do
      for suffix in ShowAnimationStyle HideAnimationStyle; do
        printf '%s%s\n' "$prefix" "$suffix"
      done
    done
  fi
  if grep -Fq 'var osdIntegrationPrefixes' "$TMP/apply.js"; then
    for prefix in volumeOsd playerOsd notificationsDndOsd; do
      printf '%sIntegrateWithNotifications\n' "$prefix"
    done
  fi
} | sort -u > "$TMP/loadable"
printf '%s\n' animationMopidyMorphEnabled animationPlayerMorphEnabled animationWeatherMorphEnabled animationTimerMorphEnabled settingsTabOrder > "$TMP/legacy"
printf '%s\n' notificationsSeenSenders > "$TMP/runtime_only"
cat "$TMP/persisted" "$TMP/standalone" "$TMP/colors" "$TMP/legacy" "$TMP/runtime_only" | sort -u > "$TMP/saved_union"
cat "$TMP/colors" "$TMP/runtime_only" | sort -u > "$TMP/loaded_exemptions"
comm -23 "$TMP/mutated" "$TMP/saved_union" > "$TMP/not_saved"
comm -23 "$TMP/mutated" "$TMP/loadable" > "$TMP/not_loaded_raw"
comm -23 "$TMP/not_loaded_raw" "$TMP/loaded_exemptions" > "$TMP/not_loaded"
cat "$TMP/colors" "$TMP/loadable" | sort -u > "$TMP/load_union"
comm -23 "$TMP/persisted" "$TMP/load_union" > "$TMP/persisted_not_loaded"
[[ ! -s "$TMP/not_saved" ]] || { echo "Settings UI fields missing from snapshots/standalone persistence/color map: $(paste -sd, "$TMP/not_saved")" >&2; exit 1; }
[[ ! -s "$TMP/not_loaded" ]] || { echo "Settings UI fields missing load handling: $(paste -sd, "$TMP/not_loaded")" >&2; exit 1; }
[[ ! -s "$TMP/persisted_not_loaded" ]] || { echo "Persisted settings without loader handling: $(paste -sd, "$TMP/persisted_not_loaded")" >&2; exit 1; }
for key in animationMopidyMorphEnabled animationPlayerMorphEnabled animationWeatherMorphEnabled animationTimerMorphEnabled; do
  qsw_assert_not_contains "$TMP/snapshot.js" "$key: config.$key" "legacy-only snapshot key $key stays excluded"
  qsw_assert_contains "$TMP/payload.js" "\"$key\"" "legacy key $key remains in managed cleanup path"
done
qsw_assert_contains "$TMP/standalone" 'settingsNavigationCollapsedGroups' 'navigation expansion is persisted as standalone UI state'
qsw_assert_not_contains "$TMP/snapshot.js" 'settingsNavigationCollapsedGroups' 'navigation expansion is not part of named-profile snapshots'
qsw_assert_contains "$TMP/persisted" 'settingsNavigationOrder' 'hierarchical navigation order remains in profile snapshots'
qsw_assert_not_contains "$TMP/snapshot.js" 'settingsTabOrder:' 'legacy flat navigation order is absent from profile snapshots'
qsw_assert_not_contains "$TMP/persisted" 'settingsTabOrder' 'legacy flat navigation order is not persisted in profile snapshots'
qsw_assert_not_contains "$TMP/snapshot.js" 'notificationsSeenSenders' 'runtime-only sender catalog is not serialized'
qsw_assert_not_contains "$TMP/payload.js" 'notificationsSeenSenders' 'runtime-only sender catalog is not standalone-persisted'
qsw_assert_contains "$TMP/snapshot.js" 'playerTimeFont: config.playerTimeFont' 'playerTimeFont remains in saved profile snapshots'
qsw_assert_contains "$TMP/apply.js" 'o.playerTimeFont !== undefined' 'playerTimeFont is restored from disk'
mutated_count=$(wc -l < "$TMP/mutated"); persisted_count=$(wc -l < "$TMP/persisted"); standalone_count=$(wc -l < "$TMP/standalone"); color_count=$(wc -l < "$TMP/colors")
printf 'Settings persistence field coverage: OK (%s UI fields, %s profile snapshot fields, %s standalone fields, %s color fields)\n' "$mutated_count" "$persisted_count" "$standalone_count" "$color_count"