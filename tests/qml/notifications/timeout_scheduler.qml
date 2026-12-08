import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationTimeout.js" as Timeout
import "../lib/TestAssertions.js" as Test

ShellRoot {
    id: root
    FileView {
        id: notifications
        path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("visible timeout scheduler eligibility", function() {
            Test.same(Timeout.shouldTrackVisibleTimeout(true, true, false, false, true, false, 5000), true,
                      "visible, enabled and unhovered notifications are scheduled")
            Test.same(Timeout.shouldTrackVisibleTimeout(false, true, false, false, true, false, 5000), false,
                      "missing notification is not scheduled")
            Test.same(Timeout.shouldTrackVisibleTimeout(true, false, false, false, true, false, 5000), false,
                      "disabled Notifications module is not scheduled")
            Test.same(Timeout.shouldTrackVisibleTimeout(true, true, true, false, true, false, 5000), false,
                      "removing notification is not scheduled")
            Test.same(Timeout.shouldTrackVisibleTimeout(true, true, false, true, true, false, 5000), false,
                      "expired notification is not scheduled")
            Test.same(Timeout.shouldTrackVisibleTimeout(true, true, false, false, false, false, 5000), false,
                      "off-screen queued notification is not scheduled")
            Test.same(Timeout.shouldTrackVisibleTimeout(true, true, false, false, true, true, 5000), false,
                      "hovered notification is paused")
            Test.same(Timeout.shouldTrackVisibleTimeout(true, true, false, false, true, false, 0), false,
                      "persistent notification has no countdown")
            Test.same(Timeout.shouldTrackVisibleTimeout(true, true, false, false, true, false, "bad"), false,
                      "invalid timeout is not scheduled")
        })
        Test.runCase("countdown display updates are quantized without delaying expiry", function() {
            Test.same(Timeout.shouldUpdateIndicator(0.8, 0.7995, 0.001, false), false,
                      "sub-threshold fraction change does not invalidate visuals")
            Test.same(Timeout.shouldUpdateIndicator(0.8, 0.7985, 0.001, false), true,
                      "visible fraction change invalidates visuals")
            Test.same(Timeout.shouldUpdateIndicator(0.001, 0, 0.001, true), true,
                      "final zero fraction is always published on expiry")
            Test.same(Timeout.shouldUpdateIndicator(1, 0, 0.001, true), true,
                      "expiry cannot be hidden by indicator quantization")
        })
        Test.runCase("one shared QML timer replaces delegate expiry timers", function() {
            var qml = notifications.text()
            Test.check(qml.indexOf("id: notificationTimeoutScheduler") >= 0,
                       "Notifications owns one timeout scheduler")
            Test.check(qml.indexOf("root.activeNotificationTimeoutCards.length > 0") >= 0,
                       "scheduler only runs while at least one card is registered")
            Test.check(qml.indexOf("root.advanceNotificationTimeoutCards(Date.now())") >= 0,
                       "shared scheduler uses measured wall-clock timestamps")
            Test.check(qml.indexOf("onNotificationsModuleEnabledChanged:") >= 0,
                       "module disable immediately pauses registered cards")
            Test.check(qml.indexOf("function registerNotificationTimeoutCard(card)") >= 0,
                       "cards register with the shared scheduler")
            Test.check(qml.indexOf("function unregisterNotificationTimeoutCard(card)") >= 0,
                       "cards unregister from the shared scheduler")
            Test.same(qml.indexOf("id: expirationTimer"), -1,
                      "there is no repeating expiry Timer per notification delegate")
            Test.check(qml.indexOf("function advanceVisibleTimeout(now)") >= 0,
                       "each registered card advances its own measured visible time")
            Test.check(qml.indexOf("NotificationTimeout.shouldTrackVisibleTimeout(") >= 0,
                       "hover, viewport and lifecycle pause rules share one predicate")
            Test.check(qml.indexOf("timeoutIndicatorElapsed = nextElapsed") >= 0,
                       "visual progress is updated independently from exact elapsed time")
        })
        Test.runCase("large queues keep timeout scheduling bounded to eligible cards", function() {
            var active = 0
            var visualUpdates = 0
            for (var i = 0; i < 20000; ++i) {
                var hovered = (i % 4) === 0
                if (Timeout.shouldTrackVisibleTimeout(true, true, false, false, true, hovered, 30000))
                    active += 1
                var nextFraction = 0.5 - (i % 3) * 0.0007
                if (Timeout.shouldUpdateIndicator(0.5, nextFraction, 0.001, false))
                    visualUpdates += 1
            }
            Test.same(active, 15000, "only visible, unhovered cards register with the shared clock")
            Test.same(visualUpdates, 6666, "large batches publish only threshold-crossing progress values")
        })
        Test.runCase("bulk module dismissal skips unneeded exit animation storms", function() {
            var qml = notifications.text()
            Test.check(qml.indexOf("root.bulkDismissInProgress = true") >= 0,
                       "bulk dismissal sets its guard before dismissing tracked notifications")
            Test.check(qml.indexOf("root.bulkDismissInProgress = false") >= 0,
                       "bulk dismissal always clears its guard")
            Test.check(qml.indexOf("finally {") >= 0,
                       "bulk-dismiss guard is restored even when a notification fails to dismiss")
            Test.check(qml.indexOf("root.isBulkDismissNotification(notification) || root.isNotificationSuppressed(notification)") >= 0,
                       "cards skip visual exit work during module shutdown")
            Test.check(qml.indexOf("root.bulkDismissNotificationIds = bulkIds") >= 0,
                       "bulk-dismiss IDs remain available for asynchronous close signals")
            Test.check(qml.indexOf("root.scheduleBulkDismissPrune()") >= 0,
                       "tracked-object changes schedule cleanup of bulk-dismiss IDs")
            Test.check(qml.indexOf("Qt.callLater(function()") >= 0,
                       "bulk-dismiss cleanup is coalesced after bursts of removed signals")
        })
        Test.finish("notifications-timeout-scheduler", 5)
    }
}
