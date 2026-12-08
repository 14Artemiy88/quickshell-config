#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home"
export XDG_CONFIG_HOME="$HOME/config"
export XDG_DATA_HOME="$HOME/share"
export XDG_STATE_HOME="$HOME/state"
export XDG_CACHE_HOME="$HOME/cache"
export XDG_RUNTIME_DIR="$TMP_ROOT/runtime"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR"
SETTINGS="$ROOT/scripts/settings"
DIR="$XDG_CONFIG_HOME/quickshell-widgets"
CFG="$DIR/settings.json"
CFG_BACKUP="$DIR/.settings.json.bak"
PROFILES="$DIR/profiles.json"
PROFILES_BACKUP="$DIR/.profiles.json.bak"
SECRETS="$DIR/secrets.json"
SECRETS_BACKUP="$DIR/.secrets.json.bak"
fail() { printf 'settings no-op write suppression test failed: %s\n' "$1" >&2; exit 1; }
file_stamp() {
    if [[ -e "$1" ]]; then stat -c '%d:%i:%s:%y' -- "$1"; else printf 'absent\n'; fi
}

initial='{"weatherToken":"stable-token","activeProfile":"Default","profiles":{"Default":{"modules":{"time":true}}},"modules":{"time":true},"geometry":{},"auditMarker":"stable"}'
"$SETTINGS" set-json-ui "$initial" "" >/dev/null
# Create a secrets backup as well, so this test catches rewrites of both the
# current secret and its recovery copy on an ordinary settings Save.
"$SETTINGS" token temporary-token >/dev/null
"$SETTINGS" token stable-token >/dev/null
snapshot="$("$SETTINGS" get)"

before_cfg="$(file_stamp "$CFG")"
before_cfg_backup="$(file_stamp "$CFG_BACKUP")"
before_profiles="$(file_stamp "$PROFILES")"
before_profiles_backup="$(file_stamp "$PROFILES_BACKUP")"
before_secrets="$(file_stamp "$SECRETS")"
before_secrets_backup="$(file_stamp "$SECRETS_BACKUP")"

# A complete UI snapshot is still sent, including unchanged profiles and token.
# It must not replace any persistent file or backup.
"$SETTINGS" set-json-ui "$snapshot" stable-token >/dev/null
[[ "$(file_stamp "$CFG")" == "$before_cfg" ]] || fail 'no-op UI snapshot rewrote settings.json'
[[ "$(file_stamp "$CFG_BACKUP")" == "$before_cfg_backup" ]] || fail 'no-op UI snapshot rewrote settings backup'
[[ "$(file_stamp "$PROFILES")" == "$before_profiles" ]] || fail 'no-op UI snapshot rewrote profiles.json'
[[ "$(file_stamp "$PROFILES_BACKUP")" == "$before_profiles_backup" ]] || fail 'no-op UI snapshot rewrote profiles backup'
[[ "$(file_stamp "$SECRETS")" == "$before_secrets" ]] || fail 'no-op UI snapshot rewrote secrets.json'
[[ "$(file_stamp "$SECRETS_BACKUP")" == "$before_secrets_backup" ]] || fail 'no-op UI snapshot rewrote secrets backup'

# A real settings edit updates the settings pair but leaves unrelated profile
# and secret files untouched.
changed_settings="$(jq -c '.auditMarker = "changed"' <<< "$snapshot")"
"$SETTINGS" set-json-ui "$changed_settings" stable-token >/dev/null
[[ "$(jq -r '.auditMarker' "$CFG")" == changed ]] || fail 'real settings edit was not committed'
[[ "$(file_stamp "$PROFILES")" == "$before_profiles" ]] || fail 'settings-only edit rewrote profiles.json'
[[ "$(file_stamp "$PROFILES_BACKUP")" == "$before_profiles_backup" ]] || fail 'settings-only edit rewrote profiles backup'
[[ "$(file_stamp "$SECRETS")" == "$before_secrets" ]] || fail 'settings-only edit rewrote secrets.json'
[[ "$(file_stamp "$SECRETS_BACKUP")" == "$before_secrets_backup" ]] || fail 'settings-only edit rewrote secrets backup'

# A token-only edit updates only the secret pair; the settings pair remains
# byte-for-byte and inode stable.
after_cfg="$(file_stamp "$CFG")"
after_cfg_backup="$(file_stamp "$CFG_BACKUP")"
changed_token="$(jq -c '.weatherToken = "new-token"' <<< "$changed_settings")"
"$SETTINGS" set-json-ui "$changed_token" stable-token >/dev/null
[[ "$(jq -r '.weatherToken' "$SECRETS")" == new-token ]] || fail 'real token edit was not committed'
[[ "$(file_stamp "$CFG")" == "$after_cfg" ]] || fail 'token-only edit rewrote settings.json'
[[ "$(file_stamp "$CFG_BACKUP")" == "$after_cfg_backup" ]] || fail 'token-only edit rewrote settings backup'
[[ "$(file_stamp "$PROFILES")" == "$before_profiles" ]] || fail 'token-only edit rewrote profiles.json'
[[ "$(file_stamp "$PROFILES_BACKUP")" == "$before_profiles_backup" ]] || fail 'token-only edit rewrote profiles backup'

printf 'Settings no-op write suppression: OK\n'
