import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/volumes/VolumePolling.js" as VolumePolling
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: volumeWidget
        path: Qt.resolvedUrl("../../../components/Volumes.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("empty and whitespace-only volume poll output is ignored", function() {
            Test.same(VolumePolling.parseBackendVolumeOutput(""), null,
                      "empty stdout is not parsed as zero percent")
            Test.same(VolumePolling.parseBackendVolumeOutput("  \n\t "), null,
                      "whitespace-only stdout is ignored")
            Test.same(VolumePolling.parseBackendVolumeOutput(null), null,
                      "a missing collector value is ignored")
            Test.same(VolumePolling.parseBackendVolumeOutput(undefined), null,
                      "an undefined collector value is ignored")
        })

        Test.runCase("malformed volume output cannot overwrite the last valid snapshot", function() {
            Test.same(VolumePolling.parseBackendVolumeOutput("not-a-volume 0"), null,
                      "a malformed first field is rejected")
            Test.same(VolumePolling.parseBackendVolumeOutput("NaN 1"), null,
                      "NaN is rejected")
            Test.same(VolumePolling.parseBackendVolumeOutput("Infinity 0"), null,
                      "infinite values are rejected")
        })

        Test.runCase("valid backend volume and mute fields are parsed independently", function() {
            var update = VolumePolling.parseBackendVolumeOutput("54 1\n")
            Test.same(update.volume, 54, "volume value is retained")
            Test.same(update.muted, 1, "mute value is retained")
            update = VolumePolling.parseBackendVolumeOutput("37")
            Test.same(update.volume, 37, "volume-only legacy output remains accepted")
            Test.same(update.muted, undefined, "missing mute state does not fabricate an unmuted value")
        })

        Test.runCase("invalid mute token does not discard a valid volume", function() {
            var update = VolumePolling.parseBackendVolumeOutput("62 unknown")
            Test.same(update.volume, 62, "valid volume still updates")
            Test.same(update.muted, undefined, "invalid mute token leaves the previous mute state intact")
        })

        Test.runCase("Volumes ignores invalid poll output and always releases the process slot", function() {
            var qml = volumeWidget.text()
            Test.check(qml.indexOf("VolumePolling.parseBackendVolumeOutput(this.text)") >= 0,
                       "collector uses the guarded production parser")
            Test.check(qml.indexOf("if (backendUpdate !== null)") >= 0,
                       "collector only accepts complete valid volume values")
            Test.check(qml.indexOf("root.acceptBackendVolume(backendUpdate.volume, backendUpdate.muted)") >= 0,
                       "accepted fields flow into the widget state handler")
            Test.check(qml.indexOf("volumePoll.running = false") > qml.indexOf("VolumePolling.parseBackendVolumeOutput(this.text)"),
                       "poll process is released even when output is invalid")
            Test.check(qml.indexOf("Number(parts[0])") < 0,
                       "empty string is never coerced to zero by the collector")
        })

        Test.finish("audio-volume-polling", 5)
    }
}
