import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/cpuGraphData.js" as CpuGraphData
import "../../../js/cava/GraphValuesModel.js" as CavaGraphValuesModel
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: cpuWidgetSource; path: Qt.resolvedUrl("../../../components/CpuGraph.qml"); blockLoading: true; printErrors: false }
    FileView { id: flowSource; path: Qt.resolvedUrl("../../../components/primitives/FlowingSegmentBarGraph.qml"); blockLoading: true; printErrors: false }
    FileView { id: cavaSource; path: Qt.resolvedUrl("../../../components/Cava.qml"); blockLoading: true; printErrors: false }
    FileView { id: cavaPrimitiveSource; path: Qt.resolvedUrl("../../../components/primitives/SegmentBarGraph.qml"); blockLoading: true; printErrors: false }

    function arrayValues(items, key) {
        var output = []
        for (var i = 0; i < items.length; ++i)
            output.push(key ? items[i][key] : items[i])
        return output
    }

    function createMockListModel() {
        var model = { rows: [], writes: [], reads: 0 }
        Object.defineProperty(model, "count", { get: function() { return this.rows.length } })
        model.get = function(index) { this.reads++; return this.rows[index] }
        model.append = function(row) { this.rows.push({ value: row.value }) }
        model.remove = function(index) { this.rows.splice(index, 1) }
        model.setProperty = function(index, role, value) {
            this.rows[index][role] = value
            this.writes.push({ index: index, role: role, value: value })
        }
        return model
    }

    Component.onCompleted: {
        Test.begin()

        // Port of test_cpu_graph_data_validation.sh.
        Test.runCase("CPU graph data validation", function() {
            var valid = []
            for (var i = 0; i < 51; ++i) valid.push(i % 101)
            Test.deepSame(CpuGraphData.normalizeHistory(valid, 51), valid, "valid history is preserved")
            Test.same(CpuGraphData.normalizeHistory(valid.slice(0, 50), 51), null, "short history is rejected")
            Test.same(CpuGraphData.normalizeHistory({}, 51), null, "non-array JSON is rejected")
            Test.same(CpuGraphData.normalizeHistory(valid, 0), null, "invalid expected length is rejected")
            var corrupt = valid.slice()
            corrupt[0] = -15; corrupt[1] = 145; corrupt[2] = "55"; corrupt[3] = null; corrupt[4] = NaN; corrupt[5] = Infinity
            var clean = CpuGraphData.normalizeHistory(corrupt, 51)
            Test.same(clean[0], 0, "negative samples are clamped")
            Test.same(clean[1], 100, "samples above 100 are clamped")
            for (var j = 2; j <= 5; ++j) Test.same(clean[j], 0, "invalid sample " + j + " becomes zero")
            Test.same(clean.length, 51, "normalized history preserves exact length")
            var widget = cpuWidgetSource.text()
            Test.check(widget.indexOf('import "../js/cpuGraphData.js" as CpuGraphData') >= 0, "CpuGraph imports normalizer")
            Test.check(widget.indexOf("CpuGraphData.normalizeHistory(parsed, 51)") >= 0, "incoming history is normalized")
            Test.check(widget.indexOf("if (normalized !== null)") >= 0, "malformed data cannot replace the last good sample")
            var bothModeStart = widget.indexOf("id: bothModeComponent")
            var topModeStart = widget.indexOf("id: topModeComponent")
            var bothModeSource = bothModeStart >= 0 && topModeStart > bothModeStart
                ? widget.slice(bothModeStart, topModeStart) : ""
            Test.same((bothModeSource.match(/Primitives\.FlowingSegmentBarGraph \{/g) || []).length, 1,
                      "mirrored CPU mode uses one flowing renderer")
            Test.check(bothModeSource.indexOf('direction: "both"') >= 0,
                       "mirrored CPU mode selects centered bars")
        })

        // Port of test_cpu_graph_flowing.sh.
        Test.runCase("CPU graph flowing frame logic", function() {
            var previous = [10, 20, 30, 40]
            var next = [20, 30, 40, 50]
            var frame = CpuGraphData.buildFlowFrame(previous, next)
            Test.deepSame(frame, [10,20,30,40,50], "new sample enters as offscreen bar")
            Test.deepSame(CpuGraphData.settleFlowFrame(frame), next, "one-pitch scroll settles to next history")
            Test.same(CpuGraphData.buildFlowFrame(previous, [20,31,40,50]), null, "discontinuous history rebases")
            Test.same(CpuGraphData.buildFlowFrame(previous, [20,30,40]), null, "different history sizes are rejected")
            Test.same(CpuGraphData.settleFlowFrame([10]), null, "short flow frame is rejected")
            Test.same(CpuGraphData.resolveFlowDuration(1000), 992, "nominal cadence leaves one-frame headroom")
            Test.same(CpuGraphData.smoothSampleInterval(1000,1016), 1004, "small jitter is smoothed")
            Test.same(CpuGraphData.smoothSampleInterval(1004,984), 999, "short fluctuation is damped")
            Test.same(CpuGraphData.smoothSampleInterval(1000,1250), 1250, "large cadence change is adopted immediately")
            Test.same(CpuGraphData.smoothSampleInterval(1000,NaN), 1000, "invalid sample does not poison cadence")
            Test.same(CpuGraphData.resolveFlowDuration(1015), 1007, "slower cadence updates duration")
            Test.same(CpuGraphData.resolveFlowDuration(900), 892, "faster cadence updates duration")
            Test.same(CpuGraphData.resolveFlowDuration(300), 750, "duration lower bound")
            Test.same(CpuGraphData.resolveFlowDuration(2500), 1500, "duration upper bound")
            Test.same(CpuGraphData.resolveFlowDuration(NaN), 992, "invalid cadence uses nominal duration")
            var flow = flowSource.text()
            Test.check(flow.indexOf("property int flowDuration: 992") >= 0, "flow renderer uses nominal duration")
            Test.check(flow.indexOf("function syncFlowModel(values)") >= 0 && flow.indexOf("function rotateFlowModel(values)") >= 0,
                       "flow renderer retains incremental sync and rotation")
            Test.check(flow.indexOf("flowModel.move(1, 0, values.length)") >= 0, "flow renderer moves stable model rows")
            Test.check(flow.indexOf("root.pendingFlowDuration = nextFlowDuration") >= 0, "next cadence is staged for the next sample")
            Test.check(flow.indexOf("readonly property int flowFrameInterval: 33") >= 0,
                       "flow renderer caps visual updates at approximately 30 FPS")
            Test.check(flow.indexOf("interval: root.flowFrameInterval") >= 0 &&
                       flow.indexOf("repeat: true") >= 0,
                       "flow renderer uses a repeating capped timer")
            Test.check(flow.indexOf("root.flowStartedAt = Date.now()") >= 0 &&
                       flow.indexOf("flowTimer.restart()") >= 0 &&
                       flow.indexOf("strip.x = -root.slotPitch * progress") >= 0,
                       "flow position follows elapsed time rather than accumulated timer ticks")
            Test.check(flow.indexOf("remaining <= root.flowFrameInterval / 2") >= 0 &&
                       flow.indexOf("root.finishFlow()") >= 0,
                       "flow ends on the nearest capped frame without cadence drift")
            Test.check(flow.indexOf("NumberAnimation {") < 0,
                       "flow renderer does not schedule an uncapped property animation")
            Test.check(flow.indexOf("layer.enabled: true") < 0,
                       "flowing strip avoids an extra texture layer when cache showed no benefit")
            Test.check(flow.indexOf('root.direction === "both"') >= 0 &&
                       flow.indexOf("(parent.height - height) / 2") >= 0,
                       "mirrored mode renders one vertically centered bar per sample")
            Test.check(flow.indexOf("model: root.isFlowing ? root.flowFrame : root.displayedValues") < 0,
                       "Repeater model is not replaced on every sample")
        })

        // Port of test_cava_incremental_value_model.sh.
        Test.runCase("CAVA incremental shared model", function() {
            var model = createMockListModel()
            var result = CavaGraphValuesModel.sync(model, [0,12,24,36,48], 5, [])
            var cachedValues = result.values
            Test.same(result.peak, 48, "peak is computed during same pass")
            Test.same(result.changedCount, 4, "initial update skips zero row")
            Test.same(model.count, 5, "one stable row per configured bar")
            Test.deepSame(arrayValues(model.writes, "index"), [1,2,3,4], "initial writes target changed rows only")
            model.writes = []
            var cacheIdentity = cachedValues
            result = CavaGraphValuesModel.sync(model, [0,12,24,36,48], 5, cachedValues)
            cachedValues = result.values
            Test.same(cachedValues === cacheIdentity, true, "normalized frame cache is reused in place")
            Test.same(result.changedCount, 0, "identical frame performs zero updates")
            Test.deepSame(model.writes, [], "identical frame does not notify delegates")
            result = CavaGraphValuesModel.sync(model, [0,15,24,0,48], 5, cachedValues)
            cachedValues = result.values
            Test.same(result.peak, 48, "peak remains exact")
            Test.same(result.changedCount, 2, "only changed samples update")
            Test.deepSame(arrayValues(model.writes, "index"), [1,3], "changed updates remain row-local")
            result = CavaGraphValuesModel.sync(model, [0,NaN,-5,0,101], 5, cachedValues)
            cachedValues = result.values
            Test.same(result.peak, 101, "peak follows existing non-negative comparison behavior")
            Test.same(result.changedCount, 3, "invalid and changed values update only affected rows")
            Test.deepSame(arrayValues(model.rows, "value"), [0,0,-5,0,101], "normalization matches historical behavior")
            result = CavaGraphValuesModel.sync(model, [8,9], 3, cachedValues)
            cachedValues = result.values
            Test.same(model.count, 3, "short frames zero-fill configured slots")
            Test.deepSame(arrayValues(model.rows, "value"), [8,9,0], "short frame values")
            Test.same(result.peak, 9, "short-frame peak")
            result = CavaGraphValuesModel.sync(model, [7,8,9,10], 2, cachedValues)
            cachedValues = result.values
            Test.same(model.count, 2, "bar-count changes resize shared model")
            Test.deepSame(arrayValues(model.rows, "value"), [7,8], "resized model values")
            Test.same(result.peak, 10, "peak scans extra unexpected input values")
            result = CavaGraphValuesModel.sync(model, [], 2, cachedValues)
            cachedValues = result.values
            Test.deepSame(arrayValues(model.rows, "value"), [0,0], "empty restart frame clears previously non-zero model rows")
            Test.same(result.changedCount, 2, "restart clears only rows that were previously non-zero")
            Test.same(model.reads, 0, "hot-path model synchronization avoids per-bar ListModel.get calls")
            Test.deepSame(cachedValues, [0,0], "returned JS snapshot tracks normalized model values")
            var cava = cavaSource.text()
            var primitive = cavaPrimitiveSource.text()
            Test.check(cava.indexOf('import "../js/cava/GraphValuesModel.js" as CavaGraphValuesModel') >= 0,
                       "CAVA imports tested incremental model")
            Test.check(cava.indexOf("ListModel { id: cavaValuesModel }") >= 0, "CAVA owns one shared model")
            Test.check(cava.indexOf("cavaValuesModel, samples, Config.cavaBars, root.cavaGraphValues") >= 0,
                       "CAVA synchronizes shared model against cached JS values")
            Test.check(cava.indexOf("root.cavaGraphValues = update.values") >= 0,
                       "CAVA keeps the normalized JS snapshot between frames")
            Test.same((cava.match(/valuesModel: cavaValuesModel/g) || []).length, 3, "three CAVA mode renderers share the same model")
            Test.check(cava.indexOf('direction: "both"') >= 0, "CAVA both mode uses one centered mirrored renderer")
            Test.check(cava.indexOf("values: root.values") < 0, "delegates do not bind to whole-array property")
            Test.check(primitive.indexOf("model: root.valuesModel") >= 0, "renderer subscribes to ListModel roles")
            Test.check(primitive.indexOf("required property real value") >= 0, "delegate consumes its value role")
            Test.check(primitive.indexOf("root.barHeightFor(value, parent.height)") >= 0, "height binding remains row-local")
            Test.check(primitive.indexOf('root.direction === "both"') >= 0 && primitive.indexOf("(height - renderedBarHeight) / 2") >= 0,
                       "mirrored CAVA bars are centered in one full-height delegate")
            Test.check(primitive.indexOf("id: barShape") >= 0 && primitive.indexOf("id: barFill") < 0 && primitive.indexOf("id: barOutline") < 0,
                       "CAVA combines each bar fill and outline into one rectangle")
            Test.check(primitive.indexOf("height: parent.renderedBarHeight + parent.outlineExpansion * 2") >= 0,
                       "combined shape expands outward to preserve the original inner fill height")
            Test.check(primitive.indexOf("width: parent.renderedBarWidth + parent.outlineExpansion * 2") >= 0,
                       "combined shape expands outward to preserve the original inner fill width")
            Test.check(primitive.indexOf("border.width: parent.outlineExpansion") >= 0,
                       "combined shape retains the configured outline thickness")
            Test.check(primitive.indexOf("color: root.barColor") >= 0 && primitive.indexOf("border.color: root.barBorderColor") >= 0,
                       "combined shape preserves both configured colors")
        })

        Test.finish("system-monitor-cpu-cava", 3)
    }
}
