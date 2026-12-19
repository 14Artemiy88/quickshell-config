import Quickshell
import QtQml
import "../../../js/player/PlayerImage.js" as PlayerImage
import "../../../js/settings/SettingsDefaults.js" as Defaults
import "../../../js/settings/SettingsApplyTimerPlayer.js" as ApplyPlayer
import "../../../js/settings/SettingsResets.js" as Resets
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        Test.runCase("Per-backend cover visibility defaults on and only disables the selected backend", function() {
            var priorities = [
                { id: "spotify", enabled: true, showCover: false },
                { id: "mopidy", enabled: true, showCover: true },
                { id: "mpv", enabled: false, showCover: false }
            ]
            Test.same(PlayerImage.isCoverEnabled("spotify", priorities), false,
                      "disabled Spotify cover is treated as absent")
            Test.same(PlayerImage.isCoverEnabled("mopidy", priorities), true,
                      "Mopidy cover remains visible independently")
            Test.same(PlayerImage.isCoverEnabled("mpv", priorities), false,
                      "cover preference is independent from backend-priority enabled state")
            Test.same(PlayerImage.isCoverEnabled("deadbeef", priorities), true,
                      "a backend without an explicit preference keeps the legacy visible default")
            Test.same(PlayerImage.isCoverEnabled("SPOTIFY", priorities), false,
                      "backend matching is case-insensitive")
        })

        Test.runCase("Legacy player-priority profiles and defaults keep artwork enabled", function() {
            Test.same(PlayerImage.isCoverEnabled("spotify", ["spotify", "mopidy"]), true,
                      "legacy string entries preserve cover visibility")
            Test.same(PlayerImage.isCoverEnabled("spotify", [{ id: "spotify", enabled: true }]), true,
                      "legacy object entries without showCover preserve visibility")
            Test.same(PlayerImage.isCoverEnabled("spotify", null), true,
                      "missing priority data does not hide artwork")
            var defaults = Defaults.value("playerPriority")
            Test.check(defaults.length > 0, "player backend defaults are available")
            for (var i = 0; i < defaults.length; ++i)
                Test.same(defaults[i].showCover, true, "new defaults show artwork for " + defaults[i].id)

            var applied = ({})
            ApplyPlayer.apply(applied, { playerPriority: [
                { id: "spotify", enabled: true, showCover: false },
                { id: "mopidy", enabled: true, showCover: true },
                "mpv"
            ] }, false)
            Test.same(applied.playerPriority[0].showCover, false, "profile apply preserves an explicitly hidden cover")
            Test.same(applied.playerPriority[1].showCover, true, "profile apply preserves an explicitly visible cover")
            Test.same(applied.playerPriority[2].showCover, true, "legacy string entries default to visible artwork")
            Test.same(applied.playerPriority[3].showCover, true, "backends missing from a sparse profile default to visible artwork")
        })

        Test.runCase("Priority normalization preserves order, independent cover flags and legacy defaults", function() {
            var normalized = PlayerImage.normalizePriority([
                { id: "spotify", enabled: false, showCover: false },
                { id: "mopidy", enabled: true, showCover: true },
                { id: "spotify", enabled: true, showCover: true },
                "mpv",
                { id: "unknown-backend", enabled: true, showCover: false }
            ])
            Test.same(normalized[0].id, "spotify", "configured backend ordering is retained")
            Test.same(normalized[0].enabled, false, "priority enable state is retained")
            Test.same(normalized[0].showCover, false, "explicitly hidden cover state is retained")
            Test.same(normalized[1].id, "mopidy", "second backend remains in its configured position")
            Test.same(normalized[1].showCover, true, "visible cover state remains independent")
            Test.same(normalized[2].id, "mpv", "legacy string backend remains supported")
            Test.same(normalized[2].showCover, true, "legacy string backend defaults to visible cover")
            Test.same(normalized.length, 6, "missing known backends are appended once and unknown IDs are discarded")
            Test.same(PlayerImage.isCoverEnabled("spotify", normalized), false, "normalized disabled cover is respected")
            Test.same(PlayerImage.isCoverEnabled("unknown-backend", normalized), true, "unknown runtime backend keeps the safe visible default")
        })

        Test.runCase("Player Reset restores per-backend covers and migrates legacy profiles", function() {
            var legacyConfig = ({})
            var legacyOwner = { defaultConfig: { playerPriority: Defaults.value("playerPriority") } }
            Resets.applyConfigKeysFromProfile(legacyOwner, legacyConfig, {
                playerPriority: [
                    { id: "spotify", enabled: true, showCover: false },
                    { id: "mopidy", enabled: true }
                ],
                textStyleOutlineSettings: ({})
            }, ["playerPriority"])
            Test.same(legacyConfig.playerPriority[0].showCover, false, "Player Reset retains an explicitly hidden backend cover")
            Test.same(legacyConfig.playerPriority[1].showCover, true, "Player Reset defaults a missing legacy cover preference to visible")

            var sparseConfig = ({})
            Resets.applyConfigKeysFromProfile(legacyOwner, sparseConfig, { textStyleOutlineSettings: ({}) }, ["playerPriority"])
            Test.same(sparseConfig.playerPriority.length, 6, "Reset of a profile without playerPriority restores the default backend list")
            for (var i = 0; i < sparseConfig.playerPriority.length; ++i)
                Test.same(sparseConfig.playerPriority[i].showCover, true, "missing profile preference restores visible artwork for " + sparseConfig.playerPriority[i].id)
        })

        Test.finish("player-cover-visibility", 4)
    }
}
