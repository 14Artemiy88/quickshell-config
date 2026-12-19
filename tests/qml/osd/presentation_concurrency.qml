import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/osd/OsdPresentationLayout.js" as OsdPresentationLayout
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: osdRuntime
        path: Qt.resolvedUrl("../../../components/osd/SystemOsd.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: shellRuntime
        path: Qt.resolvedUrl("../../../shell.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("Volume has the first stable position and no preceding offset", function() {
            Test.same(OsdPresentationLayout.precedingStackHeight("volume", true, {}, 10), 0,
                "Volume starts the integrated stack")
            Test.same(OsdPresentationLayout.precedingStackHeight("volume", false, {}, 10), 0,
                "Volume starts the standalone stack")
        })

        Test.runCase("Media stacks after an active integrated Volume card", function() {
            var states = {
                volume: OsdPresentationLayout.surfaceState(true, true, 72),
                media: OsdPresentationLayout.surfaceState(false, true, 80),
                dnd: OsdPresentationLayout.surfaceState(false, true, 60)
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("media", true, states, 10), 82,
                "Media is placed after Volume plus one gap")
        })

        Test.runCase("DND stacks after both earlier integrated OSD cards", function() {
            var states = {
                volume: OsdPresentationLayout.surfaceState(true, true, 72),
                media: OsdPresentationLayout.surfaceState(true, true, 84),
                dnd: OsdPresentationLayout.surfaceState(false, true, 60)
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("dnd", true, states, 10), 176,
                "DND reserves both active card heights and their gaps")
        })

        Test.runCase("fixed mode order prevents overlap regardless of arrival order", function() {
            // Media can appear first. Once Volume appears, the Media window
            // recomputes its position below Volume without changing its lifetime.
            var mediaFirst = {
                volume: OsdPresentationLayout.surfaceState(false, true, 72),
                media: OsdPresentationLayout.surfaceState(true, true, 84),
                dnd: OsdPresentationLayout.surfaceState(false, true, 60)
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("media", true, mediaFirst, 10), 0,
                "a lone Media card can appear immediately")
            mediaFirst.volume = OsdPresentationLayout.surfaceState(true, true, 72)
            Test.same(OsdPresentationLayout.precedingStackHeight("media", true, mediaFirst, 10), 82,
                "the already-visible Media card moves below newly shown Volume")
        })

        Test.runCase("inactive or hidden earlier OSD cards do not reserve space", function() {
            var states = {
                volume: OsdPresentationLayout.surfaceState(false, true, 72),
                media: OsdPresentationLayout.surfaceState(true, true, 84),
                dnd: OsdPresentationLayout.surfaceState(false, true, 60)
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("dnd", true, states, 10), 94,
                "only active Media contributes its height and gap")
        })

        Test.runCase("integrated and standalone OSD groups are stacked independently", function() {
            var states = {
                volume: OsdPresentationLayout.surfaceState(true, true, 72),
                media: OsdPresentationLayout.surfaceState(true, false, 84),
                dnd: OsdPresentationLayout.surfaceState(false, true, 60)
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("media", false, states, 10), 0,
                "standalone Media does not collide with integrated Volume")
            Test.same(OsdPresentationLayout.precedingStackHeight("dnd", true, states, 10), 82,
                "integrated DND stacks after integrated Volume only")
        })

        Test.runCase("three standalone OSD cards reserve independent vertical slots", function() {
            var states = {
                volume: OsdPresentationLayout.surfaceState(true, false, 64),
                media: OsdPresentationLayout.surfaceState(true, false, 96),
                dnd: OsdPresentationLayout.surfaceState(true, false, 58)
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("media", false, states, 12), 76,
                "Media follows standalone Volume")
            Test.same(OsdPresentationLayout.precedingStackHeight("dnd", false, states, 12), 184,
                "DND follows both standalone cards")
        })

        Test.runCase("notification-integrated OSD cards use the same independent stacking order", function() {
            var states = {
                volume: OsdPresentationLayout.surfaceState(true, true, 76),
                media: OsdPresentationLayout.surfaceState(true, true, 88),
                dnd: OsdPresentationLayout.surfaceState(true, true, 60)
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("dnd", true, states, 8), 180,
                "DND reserves space after both cards and does not cover ordinary notification toasts")
        })

        Test.runCase("mixed integration toggles recompute groups without stale offsets", function() {
            var states = {
                volume: OsdPresentationLayout.surfaceState(true, true, 70),
                media: OsdPresentationLayout.surfaceState(true, true, 90),
                dnd: OsdPresentationLayout.surfaceState(false, false, 58)
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("dnd", false, states, 9), 0,
                "standalone DND ignores the integrated group")
            states.media = OsdPresentationLayout.surfaceState(true, false, 90)
            Test.same(OsdPresentationLayout.precedingStackHeight("dnd", false, states, 9), 99,
                "DND joins the standalone group after Media when its integration mode changes")
        })

        Test.runCase("surface state clears the reserved height as soon as its window is inactive", function() {
            var state = OsdPresentationLayout.surfaceState(true, false, 92)
            Test.same(state.active, true, "a visible surface is registered")
            Test.same(state.height, 92, "the registered geometry is preserved")
            state = OsdPresentationLayout.surfaceState(false, false, 92)
            Test.same(state.active, false, "a hidden surface is unregistered")
            Test.same(state.height, 0, "a hidden surface reserves no space")
        })

        Test.runCase("invalid geometry and gaps are normalized safely", function() {
            var states = {
                volume: { active: true, integrated: true, height: "invalid" },
                media: { active: true, integrated: true, height: -20 },
                dnd: { active: false, integrated: true, height: 50 }
            }
            Test.same(OsdPresentationLayout.precedingStackHeight("dnd", true, states, "bad"), 0,
                "invalid heights and gaps cannot create NaN or negative offsets")
        })

        Test.runCase("unknown modes do not create unintended stack offsets", function() {
            var states = { volume: { active: true, integrated: true, height: 72 } }
            Test.same(OsdPresentationLayout.precedingStackHeight("notifications", true, states, 10), 0,
                "only the three supported OSD modes participate in the stack")
        })

        Test.runCase("production creates independent OSD windows instead of a shared presentation queue", function() {
            var osd = osdRuntime.text()
            var shell = shellRuntime.text()
            Test.same(shell.split("SystemOsd {").length - 1, 3,
                "Volume, Media and DND each own one SystemOsd instance")
            Test.includesText(shell, 'id: volumeOsd; presentationMode: "volume"', "Volume has an independent window")
            Test.includesText(shell, 'id: mediaOsd; presentationMode: "media"', "Media has an independent window")
            Test.includesText(shell, 'id: dndOsd; presentationMode: "dnd"', "DND has an independent window")
            Test.includesText(shell, "mediaOsd.showMediaOsd(snapshot)", "Player updates only the Media surface")
            Test.includesText(osd, "function syncSharedSurfaceState()", "active surfaces publish their geometry")
            Test.includesText(osd, "root.precedingOsdStackHeight", "concurrent windows reserve separate slots")
            Test.includesText(osd, "function requestPresentation(mode, payload)", "each instance validates its fixed mode")
            Test.same(osd.indexOf("pendingPresentations"), -1, "the shared FIFO is removed")
            Test.same(osd.indexOf("OsdPresentationQueue"), -1, "different OSD types no longer serialize")
        })

        Test.finish("osd-presentation-concurrency", 13)
    }
}
