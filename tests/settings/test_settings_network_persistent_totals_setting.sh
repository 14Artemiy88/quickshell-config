#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "Network persistent totals setting: FAIL: $*" >&2; exit 1; }
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
CONFIG="$ROOT/Config.qml"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
SUBTABS="$ROOT/js/settings/SettingsSubTabScopes.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
SECTION="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
SYSTEM_MONITOR="$ROOT/services/SystemMonitor.qml"
SCRIPT="$ROOT/scripts/system_monitor"

grep -Fq 'networkPersistTotalsAcrossReboots: false' "$DEFAULTS" || fail 'new setting must default to disabled'
grep -Fq 'property bool networkPersistTotalsAcrossReboots: SettingsDefaults.value("networkPersistTotalsAcrossReboots")' "$CONFIG" || fail 'Config must expose the persistence toggle'
grep -Fq 'networkPersistTotalsAcrossReboots: config.networkPersistTotalsAcrossReboots === true' "$PERSIST" || fail 'profile snapshot must persist the boolean setting'
grep -Fq 'p.networkPersistTotalsAcrossReboots = false' "$SCHEMA" || fail 'legacy/full profiles must default to session-only totals'
grep -Fq 'networkPersistTotalsAcrossReboots' "$SUBTABS" || fail 'Network Updates Save/Reset scope must own the setting'
grep -Fq 'networkPersistTotalsAcrossReboots' "$RESETS" || fail 'Network Reset must restore the persistence checkbox'
grep -Fq 'Config.networkPersistTotalsAcrossReboots = o.networkPersistTotalsAcrossReboots === true' "$APPLY" || fail 'settings loader must restore the persistence checkbox from profiles'
grep -Fq 'text: "Сохранять общий трафик между перезагрузками ПК"' "$SECTION" || fail 'Network settings must show an explicit opt-in checkbox'
grep -Fq 'settingsSearchId: "network-persist-totals"' "$SECTION" || fail 'checkbox must be discoverable through Settings Search'
grep -Fq 'Config.networkPersistTotalsAcrossReboots = checked' "$SECTION" || fail 'checkbox must update Config'
grep -Fq 'root.settings.save()' "$SECTION" || fail 'checkbox must save its profile override'
grep -Fq 'Config.networkPersistTotalsAcrossReboots ? "1" : "0"' "$SYSTEM_MONITOR" || fail 'SystemMonitor must pass the option to the collector'
grep -Fq 'Config.systemMonitorInterval' "$SYSTEM_MONITOR" || fail 'SystemMonitor must pass its polling interval for adaptive Networks cache TTL'
grep -Fq 'onNetworkPersistTotalsAcrossRebootsChanged() { root.syncProcess() }' "$SYSTEM_MONITOR" || fail 'toggling the option must refresh the collector'
grep -Fq 'network_stat_select_totals_file' "$SCRIPT" || fail 'collector must select session/persistent paths'
grep -Fq 'network-stat-totals-persistent-v1' "$SCRIPT" || fail 'new opt-in storage must not reuse the legacy always-persistent state file'
echo 'Network persistent totals opt-in setting, profile persistence, Save/Reset ownership and collector wiring: OK'
