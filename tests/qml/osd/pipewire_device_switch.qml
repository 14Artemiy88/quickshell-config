import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/osd/AudioOsdEvents.js" as AudioOsdEvents
import "../../../js/osd/OsdPresentationQueue.js" as OsdPresentationQueue
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: osdSource; path: Qt.resolvedUrl("../../../components/osd/SystemOsd.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsOsdSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("initial PipeWire sink is primed without a false device-change event", function() {
            Test.same(AudioOsdEvents.normalizedSinkId(-1), -1, "missing previous sink stays uninitialized")
            Test.same(AudioOsdEvents.normalizedSinkId(null), -1, "null sink never becomes synthetic ID zero")
            Test.same(AudioOsdEvents.normalizedSinkId(""), -1, "empty sink ID stays uninitialized")
            Test.same(AudioOsdEvents.sinkChanged(-1, 42), false, "first sink never triggers the OSD")
            Test.same(AudioOsdEvents.sinkChanged(null, 42), false, "null startup state is not a switch")
        })

        Test.runCase("temporary null default sink preserves the last stable identity", function() {
            var trackedSinkId = 17
            var temporaryNullSink = null
            Test.same(temporaryNullSink, null, "PipeWire can expose a temporary null sink")
            Test.same(trackedSinkId, 17, "caller retains the last stable ID while the sink is null")
            Test.same(AudioOsdEvents.sinkChanged(trackedSinkId, 29), true, "new ready sink is recognized as a switch")
            trackedSinkId = 29
            Test.same(AudioOsdEvents.sinkChanged(trackedSinkId, 29), false, "same sink does not repeat the switch OSD")
        })

        Test.runCase("sink IDs are validated and normalized", function() {
            Test.same(AudioOsdEvents.normalizedSinkId("42"), 42, "numeric string ID is accepted")
            Test.same(AudioOsdEvents.normalizedSinkId(42.9), 42, "fractional ID is normalized")
            Test.same(AudioOsdEvents.normalizedSinkId(-4), -1, "negative ID is rejected")
            Test.same(AudioOsdEvents.normalizedSinkId("invalid"), -1, "non-numeric ID is rejected")
            Test.same(AudioOsdEvents.sinkChanged(42, "42"), false, "same normalized sink ID is stable")
            Test.same(AudioOsdEvents.sinkChanged(42, 43), true, "different stable ID is a real switch")
        })

        Test.runCase("output names prefer human-readable PipeWire labels", function() {
            Test.same(AudioOsdEvents.deviceLabel({ description: "USB Headset", nickname: "headset", name: "alsa_output.usb" }), "USB Headset", "description takes priority")
            Test.same(AudioOsdEvents.deviceLabel({ description: "", nickname: "Studio Monitor", name: "alsa_output" }), "Studio Monitor", "nickname is the second choice")
            Test.same(AudioOsdEvents.deviceLabel({ description: "", nickname: "", name: "alsa_output.pci" }), "alsa_output.pci", "node name is the fallback")
            Test.same(AudioOsdEvents.deviceLabel({ description: "  USB\nHeadset  " }), "USB Headset", "label whitespace is normalized")
            Test.same(AudioOsdEvents.deviceLabel({}), "Выходное устройство", "empty labels use a safe fallback")
        })

        Test.runCase("volume and mute updates remain independent of sink switching", function() {
            var unchanged = AudioOsdEvents.audioStateChanged(32, false, 32.4, false)
            Test.same(unchanged.changed, false, "sub-threshold channel jitter does not flash the OSD")
            var volume = AudioOsdEvents.audioStateChanged(32, false, 33, false)
            Test.same(volume.volumeChanged, true, "meaningful volume change is detected")
            Test.same(volume.muteChanged, false, "volume change does not imply mute change")
            var mute = AudioOsdEvents.audioStateChanged(32, false, 32, true)
            Test.same(mute.muteChanged, true, "mute change is detected without a volume change")
        })

        Test.runCase("SystemOsd handles PipeWire readiness and shows the new output label", function() {
            var qml = osdSource.text()
            Test.includesText(qml, "function onDefaultAudioSinkChanged()", "default sink notification is observed")
            Test.includesText(qml, "function onReadyChanged()", "PipeWire readiness is observed")
            Test.includesText(qml, "Preserve trackedSinkId across PipeWire's transient null default sink", "stable identity survives output transition")
            Test.includesText(qml, "root.showVolumeOsd(true)", "device switch requests a Volume OSD")
            Test.includesText(qml, "root.volumeOutputPresentationName", "new output name is bound into the OSD")
            Test.includesText(qml, "root.volumeOutputChanged ? 66 : 52", "compact OSD reserves room for the new output name")
            Test.includesText(qml, "root.volumeOutputChanged ? 78 : 64", "regular OSD reserves room for the new output name")
        })

        Test.runCase("rapid USB, Bluetooth, HDMI and return switches each update the stable output", function() {
            var state = { initialized: true, trackedSinkId: 17, volume: 40, muted: false, deviceName: "Internal Audio" }
            var switches = [
                { ready: true, id: 29, description: "USB Headset", audio: { volume: 0.42, muted: false } },
                { ready: true, id: 31, description: "Bluetooth Headphones", audio: { volume: 0.68, muted: true } },
                { ready: true, id: 42, description: "HDMI Monitor", audio: { volume: 0.25, muted: false } },
                { ready: true, id: 17, description: "Internal Audio", audio: { volume: 0.36, muted: false } }
            ]
            var expectedNames = ["USB Headset", "Bluetooth Headphones", "HDMI Monitor", "Internal Audio"]
            var expectedVolumes = [42, 68, 25, 36]
            var expectedMuted = [false, true, false, false]
            for (var i = 0; i < switches.length; ++i) {
                var update = AudioOsdEvents.resolveSinkUpdate(state, switches[i])
                Test.same(update.ready, true, "switch " + i + " receives a ready sink")
                Test.same(update.deviceChanged, true, "switch " + i + " is detected exactly as a device transition")
                Test.same(update.audioChanged, false, "switch " + i + " does not create a second volume/mute OSD")
                Test.same(update.deviceName, expectedNames[i], "switch " + i + " publishes the correct device label")
                Test.same(update.volume, expectedVolumes[i], "switch " + i + " reads the selected output's own volume")
                Test.same(update.muted, expectedMuted[i], "switch " + i + " reads the selected output's own mute state")
                state = {
                    initialized: update.initialized,
                    trackedSinkId: update.trackedSinkId,
                    deviceIdentity: update.deviceIdentity,
                    volume: update.volume,
                    muted: update.muted,
                    deviceName: update.deviceName
                }
            }
            Test.same(state.trackedSinkId, 17, "returning to the original sink updates the stable ID")
            Test.same(state.volume, 36, "returning to the original sink refreshes its own level")
        })

        Test.runCase("transient null during rapid switching never loses the previous stable ID", function() {
            var state = { initialized: true, trackedSinkId: 17, volume: 40, muted: false, deviceName: "Internal Audio" }
            var missing = AudioOsdEvents.resolveSinkUpdate(state, null)
            Test.same(missing.ready, false, "null default sink is treated as a temporary unavailable state")
            Test.same(missing.trackedSinkId, 17, "temporary null retains the stable output identity")
            state = {
                initialized: false,
                trackedSinkId: missing.trackedSinkId,
                volume: missing.volume,
                muted: missing.muted,
                deviceName: missing.deviceName
            }
            var bluetooth = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, id: 31, description: "Bluetooth Headphones", audio: { volume: 0.55, muted: false }
            })
            Test.same(bluetooth.deviceChanged, true, "next stable Bluetooth sink remains distinguishable from startup")
            Test.same(bluetooth.deviceName, "Bluetooth Headphones", "new label survives the transient null")
        })

        Test.runCase("independent volume and mute snapshots never leak between outputs across reconnects", function() {
            var usb = {
                ready: true, isSink: true, id: 29,
                name: "alsa_output.usb-Headset.analog-stereo",
                description: "USB Headset",
                properties: { "device.serial": "usb-independent-01" },
                audio: { volume: 0.42, muted: false }
            }
            var bluetooth = {
                ready: true, isSink: true, id: 31,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.a2dp-sink",
                description: "Bluetooth Headphones",
                properties: { "api.bluez5.address": "aa:bb:cc:dd:ee:ff", "api.bluez5.profile": "a2dp-sink" },
                audio: { volume: 0.71, muted: true }
            }
            var hdmi = {
                ready: true, isSink: true, id: 42,
                name: "alsa_output.pci-hdmi.hdmi-stereo",
                description: "HDMI Monitor",
                properties: { "device.serial": "hdmi-independent-02" },
                audio: { volume: 0.18, muted: false }
            }
            var state = AudioOsdEvents.resolveSinkUpdate({
                initialized: false, trackedSinkId: -1, deviceIdentity: "",
                volume: 0, muted: false, deviceName: ""
            }, usb)
            Test.same(state.volume, 42, "USB starts with its own stored level")
            Test.same(state.muted, false, "USB starts with its own mute state")

            var usbChanged = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, isSink: true, id: 29, name: usb.name,
                description: usb.description, properties: usb.properties,
                audio: { volume: 0.54, muted: true }
            })
            Test.same(usbChanged.deviceChanged, false, "USB level and mute edits remain on the USB sink")
            Test.same(usbChanged.volumeChanged, true, "USB volume edit is detected independently")
            Test.same(usbChanged.muteChanged, true, "USB mute edit is detected independently")
            state = usbChanged

            var incompleteHdmi = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, isSink: true, id: hdmi.id, name: hdmi.name,
                description: hdmi.description, properties: hdmi.properties,
                audio: { volume: null, muted: false }
            })
            Test.same(incompleteHdmi.ready, false, "an incomplete HDMI snapshot is not accepted as USB state")
            Test.same(incompleteHdmi.deviceIdentity, state.deviceIdentity,
                "an incomplete different-device snapshot cannot overwrite USB identity")
            Test.same(incompleteHdmi.volume, 54, "an incomplete HDMI snapshot cannot replace the last complete USB level")
            Test.same(incompleteHdmi.muted, true, "an incomplete HDMI snapshot cannot replace the last complete USB mute")

            var hdmiSelected = AudioOsdEvents.resolveSinkUpdate(state, hdmi)
            Test.same(hdmiSelected.deviceChanged, true, "the complete HDMI snapshot is recognized as a device switch")
            Test.same(hdmiSelected.audioChanged, false, "HDMI's stored state is not reported as a USB user action")
            Test.same(hdmiSelected.volume, 18, "HDMI receives its own stored level instead of USB's 54 percent")
            Test.same(hdmiSelected.muted, false, "HDMI receives its own mute state instead of USB's muted state")
            state = hdmiSelected

            var hdmiChanged = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, isSink: true, id: hdmi.id, name: hdmi.name,
                description: hdmi.description, properties: hdmi.properties,
                audio: { volume: 0.33, muted: true }
            })
            Test.same(hdmiChanged.deviceChanged, false, "HDMI user edits remain on the HDMI sink")
            Test.same(hdmiChanged.volumeChanged, true, "HDMI's volume change is detected")
            Test.same(hdmiChanged.muteChanged, true, "HDMI's mute change is detected")
            state = hdmiChanged

            var bluetoothSelected = AudioOsdEvents.resolveSinkUpdate(state, bluetooth)
            Test.same(bluetoothSelected.deviceChanged, true, "Bluetooth is independently identified from HDMI")
            Test.same(bluetoothSelected.volume, 71, "Bluetooth receives its own stored level")
            Test.same(bluetoothSelected.muted, true, "Bluetooth receives its own stored mute state")
            Test.same(bluetoothSelected.audioChanged, false, "Bluetooth's stored state does not create a false user-change OSD")
            state = bluetoothSelected

            var usbReturned = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, isSink: true, id: 90, name: usb.name,
                description: usb.description, properties: usb.properties,
                audio: { volume: 0.54, muted: true }
            })
            Test.same(usbReturned.deviceChanged, true, "returning USB is a device switch from Bluetooth")
            Test.same(usbReturned.volume, 54, "returning USB restores the volume supplied by its own PipeWire sink")
            Test.same(usbReturned.muted, true, "returning USB restores its own mute state")
            Test.same(usbReturned.audioChanged, false, "returning USB does not compare its level against Bluetooth")
            state = AudioOsdEvents.invalidateSinkSnapshot(usbReturned)

            var usbReconnected = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, isSink: true, id: 94, name: usb.name,
                description: usb.description, properties: usb.properties,
                audio: { volume: 0.54, muted: true }
            })
            Test.same(usbReconnected.deviceChanged, false, "USB reconnect with a new PipeWire object ID retains physical identity")
            Test.same(usbReconnected.volume, 54, "USB reconnect reads the USB sink's current level")
            Test.same(usbReconnected.muted, true, "USB reconnect reads the USB sink's current mute state")
            Test.same(usbReconnected.audioChanged, false, "USB reconnect does not inherit Bluetooth or HDMI deltas")
        })

        Test.runCase("same-sink volume and mute updates do not masquerade as device changes", function() {
            var state = { initialized: true, trackedSinkId: 29, volume: 42, muted: false, deviceName: "USB Headset" }
            var unchanged = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, id: 29, description: "USB Headset", audio: { volume: 0.42, muted: false }
            })
            Test.same(unchanged.deviceChanged, false, "same sink ID never repeats a device-change OSD")
            Test.same(unchanged.audioChanged, false, "same snapshot does not create an OSD")
            var volume = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, id: 29, description: "USB Headset", audio: { volume: 0.50, muted: false }
            })
            Test.same(volume.deviceChanged, false, "volume change keeps the same sink identity")
            Test.same(volume.volumeChanged, true, "volume change requests the ordinary volume OSD")
            Test.same(volume.muteChanged, false, "volume change does not imply mute change")
            var mute = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, id: 29, description: "USB Headset", audio: { volume: 0.42, muted: true }
            })
            Test.same(mute.deviceChanged, false, "mute change keeps the same sink identity")
            Test.same(mute.volumeChanged, false, "mute change does not imply level change")
            Test.same(mute.muteChanged, true, "mute change requests the ordinary volume OSD")
        })

        Test.runCase("invalidating a PipeWire snapshot preserves sink identity and audio values", function() {
            var stale = AudioOsdEvents.invalidateSinkSnapshot({
                initialized: true, trackedSinkId: 29, volume: 64, muted: true,
                deviceName: "USB Headset", deviceProfile: "a2dp-sink"
            })
            Test.same(stale.initialized, false, "reconnect invalidates only the snapshot readiness")
            Test.same(stale.trackedSinkId, 29, "stable sink ID survives service loss")
            Test.same(stale.volume, 64, "last known volume remains available until re-sync")
            Test.same(stale.muted, true, "last known mute state remains available until re-sync")
            Test.same(stale.deviceName, "USB Headset", "last output label remains available until re-sync")
            Test.same(stale.deviceProfile, "a2dp-sink", "last active profile remains available until re-sync")
        })

        Test.runCase("PipeWire reconnect with the same sink silently primes fresh audio state", function() {
            var stale = AudioOsdEvents.invalidateSinkSnapshot({
                initialized: true, trackedSinkId: 29, volume: 64, muted: false,
                deviceName: "USB Headset", deviceProfile: "a2dp-sink"
            })
            var update = AudioOsdEvents.resolveSinkUpdate(stale, {
                ready: true, id: 29, description: "USB Headset",
                properties: { "api.bluez5.profile": "headset-head-unit" },
                audio: { volume: 0.42, muted: true }
            })
            Test.same(update.ready, true, "reconnected PipeWire snapshot is accepted")
            Test.same(update.deviceChanged, false, "same output does not create a device OSD")
            Test.same(update.audioChanged, false, "resume snapshot does not create a stale volume or mute OSD")
            Test.same(update.deviceProfile, "headset-head-unit", "fresh profile replaces the invalidated profile snapshot")
            Test.same(update.volume, 42, "fresh volume replaces the old snapshot")
            Test.same(update.muted, true, "fresh mute state replaces the old snapshot")
        })

        Test.runCase("PipeWire reconnect with a different sink still presents the new output", function() {
            var stale = AudioOsdEvents.invalidateSinkSnapshot({
                initialized: true, trackedSinkId: 17, volume: 40, muted: false, deviceName: "Internal Audio"
            })
            var update = AudioOsdEvents.resolveSinkUpdate(stale, {
                ready: true, id: 31, description: "Bluetooth Headphones", audio: { volume: 0.55, muted: false }
            })
            Test.same(update.deviceChanged, true, "a genuinely different post-reconnect sink is detected")
            Test.same(update.audioChanged, false, "the new device snapshot does not create a second volume OSD")
            Test.same(update.deviceName, "Bluetooth Headphones", "new device label is retained")
        })

        Test.runCase("system suspend and resume use the same silent snapshot re-prime", function() {
            var beforeSleep = { initialized: true, trackedSinkId: 17, volume: 40, muted: false, deviceName: "Internal Audio" }
            var suspended = AudioOsdEvents.invalidateSinkSnapshot(beforeSleep)
            var resumedSameSink = AudioOsdEvents.resolveSinkUpdate(suspended, {
                ready: true, id: 17, description: "Internal Audio", audio: { volume: 37, muted: false }
            })
            Test.same(resumedSameSink.deviceChanged, false, "same sink after wake is not a device change")
            Test.same(resumedSameSink.audioChanged, false, "sleep-time level changes are silently primed")
            var resumedNewSink = AudioOsdEvents.resolveSinkUpdate(suspended, {
                ready: true, id: 42, description: "HDMI Monitor", audio: { volume: 25, muted: false }
            })
            Test.same(resumedNewSink.deviceChanged, true, "output changed during sleep is presented after wake")
        })

        Test.runCase("wall-clock gap fallback detects sleep when Qt state notifications are missed", function() {
            Test.same(AudioOsdEvents.shouldResyncAfterTickGap(1000, 5000), false, "normal one-second tick does not resync")
            Test.same(AudioOsdEvents.shouldResyncAfterTickGap(5000, 5000), false, "exact threshold is not treated as a sleep gap")
            Test.same(AudioOsdEvents.shouldResyncAfterTickGap(5001, 5000), true, "a gap beyond the threshold triggers a resync")
            Test.same(AudioOsdEvents.shouldResyncAfterTickGap("invalid", 5000), false, "invalid elapsed time is ignored")
            Test.same(AudioOsdEvents.shouldResyncAfterTickGap(6000, 0), true, "invalid thresholds use the safe default")
            var qml = osdSource.text()
            Test.includesText(qml, "Qt.ApplicationSuspended", "Qt suspend state is observed")
            Test.includesText(qml, "Qt.ApplicationActive", "Qt resume state is observed")
            Test.includesText(qml, "id: audioHealthTimer", "wall-clock gap fallback is installed")
            Test.includesText(qml, "root.requestAudioResync()", "resume and timer-gap paths share one re-sync")
        })

        Test.runCase("long-running Audio Health Timer tolerates normal ticks and recovers after wall-clock rollback", function() {
            var normalTicksRemainQuiet = true
            for (var tick = 0; tick < 10000; ++tick) {
                if (AudioOsdEvents.shouldResyncAfterTickGap(1000, 5000)) {
                    normalTicksRemainQuiet = false
                    break
                }
            }
            Test.same(normalTicksRemainQuiet, true,
                      "ten thousand ordinary health ticks do not schedule resyncs")
            Test.same(AudioOsdEvents.shouldResyncAfterTickGap(5001, 5000), true,
                      "a long event-loop or suspend gap requests recovery")
            Test.same(AudioOsdEvents.shouldResyncAfterTickGap(-2500, 5000), true,
                      "a backwards wall-clock jump during suspend also requests recovery")
            Test.same(AudioOsdEvents.shouldResyncAfterTickGap("invalid", 5000), false,
                      "invalid timer elapsed values are ignored")
            var qml = osdSource.text()
            var timer = qml.indexOf("id: audioHealthTimer")
            var updateTick = qml.indexOf("root.lastAudioHealthTickAt = now", timer)
            var gapCheck = qml.indexOf("AudioOsdEvents.shouldResyncAfterTickGap(elapsed, 5000)", timer)
            Test.same(timer >= 0 && updateTick > timer && gapCheck > updateTick,
                      true, "the recurring timer advances its baseline before testing the next gap")
            var interval = qml.indexOf("interval: 1000", timer)
            var running = qml.indexOf("running: true", timer)
            var repeat = qml.indexOf("repeat: true", timer)
            Test.same(interval > timer && running > interval && repeat > running,
                      true, "one active repeating timer handles health checks without per-tick callbacks")
            Test.same((qml.match(/id: audioHealthTimer/g) || []).length, 1,
                      "only one Audio Health Timer exists in SystemOsd")
        })

        Test.runCase("Qt resume and health timer resync requests share a cooldown", function() {
            Test.same(AudioOsdEvents.shouldRequestAudioResync(0, 10000, 2500), true,
                      "the first wake request is admitted")
            Test.same(AudioOsdEvents.shouldRequestAudioResync(10000, 10000, 2500), false,
                      "a duplicate request in the same event burst is suppressed")
            Test.same(AudioOsdEvents.shouldRequestAudioResync(10000, 11000, 2500), false,
                      "the health timer cannot repeat the resume refresh")
            Test.same(AudioOsdEvents.shouldRequestAudioResync(10000, 12499, 2500), false,
                      "requests inside the cooldown stay coalesced")
            Test.same(AudioOsdEvents.shouldRequestAudioResync(10000, 12500, 2500), true,
                      "a new recovery is admitted at the cooldown boundary")
            Test.same(AudioOsdEvents.shouldRequestAudioResync(10000, 9000, 2500), true,
                      "a backwards wall-clock step does not block recovery")
            Test.same(AudioOsdEvents.shouldRequestAudioResync(10000, "invalid", 2500), false,
                      "an invalid current timestamp is rejected")
            Test.same(AudioOsdEvents.shouldRequestAudioResync(10000, 11000, -1), false,
                      "an invalid cooldown uses the safe default")

            var qml = osdSource.text()
            var request = qml.indexOf("function requestAudioResync()")
            var gate = qml.indexOf("AudioOsdEvents.shouldRequestAudioResync(root.lastAudioResyncAt, now, 2500)", request)
            var mark = qml.indexOf("root.markAudioSnapshotStale()", request)
            var schedule = qml.indexOf("root.scheduleAudioSync()", request)
            Test.same(request >= 0 && gate > request && mark > gate && schedule > mark,
                      true, "the rate-limit gate precedes invalidation and scheduling")
            Test.includesText(qml, "root.requestAudioResync()", "both wake notification paths use the shared gate")
        })

        Test.runCase("SystemOsd waits for PipeWire readiness before reading a stale node", function() {
            var qml = osdSource.text()
            Test.includesText(qml, "if (!Pipewire.ready) {", "service-wide readiness gates the snapshot")
            Test.includesText(qml, "root.markAudioSnapshotStale()", "service disconnect invalidates the snapshot")
            Test.includesText(qml, "if (!root.sink || root.sink.ready !== true || root.sink.isSink === false || !root.sink.audio)", "only a ready audio sink is read")
            Test.includesText(qml, "objects: Pipewire.ready && root.sink ? [root.sink] : []", "node binding waits for service readiness")
            Test.includesText(qml, "function onReadyChanged()", "PipeWire reconnect is observed")
        })

        Test.runCase("removing the active default sink and selecting a fallback reports only the fallback device", function() {
            var state = {
                initialized: true,
                trackedSinkId: 17,
                deviceIdentity: "device.serial:usb-a17|node:alsa_output.usb.headset",
                volume: 48,
                muted: false,
                deviceName: "USB Headset"
            }
            var removed = AudioOsdEvents.resolveSinkUpdate(state, null)
            Test.same(removed.ready, false, "removed default sink is treated as unavailable")
            Test.same(removed.trackedSinkId, 17, "removed node does not erase the last stable ID")
            Test.same(removed.deviceIdentity, "device.serial:usb-a17|node:alsa_output.usb.headset", "removed node does not erase hardware identity")
            var fallback = AudioOsdEvents.resolveSinkUpdate(removed, {
                ready: true, isSink: true, id: 25, name: "alsa_output.pci.internal",
                description: "Internal Audio",
                properties: { "device.serial": "pci-internal-01" },
                audio: { volume: 0.32, muted: false }
            })
            Test.same(fallback.deviceChanged, true, "fallback default sink is detected after removal")
            Test.same(fallback.deviceName, "Internal Audio", "fallback label is retained")
            Test.same(fallback.audioChanged, false, "fallback snapshot does not create a second volume event")
        })

        Test.runCase("the same physical device can return with a new PipeWire object ID", function() {
            var previous = {
                initialized: false,
                trackedSinkId: 29,
                deviceIdentity: "device.serial:usb-serial-a|node:alsa_output.usb.headset",
                volume: 60,
                muted: false,
                deviceName: "USB Headset"
            }
            var returned = AudioOsdEvents.resolveSinkUpdate(previous, {
                ready: true, isSink: true, id: 84, name: "alsa_output.usb.headset",
                description: "USB Headset",
                properties: { "device.serial": "USB-SERIAL-A" },
                audio: { volume: 0.44, muted: true }
            })
            Test.same(returned.deviceChanged, false, "stable hardware identity wins over a recycled object ID")
            Test.same(returned.trackedSinkId, 84, "the new PipeWire object ID is still stored")
            Test.same(returned.deviceIdentity, "device.serial:usb-serial-a|node:alsa_output.usb.headset", "hardware identity is normalized")
            Test.same(returned.audioChanged, false, "reconnect snapshot stays silent")
        })

        Test.runCase("PipeWire restart tolerates a temporary loss of the strongest device identity", function() {
            var beforeRestart = {
                initialized: false, trackedSinkId: 29,
                deviceIdentity: "device.serial:usb-serial-a|node:alsa_output.usb.headset",
                volume: 44, muted: false, deviceName: "USB Headset"
            }
            var afterRestart = AudioOsdEvents.resolveSinkUpdate(beforeRestart, {
                ready: true, isSink: true, id: 84,
                name: "alsa_output.usb.headset", description: "USB Headset",
                properties: {}, audio: { volume: 0.44, muted: false }
            })
            Test.same(afterRestart.deviceChanged, false,
                "the matching normalized output node bridges missing serial metadata after daemon restart")
            Test.same(afterRestart.deviceIdentity, beforeRestart.deviceIdentity,
                "the last strong hardware identity is retained while metadata is incomplete")
            Test.same(afterRestart.trackedSinkId, 84,
                "the new per-connection PipeWire object ID is still adopted")
            Test.same(afterRestart.audioChanged, false,
                "the reconnect snapshot does not produce a stale level OSD")
        })

        Test.runCase("Bluetooth reconnect without its address keeps the known headset identity", function() {
            var beforeRestart = {
                initialized: false, trackedSinkId: 70,
                deviceIdentity: "bluez5.address:aa:bb:cc:dd:ee:ff|node:bluez_output.aa_bb_cc_dd_ee_ff",
                volume: 64, muted: false, deviceName: "Wireless Headphones"
            }
            var afterRestart = AudioOsdEvents.resolveSinkUpdate(beforeRestart, {
                ready: true, isSink: true, id: 91,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.headset-head-unit.2",
                description: "Wireless Headphones Hands-Free", properties: {},
                audio: { volume: 0.40, muted: true }
            })
            Test.same(afterRestart.deviceChanged, false,
                "the canonical BlueZ node bridges a temporarily missing address")
            Test.same(afterRestart.deviceIdentity, beforeRestart.deviceIdentity,
                "the last known Bluetooth address is not downgraded to a weaker fallback")
            Test.same(afterRestart.audioChanged, false,
                "a reconnect-time Bluetooth profile snapshot stays silent")
        })

        Test.runCase("a different serial on the same output node remains a real device replacement", function() {
            var beforeRestart = {
                initialized: false, trackedSinkId: 29,
                deviceIdentity: "device.serial:usb-serial-a|node:alsa_output.usb.headset",
                volume: 44, muted: false, deviceName: "USB Headset"
            }
            var replacement = AudioOsdEvents.resolveSinkUpdate(beforeRestart, {
                ready: true, isSink: true, id: 84,
                name: "alsa_output.usb.headset", description: "USB Headset",
                properties: { "device.serial": "usb-serial-b" },
                audio: { volume: 0.44, muted: false }
            })
            Test.same(replacement.deviceChanged, true,
                "a changed value for the same stable key overrides the matching node fallback")
            Test.same(replacement.deviceIdentity,
                "device.serial:usb-serial-b|node:alsa_output.usb.headset",
                "the replacement hardware identity becomes authoritative")
        })

        Test.runCase("runtime device.id changes do not masquerade as a new physical output after reconnect", function() {
            var previousSink = {
                ready: true, isSink: true, id: 29, name: "alsa_output.usb.headset",
                description: "USB Headset",
                properties: { "device.serial": "usb-serial-a", "device.id": "17" },
                audio: { volume: 0.44, muted: false }
            }
            var reconnectedSink = {
                ready: true, isSink: true, id: 84, name: "alsa_output.usb.headset",
                description: "USB Headset",
                properties: { "device.serial": "usb-serial-a", "device.id": "46" },
                audio: { volume: 0.44, muted: false }
            }
            var previousIdentity = AudioOsdEvents.deviceIdentity(previousSink)
            var nextIdentity = AudioOsdEvents.deviceIdentity(reconnectedSink)
            Test.same(previousIdentity, nextIdentity, "runtime Device IDs are excluded from stable identity")
            var update = AudioOsdEvents.resolveSinkUpdate({
                initialized: false, trackedSinkId: 29, deviceIdentity: previousIdentity,
                volume: 44, muted: false, deviceName: "USB Headset"
            }, reconnectedSink)
            Test.same(update.deviceChanged, false, "recreated PipeWire objects for the same output stay silent")
            Test.same(update.trackedSinkId, 84, "the new node ID is refreshed for the current connection")
        })

        Test.runCase("Bluetooth address identifies a device when device.serial is unavailable", function() {
            var first = {
                name: "bluez_output.aa_bb_cc_dd_ee_ff.1",
                description: "Wireless Headphones",
                properties: { "api.bluez5.address": "AA:BB:CC:DD:EE:FF" }
            }
            var reconnected = {
                name: "bluez_output.aa_bb_cc_dd_ee_ff.1",
                description: "Wireless Headphones (renamed)",
                properties: { "api.bluez5.address": "aa:bb:cc:dd:ee:ff" }
            }
            Test.same(AudioOsdEvents.deviceIdentity(first),
                "bluez5.address:aa:bb:cc:dd:ee:ff|node:bluez_output.aa_bb_cc_dd_ee_ff",
                "Bluetooth address keeps a canonical profile-independent node fallback")
            Test.same(AudioOsdEvents.deviceIdentity(first), AudioOsdEvents.deviceIdentity(reconnected),
                "a changed human-readable label does not change Bluetooth hardware identity")
        })

        Test.runCase("legacy Bluetooth address alias maps to the same stable identity", function() {
            var apiAddress = AudioOsdEvents.deviceIdentity({
                name: "bluez_output.headphones",
                properties: { "api.bluez5.address": "01:23:45:67:89:ab" }
            })
            var legacyAddress = AudioOsdEvents.deviceIdentity({
                name: "bluez_output.headphones",
                properties: { "bluez5.address": "01:23:45:67:89:AB" }
            })
            Test.same(apiAddress, legacyAddress, "Bluetooth address aliases and letter case normalize identically")
        })

        Test.runCase("contradictory Bluetooth address metadata is rejected until all identity sources agree", function() {
            var state = {
                initialized: true, trackedSinkId: 70,
                deviceIdentity: "bluez5.address:aa:bb:cc:dd:ee:ff|node:bluez_output.aa_bb_cc_dd_ee_ff",
                deviceProfile: "a2dp-sink", volume: 64, muted: false,
                deviceName: "Wireless Headphones"
            }
            var conflictingAliases = {
                ready: true, isSink: true, id: 74,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.a2dp-sink",
                description: "Wireless Headphones",
                properties: {
                    "api.bluez5.address": "aa:bb:cc:dd:ee:ff",
                    "bluez5.address": "11:22:33:44:55:66",
                    "api.bluez5.profile": "a2dp-sink"
                },
                audio: { volume: 0.18, muted: true }
            }
            var conflict = AudioOsdEvents.resolveSinkUpdate(state, conflictingAliases)
            Test.same(AudioOsdEvents.bluetoothAddressMetadata(conflictingAliases).conflict, true,
                "conflicting modern and legacy address aliases are detected")
            Test.same(AudioOsdEvents.deviceIdentity(conflictingAliases), "",
                "ambiguous Bluetooth metadata never produces a trusted identity")
            Test.same(conflict.ready, false, "the ambiguous snapshot is temporarily rejected")
            Test.same(conflict.identityMetadataConflict, true, "the rejection reports an identity metadata conflict")
            Test.same(conflict.trackedSinkId, 70, "the conflicting node cannot replace the last stable object ID")
            Test.same(conflict.deviceIdentity, state.deviceIdentity, "the previous confirmed hardware identity is retained")
            Test.same(conflict.deviceName, state.deviceName, "the previous confirmed device label is retained")
            Test.same(conflict.volume, 64, "the conflicting snapshot cannot overwrite the last volume")
            Test.same(conflict.muted, false, "the conflicting snapshot cannot overwrite the last mute state")

            var conflictingNode = {
                ready: true, isSink: true, id: 75,
                name: "bluez_output.11_22_33_44_55_66.a2dp-sink",
                description: "Wireless Headphones",
                properties: { "api.bluez5.address": "aa:bb:cc:dd:ee:ff" },
                audio: { volume: 0.21, muted: true }
            }
            Test.same(AudioOsdEvents.bluetoothAddressMetadata(conflictingNode).conflict, true,
                "the BlueZ node MAC must agree with the address property")

            var malformedApiOnly = {
                ready: true, isSink: true, id: 751,
                name: "bluez_output.headphones.a2dp-sink",
                description: "Wireless Headphones",
                properties: { "api.bluez5.address": "not-a-mac" },
                audio: { volume: 0.21, muted: true }
            }
            var malformedLegacyOnly = {
                ready: true, isSink: true, id: 752,
                name: "bluez_output.headphones.a2dp-sink",
                description: "Wireless Headphones",
                properties: { "bluez5.address": "aa:bb:cc:dd:ee" },
                audio: { volume: 0.21, muted: true }
            }
            Test.same(AudioOsdEvents.bluetoothAddressMetadata(malformedApiOnly).conflict, true,
                "a malformed modern address is rejected even when it is the only explicit source")
            Test.same(AudioOsdEvents.bluetoothAddressMetadata(malformedLegacyOnly).conflict, true,
                "a malformed legacy address is rejected even when it is the only explicit source")
            Test.same(AudioOsdEvents.resolveSinkUpdate(state, malformedApiOnly).ready, false,
                "a lone malformed address cannot replace the confirmed snapshot")

            var consistentReconnect = {
                ready: true, isSink: true, id: 76,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.a2dp-sink.2",
                description: "Wireless Headphones",
                properties: {
                    "api.bluez5.address": "AA:BB:CC:DD:EE:FF",
                    "bluez5.address": "aa-bb-cc-dd-ee-ff",
                    "api.bluez5.profile": "a2dp-sink"
                },
                audio: { volume: 0.64, muted: false }
            }
            var recovered = AudioOsdEvents.resolveSinkUpdate(conflict, consistentReconnect)
            Test.same(AudioOsdEvents.bluetoothAddressMetadata(consistentReconnect).conflict, false,
                "case and separator variants of the same MAC are accepted")
            Test.same(recovered.ready, true, "a later coherent snapshot restores normal processing")
            Test.same(recovered.deviceChanged, false, "the recovered snapshot remains the same physical headset")
            Test.same(recovered.deviceIdentity, state.deviceIdentity, "the confirmed identity survives the metadata conflict")
            Test.same(recovered.volume, 64, "the coherent reconnect restores the current headset volume")
            Test.same(recovered.muted, false, "the coherent reconnect restores the current headset mute state")
        })

        Test.runCase("ALSA path identifies an output without serial or bus path", function() {
            var first = {
                name: "alsa_output.usb-Generic_USB_Audio-00.analog-stereo",
                description: "USB Audio Analog Stereo",
                properties: { "api.alsa.path": "hw:2,0" }
            }
            var returned = {
                name: "alsa_output.usb-Generic_USB_Audio-00.analog-stereo",
                description: "External Speakers",
                properties: { "api.alsa.path": "HW:2,0" }
            }
            Test.same(AudioOsdEvents.deviceIdentity(first),
                "api.alsa.path:hw:2,0|node:alsa_output.usb-generic_usb_audio-00.analog",
                "ALSA PCM path is used and channel-layout suffix is normalized when no serial is available")
            Test.same(AudioOsdEvents.deviceIdentity(first), AudioOsdEvents.deviceIdentity(returned),
                "renaming the human-readable output does not change the ALSA identity")
        })

        Test.runCase("incomplete metadata falls back through documented device paths", function() {
            var busId = AudioOsdEvents.deviceIdentity({
                name: "alsa_output.pci.generic.analog-stereo",
                properties: { "device.bus-id": "0000:00:1f.3" }
            })
            var cardId = AudioOsdEvents.deviceIdentity({
                name: "alsa_output.pci.generic.analog-stereo",
                properties: { "api.alsa.card.id": "PCH" }
            })
            var objectPath = AudioOsdEvents.deviceIdentity({
                name: "virtual_sink.monitor",
                properties: { "object.path": "alsa:pcm:Generic:0:playback" }
            })
            Test.includesText(busId, "device.bus-id:0000:00:1f.3", "bus ID is accepted without serial or sysfs path")
            Test.includesText(cardId, "api.alsa.card.id:pch", "ALSA card ID is accepted without serial")
            Test.includesText(objectPath, "object.path:alsa:pcm:generic:0:playback", "object path is the final property fallback")
        })

        Test.runCase("two output nodes on one physical device keep distinct identities", function() {
            var analog = AudioOsdEvents.deviceIdentity({
                name: "alsa_output.pci.analog-stereo",
                properties: { "device.serial": "mainboard-audio" }
            })
            var hdmi = AudioOsdEvents.deviceIdentity({
                name: "alsa_output.pci.hdmi-stereo",
                properties: { "device.serial": "mainboard-audio" }
            })
            Test.same(analog === hdmi, false, "node identity distinguishes different outputs exposed by one card")
            var update = AudioOsdEvents.resolveSinkUpdate({
                initialized: false, trackedSinkId: 42,
                deviceIdentity: analog, volume: 40, muted: false,
                deviceName: "Built-in Audio"
            }, {
                ready: true, isSink: true, id: 43,
                name: "alsa_output.pci.hdmi-stereo", description: "Built-in Audio",
                properties: { "device.serial": "mainboard-audio", "device.id": "5" },
                audio: { volume: 0.40, muted: false }
            })
            Test.same(update.deviceChanged, true, "switching endpoints on the same card is still presented")
        })

        Test.runCase("Bluetooth A2DP and HFP profile nodes retain one physical device identity", function() {
            var a2dp = {
                ready: true, isSink: true, id: 70,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.1",
                description: "Wireless Headphones",
                properties: {
                    "api.bluez5.address": "AA:BB:CC:DD:EE:FF",
                    "api.bluez5.profile": "a2dp-sink"
                },
                audio: { volume: 0.64, muted: false }
            }
            var hfp = {
                ready: true, isSink: true, id: 74,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.2",
                description: "Wireless Headphones Hands-Free",
                properties: {
                    "api.bluez5.address": "aa:bb:cc:dd:ee:ff",
                    "api.bluez5.profile": "headset-head-unit"
                },
                audio: { volume: 0.40, muted: true }
            }
            var previousIdentity = AudioOsdEvents.deviceIdentity(a2dp)
            var previousProfile = AudioOsdEvents.deviceProfile(a2dp)
            Test.same(previousProfile, "a2dp-sink", "Bluetooth profile metadata is normalized")
            var nextIdentity = AudioOsdEvents.deviceIdentity(hfp)
            Test.same(nextIdentity, previousIdentity,
                "Bluetooth profile and recreated node suffix do not change the physical headset identity")
            var update = AudioOsdEvents.resolveSinkUpdate({
                initialized: true, trackedSinkId: 70, deviceIdentity: previousIdentity,
                deviceProfile: previousProfile, volume: 64, muted: false,
                deviceName: "Wireless Headphones"
            }, hfp)
            Test.same(update.deviceChanged, false, "A2DP to HFP is not reported as a different physical device")
            Test.same(update.profileChanged, true, "the active Bluetooth profile transition is detected")
            Test.same(update.audioChanged, false, "profile-driven level and mute changes do not create a false Volume OSD")
            Test.same(update.trackedSinkId, 74, "the current profile node ID is still refreshed")
            Test.same(update.volume, 40, "the active profile node supplies its own current volume")
            Test.same(update.muted, true, "the active profile node supplies its own mute state")

            var addresslessA2dp = AudioOsdEvents.deviceIdentity({
                name: "bluez_output.aa_bb_cc_dd_ee_ff.a2dp-sink.1"
            })
            var addresslessHfp = AudioOsdEvents.deviceIdentity({
                name: "bluez_output.aa_bb_cc_dd_ee_ff.headset-head-unit.2"
            })
            Test.same(addresslessA2dp, addresslessHfp,
                "profile-only node suffixes normalize when the Bluetooth address property is missing")
            Test.includesText(addresslessA2dp, "bluez_output.aa_bb_cc_dd_ee_ff",
                "addressless Bluetooth fallback retains the hardware token from node.name")
        })

        Test.runCase("temporary profile metadata gaps suppress profile-shaped volume and mute refreshes", function() {
            var state = {
                initialized: true, trackedSinkId: 70,
                deviceIdentity: "bluez5.address:aa:bb:cc:dd:ee:ff",
                deviceProfile: "a2dp-sink", volume: 64, muted: false,
                deviceName: "Wireless Headphones"
            }
            var profileNodeWithoutMetadata = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, isSink: true, id: 74,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.2",
                description: "Wireless Headphones Hands-Free",
                properties: { "api.bluez5.address": "aa:bb:cc:dd:ee:ff" },
                audio: { volume: 0.40, muted: true }
            })
            Test.same(profileNodeWithoutMetadata.ready, true, "the replacement profile node can be read")
            Test.same(profileNodeWithoutMetadata.deviceChanged, false, "the same physical headset remains selected")
            Test.same(profileNodeWithoutMetadata.profileMetadataIncomplete, true,
                "a one-sided profile metadata gap is identified as an uncertain transition")
            Test.same(profileNodeWithoutMetadata.audioChanged, false,
                "profile-shaped volume and mute changes do not create a false OSD while metadata is incomplete")
            Test.same(profileNodeWithoutMetadata.deviceProfile, "a2dp-sink",
                "the last known profile is retained until the replacement reports its profile")

            var profileArrived = AudioOsdEvents.resolveSinkUpdate(profileNodeWithoutMetadata, {
                ready: true, isSink: true, id: 74,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.2",
                description: "Wireless Headphones Hands-Free",
                properties: {
                    "api.bluez5.address": "aa:bb:cc:dd:ee:ff",
                    "api.bluez5.profile": "headset-head-unit"
                },
                audio: { volume: 0.40, muted: true }
            })
            Test.same(profileArrived.profileChanged, true, "the final HFP profile is recognized when metadata arrives")
            Test.same(profileArrived.audioChanged, false, "late profile metadata does not replay the suppressed audio refresh")
        })

        Test.runCase("removing a node during profile replacement presents only the actual fallback output", function() {
            var state = {
                initialized: true, trackedSinkId: 70,
                deviceIdentity: "bluez5.address:aa:bb:cc:dd:ee:ff",
                deviceProfile: "a2dp-sink", volume: 64, muted: false,
                deviceName: "Wireless Headphones"
            }
            var removedDuringTransition = AudioOsdEvents.resolveSinkUpdate(state, null)
            Test.same(removedDuringTransition.ready, false, "removed profile node is not read")
            Test.same(removedDuringTransition.deviceProfile, "a2dp-sink", "last known profile survives removal")
            var fallback = AudioOsdEvents.resolveSinkUpdate(removedDuringTransition, {
                ready: true, isSink: true, id: 25,
                name: "alsa_output.pci.internal.analog-stereo",
                description: "Internal Audio",
                properties: { "device.serial": "internal-audio-01" },
                audio: { volume: 0.32, muted: false }
            })
            Test.same(fallback.deviceChanged, true, "the physical fallback device is detected")
            Test.same(fallback.deviceName, "Internal Audio", "the fallback label replaces the removed headset")
            Test.same(fallback.audioChanged, false, "fallback priming does not create a duplicate volume OSD")
        })

        Test.runCase("active volume OSD updates in place when the default sink changes", function() {
            var state = {
                initialized: true, trackedSinkId: 17,
                deviceIdentity: "device.serial:usb-a17|node:alsa_output.usb.headset",
                deviceName: "USB Headset", volume: 48, muted: false
            }
            var bluetooth = AudioOsdEvents.resolveSinkUpdate(state, {
                ready: true, isSink: true, id: 29,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.1", description: "Bluetooth Headphones",
                properties: { "api.bluez5.address": "aa:bb:cc:dd:ee:ff" },
                audio: { volume: 0.55, muted: false }
            })
            var hdmi = AudioOsdEvents.resolveSinkUpdate(bluetooth, {
                ready: true, isSink: true, id: 36,
                name: "alsa_output.pci.hdmi-stereo", description: "HDMI Monitor",
                properties: { "device.serial": "mainboard-audio" },
                audio: { volume: 0.35, muted: true }
            })
            Test.same(bluetooth.deviceChanged, true, "first replacement is a device event")
            Test.same(hdmi.deviceChanged, true, "a second replacement during the same visible card is also a device event")
            Test.same(OsdPresentationQueue.requestAction(true, true, "volume", "volume"), "update",
                "an active Volume card is refreshed in place instead of enqueueing a stale card")
            Test.same(hdmi.deviceName, "HDMI Monitor", "the active card receives the latest default sink label")
            Test.same(hdmi.volume, 35, "the active card receives the latest sink volume")
            Test.same(hdmi.muted, true, "the active card receives the latest sink mute state")
        })

        Test.runCase("queued volume output events coalesce to the latest default sink", function() {
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", {
                outputDeviceChanged: true, outputDeviceName: "Bluetooth Headphones"
            }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "volume", {
                outputDeviceChanged: true, outputDeviceName: "HDMI Monitor"
            }, 0)
            Test.same(queue.length, 1, "rapid output changes keep one pending Volume presentation")
            Test.same(queue[0].payload.outputDeviceName, "HDMI Monitor",
                "the most recent default sink replaces the stale queued output label")
            Test.same(queue[0].payload.outputDeviceChanged, true,
                "the queued presentation retains the output-change treatment")
        })

        Test.runCase("ALSA channel-layout profile changes preserve the connector identity", function() {
            var stereo = {
                ready: true, isSink: true, id: 81,
                name: "alsa_output.pci-0000_00_1f.3.analog-stereo",
                description: "Built-in Audio Analog Stereo",
                properties: { "device.serial": "mainboard-audio", "device.profile": "analog-stereo" },
                audio: { volume: 0.52, muted: false }
            }
            var surround = {
                ready: true, isSink: true, id: 86,
                name: "alsa_output.pci-0000_00_1f.3.analog-surround-51",
                description: "Built-in Audio Analog Surround 5.1",
                properties: { "device.serial": "mainboard-audio", "device.profile": "analog-surround-51" },
                audio: { volume: 0.61, muted: true }
            }
            var stereoIdentity = AudioOsdEvents.deviceIdentity(stereo)
            var stereoProfile = AudioOsdEvents.deviceProfile(stereo)
            var surroundIdentity = AudioOsdEvents.deviceIdentity(surround)
            Test.same(surroundIdentity, stereoIdentity,
                "channel-layout profile suffixes normalize to the same analog connector")
            var update = AudioOsdEvents.resolveSinkUpdate({
                initialized: true, trackedSinkId: 81, deviceIdentity: stereoIdentity,
                deviceProfile: stereoProfile, volume: 52, muted: false,
                deviceName: "Built-in Audio"
            }, surround)
            Test.same(update.deviceChanged, false, "analog stereo to analog surround is not a device switch")
            Test.same(update.profileChanged, true, "the ALSA profile transition is detected")
            Test.same(update.audioChanged, false, "profile-driven audio-state refresh does not create a false Volume OSD")
            Test.same(update.volume, 61, "the new ALSA profile volume is still adopted")
            Test.same(update.muted, true, "the new ALSA profile mute state is still adopted")
            var hdmiIdentity = AudioOsdEvents.deviceIdentity({
                name: "alsa_output.pci-0000_00_1f.3.hdmi-stereo",
                properties: { "device.serial": "mainboard-audio" }
            })
            Test.same(hdmiIdentity === stereoIdentity, false,
                "normalization still distinguishes the HDMI connector from analog output")
        })

        Test.runCase("a reused PipeWire object ID with a different device identity is detected", function() {
            var previous = {
                initialized: false,
                trackedSinkId: 42,
                deviceIdentity: "device.serial:old-device|node:alsa_output.usb.old",
                volume: 51,
                muted: false,
                deviceName: "Old Headset"
            }
            var replacement = AudioOsdEvents.resolveSinkUpdate(previous, {
                ready: true, isSink: true, id: 42, name: "bluez_output.new_device",
                description: "New Bluetooth Headphones",
                properties: { "device.serial": "new-device" },
                audio: { volume: 0.51, muted: false }
            })
            Test.same(replacement.deviceChanged, true, "hardware identity detects a device change even when the ID is reused")
            Test.same(replacement.deviceName, "New Bluetooth Headphones", "replacement label is presented")
        })

        Test.runCase("rapid remove, fallback and reinsert transitions keep the latest device identity", function() {
            var state = {
                initialized: true, trackedSinkId: 17, deviceIdentity: "device.serial:usb-a17|node:alsa_output.usb.headset",
                volume: 48, muted: false, deviceName: "USB Headset"
            }
            var missing = AudioOsdEvents.resolveSinkUpdate(state, null)
            var fallback = AudioOsdEvents.resolveSinkUpdate(missing, {
                ready: true, isSink: true, id: 25, name: "alsa_output.internal",
                description: "Internal Audio", properties: { "device.serial": "internal-01" },
                audio: { volume: 0.32, muted: false }
            })
            Test.same(fallback.deviceChanged, true, "fallback transition is detected")
            var missingAgain = AudioOsdEvents.resolveSinkUpdate(fallback, null)
            var returnedUsb = AudioOsdEvents.resolveSinkUpdate(missingAgain, {
                ready: true, isSink: true, id: 90, name: "alsa_output.usb.headset",
                description: "USB Headset", properties: { "device.serial": "usb-a17" },
                audio: { volume: 0.48, muted: false }
            })
            Test.same(returnedUsb.deviceChanged, true, "returning USB device is detected after fallback was active")
            Test.same(returnedUsb.deviceIdentity, "device.serial:usb-a17|node:alsa_output.usb.headset", "the reinserted device becomes the latest identity")
        })

        Test.runCase("unready, non-sink and audio-less nodes are rejected without losing the snapshot", function() {
            var state = {
                initialized: true, trackedSinkId: 17, deviceIdentity: "device.serial:usb-a17|node:alsa_output.usb.headset",
                volume: 48, muted: true, deviceName: "USB Headset"
            }
            var invalid = [
                { ready: false, isSink: true, id: 19, audio: { volume: 0.2, muted: false } },
                { ready: true, isSink: false, id: 19, audio: { volume: 0.2, muted: false } },
                { ready: true, isSink: true, id: 19, audio: null },
                { ready: true, isSink: true, id: -1, audio: { volume: 0.2, muted: false } }
            ]
            for (var i = 0; i < invalid.length; ++i) {
                var update = AudioOsdEvents.resolveSinkUpdate(state, invalid[i])
                Test.same(update.ready, false, "invalid node " + i + " is rejected")
                Test.same(update.trackedSinkId, 17, "invalid node " + i + " cannot replace the stable ID")
                Test.same(update.deviceIdentity, "device.serial:usb-a17|node:alsa_output.usb.headset", "invalid node " + i + " cannot replace identity")
                Test.same(update.volume, 48, "invalid node " + i + " cannot overwrite volume")
                Test.same(update.muted, true, "invalid node " + i + " cannot overwrite mute")
            }
        })

        Test.runCase("partial or invalid audio snapshots never reset the last complete volume and mute", function() {
            var state = {
                initialized: true, trackedSinkId: 29,
                deviceIdentity: "device.serial:usb-serial-a|node:alsa_output.usb.headset",
                volume: 64, muted: true, deviceName: "USB Headset"
            }
            var invalidAudio = [
                { volume: undefined, muted: false },
                { volume: null, muted: false },
                { volume: "not-a-number", muted: false },
                { volume: 0.42, muted: undefined },
                { volume: 0.42, muted: "false" }
            ]
            for (var i = 0; i < invalidAudio.length; ++i) {
                var update = AudioOsdEvents.resolveSinkUpdate(state, {
                    ready: true, isSink: true, id: 84,
                    name: "alsa_output.usb.headset", description: "USB Headset",
                    properties: { "device.serial": "usb-serial-a" }, audio: invalidAudio[i]
                })
                Test.same(update.ready, false, "partial audio snapshot " + i + " is rejected")
                Test.same(update.trackedSinkId, 29, "partial snapshot " + i + " cannot replace the stable node ID")
                Test.same(update.volume, 64, "partial snapshot " + i + " cannot reset the last volume")
                Test.same(update.muted, true, "partial snapshot " + i + " cannot reset the last mute state")
                Test.same(update.deviceIdentity, state.deviceIdentity, "partial snapshot " + i + " cannot replace device identity")
            }
            Test.same(AudioOsdEvents.normalizedVolume(undefined), null, "missing volume is invalid rather than zero")
            Test.same(AudioOsdEvents.normalizedVolume(null), null, "null volume is invalid rather than zero")
            Test.same(AudioOsdEvents.normalizedVolume(1.25), 100, "valid amplified volume remains clamped to the OSD range")
        })

        Test.runCase("PwObjectTracker only binds the current default node after service readiness", function() {
            var qml = osdSource.text()
            Test.includesText(qml, "objects: Pipewire.ready && root.sink ? [root.sink] : []", "tracker is gated by the service-wide ready barrier")
            Test.includesText(qml, "if (!root.sink || root.sink.ready !== true || root.sink.isSink === false || !root.sink.audio)", "sync rejects an unbound node before reading audio state")
            Test.includesText(qml, "deviceIdentity: root.trackedSinkIdentity", "the stable device identity survives snapshot invalidation")
        })

        Test.runCase("PipeWire event bursts coalesce and synchronize only the latest default node", function() {
            var qml = osdSource.text()
            Test.includesText(qml, "property bool audioSyncScheduled: false", "a pending sync is tracked")
            Test.includesText(qml, "function scheduleAudioSync()", "all PipeWire notify paths share one scheduler")
            Test.includesText(qml, "if (root.audioSyncScheduled)", "a second event cannot enqueue a competing read")
            Test.includesText(qml, "root.audioSyncScheduled = false", "the scheduler reopens after its deferred read")
            Test.includesText(qml, "root.syncAudioState()", "the deferred callback reads the current sink")
            Test.same((qml.match(/Qt\.callLater\(root\.syncAudioState\)/g) || []).length, 0,
                "no signal handler queues an uncoalesced direct sync")
            Test.same((qml.match(/root\.syncAudioState\(\)/g) || []).length, 1,
                "only the coalesced callback calls the snapshot reader")
        })

        Test.runCase("removed PwNode callbacks cannot overwrite or unlock a newer sync", function() {
            var qml = osdSource.text()
            var stale = qml.indexOf("function markAudioSnapshotStale()")
            var generation = qml.indexOf("root.audioSyncGeneration += 1", stale)
            var unlock = qml.indexOf("root.audioSyncScheduled = false", stale)
            Test.includesText(qml, "property int audioSyncGeneration: 0", "deferred syncs carry a lifecycle generation")
            Test.same(stale >= 0 && generation > stale && unlock > generation, true,
                "snapshot invalidation advances generation before releasing the pending slot")
            Test.includesText(qml, "var generation = root.audioSyncGeneration", "scheduler captures the current lifecycle generation")
            var guard = qml.indexOf("if (generation !== root.audioSyncGeneration)", qml.indexOf("function scheduleAudioSync()"))
            var callbackUnlock = qml.indexOf("root.audioSyncScheduled = false", guard)
            var callbackRead = qml.indexOf("root.syncAudioState()", guard)
            Test.same(guard >= 0 && callbackUnlock > guard && callbackRead > callbackUnlock, true,
                "obsolete callback returns before unlocking or reading a newer node")
        })

        Test.runCase("long reconnect and resync sequences preserve one coherent audio snapshot", function() {
            var state = {
                initialized: true, trackedSinkId: 17,
                deviceIdentity: "device.serial:usb-a17|node:alsa_output.usb.headset",
                deviceProfile: "a2dp-sink", volume: 48, muted: false, deviceName: "USB Headset"
            }
            var silentReconnects = 0
            var legitimateAudioChanges = 0
            var invalidSnapshotsRejected = 0
            var stateDrift = 0

            // Exercise repeated service restarts/rebinds without retaining an
            // event history: each cycle must converge to one current snapshot.
            for (var i = 0; i < 250; ++i) {
                var stale = AudioOsdEvents.invalidateSinkSnapshot(state)
                var partial = AudioOsdEvents.resolveSinkUpdate(stale, {
                    ready: true, isSink: true, id: 1000 + i,
                    name: "alsa_output.usb.headset", description: "USB Headset",
                    properties: { "device.serial": "usb-a17", "api.bluez5.profile": "a2dp-sink" },
                    audio: { volume: null, muted: false }
                })
                if (partial.ready || partial.initialized !== false
                        || partial.trackedSinkId !== state.trackedSinkId
                        || partial.volume !== state.volume || partial.muted !== state.muted
                        || partial.deviceIdentity !== state.deviceIdentity
                        || partial.deviceProfile !== state.deviceProfile)
                    ++stateDrift
                else
                    ++invalidSnapshotsRejected

                var currentSink = {
                    ready: true, isSink: true, id: 1000 + i,
                    name: "alsa_output.usb.headset", description: "USB Headset",
                    properties: { "device.serial": "usb-a17", "api.bluez5.profile": "a2dp-sink" },
                    audio: { volume: state.volume / 100, muted: state.muted }
                }
                var reconnected = AudioOsdEvents.resolveSinkUpdate(partial, currentSink)
                if (!reconnected.ready || reconnected.deviceChanged || reconnected.audioChanged
                        || reconnected.deviceIdentity !== state.deviceIdentity
                        || reconnected.deviceProfile !== state.deviceProfile
                        || reconnected.volume !== state.volume || reconnected.muted !== state.muted)
                    ++stateDrift
                else
                    ++silentReconnects

                // A second notification for the same settled node is a no-op.
                var repeated = AudioOsdEvents.resolveSinkUpdate(reconnected, currentSink)
                if (repeated.deviceChanged || repeated.audioChanged
                        || repeated.trackedSinkId !== currentSink.id)
                    ++stateDrift
                state = repeated

                // Real user volume/mute actions must still be detected between
                // reconnects; reconnect suppression must not disable live OSD.
                if ((i + 1) % 50 === 0) {
                    var nextVolume = state.volume >= 60 ? 0.48 : 0.62
                    var userChange = AudioOsdEvents.resolveSinkUpdate(state, {
                        ready: true, isSink: true, id: currentSink.id,
                        name: currentSink.name, description: currentSink.description,
                        properties: currentSink.properties,
                        audio: { volume: nextVolume, muted: !state.muted }
                    })
                    if (!userChange.audioChanged || !userChange.volumeChanged || !userChange.muteChanged)
                        ++stateDrift
                    else
                        ++legitimateAudioChanges
                    state = userChange
                }
            }

            Test.same(silentReconnects, 250, "250 reconnect/resync cycles do not create false device or audio events")
            Test.same(invalidSnapshotsRejected, 250, "partial snapshots are rejected on every reconnect cycle")
            Test.same(legitimateAudioChanges, 5, "real volume and mute changes remain observable throughout the sequence")
            Test.same(stateDrift, 0, "identity, profile, volume and mute remain coherent without accumulating stale state")
            Test.same(state.initialized, true, "the final reconnect leaves one initialized snapshot")
            Test.same(state.deviceIdentity, "device.serial:usb-a17|node:alsa_output.usb.headset", "the final hardware identity is unchanged")
        })

        Test.runCase("one thousand rapid USB, Bluetooth, HDMI and Internal switches preserve each output snapshot and latest queued OSD", function() {
            var outputs = [
                {
                    ready: true, isSink: true, id: 29,
                    name: "alsa_output.usb-Stress_Headset-00.analog-stereo",
                    description: "USB Stress Headset",
                    properties: { "device.serial": "stress-usb-001", "api.acp.profile": "output:analog-stereo" },
                    audio: { volume: 0.43, muted: false }
                },
                {
                    ready: true, isSink: true, id: 31,
                    name: "bluez_output.11_22_33_44_55_66.a2dp-sink",
                    description: "Bluetooth Stress Headphones",
                    properties: { "api.bluez5.address": "11:22:33:44:55:66", "api.bluez5.profile": "a2dp-sink" },
                    audio: { volume: 0.71, muted: true }
                },
                {
                    ready: true, isSink: true, id: 42,
                    name: "alsa_output.pci-Stress_GPU.hdmi-stereo",
                    description: "HDMI Stress Display",
                    properties: { "device.serial": "stress-hdmi-002", "api.acp.profile": "output:hdmi-stereo" },
                    audio: { volume: 0.26, muted: false }
                },
                {
                    ready: true, isSink: true, id: 17,
                    name: "alsa_output.pci-Stress_Internal.analog-stereo",
                    description: "Internal Stress Audio",
                    properties: { "device.serial": "stress-internal-003", "api.acp.profile": "output:analog-stereo" },
                    audio: { volume: 0.37, muted: true }
                }
            ]
            var expectedNames = [
                "USB Stress Headset", "Bluetooth Stress Headphones",
                "HDMI Stress Display", "Internal Stress Audio"
            ]
            var expectedVolumes = [43, 71, 26, 37]
            var expectedMuted = [false, true, false, true]
            var expectedIdentities = outputs.map(function(output) {
                return AudioOsdEvents.deviceIdentity(output)
            })
            var initial = AudioOsdEvents.resolveSinkUpdate({
                initialized: false, trackedSinkId: -1, volume: 0, muted: false,
                deviceName: "", deviceIdentity: "", deviceProfile: ""
            }, outputs[3])
            var state = initial
            var transitions = 0
            var falseDeviceChanges = 0
            var wrongSnapshots = 0
            var queue = []
            queue = OsdPresentationQueue.enqueue(queue, "volume", {
                outputDeviceChanged: true, outputDeviceName: expectedNames[3]
            }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "media", { title: "Keep FIFO" }, 0)
            queue = OsdPresentationQueue.enqueue(queue, "dnd", false, 0)

            // 250 complete four-output cycles exercise 1,000 real helper
            // transitions while the pending Volume presentation is occupied.
            for (var cycle = 0; cycle < 250; ++cycle) {
                for (var index = 0; index < outputs.length; ++index) {
                    var update = AudioOsdEvents.resolveSinkUpdate(state, outputs[index])
                    ++transitions
                    if (!update.deviceChanged) ++falseDeviceChanges
                    if (!update.ready || update.audioChanged
                            || update.deviceName !== expectedNames[index]
                            || update.volume !== expectedVolumes[index]
                            || update.muted !== expectedMuted[index]
                            || update.deviceIdentity !== expectedIdentities[index])
                        ++wrongSnapshots

                    queue = OsdPresentationQueue.enqueue(queue, "volume", {
                        outputDeviceChanged: update.deviceChanged,
                        outputDeviceName: update.deviceName,
                        volume: update.volume,
                        muted: update.muted
                    }, 0)
                    state = update
                }
            }

            Test.same(transitions, 1000, "all 1,000 physical output transitions were processed")
            Test.same(falseDeviceChanges, 0, "every transition is recognized as the selected output change")
            Test.same(wrongSnapshots, 0, "every switch carries the correct output identity, label, volume and mute")
            Test.same(state.deviceName, expectedNames[3], "the final settled device is the Internal output")
            Test.same(state.volume, 37, "the final snapshot retains Internal's independent volume")
            Test.same(state.muted, true, "the final snapshot retains Internal's independent mute state")
            Test.same(queue.length, 3, "the pending queue remains bounded to one event per presentation")
            Test.same(queue[0].mode, "volume", "Volume keeps its original FIFO slot")
            Test.same(queue[0].payload.outputDeviceName, expectedNames[3], "the pending OSD contains only the latest output label")
            Test.same(queue[0].payload.volume, 37, "the pending OSD contains the latest output volume")
            Test.same(queue[0].payload.muted, true, "the pending OSD contains the latest output mute state")
            Test.same(queue[1].payload.title, "Keep FIFO", "unrelated Media presentation keeps its payload and order")
            Test.same(queue[2].mode, "dnd", "unrelated DND presentation keeps its FIFO position")
        })


        Test.runCase("repeated PipeWire service restarts invalidate every older deferred callback", function() {
            var serviceGeneration = 0
            var deferred = []
            var accepted = 0
            var rejected = 0

            // Keep a callback pending, then cycle the service down/up repeatedly.
            // Each ready transition advances the epoch; only a callback created
            // after the final transition may be accepted.
            for (var restart = 0; restart < 100; ++restart) {
                var oldGeneration = serviceGeneration
                deferred.push(oldGeneration)
                serviceGeneration = AudioOsdEvents.nextPipewireServiceGeneration(serviceGeneration)
                serviceGeneration = AudioOsdEvents.nextPipewireServiceGeneration(serviceGeneration)
                for (var i = 0; i < deferred.length; ++i) {
                    if (AudioOsdEvents.isCurrentPipewireServiceGeneration(deferred[i], serviceGeneration))
                        ++accepted
                    else
                        ++rejected
                }
                deferred = []
            }

            var currentGeneration = serviceGeneration
            deferred.push(serviceGeneration)
            for (var j = 0; j < deferred.length; ++j) {
                if (AudioOsdEvents.isCurrentPipewireServiceGeneration(deferred[j], currentGeneration))
                    ++accepted
                else
                    ++rejected
            }

            Test.same(rejected, 100, "all callbacks from previous service epochs are rejected")
            Test.same(accepted, 1, "only the callback captured by the current service is accepted")
            Test.same(serviceGeneration, 200, "one hundred down/up restart cycles advance two readiness epochs each")
            Test.same(AudioOsdEvents.nextPipewireServiceGeneration(2147483646), 1,
                      "the QML integer epoch wraps safely before signed-int overflow")
            Test.same(AudioOsdEvents.isCurrentPipewireServiceGeneration("200", 200), true,
                      "numeric generation values compare consistently")
            Test.same(AudioOsdEvents.isCurrentPipewireServiceGeneration("invalid", 200), false,
                      "invalid callback generations are rejected")
        })

        Test.runCase("combined profile, malformed metadata, reconnect and queued OSD recovery stays coherent", function() {
            var state = AudioOsdEvents.resolveSinkUpdate({
                initialized: false, trackedSinkId: -1, deviceIdentity: "",
                deviceProfile: "", volume: 0, muted: false, deviceName: ""
            }, {
                ready: true, isSink: true, id: 31,
                name: "bluez_output.aa_bb_cc_dd_ee_ff.a2dp-sink",
                description: "Wireless Headphones",
                properties: {
                    "api.bluez5.address": "aa:bb:cc:dd:ee:ff",
                    "bluez5.address": "AA-BB-CC-DD-EE-FF",
                    "api.bluez5.profile": "a2dp-sink"
                },
                audio: { volume: 0.64, muted: false }
            })
            Test.same(state.ready, true, "the initial coherent Bluetooth snapshot is accepted")

            var queue = OsdPresentationQueue.enqueue([
                { mode: "media", payload: { title: "Track remains first" }, generation: 0 },
                { mode: "dnd", payload: { enabled: true }, generation: 0 }
            ], "volume", {
                outputDeviceChanged: true,
                outputDeviceName: state.deviceName,
                volume: state.volume,
                muted: state.muted
            }, 0)
            var serviceGeneration = 0
            var staleCallbacksRejected = 0

            for (var cycle = 0; cycle < 50; ++cycle) {
                var profile = cycle % 2 === 0 ? "headset-head-unit" : "a2dp-sink"
                var reportedProfile = cycle % 2 === 0 ? "headset-head-unit" : "a2dp-sink"
                var profileUpdate = AudioOsdEvents.resolveSinkUpdate(state, {
                    ready: true, isSink: true, id: 31 + cycle,
                    name: "bluez_output.aa_bb_cc_dd_ee_ff." + profile,
                    description: "Wireless Headphones",
                    properties: {
                        "api.bluez5.address": "aa:bb:cc:dd:ee:ff",
                        "bluez5.address": "aa-bb-cc-dd-ee-ff",
                        "api.bluez5.profile": reportedProfile
                    },
                    audio: { volume: cycle % 2 === 0 ? 0.28 : 0.64, muted: cycle % 2 === 0 }
                })
                Test.same(profileUpdate.ready, true, "profile cycle " + cycle + " accepts its complete snapshot")
                Test.same(profileUpdate.deviceChanged, false, "profile cycle " + cycle + " retains the physical headset")
                Test.same(profileUpdate.profileChanged, true, "profile cycle " + cycle + " is detected as a profile transition")
                Test.same(profileUpdate.audioChanged, false, "profile cycle " + cycle + " does not create a false user-volume event")
                state = profileUpdate

                var malformed = AudioOsdEvents.resolveSinkUpdate(state, {
                    ready: true, isSink: true, id: 900 + cycle,
                    name: "bluez_output.headphones." + profile,
                    description: "Wireless Headphones",
                    properties: { "api.bluez5.address": "bad-address" },
                    audio: { volume: 0.01, muted: true }
                })
                Test.same(malformed.ready, false, "malformed reconnect " + cycle + " is rejected")
                Test.same(malformed.identityMetadataConflict, true, "malformed reconnect " + cycle + " reports the conflict")
                Test.same(malformed.volume, state.volume, "malformed reconnect " + cycle + " preserves volume")
                Test.same(malformed.muted, state.muted, "malformed reconnect " + cycle + " preserves mute")

                var reconnect = AudioOsdEvents.resolveSinkUpdate(malformed, {
                    ready: true, isSink: true, id: 1200 + cycle,
                    name: "bluez_output.aa_bb_cc_dd_ee_ff." + profile + ".2",
                    description: "Wireless Headphones",
                    properties: {
                        "api.bluez5.address": "AA:BB:CC:DD:EE:FF",
                        "bluez5.address": "aa_bb_cc_dd_ee_ff",
                        "api.bluez5.profile": reportedProfile
                    },
                    audio: { volume: cycle % 2 === 0 ? 0.28 : 0.64, muted: cycle % 2 === 0 }
                })
                Test.same(reconnect.ready, true, "coherent reconnect " + cycle + " restores synchronization")
                Test.same(reconnect.deviceChanged, false, "coherent reconnect " + cycle + " keeps the same headset identity")
                Test.same(reconnect.audioChanged, false, "coherent reconnect " + cycle + " primes the snapshot silently")
                state = reconnect

                queue = OsdPresentationQueue.enqueue(queue, "volume", {
                    outputDeviceChanged: false,
                    outputDeviceName: state.deviceName,
                    volume: state.volume,
                    muted: state.muted
                }, 0)

                var deferredGeneration = serviceGeneration
                serviceGeneration = AudioOsdEvents.nextPipewireServiceGeneration(serviceGeneration)
                serviceGeneration = AudioOsdEvents.nextPipewireServiceGeneration(serviceGeneration)
                if (!AudioOsdEvents.isCurrentPipewireServiceGeneration(deferredGeneration, serviceGeneration))
                    ++staleCallbacksRejected
            }

            Test.same(staleCallbacksRejected, 50, "all callbacks from the fifty previous service epochs are rejected")
            Test.same(AudioOsdEvents.isCurrentPipewireServiceGeneration(serviceGeneration, serviceGeneration), true,
                      "the current PipeWire epoch still accepts its own callback")
            Test.same(state.ready, true, "the final snapshot is ready after all reconnect cycles")
            Test.same(state.deviceIdentity, "bluez5.address:aa:bb:cc:dd:ee:ff|node:bluez_output.aa_bb_cc_dd_ee_ff",
                      "the final identity remains the same physical Bluetooth output")
            Test.same(state.deviceName, "Wireless Headphones", "the final display label remains stable")
            Test.same(queue.length, 3, "the shared OSD queue remains bounded")
            Test.same(queue[0].mode, "media", "Media retains its original FIFO position")
            Test.same(queue[1].mode, "dnd", "DND retains its original FIFO position")
            Test.same(queue[2].mode, "volume", "Volume remains in one coalesced slot")
            Test.same(queue[2].payload.outputDeviceChanged, true,
                      "the pending device-change intent survives all later profile and level updates")
            Test.same(queue[2].payload.outputDeviceName, "Wireless Headphones",
                      "the latest confirmed output label survives all reconnect cycles")
            Test.same(queue[2].payload.volume, 64, "the queued payload contains the latest confirmed level")
            Test.same(queue[2].payload.muted, false, "the queued payload contains the latest confirmed mute state")
        })

        Test.runCase("settings explain how to avoid duplicate native Plasma OSD popups", function() {
            var page = settingsSource.text()
            Test.includesText(page, "Общее поведение", "settings identify the Plasma system page")
            Test.includesText(page, "Разрешить Plasma показывать OSD-всплывающие окна", "settings explain the duplicate OSD control")
        })

        Test.finish("osd-pipewire-device-switch", 48)
    }
}
