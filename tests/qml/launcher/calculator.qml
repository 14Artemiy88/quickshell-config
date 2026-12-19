import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/Calculator.js" as Calculator
import "../../../js/launcher/CalculatorHistory.js" as CalculatorHistory
import "../../../js/launcher/LauncherSelection.js" as LauncherSelection
import "../../../js/launcher/LauncherGeometry.js" as LauncherGeometry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("calculator parser preserves precedence, parentheses and right-associative powers", function() {
            Test.same(Calculator.evaluate("2+3*4").text, "14", "multiplication precedes addition")
            Test.same(Calculator.evaluate("(2+3)*4").text, "20", "parentheses override precedence")
            Test.same(Calculator.evaluate("2^3^2").text, "512", "power is right-associative")
            Test.same(Calculator.evaluate("-2^2").text, "-4", "unary minus follows the power binding")
            Test.same(Calculator.evaluate("8%3").text, "2", "remainder operator is supported")
        })

        Test.runCase("calculator accepts decimal comma and typographic operators", function() {
            Test.same(Calculator.evaluate(".5+1,25").text, "1.75", "comma decimal is normalized")
            Test.same(Calculator.evaluate("2×3").text, "6", "multiplication sign is accepted")
            Test.same(Calculator.evaluate("8÷2").text, "4", "division sign is accepted")
            Test.same(Calculator.evaluate("5−7").text, "-2", "minus sign is accepted")
            Test.same(Calculator.evaluate("10/4").text, "2.5", "non-integer output is compact")
        })

        Test.runCase("calculator rejects executable, malformed, non-finite and oversized expressions", function() {
            var invalid = ["", "1/0", "2/0", "foo()", "2+", "1..2", "2**2", "1e3", "NaN", "(2+3", "2+3)"]
            for (var i = 0; i < invalid.length; ++i)
                Test.same(Calculator.evaluate(invalid[i]), null, "invalid expression index " + i)
            Test.same(Calculator.evaluate("1".repeat(129)), null, "input length is bounded")
            Test.same(Calculator.hasOperators("42"), false, "plain number is not cross-search calculator input")
            Test.same(Calculator.hasOperators("2×2"), true, "typographic operator enables cross-search")
        })

        Test.runCase("calculator history normalizes, deduplicates and bounds persisted entries", function() {
            var raw = [{ expression: " 2+2 ", result: " 4 " }, { expression: "2+2", result: "4" }, null,
                       { expression: "", result: "5" }, { expression: "3*3", result: "9" }]
            var history = CalculatorHistory.parseHistory(JSON.stringify(raw))
            Test.same(history.length, 2, "duplicate and invalid records are discarded")
            Test.deepSame(history[0], { expression: "2+2", result: "4" }, "history values are trimmed")
            var many = []
            for (var n = 0; n < 55; ++n) many.push({ expression: "x" + n, result: String(n) })
            Test.same(CalculatorHistory.parseHistory(JSON.stringify(many)).length, 50, "history limit is enforced")
            Test.same(CalculatorHistory.parseHistory("{broken").length, 0, "malformed storage is safe")
        })

        Test.runCase("calculator history mutation and linear navigation preserve stable order", function() {
            var initial = [{ expression: "1+1", result: "2" }, { expression: "2+2", result: "4" }]
            var remembered = CalculatorHistory.remember(initial, { expression: "2+2", result: "4" })
            Test.deepSame(remembered.map(function(item) { return item.expression }), ["2+2", "1+1"], "remember moves duplicate to front")
            var changed = CalculatorHistory.applyMutations(remembered, [
                { type: "remember", entry: { expression: "3+3", result: "6" } },
                { type: "clear" },
                { type: "remember", entry: { expression: "4+4", result: "8" } }
            ])
            Test.deepSame(changed, [{ expression: "4+4", result: "8" }], "mutations apply in order")
            Test.same(CalculatorHistory.parseHistory(CalculatorHistory.serialize(remembered)).length, 2, "serialized history round-trips")
            Test.same(LauncherSelection.moveLinearIndex(-1, 1, 4), 0, "unset selection enters at first row")
            Test.same(LauncherSelection.moveLinearIndex(3, 1, 4), 0, "forward navigation wraps")
            Test.same(LauncherSelection.moveLinearIndex(0, -1, 4), 3, "backward navigation wraps")
        })

        Test.runCase("Run history deletion anchors a surviving row before in-place removal", function() {
            Test.same(LauncherSelection.indexBeforeRemoval(0, 4), 1, "first-row deletion anchors the old second row")
            Test.same(LauncherSelection.indexBeforeRemoval(1, 4), 2, "middle-row deletion anchors its successor")
            Test.same(LauncherSelection.indexBeforeRemoval(3, 4), 2, "last-row deletion anchors its predecessor")
            Test.same(LauncherSelection.indexBeforeRemoval(0, 1), -1, "single-row deletion clears the old anchor")
            Test.same(LauncherSelection.indexBeforeRemoval(2, 4) - 1, 2, "current neighbor shifts into the deleted middle-row slot")
            Test.same(LauncherSelection.indexBeforeRemoval(3, 4), 2, "last-row deletion leaves the previous row at its index")
        })

        Test.finish("launcher-calculator", 6)
    }
}
