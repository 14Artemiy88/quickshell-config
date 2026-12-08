import Quickshell
import QtQml
import "../../../js/settings/SettingsApplyTimerPlayer.js" as SettingsApplyTimerPlayer
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../../../js/settings/SettingsDefaults.js" as SettingsDefaults
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var roles = [
            "mopidyBrowseParentIcon", "mopidyBrowseFolderIcon", "mopidyBrowseTrackIcon",
            "mopidyPlaylistRenameIcon", "mopidyPlaylistHeaderDeleteIcon"
        ]

        Test.runCase("all five module icon roles apply six independent style fields", function() {
            var config = ({})
            var payload = ({})
            for (var i = 0; i < roles.length; ++i) {
                var role = roles[i]
                config[role + "Size"] = 12
                config[role + "X"] = 0
                config[role + "Y"] = 0
                config[role + "Color"] = ""
                config["mopidyShow" + role.slice("mopidy".length)] = true
                payload[role] = "glyph-" + i
                payload[role + "Size"] = i === 0 ? 99 : 20 + i
                payload[role + "Color"] = i === 1 ? "#123456" : "#abcdef"
                payload[role + "X"] = i === 2 ? -99 : i
                payload[role + "Y"] = i === 3 ? 99 : -i
                payload["mopidyShow" + role.slice("mopidy".length)] = i % 2 === 0
            }

            SettingsApplyTimerPlayer.apply(config, payload, false)

            for (var j = 0; j < roles.length; ++j) {
                var currentRole = roles[j]
                Test.same(config[currentRole], "glyph-" + j, currentRole + " Glyph is applied")
                Test.same(config[currentRole + "Size"], j === 0 ? 64 : 20 + j,
                          currentRole + " size is applied and clamped")
                Test.same(config[currentRole + "Color"], j === 1 ? "#123456" : "#abcdef",
                          currentRole + " color is applied")
                Test.same(config[currentRole + "X"], j === 2 ? -20 : j,
                          currentRole + " X is applied and clamped")
                Test.same(config[currentRole + "Y"], j === 3 ? 20 : -j,
                          currentRole + " Y is applied and clamped")
                Test.same(config["mopidyShow" + currentRole.slice("mopidy".length)], j % 2 === 0,
                          currentRole + " visibility is applied")
            }
        })

        Test.runCase("default profile contains the previous appearance and enables every icon", function() {
            var defaults = SettingsDefaults.defaultConfig
            var glyphs = ["", "", "", "", ""]
            for (var i = 0; i < roles.length; ++i) {
                var role = roles[i]
                Test.same(defaults[role], glyphs[i], role + " default Glyph is preserved")
                Test.same(defaults[role + "Size"], 12, role + " default size matches the former rendering")
                Test.same(defaults[role + "Color"], "", role + " inherits its former contextual color")
                Test.same(defaults[role + "X"], 0, role + " default X is neutral")
                Test.same(defaults[role + "Y"], 0, role + " default Y is neutral")
                Test.same(defaults["mopidyShow" + role.slice("mopidy".length)], true,
                          role + " is visible by default")
            }
        })

        Test.runCase("Mopidy Icons subtab scope includes every new icon key", function() {
            var spec = SettingsSubTabScopes.changeSpec("mopidy", 2)
            Test.check(!!spec, "Mopidy Icons subtab scope exists")
            function contains(key) {
                var keys = spec.keys || []
                if (keys.indexOf(key) >= 0) return true
                var prefixes = spec.prefixes || []
                for (var i = 0; i < prefixes.length; ++i)
                    if (key.indexOf(prefixes[i]) === 0) return true
                return false
            }
            for (var ri = 0; ri < roles.length; ++ri) {
                var role = roles[ri]
                var fields = [role, role + "Size", role + "Color", role + "X", role + "Y",
                              "mopidyShow" + role.slice("mopidy".length)]
                for (var fi = 0; fi < fields.length; ++fi)
                    Test.check(contains(fields[fi]), fields[fi] + " is included in page-level Reset scope")
            }
        })

        Test.finish("mopidy-browser-playlist-icon-styles", 3)
    }
}
