#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FIELD="$ROOT/components/settings/primitives/SettingsColorField.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
  'property bool userEdited: false' \
  'onTextEdited: userEdited = true' \
  'field.text = String(root.value)' \
  'if (!userEdited)' \
  'root.commit(text)' \
  'userEdited = false' \
  'var hexValue = v.charAt(0) === "#" ? v.slice(1) : v' \
  'return "#" + hexValue'; do
  qsw_assert_contains "$FIELD" "$needle" "color field edit/restore contract: $needle"
done
qsw_assert_section_contains "$FIELD" 'onEditingFinished: {' $'\n            }' 'if (!userEdited)' 'editingFinished must guard no-edit commits'
qsw_assert_section_contains "$FIELD" 'onEditingFinished: {' $'\n            }' 'field.text = String(root.value)' 'no-edit focus exit restores model value'
echo 'Color field focus/reset regression guard: OK'
