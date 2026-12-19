#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SECTION="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"

# New values have defaults, are persisted/restored, and participate in launcher profile reset.
for key in launcherTabLabels launcherTabIcons; do
  grep -Fq "$key" "$CONFIG"
  grep -Fq "$key" "$DEFAULTS"
  grep -Fq "$key" "$PERSIST"
  grep -Fq "$key" "$APPLY"
  grep -Fq "$key" "$RESETS"
  grep -Fq "$key" "$SECTION"
done
grep -Fq 'Config.launcherTabLabels = validLauncherLabels' "$APPLY"
grep -Fq 'Config.launcherTabIcons = validLauncherIcons' "$APPLY"
grep -Fq 'var sourceLauncherLabels = o.launcherTabLabels instanceof Array ? o.launcherTabLabels : defaultLauncherTabLabels' "$APPLY"
grep -Fq 'var sourceLauncherIcons = o.launcherTabIcons instanceof Array ? o.launcherTabIcons : defaultLauncherTabIcons' "$APPLY"
grep -Fq 'root.settings.save()' "$SECTION"
grep -Fq 'heading: "Настройка вкладок"' "$SECTION"
grep -Fq 'root.setTabLabel(launcherTabRow.modelData.id, text)' "$SECTION"
grep -Fq 'root.setTabIcon(launcherTabRow.modelData.id, text)' "$SECTION"
grep -Fq 'text: modelData.icon' "$LAUNCHER"
grep -Fq 'SettingsPrimitives.SettingsToolTip {' "$LAUNCHER"
grep -Fq 'text: modelData.label' "$LAUNCHER"
grep -Fq 'return tabs[i].label' "$LAUNCHER"
grep -Fq 'var labels = Config.launcherTabLabels instanceof Array' "$LAUNCHER"
grep -Fq 'var icons = Config.launcherTabIcons instanceof Array' "$LAUNCHER"
for key in launcherTabOrder launcherTabVisible launcherTabLabels launcherTabIcons; do grep -Fq "\"$key\"" "$RESETS"; done
grep -Fq '"launcherTabLabels", "launcherTabIcons"' "$RESETS"
grep -Fq 'if (profile[legacyKey] === undefined && defaults[legacyKey] !== undefined)' "$RESETS"

# Launcher is a standalone interface, not a built-in module. Its tab icons stay
# on the established lightweight glyph customization and must not adopt the
# module-only six-parameter SettingsIconStyleEditor contract.
for file in "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$RESETS" "$SECTION" "$LAUNCHER" "$ROOT/components/settings/SettingsNavigationController.qml"; do
  ! grep -Fq 'launcherTabIconStyles' "$file" || { printf 'Launcher icon-style primitive leaked into %s\n' "$file" >&2; exit 1; }
  ! grep -Fq 'LauncherTabIconStyles' "$file" || { printf 'Launcher icon-style helper leaked into %s\n' "$file" >&2; exit 1; }
done
! grep -Fq 'SettingsIconStyleEditor {' "$SECTION"
grep -Fq 'id: launcherTabIconField' "$SECTION"

# Player keeps the seven original settings subtabs; this task is specifically for the launcher.
! grep -Fq 'playerSettingsTabLabels' "$CONFIG"
! grep -Fq 'playerSettingsTabIcons' "$CONFIG"
grep -Fq '{ id: "player", saveScope: "player", subTabs: ["Общее", "Тишина", "Оставшееся время", "Метаданные", "Иконки", "Прогресс", "Обложка и фон", "Анимация"] }' "$REGISTRY"
! grep -Fq 'playerSettingsTabLabel' "$WIDGET"

source "$ROOT/tests/lib/assertions.sh"
for key in launcherTabLabels launcherTabIcons; do
  grep -Fq "property var $key: SettingsDefaults.value(\"$key\")" "$CONFIG"
  count="$(awk -v key="$key" '
    index($0, key ":") {
      open = index($0, "[")
      closing = index($0, "]")
      if (!open || !closing || closing < open) { print 0; found = 1; exit }
      text = substr($0, open + 1, closing - open - 1)
      quote_count = gsub(/"/, "", text)
      print int(quote_count / 2)
      found = 1
      exit
    }
    END { if (!found) print 0 }
  ' "$DEFAULTS")"
  [[ "$count" == 10 ]] || { printf '%s: %s should have ten entries, got %s\n' "$DEFAULTS" "$key" "$count" >&2; exit 1; }
done

printf 'Launcher tab label/icon defaults and persistence wiring: OK\n'
printf 'launcher tab label/icon customization and Player rollback: OK\n'
