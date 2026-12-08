import Quickshell
import QtQml
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsDefaults.js" as Defaults
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        Test.runCase("legacy transparent CAVA outline migrates to width zero and colors accept hashless hex", function() {
            var oldFull = Schema.normalizeProfile({
                cavaBarOutlineColor: "transparent", cavaBarOutlineWidth: 3
            }, false)
            Test.same(oldFull.cavaBarOutlineColor, "#ffffff",
                      "legacy transparent color migrates to the current default color")
            Test.same(oldFull.cavaBarOutlineWidth, 0,
                      "legacy transparent color preserves its invisible appearance through zero width")

            var oldSparse = Schema.normalizeProfile({
                cavaBarOutlineColor: "transparent", cavaBarOutlineWidth: 2
            }, true)
            Test.same(oldSparse.cavaBarOutlineColor, "#ffffff",
                      "legacy sparse transparent override is canonicalized")
            Test.same(oldSparse.cavaBarOutlineWidth, 0,
                      "legacy sparse transparent override cannot unexpectedly enable the outline")

            var hashless = Schema.normalizeProfile({
                cavaBarOutlineColor: "A1B2C3", cavaBarOutlineWidth: 9
            }, true)
            Test.same(hashless.cavaBarOutlineColor, "#a1b2c3",
                      "hashless RGB input is normalized to canonical hex")
            Test.same(hashless.cavaBarOutlineWidth, 4,
                      "outline width remains clamped to its supported maximum")

            var alpha = Schema.normalizeProfile({ cavaBarOutlineColor: "80ABCDEF" }, true)
            Test.same(alpha.cavaBarOutlineColor, "#80abcdef",
                      "hashless ARGB input is normalized without dropping alpha")
            Test.same(Defaults.value("cavaBarOutlineWidth"), 0,
                      "new profiles disable the outline through width zero")
        })

        Test.finish("cava-outline-color-migration", 1)
    }
}
