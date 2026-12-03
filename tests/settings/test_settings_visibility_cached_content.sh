#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
SHELL_QML="$ROOT/shell.qml"
for needle in 'property bool cacheContent: false' 'layer.enabled: root.cacheContent' 'layer.smooth: root.cacheContent'; do
  qsw_assert_contains "$QML" "$needle" "AnimatedVisibility content cache: $needle"
done
qsw_assert_section_contains "$SHELL_QML" 'id: settingsVisibility' 'SettingsWidget {' 'cacheContent: true' 'Settings panel caches content'
qsw_assert_section_contains "$SHELL_QML" 'id: settingsVisibility' 'SettingsWidget {' 'animationStyle: Config.animationSettingsVisibilityStyle' 'Settings panel cache is paired with slide animation'
prefix="$(mktemp)"
trap 'rm -f "$prefix"' EXIT
sed '/id: settingsVisibility/,$d' "$SHELL_QML" > "$prefix"
qsw_assert_not_contains "$prefix" 'cacheContent: true' 'other panels before Settings do not opt into content caching'
printf 'Settings panel uses cached content during slide transitions only: OK\n'
