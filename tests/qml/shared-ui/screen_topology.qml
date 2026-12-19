import Quickshell
import Quickshell.Io
import QtQuick
import QtQml
import "../../../js/utils/ScreenTopology.js" as ScreenTopologyUtils
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        Test.runCase("empty and transitional screens are not usable", function() {
            Test.check(!ScreenTopologyUtils.hasUsableScreens([]), "empty output list is not ready")
            Test.check(!ScreenTopologyUtils.hasUsableScreens(null), "missing output list is not ready")
            Test.check(!ScreenTopologyUtils.hasUsableScreens([{ name: "DP-1", width: 0, height: 1080 }]),
                       "zero-width transitional output is not ready")
            Test.check(!ScreenTopologyUtils.hasUsableScreens([{ name: "DP-1", width: 1920, height: -1 }]),
                       "invalid-height transitional output is not ready")
            Test.check(ScreenTopologyUtils.hasUsableScreens([
                { name: "DP-1", width: 1920, height: 1080 },
                { name: "HDMI-A-1", width: 2560, height: 1440 }
            ]), "all current outputs with usable geometry are ready")
        })

        Test.runCase("screen references are validated by object identity", function() {
            var current = { name: "DP-1", width: 1920, height: 1080 }
            var replacement = { name: "DP-1", width: 1920, height: 1080 }
            Test.check(ScreenTopologyUtils.containsScreen([current], current),
                       "current ShellScreen reference is accepted")
            Test.check(!ScreenTopologyUtils.containsScreen([replacement], current),
                       "a removed reference is rejected even when its connector name was reused")
            Test.check(!ScreenTopologyUtils.containsScreen([current], null),
                       "null cannot be considered a current screen")
            Test.check(ScreenTopologyUtils.sameScreenObjects([current], [current]),
                       "a repeated topology notification with identical object references is a duplicate")
            Test.check(!ScreenTopologyUtils.sameScreenObjects([current], [replacement]),
                       "a replacement ShellScreen is not suppressed even when connector and geometry match")
            Test.check(!ScreenTopologyUtils.sameScreenObjects([current, replacement], [replacement, current]),
                       "a reordered screen-object list is allowed to settle again")
        })

        Test.runCase("screen resolver prefers configured connector then safe fallback", function() {
            var primary = { name: "eDP-1", model: "Laptop panel", width: 1920, height: 1200 }
            var external = { name: "DP-2", model: "External", width: 2560, height: 1440 }
            var screens = [primary, external]
            Test.same(ScreenTopologyUtils.resolveScreen(screens, "DP-2", "eDP-1"), external,
                      "configured connector wins")
            Test.same(ScreenTopologyUtils.resolveScreen(screens, "missing", "eDP-1"), primary,
                      "configured fallback connector is used")
            Test.same(ScreenTopologyUtils.resolveScreen(screens, "missing", ""), primary,
                      "first current screen is the final safe fallback")
            Test.same(ScreenTopologyUtils.resolveScreen([], "DP-2", "eDP-1"), null,
                      "resolver never returns a stale reference for an empty topology")
            Test.check(ScreenTopologyUtils.topologySignature(screens) !== "",
                       "fully usable outputs have a stable topology signature")
            Test.same(ScreenTopologyUtils.topologySignature(screens), ScreenTopologyUtils.topologySignature([
                { name: "DP-2", model: "External", width: 2560, height: 1440 },
                { name: "eDP-1", model: "Laptop panel", width: 1920, height: 1200 }
            ]), "signature is independent of object identity and list order")
            Test.check(ScreenTopologyUtils.topologySignature([
                { name: "DP-2", model: "External", width: 2560, height: 1440 },
                { name: "eDP-1", model: "Laptop panel", width: 1920, height: 1200, x: 10 }
            ]) !== ScreenTopologyUtils.topologySignature(screens),
               "real geometry changes alter the topology signature")
        })

        Test.runCase("screen storage identity is stable and optional", function() {
            Test.same(ScreenTopologyUtils.storageName({ name: "DP-3", model: "Display" }), "DP-3",
                      "connector name is preferred")
            Test.same(ScreenTopologyUtils.storageName({ name: "", model: "Model X" }), "Model X",
                      "model is retained as legacy fallback")
            Test.same(ScreenTopologyUtils.storageName(null), "", "missing screen has no identity")
        })

        Test.finish("screen-topology", 4)
    }
}
