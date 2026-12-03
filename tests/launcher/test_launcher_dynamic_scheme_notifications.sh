#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
L="$ROOT/components/launcher/Launcher.qml"; D="$ROOT/js/launcher/LauncherDynamicScheme.js"
for file in "$L" "$D"; do qsw_assert_not_contains "$file" 'dynamicSchemeProcessing'; done
qsw_assert_contains "$D" $'if (busy)\n        return []'
qsw_assert_contains "$L" $'if (root.dynamicSchemeBusy)\n                return []'
qsw_assert_section_contains "$L" 'id: dynamicSchemeProgressNotificationProcess' 'id: dynamicSchemeSuccessNotificationProcess' '"--print-id"'
qsw_assert_section_contains "$L" 'id: dynamicSchemeProgressNotificationProcess' 'id: dynamicSchemeSuccessNotificationProcess' '"Создаётся цветовая схема…"'
qsw_assert_section_contains "$L" 'id: dynamicSchemeSuccessNotificationProcess' '// Failures replace the in-progress toast' '"--replace-id=" + String(root.dynamicSchemeProgressNotificationId)'
qsw_assert_section_contains "$L" 'id: dynamicSchemeSuccessNotificationProcess' '// Failures replace the in-progress toast' '"Цветовая схема создана"'
qsw_assert_section_contains "$L" '// Failures replace the in-progress toast' 'id: dynamicSchemeCopyErrorProcess' '"--replace-id=" + String(root.dynamicSchemeProgressNotificationId)'
qsw_assert_section_contains "$L" '// Failures replace the in-progress toast' 'id: dynamicSchemeCopyErrorProcess' '--action=copy-error=Копировать ошибку'
for token in 'root.dynamicSchemeNotificationCopyPayload = root.dynamicSchemeNotificationBody' 'function finishDynamicSchemeProgressNotificationWhenReady()' 'function finishPendingDynamicSchemeNotificationUpdate()' 'root.queueDynamicSchemeNotificationUpdate("success")' 'root.queueDynamicSchemeNotificationUpdate("error")' 'dynamicSchemeNotificationPendingUpdate'; do qsw_assert_contains "$L" "$token"; done
qsw_assert_section_contains "$L" 'id: dynamicSchemeCopyErrorProcess' 'Connections {' 'root.dynamicSchemeNotificationCopyPayload'
qsw_assert_section_contains "$L" 'function finishDynamicScheme(exitCode)' 'function setWallpaperScope' 'root.hideLauncher()'
echo 'Launcher dynamic scheme notification lifecycle: OK'
