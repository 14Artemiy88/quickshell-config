#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WIDGET="$ROOT/components/WidgetWindow.qml"
BOTTOM_WIDGET="$ROOT/components/BottomWidget.qml"
VISIBILITY="$ROOT/components/primitives/AnimatedVisibility.qml"
SHELL_QML="$ROOT/shell.qml"

# Dedicated windows retain their local mask; shared Bottom items export input/blur
# geometry to the per-monitor surface that owns their actual layer-shell region.
for token in \
    'property bool manageInputMask: false' \
    'property bool inputMaskEnabled: true' \
    'mask: (root.manageInputMask || root.moduleName !== "") ? managedInputMask : null' \
    'item: root.inputMaskEnabled && root.moduleEnabled && contentHost.visible && contentHost.enabled ? contentHost : null' \
    'property Item backgroundBlurItem: contentHost' \
    'property bool backgroundBlurVisible: true'; do
    qsw_assert_contains "$WIDGET" "$token" "WidgetWindow stable surface contract: $token"
done
qsw_assert_contains "$WIDGET" 'width: 0' 'WidgetWindow managed mask starts with zero width'
qsw_assert_contains "$WIDGET" 'height: 0' 'WidgetWindow managed mask starts with zero height'
for token in \
    'readonly property Item surfaceInputItem:' \
    'return root.inputMaskEnabled ? contentHost : null' \
    'readonly property Item surfaceBlurItem:' \
    'root.backgroundBlurEnabled && root.backgroundBlurVisible' \
    'property bool backgroundBlurVisible: true' \
    'property bool manageInputMask: false'; do
    qsw_assert_contains "$BOTTOM_WIDGET" "$token" "BottomWidget exported surface contract: $token"
done
qsw_assert_contains "$BOTTOM_WIDGET" 'z: root.stackOrder' 'BottomWidget applies universal QQuickItem z order'

# Blur must follow the content item that physically moves with the slide.
for token in \
    'readonly property Item blurRegionItem: contentHost' \
    'target: root' \
    'property: "transitionProgress"' \
    'x: root.transitionProgress * root.activeHiddenX' \
    'y: root.transitionProgress * root.activeHiddenY'; do
    qsw_assert_contains "$VISIBILITY" "$token" "AnimatedVisibility slide/blur contract: $token"
done
qsw_assert_not_contains "$VISIBILITY" 'contentTransform' 'no stationary Translate-only content transform'

# Keep structural checks for each touched QML source; no QML parser dependency.
for file in "$WIDGET" "$BOTTOM_WIDGET" "$VISIBILITY" "$SHELL_QML"; do
    qsw_assert_delimiter_balance "$file" "balanced QML delimiters: ${file#$ROOT/}"
done

# Each surface has its own content visibility, input mask and moving blur region.
for entry in \
    'id: calendarWindow|moduleEnabled: Settings.calendar|backgroundBlurItem: calendarVisibility.blurRegionItem|inputMaskEnabled: shell.calendarVisible || Config.calendarAlwaysVisible || calendarVisibility.running || shell.layoutEditMode' \
    'id: mopidyWindow|moduleEnabled: Settings.mopidy|backgroundBlurItem: mopidyVisibility.blurRegionItem|inputMaskEnabled: !Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible || mopidyVisibility.running || shell.layoutEditMode' \
    'id: settingsWindow|visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(settingsWindow.resolvedWindowScreen)|backgroundBlurItem: settingsVisibility.blurRegionItem|inputMaskEnabled: shell.settingsVisible || settingsVisibility.running'; do
    IFS='|' read -r marker module_state blur mask <<<"$entry"
    qsw_assert_window_contains "$SHELL_QML" "$marker" 3200 "$module_state" "${marker}: stable surface activation"
    qsw_assert_window_contains "$SHELL_QML" "$marker" 3200 'manageInputMask: true' "${marker}: managed click-through mask"
    qsw_assert_window_contains "$SHELL_QML" "$marker" 3200 "$mask" "${marker}: content-driven input mask"
    qsw_assert_window_contains "$SHELL_QML" "$marker" 3200 "$blur" "${marker}: animated blur region"
    qsw_assert_window_contains "$SHELL_QML" "$marker" 3200 'backgroundBlurVisible:' "${marker}: hidden blur is cleared"
done

echo 'Stable surfaces avoid compositor fade; hidden input masks clear and blur follows slide geometry: OK'
