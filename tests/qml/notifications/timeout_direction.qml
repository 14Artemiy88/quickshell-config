import Quickshell
import QtQml
import "../../../js/notifications/NotificationTimeout.js" as NotificationTimeout
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../lib/TestAssertions.js" as Test

ShellRoot {
    function pathLength(points) {
        var total = 0
        for (var i = 1; i < points.length; ++i)
            total += Math.hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
        return total
    }

    Component.onCompleted: {
        Test.begin()

        // Port of test_notifications_timeout_direction.sh.
        Test.runCase("notification timeout direction and profile migration", function() {
            var clockwise = NotificationTimeout.roundedPerimeterPoints(400, 180, 18, 0.12, 1, "clockwise")
            var counter = NotificationTimeout.roundedPerimeterPoints(400, 180, 18, 0.12, 1, "counterclockwise")
            Test.check(clockwise.length > 1 && counter.length > 1, "both directions produce visible segments")
            Test.close(clockwise[0].x, counter[0].x, 1e-9, "both directions share x anchor")
            Test.close(clockwise[0].y, counter[0].y, 1e-9, "both directions share y anchor")
            Test.check(clockwise[1].x > clockwise[0].x && Math.abs(clockwise[1].y - clockwise[0].y) < 1e-9,
                       "clockwise path begins along top edge")
            Test.check(counter[1].x < counter[0].x && counter[1].y > counter[0].y,
                       "counterclockwise path begins around top-left corner")
            var directions = ["clockwise", "counterclockwise"]
            for (var i = 0; i < directions.length; ++i) {
                var direction = directions[i]
                var empty = NotificationTimeout.roundedPerimeterPoints(400,180,18,0,1,direction)
                var half = NotificationTimeout.roundedPerimeterPoints(400,180,18,0.5,1,direction)
                var full = NotificationTimeout.roundedPerimeterPoints(400,180,18,1,1,direction)
                Test.same(empty.length, 1, direction + " zero progress is empty")
                Test.check(half.length > 10 && full.length > 20, direction + " rounded corners are sampled smoothly")
                Test.close(pathLength(half) / pathLength(full), 0.5, 0.02, direction + " half progress covers half perimeter")
                Test.check(Math.hypot(full[0].x - full[full.length - 1].x, full[0].y - full[full.length - 1].y) < 0.001,
                           direction + " full path closes")
            }
            var legacy = SettingsSchema.normalizeProfile({notificationsTimeoutIndicatorStyle:"border"}, false)
            Test.same(legacy.notificationsTimeoutIndicatorDirection, "clockwise", "legacy full profile defaults clockwise")
            var sparse = SettingsSchema.normalizeProfile({notificationsTimeoutIndicatorDirection:"counterclockwise"}, true)
            Test.same(sparse.notificationsTimeoutIndicatorDirection, "counterclockwise", "sparse profile preserves selected direction")
            var invalidSparse = SettingsSchema.normalizeProfile({notificationsTimeoutIndicatorDirection:"sideways"}, true)
            Test.same(Object.prototype.hasOwnProperty.call(invalidSparse, "notificationsTimeoutIndicatorDirection"), false,
                      "invalid sparse direction is discarded")
            var invalidFull = SettingsSchema.normalizeProfile({notificationsTimeoutIndicatorDirection:"sideways"}, false)
            Test.same(invalidFull.notificationsTimeoutIndicatorDirection, "clockwise", "invalid full profile direction falls back")
        })

        // Port of test_notifications_timeout_perimeter.sh.
        Test.runCase("notification rounded perimeter geometry", function() {
            var empty = NotificationTimeout.roundedPerimeterPoints(400,180,18,0,1)
            var half = NotificationTimeout.roundedPerimeterPoints(400,180,18,0.5,1)
            var full = NotificationTimeout.roundedPerimeterPoints(400,180,18,1,1)
            Test.same(empty.length, 1, "zero fraction draws no segment")
            Test.check(half.length >= 10 && full.length >= 20, "rounded corners use sufficiently smooth points")
            Test.close(pathLength(half) / pathLength(full), 0.5, 0.015, "half fraction is half perimeter length")
            Test.check(Math.hypot(full[0].x-full[full.length-1].x, full[0].y-full[full.length-1].y) <= 0.001,
                       "full perimeter closes at starting point")
            for (var i = 0; i < full.length; ++i)
                Test.check(full[i].x >= 0 && full[i].y >= 0 && full[i].x <= 400 && full[i].y <= 180,
                           "perimeter point stays inside card bounds")
            var shortCard = NotificationTimeout.roundedPerimeterPoints(20,10,12,0.7,1)
            for (var j = 0; j < shortCard.length; ++j)
                Test.check(isFinite(shortCard[j].x) && isFinite(shortCard[j].y), "small card geometry remains finite")
        })

        Test.finish("notifications-timeout-direction", 2)
    }
}
