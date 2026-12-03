#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/launcher/Launcher.qml"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_section_contains "$FILE" 'id: appIconImage' 'id: projectFolderFallback' 'Quickshell.iconPath(String(appDelegate.entry.icon), true)' 'missing theme icon lookup is checked'
for needle in \
 'appDelegate.itemData.kind === "app"' \
 'String(source).length > 0' \
 'visible: !appIconImage.visible' \
 'text: "󰀻"' \
 'id: projectFolderFallback' \
 'height: 22' \
 'appDelegate.itemData && appDelegate.itemData.project && appDelegate.itemData.project.icon' \
 'id: runCommandFallback' \
 'text: ">_"'; do
 qsw_assert_contains "$FILE" "$needle" "Launcher fallback icon: $needle"
done
qsw_assert_not_contains "$FILE" 'Quickshell.iconPath(String(appDelegate.entry.icon))' 'unchecked iconPath must not produce missing texture'
qsw_assert_not_contains "$FILE" 'image://icon/' 'old icon provider URL must remain absent'
echo 'Launcher missing-icon fallback: OK'
