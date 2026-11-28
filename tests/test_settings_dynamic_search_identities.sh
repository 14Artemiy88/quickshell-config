#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECTS="$ROOT/js/settings/SettingsLauncherProjects.js"
LAUNCHER="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
TIMERS="$ROOT/components/settings/sections/SettingsTimersSection.qml"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
PLAYER="$ROOT/components/settings/sections/SettingsPlayerSection.qml"

fail() { printf 'Settings dynamic search identities: %s\n' "$1" >&2; exit 1; }
expect() {
    local file="$1" needle="$2" description="$3"
    grep -Fq -- "$needle" "$file" || fail "$description"
}

# Repeater-backed settings use model identity, never a display index.
for needle in \
    'settingsSearchId: "storage-path." + String(modelData.id)' \
    'settingsSearchId: "launcher.builtin-tab." + String(modelData.id)' \
    'settingsSearchId: "launcher.builtin-tool." + String(modelData.id)' \
    'settingsSearchId: "launcher.tab." + String(launcherTabRow.modelData.id)' \
    'settingsSearchId: "launcher.project." + String(projectSettingsCard.modelData.id)' \
    'settingsSearchId: "launcher.custom-action." + String(customActionCard.modelData.id)' \
    'settingsSearchId: "launcher.application." + String(modelData.id)' ; do
    if ! grep -Fq -- "$needle" "$GENERAL" "$LAUNCHER"; then
        fail "dynamic model ID contract missing: $needle"
    fi
done
expect "$PLAYER" 'settingsSearchId: "player.backend." + String(model.backendId)' "player backend ID is not based on backendId"
expect "$TIMERS" 'settingsSearchId: "timers.preset." + String(presetIndex + 1)' "timer preset slot does not have a semantic ID"
expect "$TIMERS" 'settingsSearchId: "timers.icon." + String(modelData) + ".enabled"' "timer/alarm icon ID is not based on its semantic key"
expect "$TIMERS" 'settingsSearchId: "timers.options-icon." + String(modelData) + ".enabled"' "timer option icon ID is not based on its semantic key"
expect "$WINDOW" 'settingsSearchId: "settings-window.geometry."' "settings-window geometry fields lack semantic IDs"
expect "$WINDOW" 'settingsSearchId: "settings-navigation.page-label." + String(modelData.id)' "page label field does not use stable page ID"

[[ "$(grep -c 'settingsSearchId: "launcher.project."' "$LAUNCHER")" -eq 4 ]] || fail "all four project fields must have their own stable IDs"
[[ "$(grep -c 'settingsSearchId: "launcher.custom-action."' "$LAUNCHER")" -eq 5 ]] || fail "all five custom-action controls must have stable IDs"

node - "$PROJECTS" <<'JS'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\.pragma library\s*/, '');
const api = vm.runInThisContext(source + '\n({ normalize, update, add, remove, moveTo })');

// Old profiles without IDs get deterministic IDs once, then keep them through edits/reordering.
const legacy = api.normalize([
  { name: 'One', path: '/one', ide: 'code' },
  { name: 'Two', path: '/two', ide: 'nvim' }
]);
assert.deepStrictEqual(legacy.map(item => item.id), ['project-1', 'project-2']);
const moved = api.moveTo(legacy, 0, 1);
assert.deepStrictEqual(moved.map(item => item.id), ['project-2', 'project-1'], 'reorder preserves project identity');
const renamed = api.update(moved, 1, 'name', 'Renamed');
assert.strictEqual(renamed[1].id, 'project-1', 'editing the name preserves project identity');
assert.strictEqual(renamed[1].name, 'Renamed');
const persisted = api.normalize(JSON.parse(JSON.stringify(renamed)));
assert.deepStrictEqual(persisted.map(item => item.id), ['project-2', 'project-1'], 'serialized project IDs survive profile/settings round-trip');
const added = api.add(persisted);
assert.strictEqual(new Set(added.map(item => item.id)).size, added.length, 'adding a project keeps IDs unique');
assert.deepStrictEqual(added.slice(0, 2).map(item => item.id), ['project-2', 'project-1'], 'adding does not rewrite existing IDs');
const removed = api.remove(added, 0);
assert.strictEqual(removed[0].id, 'project-1', 'removing a neighbour does not rewrite remaining IDs');
const duplicates = api.normalize([{ id: 'same', name: 'A' }, { id: 'same', name: 'B' }]);
assert.deepStrictEqual(duplicates.map(item => item.id), ['same', 'same-2'], 'legacy duplicate IDs are made unique');
const hostile = api.normalize([{ id: '__proto__' }, { id: 'constructor' }]);
assert.deepStrictEqual(hostile.map(item => item.id), ['__proto__', 'constructor'], 'prototype-named IDs remain valid values');
JS

printf 'Settings dynamic search identities and Launcher project ID migration: OK\n'
