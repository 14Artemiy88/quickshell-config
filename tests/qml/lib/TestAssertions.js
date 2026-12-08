// QML suites report a result marker; the Bash runner owns Quickshell shutdown via PID-specific IPC.
// INFO is captured with the runner's -v flag; console.log would be filtered as DEBUG.
.pragma library

var _failures = []
var _checks = 0
var _cases = 0

function begin() {
    _failures = []
    _checks = 0
    _cases = 0
}

function check(condition, label) {
    _checks++
    if (!condition)
        _failures.push(String(label || "assertion failed"))
}

function includesText(source, token, label) {
    check(String(source).indexOf(token) >= 0, label || token)
}

function countLiteral(source, needle) {
    var text = String(source)
    var token = String(needle)
    if (token.length === 0) return 0

    var count = 0
    var offset = 0
    while (true) {
        var found = text.indexOf(token, offset)
        if (found < 0) break
        count++
        offset = found + token.length
    }
    return count
}

function same(actual, expected, label) {
    check(actual === expected, String(label || "values differ")
          + " (actual: " + String(actual) + ", expected: " + String(expected) + ")")
}

function _deepEqual(actual, expected) {
    if (actual === expected) return true
    if (actual === null || expected === null) return actual === expected
    if (typeof actual !== typeof expected) return false
    if (typeof actual !== "object") return false

    var actualArray = Array.isArray(actual)
    var expectedArray = Array.isArray(expected)
    if (actualArray !== expectedArray) return false
    if (actualArray) {
        if (actual.length !== expected.length) return false
        for (var i = 0; i < actual.length; ++i) {
            if (!_deepEqual(actual[i], expected[i])) return false
        }
        return true
    }

    var actualKeys = Object.keys(actual).sort()
    var expectedKeys = Object.keys(expected).sort()
    if (!_deepEqual(actualKeys, expectedKeys)) return false
    for (var k = 0; k < actualKeys.length; ++k) {
        var key = actualKeys[k]
        if (!_deepEqual(actual[key], expected[key])) return false
    }
    return true
}

function deepSame(actual, expected, label) {
    check(_deepEqual(actual, expected), String(label || "objects differ")
          + " (actual: " + JSON.stringify(actual) + ", expected: " + JSON.stringify(expected) + ")")
}

function close(actual, expected, tolerance, label) {
    var a = Number(actual)
    var e = Number(expected)
    check(isFinite(a) && isFinite(e) && Math.abs(a - e) <= Number(tolerance),
          String(label || "numbers differ") + " (actual: " + a + ", expected: " + e + ")")
}

function runCase(name, callback) {
    _cases++
    try {
        callback()
    } catch (error) {
        _failures.push(String(name) + ": uncaught exception: " + String(error))
    }
}

function finish(suiteName, expectedCases) {
    if (expectedCases !== undefined && _cases !== expectedCases)
        _failures.push("suite case count is " + _cases + ", expected " + expectedCases)

    if (_failures.length > 0) {
        for (var i = 0; i < _failures.length; ++i)
            console.error("QML_TEST_FAILURE: " + _failures[i])
        console.error("QML_TEST_RESULT: FAIL " + suiteName + " (" + _failures.length + " failures, "
                      + _checks + " assertions, " + _cases + " cases)")
    } else {
        console.info("QML_TEST_RESULT: PASS " + suiteName + " (" + _checks + " assertions, "
                    + _cases + " cases)")
    }
}
