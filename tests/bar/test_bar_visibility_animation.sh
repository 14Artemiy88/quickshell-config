#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
BAR="$ROOT/components/Bar.qml"
MODEL="$ROOT/js/bar/BarModel.js"
SLOT="$ROOT/components/primitives/BarVisibilitySlot.qml"

[[ -s "$BAR" && -s "$SLOT" ]] || { echo 'Bar or animated visibility slot source is missing' >&2; exit 1; }

qsw_assert_contains "$SLOT" 'property bool shown: true' 'visibility slot receives its independent target state'
qsw_assert_contains "$SLOT" 'property real progress: shown ? 1 : 0' 'one progress value drives both enter and exit transitions'
qsw_assert_contains "$SLOT" 'implicitWidth: Math.max(0, Number(contentWidth) || 0) * (vertical ? 1 : normalizedProgress)' 'horizontal slot width collapses smoothly while vertical slots keep their cross-axis width'
qsw_assert_contains "$SLOT" 'opacity: root.normalizedProgress' 'slot content fades in sync with its layout morph'
qsw_assert_contains "$SLOT" 'scale: 0.94 + 0.06 * root.normalizedProgress' 'slot content uses a restrained scale transition'
qsw_assert_contains "$SLOT" 'visible: shown || normalizedProgress > 0.001' 'slot remains alive until its exit animation finishes'
qsw_assert_contains "$SLOT" 'clip: true' 'slot clips content during either-axis collapse'
qsw_assert_contains "$SLOT" 'Behavior on progress' 'rapid state changes reverse the active transition instead of restarting it'
qsw_assert_contains "$SLOT" 'onStopped: root.notifyHiddenAfterExit()' 'the app-list snapshot is released only after the full exit animation stops'
qsw_assert_contains "$SLOT" 'root.duration <= 0' 'zero-duration exits still complete their retained content lifecycle'
qsw_assert_contains "$SLOT" 'Config.animationDuration(180, "appearance")' 'Bar transitions use the shared appearance timing'
qsw_assert_contains "$SLOT" 'Config.animationEasingType(root.animationProfile, root.shown ? "enter" : "exit")' 'Bar transitions use the shared enter/exit easing'
qsw_assert_contains "$SLOT" 'easing.bezierCurve: Config.animationBezierCurve' 'Bar transitions preserve custom Bezier easing'
qsw_assert_contains "$SLOT" 'signal hidden()' 'the app-list snapshot can be released after its exit completes'
qsw_assert_contains "$SLOT" 'readonly property Item inputRegion: clickArea' 'the Gmail-only click target can be used as the PanelWindow mask'
qsw_assert_contains "$SLOT" 'acceptedButtons: root.interactive ? Qt.LeftButton : Qt.NoButton' 'noninteractive Bar slots remain click-through'

qsw_assert_contains "$BAR" 'import "primitives" as Primitives' 'Bar uses the shared animation primitive'
qsw_assert_contains "$BAR" 'id: appsVisibilitySlot' 'the running-app strip animates as one layout item'
qsw_assert_contains "$BAR" 'shown: root.applicationListTargetVisible' 'the app strip follows the configured and available state'
qsw_assert_contains "$BAR" 'onHidden: root.clearApplicationSnapshotAfterExit()' 'the old app list is retained through the exit morph'
qsw_assert_contains "$BAR" 'property var applicationSnapshot: []' 'the app strip keeps its last visible model during exit'
qsw_assert_contains "$BAR" 'if (root.applicationListTargetVisible)' 'the app snapshot only updates while the strip is meant to be visible'
qsw_assert_contains "$BAR" 'root.applicationSnapshot = []' 'the retained app snapshot is released after the exit transition'
qsw_assert_contains "$BAR" 'appsVisibilitySlot.width' 'capsule sizing retains the app strip through its exit transition'
qsw_assert_contains "$MODEL" '21 * apps * indicators' 'app/divider spacing morphs without an end-of-transition jump'
qsw_assert_contains "$MODEL" 'return Math.max(apps, indicators)' 'the shared capsule inset follows the active item morph'
qsw_assert_contains "$BAR" 'visible: width >= 24 || root.appVisibilityProgress < 0.999' 'the original minimum capsule width is preserved outside transitions'
qsw_assert_contains "$BAR" 'opacity: root.layoutDragHidden ? 0 : Math.max(root.appVisibilityProgress, root.indicatorVisibilityProgress)' 'the capsule fades with its last visible Bar content'
qsw_assert_contains "$BAR" 'id: keyboardIndicatorSlot' 'keyboard layout visibility animates'
qsw_assert_contains "$BAR" 'id: updatesIndicatorSlot' 'update indicator visibility animates'
qsw_assert_contains "$BAR" 'BarStatus.updatesCount > 0' 'the internal package count still controls whether updates are available'
qsw_assert_not_contains "$BAR" 'String(BarStatus.updatesCount)' 'the Updates indicator no longer displays an unexplained numeric package count'
qsw_assert_contains "$BAR" 'id: gmailIndicatorTarget' 'Gmail indicator visibility animates'
qsw_assert_contains "$BAR" 'BarModel.applicationSlotsForBarWidgetOrder(applicationCapacityScreenWidth, targetStatusSizes, widgetOrder, targetWidgetProgress, applicationIconSize)' 'application overflow calculations reserve the complete target widget order'
qsw_assert_contains "$BAR" 'capsuleInsetProgress: widgetLayout.insetProgress' 'outer capsule padding follows every ordered widget during its exit morph'
qsw_assert_contains "$BAR" 'BarModel.barWidgetLayout(widgetOrder,' 'widget positions and animated gaps share the Bar layout model'
qsw_assert_contains "$BAR" 'capsulePreferredWidth: verticalOrientation' 'capsule dimensions switch their primary axis with orientation'
qsw_assert_contains "$BAR" 'root.widgetX("keyboard")' 'keyboard position follows saved widget ordering without losing visibility animation'
qsw_assert_contains "$BAR" 'root.widgetX("updates")' 'updates position follows saved widget ordering without losing visibility animation'
qsw_assert_contains "$BAR" 'root.widgetX("gmail")' 'Gmail position follows saved widget ordering without losing its isolated click region'
qsw_assert_contains "$BAR" 'id: gmailIconSlot' 'the optional Gmail glyph also animates independently'
qsw_assert_contains "$MODEL" 'dividerPositions: dividerPositions' 'the app/status divider remains part of the animated layout flow'
qsw_assert_contains "$BAR" 'keyboardIndicatorSlot.normalizedProgress' 'Bar indicator presence follows animated slot geometry'
qsw_assert_contains "$BAR" 'updatesIndicatorSlot.normalizedProgress' 'update indicator spacing follows its animated visibility'
qsw_assert_contains "$BAR" 'gmailIndicatorTarget.normalizedProgress' 'Gmail indicator spacing follows its animated visibility'
qsw_assert_count "$BAR" 'Primitives.BarVisibilitySlot {' 10 'app list, system tray, status indicators, Gmail glyph, and app badges use the shared transition slot'
qsw_assert_contains "$BAR" 'Qt.openUrlExternally("https://mail.google.com/")' 'Gmail click behavior is preserved through the animation wrapper'
qsw_assert_delimiter_balance "$SLOT" 'Bar visibility slot QML delimiters'
qsw_assert_delimiter_balance "$BAR" 'Bar QML delimiters'

printf 'Bar visibility morph: animated application strip, indicators, Gmail glyph, and app badges: OK\n'
