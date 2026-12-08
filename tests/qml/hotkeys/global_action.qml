import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/hotkeys/HotkeyRegistry.js" as HotkeyRegistry
import "../../../js/hotkeys/KdeSignalParser.js" as KdeSignalParser
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: managerSource; path: Qt.resolvedUrl("../../../components/hotkeys/HotkeyManager.qml"); blockLoading: true; printErrors: false }
    FileView { id: globalBackendSource; path: Qt.resolvedUrl("../../../scripts/kde_global_hotkeys.sh"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_hotkey_dnd_global_action.sh.
        Test.runCase("DND global action has a stable shell action identity", function() {
            var action = HotkeyRegistry.actionById("shell.toggleDnd")
            Test.check(!!action, "DND action is registered")
            Test.same(action.context, "shell", "DND action belongs to shell context")
            Test.same(action.defaultSequence, "", "DND action has no default key binding")
            Test.same(HotkeyRegistry.sequenceFor({}, "shell.toggleDnd"), "", "unbound DND action stays unbound")
            var bound = HotkeyRegistry.setBinding({}, "shell.toggleDnd", "Ctrl+Alt+D")
            Test.same(bound.ok, true, "valid global DND binding is accepted")
            Test.same(HotkeyRegistry.sequenceFor(bound.bindings, "shell.toggleDnd"), "Ctrl+Alt+D", "DND binding persists canonically")
            Test.same(HotkeyRegistry.actionById("missing.action"), null, "unknown action ID is rejected")
        })

        Test.runCase("Power window owns a separate global toggle and local close action", function() {
            var open = HotkeyRegistry.actionById("shell.togglePowerWindow")
            var close = HotkeyRegistry.actionById("powerWindow.close")
            Test.check(!!open && !!close, "both Power window hotkey actions are registered")
            Test.same(open.context, "shell", "Power window toggle is globally available")
            Test.same(open.defaultSequence, "", "Power window has no conflicting default global chord")
            Test.same(close.context, "powerWindow", "close shortcut is limited to the visible Power window")
            Test.same(HotkeyRegistry.sequenceFor({}, "powerWindow.close"), "Esc", "Escape closes the Power window by default")
            var bound = HotkeyRegistry.setBinding({}, "shell.togglePowerWindow", "Ctrl+Alt+P")
            Test.same(bound.ok, true, "custom global Power window chord is accepted")
            Test.same(HotkeyRegistry.sequenceFor(bound.bindings, "shell.togglePowerWindow"), "Ctrl+Alt+P", "custom Power binding reads back")
        })

        // Port of test_hotkey_launcher_context_actions.sh.
        Test.runCase("Launcher hotkey actions are grouped by category and context", function() {
            var launcher = HotkeyRegistry.actionsForCategory("Лаунчер")
            Test.check(launcher.length >= 10, "Launcher category exposes its action catalog")
            Test.check(launcher.some(function(action) { return action.id === "launcher.tab.1" }), "tab navigation appears in Launcher category")
            Test.check(launcher.some(function(action) { return action.id === "launcher.emoji.toggleFavorite" }), "favorite action appears in Launcher category")
            Test.same(HotkeyRegistry.contextFor("launcher.tab.1"), "launcher", "tab action is Launcher-context scoped")
            Test.same(HotkeyRegistry.contextFor("shell.toggleLauncher"), "shell", "Launcher toggle is shell-context scoped")
            Test.same(HotkeyRegistry.contextsOverlap("shell", "launcher"), true, "shell and Launcher contexts conflict safely")
            Test.same(HotkeyRegistry.contextsOverlap("settings", "launcher"), false, "unrelated contexts may reuse a sequence")
            Test.same(HotkeyRegistry.actionsForIds(["launcher.tab.1", "missing", "launcher.tab.2"]).length, 2,
                      "ID projection ignores unknown actions")
        })

        // Port of test_hotkey_launcher_tab_actions.sh.
        Test.runCase("Launcher tab shortcuts follow visible tab numbering", function() {
            var expected = ["Alt+1", "Alt+2", "Alt+3", "Alt+4", "Alt+5", "Alt+6", "Alt+7", "Alt+8", "Alt+9", "Alt+0"]
            var ids = ["launcher.tab.1", "launcher.tab.2", "launcher.tab.3", "launcher.tab.4", "launcher.tab.5",
                       "launcher.tab.6", "launcher.tab.7", "launcher.tab.8", "launcher.tab.9", "launcher.tab.0"]
            for (var i = 0; i < ids.length; ++i)
                Test.same(HotkeyRegistry.sequenceFor({}, ids[i]), expected[i], "default sequence for " + ids[i])
            Test.same(HotkeyRegistry.normalizeSequence("alt+1"), "Alt+1", "sequence casing is canonicalized")
            Test.same(HotkeyRegistry.normalizeSequence("Ctrl+Shift+P"), "Ctrl+Shift+P", "multi-modifier sequence remains stable")
            Test.same(HotkeyRegistry.normalizeSequence("A"), "", "printable key without modifier is rejected")
        })

        // Port of test_hotkey_modifier_only_chords.sh.
        Test.runCase("modifier-only chords are limited to global shell actions", function() {
            Test.same(HotkeyRegistry.normalizeSequence("Ctrl+Shift"), "Ctrl+Shift", "two modifier chord is supported")
            Test.same(HotkeyRegistry.isModifierOnlySequence("Ctrl+Shift"), true, "modifier-only sequence is detected")
            Test.same(HotkeyRegistry.normalizeSequence("Meta"), "", "single modifier cannot be bound")
            Test.same(HotkeyRegistry.normalizeModifierSequence(["Meta", "Alt"]), "Alt+Meta", "modifier order is canonical")
            Test.same(HotkeyRegistry.modifierNameFromKeyEvent(0x01000021), "Ctrl", "Qt Control key is recognized")
            Test.same(HotkeyRegistry.modifierNameFromKeyEvent(0x01000022), "Meta", "Qt Meta key is recognized")
            Test.same(HotkeyRegistry.qtCombinedKeyCode("Ctrl+Shift+P"), 0x06000050, "Qt combined key code contains modifier and key bits")
            Test.same(HotkeyRegistry.setBinding({}, "launcher.tab.1", "Ctrl+Shift").ok, false,
                      "modifier-only chord is rejected outside shell context")
            Test.same(HotkeyRegistry.setBinding({}, "shell.toggleDnd", "Ctrl+Shift").ok, true,
                      "modifier-only chord is accepted for shell action")
        })

        // Port of test_hotkey_registry.sh.
        Test.runCase("hotkey registry normalizes, conflicts and resets bindings", function() {
            var source = { "launcher.tab.1": "Alt+1", "shell.toggleLauncher": "Alt+1", "invalid.id": "Ctrl+X" }
            var normalized = HotkeyRegistry.normalizeBindings(source)
            Test.same(Object.prototype.hasOwnProperty.call(normalized, "launcher.tab.1"), false,
                      "default binding is not persisted as an override")
            Test.same(HotkeyRegistry.sequenceFor(normalized, "launcher.tab.1"), "Alt+1",
                      "effective default is preserved after override normalization")
            Test.same(normalized["shell.toggleLauncher"], "Alt+1", "normalization retains individually valid source assignments")
            Test.same(HotkeyRegistry.conflictFor({ "launcher.tab.1": "Alt+1" }, "shell.toggleLauncher", "Alt+1").id,
                      "launcher.tab.1", "shell action detects overlapping Launcher default")
            var set = HotkeyRegistry.setBinding({}, "shell.toggleLauncher", "Ctrl+Alt+Space")
            Test.same(set.ok, true, "non-conflicting global binding is accepted")
            Test.same(HotkeyRegistry.sequenceFor(set.bindings, "shell.toggleLauncher"), "Ctrl+Alt+Space", "custom binding reads back")
            var reset = HotkeyRegistry.resetBinding(set.bindings, "shell.toggleLauncher")
            Test.same(HotkeyRegistry.sequenceFor(reset, "shell.toggleLauncher"), "", "reset restores unbound default")
            Test.same(HotkeyRegistry.qtCombinedKeyCode("Ctrl+Alt+Space"), 0x0c000020, "Qt key code maps space and modifiers")
        })

        // Port of test_kde_global_hotkey_backend.sh.
        Test.runCase("KDE global hotkey signal parser validates sender and suppresses duplicates", function() {
            var header = "signal time=1 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=pressed"
            Test.same(KdeSignalParser.isMonitorReadySignal('signal sender=org.freedesktop.DBus path=/org/freedesktop/DBus interface=org.freedesktop.DBus member=NameAcquired'),
                      true, "D-Bus NameAcquired signal marks monitor ready")
            var parsed = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), header, "quickshell_widgets")
            parsed = KdeSignalParser.consumeLine(parsed.state, 'string "toggle_dnd"', "quickshell_widgets")
            Test.same(parsed.actionId, "toggle_dnd", "modern pressed signal dispatches action ID")
            var legacyHeader = "signal time=2 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=globalShortcutPressed"
            var legacy = KdeSignalParser.consumeLine(parsed.state, legacyHeader, "quickshell_widgets")
            legacy = KdeSignalParser.consumeLine(legacy.state, 'string "quickshell_widgets"', "quickshell_widgets")
            legacy = KdeSignalParser.consumeLine(legacy.state, 'string "toggle_dnd"', "quickshell_widgets")
            Test.same(legacy.actionId, "", "legacy companion event is suppressed after modern event")
            Test.same(legacy.skippedLegacy, true, "duplicate is explicitly marked as skipped")
            var wrongSender = KdeSignalParser.consumeLine(KdeSignalParser.initialState(),
                "signal sender=org.kde.kglobalaccel path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=pressed",
                "quickshell_widgets")
            Test.same(wrongSender.state.mode, "", "well-known sender is rejected")
            Test.check(managerSource.text().indexOf("KdeSignalParser.js") >= 0, "HotkeyManager uses strict KDE signal parser")
            Test.check(globalBackendSource.text().indexOf("setShortcut") >= 0, "KDE backend registers global shortcuts through KGlobalAccel")
        })

        Test.finish("hotkeys-global-action", 7)
    }
}
