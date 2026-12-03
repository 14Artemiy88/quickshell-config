#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNTIME="$ROOT/components/notifications/Notifications.qml"; MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"; SETTINGS="$ROOT/components/settings/sections/SettingsInterfaceSection.qml"
for fragment in 'readonly property int notificationFrameBorderWidth: Settings.moduleFrames.notifications !== false && Config.cardBordersEnabled' '? Math.max(1, Math.round(Config.frameBorderWidth * notificationUiScale)) : 0' 'checked: settings.moduleFrames[moduleRow.moduleName] !== false' 'values[moduleRow.moduleName] = checked' 'settings.moduleFrames = values' 'checked: Config.cardBordersEnabled' 'Config.cardBordersEnabled = checked' 'Settings.moduleBackgrounds.notifications !== false ? Config.notificationsBackgroundColor : Config.transparent' 'Settings.moduleBlurEnabled.notifications === true'; do
  found=0
  for file in "$RUNTIME" "$MODULES" "$SETTINGS"; do if grep -Fq "$fragment" "$file"; then found=1; break; fi; done
  [[ $found -eq 1 ]] || { printf 'FAIL: missing notification module frame contract: %s\n' "$fragment" >&2; exit 1; }
done
qsw_assert_count "$RUNTIME" 'border.width: root.notificationFrameBorderWidth' 2 'live cards and smart-edit preview share frame width'
printf 'Notifications per-module/global frame toggles and independent background/blur: OK\n'
