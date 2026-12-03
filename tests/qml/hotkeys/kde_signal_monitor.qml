import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/hotkeys/KdeSignalParser.js" as KdeSignalParser
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: managerSource; path: Qt.resolvedUrl("../../../components/hotkeys/HotkeyManager.qml"); blockLoading: true; printErrors: false }
    FileView { id: backendSource; path: Qt.resolvedUrl("../../../scripts/kde_global_hotkeys.sh"); blockLoading: true; printErrors: false }

    function componentHeader(member, sender) {
        return "signal time=1 sender=" + (sender || ":1.5")
            + " path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=" + member
    }
    function ownerHeader() {
        return "signal time=1 sender=org.freedesktop.DBus path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameOwnerChanged"
    }
    function ownerChange(oldOwner, newOwner, name) {
        var header = ownerHeader()
        var a = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), header, "quickshell_widgets")
        var b = KdeSignalParser.consumeLine(a.state, 'string "' + (name || "org.kde.kglobalaccel") + '"', "quickshell_widgets")
        var c = KdeSignalParser.consumeLine(b.state, 'string "' + oldOwner + '"', "quickshell_widgets")
        return KdeSignalParser.consumeLine(c.state, 'string "' + newOwner + '"', "quickshell_widgets")
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("D-Bus monitor readiness requires the exact daemon signal", function() {
            var valid = "signal time=1 sender=org.freedesktop.DBus path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameAcquired"
            Test.same(KdeSignalParser.isMonitorReadySignal(valid), true, "exact NameAcquired header is accepted")
            Test.same(KdeSignalParser.isMonitorReadySignal(valid.replace("member=NameAcquired", "member=NameLost")), false, "other members are rejected")
            Test.same(KdeSignalParser.isMonitorReadySignal(valid.replace("sender=org.freedesktop.DBus", "sender=:1.9")), false, "unique sender is not the bus daemon")
            Test.same(KdeSignalParser.isMonitorReadySignal(valid.replace("path=/org/freedesktop/DBus", "path=/component/other")), false, "wrong object path is rejected")
            Test.same(KdeSignalParser.isMonitorReadySignal("string \"org.freedesktop.DBus\""), false, "body strings cannot satisfy readiness")
        })

        Test.runCase("modern component signals dispatch only valid action identifiers", function() {
            var start = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("pressed"), "quickshell_widgets")
            Test.same(start.state.mode, "pressed", "valid component header enters pressed mode")
            var valid = KdeSignalParser.consumeLine(start.state, 'string "open_dashboard"', "quickshell_widgets")
            Test.same(valid.actionId, "open_dashboard", "modern pressed body dispatches the action immediately")
            var invalidStart = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("pressed"), "quickshell_widgets")
            var invalid = KdeSignalParser.consumeLine(invalidStart.state, 'string "bad action id"', "quickshell_widgets")
            Test.same(invalid.actionId, "", "whitespace in an action ID is rejected")
            var punctuationStart = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("pressed"), "quickshell_widgets")
            var punctuation = KdeSignalParser.consumeLine(punctuationStart.state, 'string "toggle_dnd:global"', "quickshell_widgets")
            Test.same(punctuation.actionId, "toggle_dnd:global", "supported token punctuation remains valid")
        })

        Test.runCase("legacy signals validate the component argument before action dispatch", function() {
            var start = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("globalShortcutPressed"), "quickshell_widgets")
            var wrong = KdeSignalParser.consumeLine(start.state, 'string "another_component"', "quickshell_widgets")
            Test.same(wrong.actionId, "", "foreign component name is rejected")
            Test.same(wrong.state.mode, "", "foreign component clears the pending message")
            var goodStart = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("globalShortcutPressed"), "quickshell_widgets")
            var component = KdeSignalParser.consumeLine(goodStart.state, 'string "quickshell_widgets"', "quickshell_widgets")
            Test.same(component.actionId, "", "component argument alone does not dispatch")
            var action = KdeSignalParser.consumeLine(component.state, 'string "open_dashboard"', "quickshell_widgets")
            Test.same(action.actionId, "open_dashboard", "second valid string dispatches the legacy action")
        })

        Test.runCase("modern and legacy companion events are deduplicated only once", function() {
            var modernHeader = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("pressed"), "quickshell_widgets")
            var modern = KdeSignalParser.consumeLine(modernHeader.state, 'string "open_dashboard"', "quickshell_widgets")
            Test.same(modern.actionId, "open_dashboard", "modern event is delivered")
            Test.same(modern.state.suppressLegacyAction, "open_dashboard", "modern event arms one companion marker")
            var legacyHeader = KdeSignalParser.consumeLine(modern.state, componentHeader("globalShortcutPressed"), "quickshell_widgets")
            var component = KdeSignalParser.consumeLine(legacyHeader.state, 'string "quickshell_widgets"', "quickshell_widgets")
            var duplicate = KdeSignalParser.consumeLine(component.state, 'string "open_dashboard"', "quickshell_widgets")
            Test.same(duplicate.actionId, "", "immediate legacy companion is suppressed")
            Test.same(duplicate.skippedLegacy, true, "suppression is explicitly reported")
            var expired = KdeSignalParser.expireLegacySuppression(modern.state)
            var laterHeader = KdeSignalParser.consumeLine(expired, componentHeader("globalShortcutPressed"), "quickshell_widgets")
            var laterComponent = KdeSignalParser.consumeLine(laterHeader.state, 'string "quickshell_widgets"', "quickshell_widgets")
            var later = KdeSignalParser.consumeLine(laterComponent.state, 'string "open_dashboard"', "quickshell_widgets")
            Test.same(later.actionId, "open_dashboard", "expired marker cannot swallow a later shortcut")
        })

        Test.runCase("malformed headers and body fields invalidate partial messages", function() {
            var partial = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("globalShortcutPressed"), "quickshell_widgets")
            var foreign = KdeSignalParser.consumeLine(partial.state,
                componentHeader("globalShortcutPressed", "org.kde.kglobalaccel"), "quickshell_widgets")
            Test.same(foreign.state.mode, "", "well-known component sender is rejected")
            var stale = KdeSignalParser.consumeLine(foreign.state, 'string "open_dashboard"', "quickshell_widgets")
            Test.same(stale.actionId, "", "body after malformed header cannot dispatch")
            var newPartial = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("pressed"), "quickshell_widgets")
            var malformedBody = KdeSignalParser.consumeLine(newPartial.state, "boolean true", "quickshell_widgets")
            Test.same(malformedBody.state.mode, "", "non-string body clears partial signal state")
            var malformedIdHeader = KdeSignalParser.consumeLine(KdeSignalParser.initialState(), componentHeader("unknownMember"), "quickshell_widgets")
            Test.same(malformedIdHeader.state.mode, "", "unknown component member is ignored")
        })

        Test.runCase("KGlobalAccel owner loss, acquisition and direct replacement are distinct", function() {
            var lost = ownerChange(":1.20", "")
            Test.same(lost.backendOwnerChanged, true, "owner loss is recognized")
            Test.same(lost.backendOwnerLost, true, "loss flag is set")
            Test.same(lost.backendOwnerAcquired, false, "loss does not request premature registration")
            var acquired = ownerChange("", ":1.42")
            Test.same(acquired.backendOwnerAcquired, true, "new owner requests registration")
            Test.same(acquired.backendOwnerLost, false, "acquisition is not a loss")
            var replaced = ownerChange(":1.20", ":1.42")
            Test.same(replaced.backendOwnerChanged, true, "direct owner replacement is a change")
            Test.same(replaced.backendOwnerAcquired, true, "replacement requests re-registration")
            Test.same(replaced.backendOwnerLost, false, "replacement is not treated as a gap")
            Test.same(ownerChange(":1.20", ":1.21", "org.example.Other").backendOwnerChanged, false,
                      "unrelated service owner changes are ignored")
        })

        Test.finish("hotkeys-kde-signal-monitor", 6)
    }
}
