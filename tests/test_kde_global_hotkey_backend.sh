#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const root = process.argv[2];
const source = fs.readFileSync(path.join(root, 'js/hotkeys/HotkeyRegistry.js'), 'utf8').replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(source + '\nthis.api = { normalizeSequence, sequenceFromKeyEvent, qtCombinedKeyCode, isModifierOnlySequence, normalizeModifierSequence };', context);
const api = context.api;
assert.strictEqual(api.qtCombinedKeyCode('Meta+Z'), 0x1000005A);
assert.strictEqual(api.qtCombinedKeyCode('Meta+Space'), 0x10000020);
assert.strictEqual(api.qtCombinedKeyCode('Alt+Meta+Z'), 0x1800005A);
assert.strictEqual(api.qtCombinedKeyCode('Ctrl+Alt+Shift+Meta+K'), 0x1e00004b);
assert.strictEqual(api.qtCombinedKeyCode('Meta+Alt'), 0x18000000);
assert.strictEqual(api.qtCombinedKeyCode('Ctrl+Meta'), 0x14000000);
assert.strictEqual(api.isModifierOnlySequence('Ctrl+Meta'), true);
assert.strictEqual(api.isModifierOnlySequence('Meta+Z'), false);

const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
const section = fs.readFileSync(path.join(root, 'components/settings/sections/SettingsHotkeysSection.qml'), 'utf8');
const settings = fs.readFileSync(path.join(root, 'components/settings/SettingsWidget.qml'), 'utf8');
const signalParser = fs.readFileSync(path.join(root, 'js/hotkeys/KdeSignalParser.js'), 'utf8').replace(/^\.pragma library\s*$/gm, '');
assert(manager.includes('Quickshell.env("XDG_CURRENT_DESKTOP")') && manager.includes('indexOf("KDE")'), 'KDE session detection must use the session desktop');
assert(manager.includes('dbus-monitor') && manager.includes('KdeSignalParser.js') && manager.includes("path='/component/quickshell_widgets'"), 'KGlobalAccel component signals must be monitored on the registered component path');
assert(manager.includes('activateKdeAction(result.actionId)') && manager.includes('toggle_launcher') && manager.includes('open_dashboard') && manager.includes('toggle_dnd'), 'global signal action IDs must dispatch to shell actions');
assert(manager.includes('kdeBindingsSuspended') && manager.includes('"suspend"'), 'global registrations must be suspended while recording a key');
assert(manager.includes('onHotkeyBindingsChanged') && manager.includes('syncKdeGlobalBindings'), 'profile binding changes must re-register KDE shortcuts');
assert(manager.includes('Quickshell.execDetached') && manager.includes('"suspend"'), 'registered KDE actions must be marked inactive when the manager is destroyed');
assert(settings.includes('property string hotkeyBackendStatus'), 'Settings must expose KDE backend status');
assert(section.includes('root.host.hotkeyBackendStatus') && section.includes('KRunner/Plasma Search') && section.includes('В KDE четыре действия оболочки'), 'Settings must explain global conflicts and the Meta+Space system binding');
assert(section.includes('Keys.onReleased') && section.includes('normalizeModifierSequence')
    && section.includes('Meta+Alt / Ctrl+Meta'), 'modifier-only chords are captured on modifier release');
const parserContext = {};
vm.runInNewContext(signalParser + '\nthis.api = { initialState, consumeLine };', parserContext);
const parser = parserContext.api;
let state = parser.initialState();
let result = parser.consumeLine(state, 'signal time=1 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=pressed', 'quickshell_widgets');
state = result.state;
assert.strictEqual(result.actionId, '', 'new KDE signal header only starts parsing');
result = parser.consumeLine(state, '   string "open_dashboard"', 'quickshell_widgets');
assert.strictEqual(result.actionId, 'open_dashboard');
state = result.state;
result = parser.consumeLine(state, 'signal time=2 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=globalShortcutPressed', 'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "quickshell_widgets"', 'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "open_dashboard"', 'quickshell_widgets');
assert.strictEqual(result.actionId, '', 'legacy companion signal must not dispatch the same event twice');
assert.strictEqual(result.skippedLegacy, true);
state = parser.initialState();
result = parser.consumeLine(state, 'signal time=3 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=globalShortcutPressed', 'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "quickshell_widgets"', 'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "open_settings"', 'quickshell_widgets');
assert.strictEqual(result.actionId, 'open_settings', 'legacy-only KDE event must remain supported');
let dndState = parser.initialState();
let dndResult = parser.consumeLine(dndState, 'signal time=3 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=pressed', 'quickshell_widgets');
dndState = dndResult.state;
dndResult = parser.consumeLine(dndState, ' string "toggle_dnd"', 'quickshell_widgets');
assert.strictEqual(dndResult.actionId, 'toggle_dnd', 'DND global action is parsed through the same signal path');
assert(parser.consumeLine(parser.initialState(), 'signal path=/component/other; member=pressed', 'quickshell_widgets').actionId === '');
console.log('KDE global hotkey QML integration and key encoding: PASS');
NODE

