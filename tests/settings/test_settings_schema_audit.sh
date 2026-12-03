#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
CORE="$ROOT/js/settings/SettingsApplyCore.js"
PLAYER="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
STATE="$ROOT/js/settings/SettingsApplyState.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"

# New snapshots must omit obsolete aliases. Legacy full snapshots remain
# readable and are converted to sparse deltas when loaded.
! grep -Fq 'playerControlIconSize: config.playerControlIconSize' "$PERSIST"
! grep -Fq 'timerFinishedImageTopMargin: config.timerFinishedImageMargin' "$PERSIST"
! grep -Fq 'timerFinishedImageBottomMargin: config.timerFinishedImageMargin' "$PERSIST"
! grep -Fq 'mopidyShowMoveButtons: config.mopidyShowMoveButtons' "$PERSIST"

# Legacy formats must remain readable, and the damaged QColor-object shape
# must be normalized instead of stringifying to "[object Object]".
grep -Fq 'String(o.weatherToken).trim()' "$CORE"
grep -Fq 'Schema.normalizeSavedColor(o.timerFinishedBackgroundColor' "$CORE"
grep -Fq 'Schema.normalizeSavedColor(o.timerFinishedTitleColor' "$CORE"
grep -Fq 'o.playerTimeFont !== undefined' "$ROOT/js/settings/SettingsApplyTimerPlayer.js"
grep -Fq 'o.timerFinishedImageTopMargin' "$CORE"
grep -Fq 'o.mopidyShowMoveButtons' "$PLAYER"
grep -Fq 'Schema.normalizeProfiles(o.profiles, sparseProfiles)' "$STATE"
grep -Fq 'delete p.playerControlIconSize' "$SCHEMA"
grep -Fq 'delete p.timerFinishedImageTopMargin' "$SCHEMA"
grep -Fq 'delete p.mopidyShowMoveButtons' "$SCHEMA"
grep -Fq 'mopidyAlbumBold: true' "$DEFAULTS"

# Test the user's settings sample when available; fixture paths can be
# overridden by tests without copying sensitive settings into the project.
source_sample="${QSW_SETTINGS_SAMPLE:-/mnt/data/settings(1).json}"
if [[ -f "$source_sample" ]]; then
    jq -e '
      .activeProfile as $active
      | .profiles[$active] as $profile
      | del(.profiles, .customThemes, .activeProfile, .profileStorageFormat) as $rootState
      | (($profile | type) == "object")
        and (if .profileStorageFormat == "sparse-v1" then
               (($profile | has("weatherToken")) | not)
               and (($profile | length) < ($rootState | length))
             else $rootState == $profile
             end)
    ' "$source_sample" >/dev/null || {
      echo 'settings schema audit: saved-settings sample violates profile invariants' >&2
      exit 1
    }
fi
printf 'settings schema audit: OK\n'
