import Quickshell
import QtQml
import "../../../js/launcher/LauncherScreen.js" as LauncherScreen
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        Test.runCase("Launcher resolves monitor identity safely across reordering, hotplug and legacy profiles", function() {
            var dp1 = { name: "DP-1", model: "Dell U2720Q", x: 0, y: 0, width: 1920, height: 1080 }
            var dp2 = { name: "DP-2", model: "Dell U2720Q", x: 1920, y: 0, width: 1920, height: 1080 }
            var edp = { name: "eDP-1", model: "Internal Panel", x: -1920, y: 0, width: 1920, height: 1080 }

            Test.same(LauncherScreen.resolveScreen([dp1, dp2], "DP-2", "DP-1"), dp2,
                      "configured connector selects its exact output")
            Test.same(LauncherScreen.resolveScreen([dp2, dp1], "DP-2", "DP-1"), dp2,
                      "screen enumeration reordering does not change the selected connector")
            Test.same(LauncherScreen.resolveScreen([dp2], "DP-1", "DP-2"), dp2,
                      "disconnected saved output falls back to the configured default output")
            Test.same(LauncherScreen.resolveScreen([dp1, dp2, edp], "Dell U2720Q", "eDP-1"), edp,
                      "ambiguous legacy model is rejected and fallback connector is used")

            var legacyUnique = { name: "", model: "Legacy Monitor", x: 0, y: 0, width: 1280, height: 720 }
            Test.same(LauncherScreen.resolveScreen([legacyUnique], "Legacy Monitor", ""), legacyUnique,
                      "legacy model-based monitor settings remain supported when unique")
            var duplicatedNameA = { name: "DUP-1", model: "Panel A", x: 0, y: 0, width: 100, height: 100 }
            var duplicatedNameB = { name: "DUP-1", model: "Panel B", x: 100, y: 0, width: 100, height: 100 }
            Test.same(LauncherScreen.resolveScreen([duplicatedNameA, duplicatedNameB, edp], "DUP-1", "eDP-1"), edp,
                      "ambiguous connector identity is never resolved by taking the first match")
            Test.same(LauncherScreen.resolveScreen([null, dp2], "missing", "also-missing"), dp2,
                      "unmatched preferences retain a non-null available-screen fallback")
            var transientAtStart = { name: "TRANSIENT", model: "", x: 0, y: 0, width: 0, height: 0 }
            Test.same(LauncherScreen.resolveScreen([transientAtStart, dp2], "missing", "also-missing"), dp2,
                      "fallback selection skips a transient zero-sized screen")
            Test.same(LauncherScreen.resolveScreen([], "DP-1", "DP-2"), null,
                      "no available screens resolves to null")

            Test.same(LauncherScreen.shouldRestoreFocusAfterMigration(true, true, false), true,
                      "active keyboard focus is restored after the Launcher changes output")
            Test.same(LauncherScreen.shouldRestoreFocusAfterMigration(false, true, false), true,
                      "focus lost during an output handoff is restored when no prior focus-loss close is pending")
            Test.same(LauncherScreen.shouldRestoreFocusAfterMigration(false, true, true), false,
                      "a focus-loss close already pending before migration is not cancelled")
            Test.same(LauncherScreen.shouldRestoreFocusAfterMigration(false, false, false), false,
                      "screen migration does not invent a keyboard-focus session")

            Test.same(LauncherScreen.storageName(dp1, [dp1, dp2]), "DP-1",
                      "unique connector is persisted as monitor identity")
            Test.same(LauncherScreen.storageName(legacyUnique, [legacyUnique]), "Legacy Monitor",
                      "unique legacy model remains persistable")
            Test.same(LauncherScreen.storageName(dp1, [dp1, { name: "DP-1", model: "Other" }]), "Dell U2720Q",
                      "duplicate connector identity may use a unique legacy model")
            Test.same(LauncherScreen.storageName(dp1, [dp1, { name: "DP-3", model: "Dell U2720Q" }]), "DP-1",
                      "unique connector takes precedence over duplicate monitor models")
            var sameModelA = { name: "", model: "Twin Model" }
            var sameModelB = { name: "", model: "Twin Model" }
            Test.same(LauncherScreen.storageName(sameModelA, [sameModelA, sameModelB]), "",
                      "monitor without a unique connector or model is not persisted")
            var modelNameCollision = { name: "", model: "DP-1" }
            Test.same(LauncherScreen.storageName(modelNameCollision, [dp1, modelNameCollision]), "",
                      "model fallback is rejected when it collides with another connector name")

            var changing = [edp, dp1, dp2]
            Test.same(LauncherScreen.screenForGlobalPoint(changing, -500, 500, dp1), edp,
                      "global drag coordinates select a screen with negative virtual-desktop origin")
            Test.same(LauncherScreen.screenForGlobalPoint([dp2, dp1], 2200, 500, dp1), dp2,
                      "global drag target remains correct when screen order changes")
            var transient = { name: "TRANSIENT", model: "", x: 0, y: 0, width: 0, height: 0 }
            Test.same(LauncherScreen.screenForGlobalPoint([transient, dp2], 2200, 500, transient), dp2,
                      "zero-sized hotplug transition screens are excluded from drag targeting")
            Test.same(LauncherScreen.screenForGlobalPoint([dp2], 20, 20, dp1), dp2,
                      "removed fallback screens are not returned after hotplug")
            Test.same(LauncherScreen.screenForGlobalPoint([dp2], NaN, 10, dp2), dp2,
                      "invalid drag coordinates use only a still-connected fallback screen")
            Test.same(LauncherScreen.screenForGlobalPoint([transient], 10, 10, transient), null,
                      "drag selection cancels when every output has transient invalid geometry")
        })

        Test.finish("launcher-screen-resolution", 1)
    }
}