cat > "$TMP/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$BUSCTL_LOG"
case " $* " in
  *" getComponent "*) printf 'o "/component/quickshell_widgets"\n' ;;
  *" setShortcutKeys "*)
    if [[ "${MOCK_CONFLICT:-0}" == "1" ]]; then
      printf 'a(ai) 0\n'
    else
      code="${@: -2:1}"
      if [[ "$code" == "6" ]]; then code=0; fi
      if [[ "$code" == "0" ]]; then printf 'a(ai) 0\n'; else printf 'a(ai) 1 1 %s\n' "$code"; fi
    fi
    ;;
  *) : ;;
esac
MOCK
chmod +x "$TMP/busctl"
export BUSCTL="$TMP/busctl"
export BUSCTL_LOG="$TMP/busctl.log"

output="$(bash "$ROOT/scripts/kde_global_hotkeys.sh" register 268435546 268435488 0 0)"
grep -Fq 'REQUEST|0' <<< "$output"
grep -Fq 'RESULT|toggle_launcher|OK|268435546' <<< "$output"
grep -Fq 'RESULT|open_dashboard|OK|268435488' <<< "$output"
grep -Fq 'RESULT|open_settings|DISABLED|0' <<< "$output"
grep -Fq 'RESULT|toggle_dnd|DISABLED|0' <<< "$output"
grep -Fq 'PATH|/component/quickshell_widgets' <<< "$output"
grep -Fq 'setShortcutKeys asa(ai)u' "$BUSCTL_LOG"
grep -Fq ' 1 1 268435546 6' "$BUSCTL_LOG"

: > "$BUSCTL_LOG"
output="$(bash "$ROOT/scripts/kde_global_hotkeys.sh" register 402653184 335544320 0 0)"
grep -Fq 'RESULT|toggle_launcher|OK|402653184' <<< "$output"
grep -Fq 'RESULT|open_dashboard|OK|335544320' <<< "$output"
grep -Fq ' 1 1 402653184 6' "$BUSCTL_LOG"
grep -Fq ' 1 1 335544320 6' "$BUSCTL_LOG"

: > "$BUSCTL_LOG"
MOCK_CONFLICT=1 output="$(MOCK_CONFLICT=1 bash "$ROOT/scripts/kde_global_hotkeys.sh" register 268435546 0 0 0)"
grep -Fq 'RESULT|toggle_launcher|CONFLICT|268435546' <<< "$output"

: > "$BUSCTL_LOG"
output="$(bash "$ROOT/scripts/kde_global_hotkeys.sh" suspend)"
grep -Fq 'REQUEST|0' <<< "$output"
grep -Fq 'STATUS|SUSPENDED' <<< "$output"

: > "$BUSCTL_LOG"
output="$(bash "$ROOT/scripts/kde_global_hotkeys.sh" register 42 268435546 0 0 0)"
grep -Fq 'REQUEST|42' <<< "$output"
grep -Fq 'RESULT|toggle_launcher|OK|268435546' <<< "$output"

: > "$BUSCTL_LOG"
output="$(bash "$ROOT/scripts/kde_global_hotkeys.sh" suspend 43)"
grep -Fq 'REQUEST|43' <<< "$output"
grep -Fq 'STATUS|SUSPENDED' <<< "$output"
[[ "$(grep -c ' setInactive as 4 ' "$BUSCTL_LOG")" -eq 4 ]]

printf 'KGlobalAccel D-Bus registration, conflict reporting and capture suspension: PASS\n'
