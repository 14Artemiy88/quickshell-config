#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

SETTINGS="$ROOT/Settings.qml"
SYSTEM_MONITOR="$ROOT/services/SystemMonitor.qml"
WEATHER="$ROOT/services/Weather.qml"
CAVA="$ROOT/components/Cava.qml"

qsw_assert_contains "$SETTINGS" 'property bool applying: false' 'Settings exposes an initially inactive apply transaction'
qsw_assert_section_contains "$SETTINGS" 'function applyObject(o)' 'function setModuleBlurEnabled' 'var wasApplying = root.applying' 'Settings apply preserves nested transaction state'
qsw_assert_section_before "$SETTINGS" 'function applyObject(o)' 'function setModuleBlurEnabled' 'root.applying = true' 'SettingsApply.applyObject(root, Config, o' 'services are suspended before snapshot properties change'
qsw_assert_section_contains "$SETTINGS" 'function applyObject(o)' 'function setModuleBlurEnabled' 'finally {' 'Settings transaction always closes in finally'
qsw_assert_section_contains "$SETTINGS" 'function applyObject(o)' 'function setModuleBlurEnabled' 'if (!wasApplying) root.applying = false' 'nested apply does not close its outer transaction'

qsw_assert_contains "$SYSTEM_MONITOR" 'Settings.loaded && !Settings.applying && (Settings.topAppsCpu' 'System Monitor stays disabled while a settings snapshot is being applied'
qsw_assert_contains "$SYSTEM_MONITOR" 'function onApplyingChanged() { root.syncProcess() }' 'System Monitor reconciles exactly at the transaction boundary'

qsw_assert_contains "$CAVA" 'if (Settings.applying)' 'CAVA defers process restarts during an apply transaction'
qsw_assert_contains "$CAVA" 'function onApplyingChanged() {' 'CAVA reconciles when the apply transaction ends'
qsw_assert_contains "$CAVA" 'root.scheduleCavaRestart()' 'CAVA coalesces pending profile changes into one restart'

qsw_assert_section_contains "$WEATHER" 'function refreshNow(forceApi)' 'function refreshHourly(forceApi)' 'Settings.loaded && !Settings.applying && Settings.weatherNow' 'current-weather requests wait for a complete apply'
qsw_assert_section_contains "$WEATHER" 'function refreshHourly(forceApi)' 'function refreshDaily(forceApi)' 'Settings.loaded && !Settings.applying && Settings.weatherHourly' 'hourly requests wait for a complete apply'
qsw_assert_section_contains "$WEATHER" 'function refreshDaily(forceApi)' 'function finishFeed(feed, proc, text)' 'Settings.loaded && !Settings.applying && Settings.weatherDaily' 'daily requests wait for a complete apply'
qsw_assert_contains "$WEATHER" 'return token.length > 0 && persistedToken === token' 'Gismeteo requests wait until the selected token is committed to storage'
qsw_assert_contains "$WEATHER" 'property string requestSignatureAtStart: ""' 'weather processes capture the selected provider and credentials used by each request'
qsw_assert_contains "$WEATHER" 'function onPersistedWeatherTokenChanged()' 'weather refreshes only after a new token is committed'
qsw_assert_contains "$WEATHER" 'pendingApplySyncAll = true' 'a Weather Loader created midway through application waits for the transaction to finish'
qsw_assert_contains "$WEATHER" 'function finishSettingsApply()' 'Weather has one transaction reconciliation point'
qsw_assert_contains "$WEATHER" 'if (!feedEnabled || requestSignature !== providerSignature() || !weatherProviderReady())' 'responses from disabled feeds or superseded provider settings are discarded without retry'
qsw_assert_contains "$WEATHER" 'data fetched with an old token or schedule retries for a disabled' 'discarded weather responses cannot repopulate disabled feeds'
qsw_assert_contains "$WEATHER" 'function onApplyingChanged()' 'Weather listens for completion of the settings transaction'
qsw_assert_contains "$WEATHER" 'root.finishSettingsApply()' 'Weather reconciles after the complete snapshot is applied'
qsw_assert_contains "$WEATHER" 'if (!Settings.loaded || Settings.applying || manualRefreshCoolingDown)' 'manual weather refresh cannot bypass the transaction boundary'

printf 'Settings apply transaction and service startup gating: PASS\n'
