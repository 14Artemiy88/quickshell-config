import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/osd/OsdPresentationQueue.js" as OsdPresentationQueue
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: osdRuntime
        path: Qt.resolvedUrl("../../../components/osd/SystemOsd.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("different OSD presentations retain their own order", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", null)
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Track A" })
            queue = OsdPresentationQueue.enqueue(queue, "dnd", true)
            Test.same(queue.length, 3, "volume, media and DND are all retained")
            Test.same(queue[0].mode, "volume", "Volume keeps its first-arrival position")
            Test.same(queue[1].mode, "media", "Media keeps its first-arrival position")
            Test.same(queue[2].mode, "dnd", "DND keeps its first-arrival position")
        })

        Test.runCase("repeated updates coalesce without reordering presentations", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 20 })
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Old title" })
            queue = OsdPresentationQueue.enqueue(queue, "dnd", false)
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Latest title" })
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 75 })
            Test.same(queue.length, 3, "each presentation has at most one queued item")
            Test.same(queue[0].mode, "volume", "Volume remains first")
            Test.same(queue[0].payload.level, 75, "Volume receives its latest value")
            Test.same(queue[1].payload.title, "Latest title", "Media receives its latest snapshot")
            Test.same(queue[2].mode, "dnd", "DND remains in its original place")
        })

        Test.runCase("requests during the hide transition wait for the old card to unload", function() {
            Test.same(OsdPresentationQueue.requestAction(true, true, "volume", "volume"), "update", "visible active mode refreshes in place")
            Test.same(OsdPresentationQueue.requestAction(true, true, "volume", "media"), "enqueue", "different mode waits while current card is visible")
            Test.same(OsdPresentationQueue.requestAction(false, true, "volume", "media"), "enqueue", "different mode waits during the hide animation even with an empty queue")
            Test.same(OsdPresentationQueue.requestAction(false, true, "volume", "volume"), "enqueue", "same mode also waits once its hide animation has begun")
            Test.same(OsdPresentationQueue.requestAction(false, false, "volume", "media"), "show", "idle window shows a new event immediately")
        })

        Test.runCase("dequeue and disable cleanup affect only the selected presentation", function() {
            var queue = [
                { mode: "volume", payload: null },
                { mode: "media", payload: { title: "Song" } },
                { mode: "dnd", payload: true }
            ]
            var next = OsdPresentationQueue.dequeue(queue)
            Test.same(next.item.mode, "volume", "the oldest presentation is displayed next")
            Test.same(next.queue.length, 2, "dequeue removes only one item")
            var withoutMedia = OsdPresentationQueue.removeMode(next.queue, "media")
            Test.same(withoutMedia.length, 1, "disabling Media removes only its pending event")
            Test.same(withoutMedia[0].mode, "dnd", "other pending presentations remain queued")
            Test.same(queue.length, 3, "queue helpers do not mutate the original queue")
        })

        Test.runCase("disabling a queued mode removes only its pending entries", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 30 })
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Song" })
            queue = OsdPresentationQueue.enqueue(queue, "dnd", true)
            var cancelled = OsdPresentationQueue.cancelMode(queue, "volume", "media", false, true)
            Test.same(cancelled.queue.length, 2, "only Media pending events are removed")
            Test.same(cancelled.queue[0].mode, "volume", "Volume remains at the front")
            Test.same(cancelled.queue[1].mode, "dnd", "DND remains behind Volume")
            Test.same(cancelled.hideActive, false, "a different active mode is not hidden")
            Test.same(cancelled.activeModeCancelled, false, "the active Volume mode is preserved")
        })

        Test.runCase("disabling the visible active mode requests one immediate hide", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Old track" })
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 80 })
            var cancelled = OsdPresentationQueue.cancelMode(queue, "media", "media", true, true)
            Test.same(cancelled.queue.length, 1, "only queued Media updates are removed")
            Test.same(cancelled.queue[0].mode, "volume", "queued Volume is retained")
            Test.same(cancelled.activeModeCancelled, true, "the active Media card is identified")
            Test.same(cancelled.hideActive, true, "a visible active card must begin hiding")
            Test.same(cancelled.preserveHideTransition, false, "no prior hide transition exists")
        })

        Test.runCase("disabling a closing active mode preserves its existing hide transition", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 50 })
            queue = OsdPresentationQueue.enqueue(queue, "dnd", false)
            var cancelled = OsdPresentationQueue.cancelMode(queue, "volume", "volume", false, true)
            Test.same(cancelled.queue.length, 1, "the disabled Volume item is removed")
            Test.same(cancelled.queue[0].mode, "dnd", "DND remains queued")
            Test.same(cancelled.activeModeCancelled, true, "the closing Volume card is identified")
            Test.same(cancelled.hideActive, false, "the hide animation is not restarted")
            Test.same(cancelled.preserveHideTransition, true, "the current unload deadline is preserved")
        })

        Test.runCase("re-enabling a mode does not resurrect cancelled events", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Stale" })
            queue = OsdPresentationQueue.enqueue(queue, "dnd", true)
            var cancelled = OsdPresentationQueue.cancelMode(queue, "volume", "media", false, true)
            Test.same(cancelled.queue.length, 1, "old Media event is removed")
            var reenabledQueue = OsdPresentationQueue.enqueue(cancelled.queue, "media", { title: "Fresh" })
            Test.same(reenabledQueue.length, 2, "a new event can be queued after re-enable")
            Test.same(reenabledQueue[1].payload.title, "Fresh", "only fresh payload is retained")
        })

        Test.runCase("mode generations advance independently without mutating the previous snapshot", function() {
            var generations = { volume: 0, media: 0, dnd: 0 }
            var next = OsdPresentationQueue.advanceGeneration(generations, "media")
            Test.same(next.generation, 1, "Media generation advances to one")
            Test.same(next.generations.media, 1, "the returned generation map is updated")
            Test.same(next.generations.volume, 0, "Volume generation is unchanged")
            Test.same(generations.media, 0, "the previous generation map remains immutable")
            Test.same(OsdPresentationQueue.currentGeneration(next.generations, "media"), 1, "current generation reads the new value")
        })

        Test.runCase("reconciliation drops disabled and stale events while preserving current FIFO order", function() {
            var generations = { volume: 0, media: 0, dnd: 1 }
            var queue = [
                { mode: "volume", payload: { level: 40 }, generation: 0 },
                { mode: "media", payload: { title: "Current" }, generation: 0 },
                { mode: "dnd", payload: true, generation: 0 },
                { mode: "dnd", payload: false, generation: 1 }
            ]
            var current = OsdPresentationQueue.retainCurrent(queue, generations, {
                volume: true, media: true, dnd: true
            })
            Test.same(current.length, 3, "disabled-period DND event is discarded")
            Test.same(current[0].mode, "volume", "current Volume stays first")
            Test.same(current[1].mode, "media", "current Media stays second")
            Test.same(current[2].generation, 1, "only current-generation DND is retained")
            var withDndDisabled = OsdPresentationQueue.retainCurrent(current, generations, {
                volume: true, media: true, dnd: false
            })
            Test.same(withDndDisabled.length, 2, "disabled modes are removed before queue advancement")
            Test.same(queue.length, 4, "reconciliation does not mutate the source queue")
        })

        Test.runCase("a fresh event after re-enable does not inherit the stale event queue position", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 10 }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Between" }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 80 }, 1)
            Test.same(queue.length, 2, "only one Volume event remains")
            Test.same(queue[0].mode, "media", "Media keeps its actual earlier position")
            Test.same(queue[1].mode, "volume", "fresh Volume enters after Media")
            Test.same(queue[1].payload.level, 80, "the new enabled period carries its latest payload")
            Test.same(queue[1].generation, 1, "the fresh event uses the new generation")
        })

        Test.runCase("rapid disable and re-enable cycles never resurrect an old presentation", function() {
            var generations = { volume: 0, media: 0, dnd: 0 }
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 15 }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Song" }, 0)

            var cycleOne = OsdPresentationQueue.advanceGeneration(generations, "volume")
            generations = cycleOne.generations
            queue = OsdPresentationQueue.cancelMode(queue, "media", "volume", false, true).queue
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 35 }, cycleOne.generation)

            var cycleTwo = OsdPresentationQueue.advanceGeneration(generations, "volume")
            generations = cycleTwo.generations
            queue = OsdPresentationQueue.cancelMode(queue, "media", "volume", false, true).queue
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 85 }, cycleTwo.generation)

            var reconciled = OsdPresentationQueue.retainCurrent(queue, generations, {
                volume: true, media: true, dnd: true
            })
            Test.same(reconciled.length, 2, "the unrelated Media event and final Volume event remain")
            Test.same(reconciled[0].mode, "media", "the unrelated Media event keeps its FIFO position")
            Test.same(reconciled[1].mode, "volume", "the current Volume event follows Media")
            Test.same(reconciled[1].payload.level, 85, "the final cycle's payload is displayed")
            Test.same(reconciled[1].generation, 2, "the final event carries the current generation")
        })

        Test.runCase("disabling a visible mode and re-enabling during its hide animation queues only fresh events", function() {
            var generations = { volume: 0, media: 0, dnd: 0 }
            var queue = []
            var disabled = OsdPresentationQueue.advanceGeneration(generations, "volume")
            generations = disabled.generations
            var cancellation = OsdPresentationQueue.cancelMode(queue, "volume", "volume", true, true)
            Test.same(cancellation.hideActive, true, "the visible Volume card begins hiding")
            Test.same(cancellation.preserveHideTransition, false, "there was no hide transition before cancellation")
            Test.same(OsdPresentationQueue.requestAction(false, true, "volume", "volume"), "enqueue", "a fresh Volume event waits for the old hide animation")
            queue = OsdPresentationQueue.enqueue(cancellation.queue, "volume", { level: 92 }, disabled.generation)
            var current = OsdPresentationQueue.retainCurrent(queue, generations, { volume: true, media: true, dnd: true })
            Test.same(current.length, 1, "only the new enabled-period event remains")
            Test.same(current[0].generation, 1, "the re-enabled event carries the new generation")
            Test.same(current[0].payload.level, 92, "the new value is retained for after the hide transition")
        })

        Test.runCase("repeated disable notifications preserve an already running hide transition", function() {
            var generations = { volume: 0, media: 0, dnd: 0 }
            var queue = [
                { mode: "volume", payload: { level: 30 }, generation: 0 },
                { mode: "media", payload: { title: "Keep this" }, generation: 0 },
                { mode: "dnd", payload: true, generation: 0 }
            ]
            var first = OsdPresentationQueue.advanceGeneration(generations, "volume")
            generations = first.generations
            var firstCancel = OsdPresentationQueue.cancelMode(queue, "volume", "volume", false, true)
            Test.same(firstCancel.preserveHideTransition, true, "first cancellation preserves the running hide animation")
            Test.same(firstCancel.queue.length, 2, "first cancellation removes only Volume")
            var second = OsdPresentationQueue.advanceGeneration(generations, "volume")
            generations = second.generations
            var secondCancel = OsdPresentationQueue.cancelMode(firstCancel.queue, "volume", "volume", false, true)
            Test.same(secondCancel.preserveHideTransition, true, "repeated cancellation does not restart the same transition")
            Test.same(secondCancel.queue.length, 2, "unrelated queued presentations survive repeated cancellation")
            Test.same(secondCancel.queue[0].mode, "media", "Media retains its original order")
            Test.same(secondCancel.queue[1].mode, "dnd", "DND retains its original order")
            Test.same(OsdPresentationQueue.currentGeneration(generations, "volume"), 2, "repeated disable notifications invalidate all earlier Volume generations")
        })

        Test.runCase("toggling a queued mode does not interrupt a different active presentation", function() {
            var generations = { volume: 0, media: 0, dnd: 0 }
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 10 }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "dnd", true, 0)
            var next = OsdPresentationQueue.advanceGeneration(generations, "volume")
            generations = next.generations
            var cancellation = OsdPresentationQueue.cancelMode(queue, "media", "volume", true, true)
            Test.same(cancellation.hideActive, false, "a queued Volume cancellation does not hide active Media")
            Test.same(cancellation.activeModeCancelled, false, "the active Media presentation remains active")
            queue = OsdPresentationQueue.enqueue(cancellation.queue, "volume", { level: 88 }, next.generation)
            var current = OsdPresentationQueue.retainCurrent(queue, generations, { volume: true, media: true, dnd: true })
            Test.same(current.length, 2, "fresh Volume and unrelated DND remain queued")
            Test.same(current[0].mode, "dnd", "DND keeps its earlier arrival position")
            Test.same(current[1].mode, "volume", "re-enabled Volume enters at its new arrival position")
        })

        Test.runCase("rapid toggles of every OSD mode remain independent during one hide transition", function() {
            var modes = ["volume", "media", "dnd"]
            var generations = { volume: 0, media: 0, dnd: 0 }
            var queue = [
                { mode: "volume", payload: { level: 1 }, generation: 0 },
                { mode: "media", payload: { title: "Old" }, generation: 0 },
                { mode: "dnd", payload: false, generation: 0 }
            ]
            for (var i = 0; i < modes.length; ++i) {
                var mode = modes[i]
                var next = OsdPresentationQueue.advanceGeneration(generations, mode)
                generations = next.generations
                var cancellation = OsdPresentationQueue.cancelMode(queue, "media", mode, false, true)
                queue = cancellation.queue
                queue = OsdPresentationQueue.enqueue(queue, mode, { fresh: mode }, next.generation)
            }
            var current = OsdPresentationQueue.retainCurrent(queue, generations, { volume: true, media: true, dnd: true })
            Test.same(current.length, 3, "each enabled mode has one current-generation item")
            Test.same(current[0].mode, "volume", "Volume keeps its independent new event")
            Test.same(current[1].mode, "media", "Media keeps its independent new event")
            Test.same(current[2].mode, "dnd", "DND keeps its independent new event")
            Test.same(current[0].generation, 1, "Volume generation is independent")
            Test.same(current[1].generation, 1, "Media generation is independent")
            Test.same(current[2].generation, 1, "DND generation is independent")
        })

        Test.runCase("queue advancement after re-enable filters stale entries without changing fresh FIFO order", function() {
            var generations = { volume: 1, media: 0, dnd: 1 }
            var queue = [
                { mode: "volume", payload: { level: 1 }, generation: 0 },
                { mode: "media", payload: { title: "Song" }, generation: 0 },
                { mode: "volume", payload: { level: 99 }, generation: 1 },
                { mode: "dnd", payload: true, generation: 0 },
                { mode: "dnd", payload: false, generation: 1 }
            ]
            var current = OsdPresentationQueue.retainCurrent(queue, generations, { volume: true, media: true, dnd: true })
            Test.same(current.length, 3, "only current-generation events survive")
            Test.same(current[0].mode, "media", "Media remains first among fresh events")
            Test.same(current[1].mode, "volume", "fresh Volume follows Media")
            Test.same(current[2].mode, "dnd", "fresh DND remains last")
            Test.same(current[1].payload.level, 99, "the stale Volume payload is discarded")
            Test.same(current[2].payload, false, "the stale DND payload is discarded")
        })

        Test.runCase("enqueue repairs duplicate same-mode events without moving the first current slot", function() {
            var source = [
                { mode: "volume", payload: { level: 10 }, generation: 0 },
                { mode: "media", payload: { title: "Song" }, generation: 0 },
                { mode: "volume", payload: { level: 20 }, generation: 0 },
                { mode: "dnd", payload: true, generation: 0 }
            ]
            var queue = OsdPresentationQueue.enqueue(source, "volume", { level: 95 }, 0)
            Test.same(queue.length, 3, "duplicate Volume entries collapse to one");
            Test.same(queue[0].mode, "volume", "Volume keeps its first current-generation slot");
            Test.same(queue[0].payload.level, 95, "the latest Volume payload wins");
            Test.same(queue[1].mode, "media", "Media does not move ahead of the coalesced Volume event");
            Test.same(queue[2].mode, "dnd", "DND retains its FIFO position");
            Test.same(source.length, 4, "normalization does not mutate the original queue");
        })

        Test.runCase("reconciliation deduplicates current events and keeps the latest payload", function() {
            var queue = [
                { mode: "volume", payload: { level: 1 }, generation: 0 },
                { mode: "media", payload: { title: "Song" }, generation: 2 },
                { mode: "volume", payload: { level: 90 }, generation: 1 },
                { mode: "media", payload: { title: "Latest song" }, generation: 2 },
                { mode: "dnd", payload: true, generation: 0 }
            ]
            var current = OsdPresentationQueue.retainCurrent(queue,
                { volume: 1, media: 2, dnd: 0 }, { volume: true, media: true, dnd: true })
            Test.same(current.length, 3, "only one current event per OSD mode survives");
            Test.same(current[0].mode, "media", "the first current-generation Media slot determines FIFO order");
            Test.same(current[0].payload.title, "Latest song", "the latest duplicate Media payload wins");
            Test.same(current[1].mode, "volume", "stale Volume is dropped and fresh Volume keeps its actual slot");
            Test.same(current[1].payload.level, 90, "the fresh Volume payload survives");
            Test.same(current[2].mode, "dnd", "unrelated DND remains last");
            Test.same(queue.length, 5, "reconciliation does not mutate the source queue");
        })

        Test.runCase("high-frequency alternating events keep a bounded queue and latest payloads", function() {
            var modes = ["volume", "media", "dnd"]
            var queue = []
            var activePayload = null
            for (var i = 0; i < 300; ++i) {
                var mode = modes[i % modes.length]
                var payload = { sequence: i }
                var action = OsdPresentationQueue.requestAction(true, true, "volume", mode)
                if (action === "update")
                    activePayload = payload
                else
                    queue = OsdPresentationQueue.enqueue(queue, mode, payload, 0)
            }
            Test.same(activePayload.sequence, 297, "visible Volume keeps receiving its newest live value");
            Test.same(queue.length, 2, "only one pending Media and DND event is retained");
            Test.same(queue[0].mode, "media", "Media keeps its first pending position");
            Test.same(queue[0].payload.sequence, 298, "Media keeps its latest payload after the event burst");
            Test.same(queue[1].mode, "dnd", "DND keeps its second pending position");
            Test.same(queue[1].payload.sequence, 299, "DND keeps its latest payload after the event burst");
        })

        Test.runCase("handoff remains FIFO when new events arrive during the next presentation", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Track A" }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "dnd", true, 0)
            var first = OsdPresentationQueue.dequeue(queue)
            queue = first.queue
            Test.same(first.item.mode, "media", "Media is handed off before DND");

            var action = OsdPresentationQueue.requestAction(true, true, "media", "volume")
            Test.same(action, "enqueue", "Volume waits while Media is visible");
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 64 }, 0)
            var mediaUpdate = OsdPresentationQueue.requestAction(true, true, "media", "media")
            Test.same(mediaUpdate, "update", "the active Media card updates in place");

            var second = OsdPresentationQueue.dequeue(queue)
            var third = OsdPresentationQueue.dequeue(second.queue)
            Test.same(second.item.mode, "dnd", "older queued DND stays ahead of newly arrived Volume");
            Test.same(third.item.mode, "volume", "Volume is shown after DND");
            Test.same(third.item.payload.level, 64, "the new Volume payload is preserved");
        })

        Test.runCase("queued Volume keeps a pending device change and newest output label through later audio updates", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Track A" }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "volume", {
                outputDeviceChanged: true, outputDeviceName: "Bluetooth Headphones", level: 55
            }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "dnd", true, 0)
            queue = OsdPresentationQueue.enqueue(queue, "volume", {
                outputDeviceChanged: false, outputDeviceName: "", level: 63
            }, 0)
            Test.same(queue.length, 3, "queued Volume remains one item between Media and DND")
            Test.same(queue[0].mode, "media", "older Media keeps its FIFO position")
            Test.same(queue[1].mode, "volume", "Volume retains its original arrival slot")
            Test.same(queue[1].payload.outputDeviceChanged, true,
                "an ordinary level update cannot erase the pending device-change treatment")
            Test.same(queue[1].payload.outputDeviceName, "Bluetooth Headphones",
                "the most recent non-empty output label remains available for presentation")
            Test.same(queue[1].payload.level, 63, "the latest volume snapshot still wins")
            Test.same(queue[2].mode, "dnd", "DND keeps its FIFO position")

            queue = OsdPresentationQueue.enqueue(queue, "volume", {
                outputDeviceChanged: true, outputDeviceName: "HDMI Monitor", level: 35
            }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "volume", {
                outputDeviceChanged: true, outputDeviceName: "Internal Audio", level: 28
            }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "volume", {
                outputDeviceChanged: false, outputDeviceName: "", level: 24
            }, 0)
            Test.same(queue.length, 3, "rapid device and level updates never duplicate Volume")
            Test.same(queue[1].payload.outputDeviceName, "Internal Audio",
                "the latest physical output replaces the earlier pending output label")
            Test.same(queue[1].payload.level, 24, "the latest level is displayed for the latest output")
            Test.same(queue[0].mode, "media", "coalescing does not move Media")
            Test.same(queue[2].mode, "dnd", "coalescing does not move DND")
        })

        Test.runCase("reconciliation preserves pending Volume device-change intent across duplicate repair", function() {
            var queue = [
                { mode: "media", payload: { title: "Track" }, generation: 0 },
                { mode: "volume", payload: { outputDeviceChanged: true, outputDeviceName: "USB Headset", level: 70 }, generation: 0 },
                { mode: "volume", payload: { outputDeviceChanged: false, outputDeviceName: "", level: 45 }, generation: 0 },
                { mode: "dnd", payload: true, generation: 0 }
            ]
            var current = OsdPresentationQueue.retainCurrent(queue,
                { volume: 0, media: 0, dnd: 0 }, { volume: true, media: true, dnd: true })
            Test.same(current.length, 3, "duplicate Volume events collapse to one current item")
            Test.same(current[0].mode, "media", "Media remains first")
            Test.same(current[1].mode, "volume", "Volume keeps its first current slot")
            Test.same(current[1].payload.outputDeviceChanged, true,
                "duplicate repair cannot discard the pending device-change intent")
            Test.same(current[1].payload.outputDeviceName, "USB Headset",
                "duplicate repair keeps the latest available output label")
            Test.same(current[1].payload.level, 45,
                "duplicate repair still takes the latest volume level")
            Test.same(current[2].mode, "dnd", "DND remains last")
        })

        Test.runCase("all six initial mode orders drain without loss or duplication", function() {
            var permutations = [
                ["volume", "media", "dnd"], ["volume", "dnd", "media"],
                ["media", "volume", "dnd"], ["media", "dnd", "volume"],
                ["dnd", "volume", "media"], ["dnd", "media", "volume"]
            ]
            for (var p = 0; p < permutations.length; ++p) {
                var queue = []
                for (var i = 0; i < permutations[p].length; ++i)
                    queue = OsdPresentationQueue.enqueue(queue, permutations[p][i], { order: p }, 0)
                for (var j = 0; j < permutations[p].length; ++j) {
                    var next = OsdPresentationQueue.dequeue(queue)
                    queue = next.queue
                    Test.same(next.item.mode, permutations[p][j], "permutation " + p + " drains in FIFO order at index " + j)
                }
                Test.same(queue.length, 0, "permutation " + p + " drains completely")
            }
        })

        Test.runCase("high-volume updates remain bounded to the three supported OSD modes", function() {
            var queue = []
            var modes = ["volume", "media", "dnd"]
            for (var i = 0; i < 60000; ++i) {
                var mode = modes[i % modes.length]
                var payload = { sequence: i }
                queue = OsdPresentationQueue.enqueue(queue, mode, payload, 0)
            }
            Test.same(queue.length, 3, "queue never exceeds one entry per supported mode after the burst")
            Test.same(queue[0].mode, "volume", "Volume retains its first-arrival slot")
            Test.same(queue[0].payload.sequence, 59997, "Volume retains its last payload")
            Test.same(queue[1].mode, "media", "Media retains its first-arrival slot")
            Test.same(queue[1].payload.sequence, 59998, "Media retains its last payload")
            Test.same(queue[2].mode, "dnd", "DND retains its first-arrival slot")
            Test.same(queue[2].payload.sequence, 59999, "DND retains its last payload")
        })

        Test.runCase("unsupported burst sources cannot inflate or reorder the OSD queue", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Track" }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "unknown", { sequence: 1 }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "notifications", { sequence: 2 }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 65 }, 0)
            Test.same(queue.length, 2, "unknown sources are ignored")
            Test.same(queue[0].mode, "media", "valid Media keeps its arrival order")
            Test.same(queue[1].mode, "volume", "valid Volume is retained after Media")
            Test.same(OsdPresentationQueue.requestAction(true, true, "volume", "unknown"), "ignore", "unknown requests do not enter the active lifecycle")
        })

        Test.runCase("rapid generation churn keeps only the newest enabled-period payload", function() {
            var generations = { volume: 0, media: 0, dnd: 0 }
            var queue = []
            for (var i = 0; i < 12000; ++i) {
                var mode = ["volume", "media", "dnd"][i % 3]
                if (i % 4 === 0) {
                    var advanced = OsdPresentationQueue.advanceGeneration(generations, mode)
                    generations = advanced.generations
                    queue = OsdPresentationQueue.removeMode(queue, mode)
                }
                queue = OsdPresentationQueue.enqueue(queue, mode, { sequence: i },
                    OsdPresentationQueue.currentGeneration(generations, mode))
                queue = OsdPresentationQueue.retainCurrent(queue, generations,
                    { volume: true, media: true, dnd: true })
            }
            Test.same(queue.length, 3, "generation churn leaves one pending event per mode")
            for (var j = 0; j < queue.length; ++j) {
                Test.same(queue[j].generation, OsdPresentationQueue.currentGeneration(generations, queue[j].mode),
                    queue[j].mode + " has only its current generation")
            }
        })

        Test.runCase("reconciliation discards unknown modes and coalesces large duplicate sets", function() {
            var malformed = []
            for (var i = 0; i < 30000; ++i) {
                var mode = ["volume", "media", "dnd", "unknown"][i % 4]
                malformed.push({ mode: mode, payload: { sequence: i }, generation: 0 })
            }
            var current = OsdPresentationQueue.retainCurrent(malformed,
                { volume: 0, media: 0, dnd: 0 }, { volume: true, media: true, dnd: true })
            Test.same(current.length, 3, "large malformed queue collapses to three valid modes")
            Test.same(current[0].mode, "volume", "first Volume slot determines FIFO order")
            Test.same(current[0].payload.sequence, 29996, "latest Volume payload wins")
            Test.same(current[1].mode, "media", "Media retains its first slot")
            Test.same(current[1].payload.sequence, 29997, "latest Media payload wins")
            Test.same(current[2].mode, "dnd", "DND retains its first slot")
            Test.same(current[2].payload.sequence, 29998, "latest DND payload wins")
            Test.same(malformed.length, 30000, "reconciliation leaves the original queue untouched")
        })

        Test.runCase("handoff waits for the actual hide transition completion", function() {
            Test.same(OsdPresentationQueue.canAdvanceAfterHide(false, true, true), false,
                "the next OSD cannot replace content while the old exit animation is running")
            Test.same(OsdPresentationQueue.canAdvanceAfterHide(true, true, false), false,
                "a still-visible OSD cannot advance even when no animation is running")
            Test.same(OsdPresentationQueue.canAdvanceAfterHide(false, false, false), false,
                "an already inactive PanelWindow does not start a queued event")
            Test.same(OsdPresentationQueue.canAdvanceAfterHide(false, true, false), true,
                "a hidden active host can advance after the exit animation settles")
        })

        Test.runCase("simultaneous DND and Volume events both receive a presentation slot", function() {
            var queue = []
            var generations = { volume: 0, media: 0, dnd: 0 }
            var activeMode = "dnd"
            var visible = true
            var active = true

            var action = OsdPresentationQueue.requestAction(visible, active, activeMode, "volume")
            Test.same(action, "enqueue", "Volume arriving while DND is visible is queued")
            queue = OsdPresentationQueue.enqueue(queue, "volume", { level: 63 },
                OsdPresentationQueue.currentGeneration(generations, "volume"))

            visible = false
            Test.same(OsdPresentationQueue.canAdvanceAfterHide(visible, active, true), false,
                "queued Volume waits while DND is still animating out")
            Test.same(queue.length, 1, "the pending Volume event survives the exit animation")

            Test.same(OsdPresentationQueue.canAdvanceAfterHide(visible, active, false), true,
                "handoff becomes eligible when the DND transition settles")
            var next = OsdPresentationQueue.dequeue(queue)
            queue = next.queue
            activeMode = next.item.mode
            visible = true
            Test.same(activeMode, "volume", "Volume becomes the next visible presentation")
            Test.same(next.item.payload.level, 63, "the requested Volume state is preserved")
            Test.same(queue.length, 0, "the handoff drains the pending item exactly once")
        })

        Test.runCase("SystemOsd serializes events and advances the queue after the hide transition", function() {
            var runtime = osdRuntime.text()
            Test.includesText(runtime, "OsdPresentationQueue.requestAction(", "SystemOsd routes presentations through the tested queue helper")
            Test.includesText(runtime, 'property var presentationGenerations: ({ volume: 0, media: 0, dnd: 0 })', "each OSD mode has an independent generation")
            Test.includesText(runtime, 'OsdPresentationQueue.advanceGeneration(root.presentationGenerations, mode)', "mode cancellation invalidates the previous enabled period")
            Test.includesText(runtime, 'OsdPresentationQueue.retainCurrent(', "queue advancement reconciles generations and current settings")
            Test.includesText(runtime, 'root.presentationAvailability()', "queue reconciliation reads all three live mode states")
            Test.includesText(runtime, "function requestPresentation(mode, payload)", "all OSD modes enter one presentation coordinator")
            Test.includesText(runtime, "OsdPresentationQueue.requestAction(", "events use the tested visible/closing/idle lifecycle decision")
            Test.includesText(runtime, 'if (action === "update")', "only the currently visible mode updates in place")
            Test.includesText(runtime, 'if (action === "enqueue")', "events arriving during hide animation are queued")
            Test.includesText(runtime, "root.presentationMode, mode)", "the active mode is passed to the lifecycle routing helper")
            Test.includesText(runtime, "root.enqueuePresentation(mode, payload)", "different modes are queued rather than overwriting the active OSD")
            Test.includesText(runtime, "function showNextPresentation()", "queued presentations have a single advance path")
            Test.includesText(runtime, 'interval: Math.max(40, (osdVisibility.activeAnimationStyle !== \"none\"', "timer fallback uses the frozen transition duration instead of sampling a racing running flag")
            Test.includesText(runtime, 'id: osdVisibility', "SystemOsd reads the visibility component's real transition state")
            Test.includesText(runtime, 'function completeHideTransition()', "all queue handoffs share one guarded completion function")
            Test.includesText(runtime, 'function onRunningChanged()', "SystemOsd listens for the actual animation completion")
            Test.includesText(runtime, 'OsdPresentationQueue.canAdvanceAfterHide(', "handoff rejects a still-running exit animation")
            Test.includesText(runtime, 'root.completeHideTransition()', "the completion signal advances pending events")
            Test.includesText(runtime, "OsdPresentationQueue.dequeue(root.pendingPresentations)", "the next presentation is selected in FIFO order")
            Test.includesText(runtime, 'root.cancelPresentation("volume")', "disabling Volume cancels only Volume")
            Test.includesText(runtime, 'root.cancelPresentation("media")', "disabling Player cancels only Player")
            Test.includesText(runtime, 'root.cancelPresentation("dnd")', "disabling DND cancels only DND")
            Test.includesText(runtime, "!root.osdVisible)", "repeated cancellation during hide animation does not restart its unload deadline")
            Test.includesText(runtime, "if (root.pendingPresentations.length > 0)\n                    root.showNextPresentation()", "the next OSD starts after the active hide animation")
            Test.includesText(runtime, 'return root.requestPresentation("volume", {', "Volume uses the shared coordinator with output-device metadata")
            Test.includesText(runtime, 'return root.requestPresentation("dnd", enabled === true)', "DND uses the shared coordinator")
            Test.includesText(runtime, 'return root.requestPresentation("media", payload)', "Media uses the shared coordinator")
        })

        Test.finish("osd-presentation-queue", 31)
    }
}
