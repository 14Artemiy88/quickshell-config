#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
RESETS="$ROOT/js/settings/SettingsResets.js"

qsw_assert_contains "$CONFIG" 'import "js/settings/SettingsDefaults.js" as SettingsDefaults' \
    'Config imports the canonical defaults table'
qsw_assert_contains "$DEFAULTS" 'var defaultConfig = ({' \
    'SettingsDefaults owns the complete configuration table'
qsw_assert_contains "$DEFAULTS" 'function value(key)' \
    'Config reads defaults through the shared accessor'
qsw_assert_contains "$DEFAULTS" 'Object.prototype.hasOwnProperty.call(defaultConfig, key)' \
    'unknown keys do not silently inherit an unrelated default'
qsw_assert_contains "$DEFAULTS" 'JSON.parse(JSON.stringify(source))' \
    'arrays and maps are copied instead of shared with the defaults table'
qsw_assert_contains "$RESETS" 'config[name] = cloneResetScopeValue(owner.defaultConfig[name])' \
    'scoped reset clones defaults before assigning mutable values'
qsw_assert_contains "$RESETS" 'config.hotkeyBindings = cloneResetScopeValue(defaults.hotkeyBindings || ({}))' \
    'hotkey reset does not expose the canonical default object to mutation'

config_keys="$(mktemp)"
default_keys="$(mktemp)"
trap 'rm -f "$config_keys" "$default_keys"' EXIT

awk '
    /^    property [A-Za-z_][A-Za-z0-9_]* [A-Za-z_][A-Za-z0-9_]*:/ {
        name=$3
        sub(/:$/, "", name)
        # These six properties are transient surface telemetry, not persisted settings.
        if (name ~ /^(volume|player|notificationsDnd)OsdSurface(Active|Height)$/) next
        total++
        if ($0 !~ /: SettingsDefaults\.value\("[A-Za-z_][A-Za-z0-9_]*"\)[[:space:]]*(\/\/.*)?$/) {
            print "Config property still has a local default: " $0 > "/dev/stderr"
            failed=1
        }
        print name
    }
    END { if (failed) exit 1; if (total == 0) exit 1 }
' "$CONFIG" | sort -u > "$config_keys"

awk '
    /^var defaultConfig = \(/ { inside=1; next }
    inside && /^\}\)/ { inside=0; exit }
    inside && /^    [A-Za-z_][A-Za-z0-9_]*:/ {
        line=$0
        sub(/^    /, "", line)
        sub(/:.*/, "", line)
        print line
    }
' "$DEFAULTS" | sort -u > "$default_keys"

config_count="$(wc -l < "$config_keys" | tr -d ' ')"
default_count="$(wc -l < "$default_keys" | tr -d ' ')"
[[ "$config_count" -gt 0 ]] || { echo "Config property inventory is empty" >&2; exit 1; }
[[ "$default_count" -eq "$config_count" ]] || { echo "Config has $config_count keys but defaults table has $default_count" >&2; exit 1; }
if ! diff -u "$config_keys" "$default_keys"; then
    echo 'Config and SettingsDefaults key inventories differ' >&2
    exit 1
fi

# Representative defaults spanning UI, animation, Timer, audio and monitoring.
for token in \
    'settingsPadding: 10' \
    'cavaBars: 75' \
    'cavaBarColor: ""' \
    'cavaBarOutlineColor: "#ffffff"' \
    'cavaBarOutlineWidth: 0' \
    'systemMonitorInterval: 2000' \
    'timerCommentGap: 18' \
    'volumeMainRowHeight: 32' \
    'timerFinishedNotificationMode: "popup"' \
    'notificationsShowAppName: true' \
    'launcherProjects: LauncherProjects.defaults()'; do
    qsw_assert_contains "$DEFAULTS" "$token" "canonical default exists: $token"
done

echo "Config defaults single source: $config_count properties use $default_count canonical defaults: OK"
