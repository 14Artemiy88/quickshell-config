#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
qml="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
script="$ROOT/scripts/copy_text"
registry="$ROOT/js/settings/SettingsPageRegistry.js"
storage_paths="$ROOT/scripts/storage_paths"

qsw_assert_contains "$registry" '{ id: "general", saveScope: "", subTabs: ["Профили", "Хранилища"] }' 'storage paths have a separate General subtab'
qsw_assert_contains "$qml" 'visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 1' 'storage paths are not shown in the General interface subtab'
for title in 'Настройки и профили' 'Календарь' 'Данные модулей и кэши' 'Временные данные'; do
    qsw_assert_contains "$qml" "title: \"$title\"" 'storage paths are grouped into framed sections'
done
qsw_assert_contains "$qml" 'root.storagePathEntries.filter(function(entry)' 'path groups filter entries by stable IDs'
qsw_assert_contains "$qml" 'storagePathsGroup.groupEntryIds.indexOf(entry.id)' 'path groups select entries by their stable IDs'
qsw_assert_contains "$qml" 'scripts/storage_paths' 'paths are loaded from the canonical resolver script'
qsw_assert_contains "$qml" $'text: modelData.path\n                        readOnly: true\n                        selectByMouse: true' 'path entries use a read-only selectable TextArea'
qsw_assert_contains "$qml" 'wrapMode: TextArea.WrapAnywhere' 'path TextArea supports arbitrary wrapping'
qsw_assert_contains "$qml" 'background: null' 'path TextArea has no extra background'
qsw_assert_contains "$qml" 'root.copyStoragePath(modelData.path)' 'copy button uses the exact path'
qsw_assert_contains "$qml" 'Quickshell.execDetached([Quickshell.shellDir + "/scripts/copy_text", String(path || "")])' 'copy script is invoked without shell interpolation'
qsw_assert_contains "$storage_paths" 'editable:true' 'storage resolver marks editable paths explicitly'
for item in 'settings.json' 'profiles.json' 'calendar-notes.json' 'calendar-marks.json'; do
    qsw_assert_contains "$storage_paths" "$item" 'only supported JSON storage paths are editable'
done
qsw_assert_contains "$qml" '"set"' 'path editor delegates to the safe migration command'
qsw_assert_contains "$qml" 'requestStoragePathMove(modelData.id, storagePathTargetField.text)' 'path editor submits a stable path ID and target'
qsw_assert_contains "$qml" 'text: "Применить"' 'path action covers both moving and reconnecting an existing file'
qsw_assert_contains "$qml" 'root.clearStoragePathDraft(completedId)' 'successful path edit clears its draft'
qsw_assert_contains "$qml" 'text: root.storagePathDrafts[modelData.id] || ""' 'failed path edit retains its draft'
qsw_assert_contains "$qml" 'существующий корректный JSON-файл' 'path editor explains existing JSON adoption'
qsw_assert_contains "$qml" 'не перезаписывается' 'path editor explains that adopting an existing file never overwrites it'
qsw_assert_contains "$qml" 'modelData.id === "calendarNotes" || modelData.id === "calendarMarks"' 'existing-file adoption is offered only for calendar stores'
qsw_assert_contains "$storage_paths" 'Существующий JSON-файл подключён без перезаписи' 'storage path command confirms safe existing-file adoption'
qsw_assert_contains "$qml" 'рекомендуется перезапустить Quickshell' 'path editor explains restart behavior'
qsw_assert_contains "$qml" 'storagePathApplyMessage' 'path changes expose operation status'
qsw_assert_contains "$qml" 'storagePathApplyError' 'path changes expose operation errors'
qsw_assert_contains "$storage_paths" 'Можно редактировать вручную' 'profile path is described as independently editable'
for utility in 'wl-copy' 'xclip' 'xsel'; do
    qsw_assert_contains "$script" "$utility" 'clipboard fallback supports common Linux utilities'
done

# Parse the entryIds lists with POSIX awk and require every expected ID exactly once.
awk '
    BEGIN {
        n = split("settings profiles settingsBackup calendarNotes calendarMarks configDir dataDir stateDir cacheDir weatherCache mopidyCovers launcherHistory timerRuntimeDir", ids, " ")
        for (i = 1; i <= n; i++) expected[ids[i]] = 1
    }
    /entryIds: \[/ {
        line = $0
        sub(/^.*entryIds: \[/, "", line)
        sub(/\].*$/, "", line)
        count = split(line, parts, ",")
        for (i = 1; i <= count; i++) {
            id = parts[i]
            gsub(/[[:space:]\"]/, "", id)
            if (id != "") { actual[id]++; total++ }
        }
    }
    END {
        if (total != n) exit 1
        for (id in expected) if (actual[id] != 1) exit 1
        for (id in actual) if (expected[id] != 1) exit 1
    }
' "$qml" || { printf 'FAIL: every resolved storage path must belong to exactly one framed group\n' >&2; exit 1; }
qsw_assert_contains "$qml" 'showFrame: true' 'storage groups are framed'
qsw_assert_contains "$qml" 'heading: modelData.title' 'storage groups use explicit headings'
qsw_assert_not_contains "$qml" 'heading: "Пути хранения данных"' 'legacy single storage frame is removed'

# Clipboard payload is passed as an argument, not interpolated into a command string.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"
cat > "$TMP/bin/wl-copy" <<'CLIP'
#!/usr/bin/env bash
cat > "$CLIPBOARD_CAPTURE"
CLIP
chmod +x "$TMP/bin/wl-copy"
export PATH="$TMP/bin:$PATH" CLIPBOARD_CAPTURE="$TMP/captured"
value="$TMP/a path with spaces/and ; symbols"
"$ROOT/scripts/copy_text" "$value"
[[ "$(cat "$CLIPBOARD_CAPTURE")" == "$value" ]]
printf 'settings general storage paths UI: OK\nstorage path clipboard helper: OK\n'
