#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
OPTIONS="$ROOT/js/bar/BarSettings.js"
SERVICE="$ROOT/services/CustomBarWidgets.qml"
BAR="$ROOT/components/Bar.qml"
SECTION="$ROOT/components/settings/sections/SettingsBarSection.qml"
MODEL="$ROOT/js/bar/BarModel.js"
OUTPUT="$ROOT/js/bar/CustomBarOutput.js"
QMLDIR="$ROOT/qmldir"
for file in "$OPTIONS" "$SERVICE" "$BAR" "$SECTION" "$MODEL" "$OUTPUT" "$QMLDIR"; do
    [[ -s "$file" ]] || { printf 'Custom Bar Widgets: missing %s\n' "$file" >&2; exit 1; }
done
qsw_assert_contains "$QMLDIR" 'singleton CustomBarWidgets 1.0 services/CustomBarWidgets.qml' 'one shared custom widget collector is registered'
for token in 'showCustomWidgets: true' 'customWidgets: []' 'function normalize(value)' 'source.customWidgets.slice(0, 8)' 'refreshInterval:' 'timeoutMs:' 'maxOutputBytes:' 'leftAction:' 'middleAction:' 'rightAction:'; do
    qsw_assert_contains "$OPTIONS" "$token" "profile schema: $token"
done
for token in 'function normalizedDefinitions()' 'output.length < 8' 'function acceptOutput(definition, raw)' 'JSON.parse(source)' 'encodedLength > definition.maxOutputBytes' 'function setError(id, message)' 'function startNext()' 'Settings.barSettings.showCustomWidgets === false' 'invalid_unicode' 'definitionsRevision' 'activeDefinitionsRevision' 'encodeURIComponent(source)' 'function appendStdoutChunk(chunk)' 'CustomBarOutput.appendChunk(' 'stdoutBuffer' 'stdoutBytes' 'outputFailure' 'proc.signal(9)' 'function runAction(action)' 'function launchValidatedProcess(exitCode)' 'Команда не найдена' 'resolved=$(command -v' 'custom-bar-widget-validator' 'command -v "$1"' 'validator.running = true' 'timeoutTimer.restart()' 'proc.running = false' 'interval: 1000' 'Qt.callLater(root.startNext)' 'last valid result survives' 'Process {' 'onExited: function(exitCode)'; do
    qsw_assert_contains "$SERVICE" "$token" "collector contract: $token"
done
qsw_assert_contains "$SERVICE" $'stdout: SplitParser {\n            splitMarker: ""\n            onRead: chunk => root.appendStdoutChunk(chunk)\n        }' 'stdout is consumed as bounded arbitrary-sized chunks instead of a whole-stream collector'
qsw_assert_contains "$SERVICE" $'stderr: SplitParser {\n            splitMarker: ""\n            onRead: chunk => { }\n        }' 'stderr is continuously drained without retaining an unbounded buffer'
qsw_assert_not_contains "$SERVICE" 'StdioCollector' 'custom widget streams never use an unbounded stdio collector'
for token in 'function utf8ByteLength(value)' 'function appendChunk(current, chunk, currentBytes, maxBytes)' 'addedBytes < 0' 'used + addedBytes > limit' 'error: "output_limit"' 'error: "invalid_unicode"'; do
    qsw_assert_contains "$OUTPUT" "$token" "bounded output helper: $token"
done
qsw_assert_before "$OUTPUT" 'used + addedBytes > limit' 'text: text + addition' 'output helper checks the byte budget before appending'
qsw_assert_contains "$SERVICE" 'proc.command = [definition.command].concat(definition.arguments)' 'commands and arguments are passed without shell expansion'
qsw_assert_contains "$BAR" 'BarModel.barWidgetLayout(widgetOrder,' 'custom widget participates in the shared ordered layout'
qsw_assert_contains "$BAR" 'root.widgetX("custom")' 'custom widget group follows the configured widget order'
qsw_assert_contains "$BAR" 'CustomBarWidgets.results[modelData.id]' 'Bar renders the shared last-good result'
qsw_assert_contains "$BAR" 'columns: root.verticalOrientation ? 1 : Math.max(1, root.customWidgetDefinitions.length)' 'custom widgets stack in the vertical Bar and share a row horizontally'
qsw_assert_contains "$BAR" 'Math.max(customWidgetIcon.implicitWidth, customWidgetLabel.implicitWidth)' 'vertical widgets reserve cross-axis space for their text labels'
qsw_assert_contains "$BAR" 'CustomBarWidgets.runAction(customWidgetItem.modelData.leftAction)' 'left click dispatches the configured action'
qsw_assert_contains "$BAR" 'PopupWindow {' 'custom widget tooltips use an independent native popup surface'
qsw_assert_contains "$BAR" 'anchor.item: customWidgetItem' 'custom widget tooltip is anchored to its widget without using the Bar overlay'
qsw_assert_contains "$BAR" 'root.barOnRight ? -width - 8 : customWidgetItem.width + 8' 'vertical tooltips open outside the left/right edge of the Bar'
qsw_assert_contains "$BAR" 'customWidgetTooltipMetrics.advanceWidth' 'custom widget tooltips wrap to a bounded width'
qsw_assert_contains "$BAR" 'tooltipDelayElapsed' 'custom widget tooltip preserves its hover delay'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? null : (root.customWidgetsTargetVisible ? customWidgetSlot : null) }' 'custom widgets receive input only inside their own hit region' 
qsw_assert_contains "$SECTION" 'heading: "Пользовательские виджеты"' 'settings expose custom widget definitions'
qsw_assert_contains "$SECTION" 'Ошибка запуска:' 'runtime command validation errors are visible in Bar settings'
qsw_assert_contains "$SECTION" 'settings.setBarSetting("customWidgets", normalized, true)' 'definitions are written to disk immediately while remaining profile-dirty until Save'
qsw_assert_contains "$SECTION" 'Применить JSON' 'settings validate JSON before applying it'
qsw_assert_contains "$MODEL" '"custom"' 'layout engine recognizes the custom widget group'
qsw_assert_delimiter_balance "$SERVICE" 'CustomBarWidgets QML delimiters'
qsw_assert_delimiter_balance "$BAR" 'Bar custom widget QML delimiters'
qsw_assert_delimiter_balance "$SECTION" 'Bar custom widget settings QML delimiters'
qsw_assert_contains "$OPTIONS" 'label: String(item.label || item.text || "")' 'profile JSON owns the static widget label (legacy text migrates to label)'
qsw_assert_contains "$SERVICE" 'text: String(parsed.text === undefined ? (parsed.value || "") : parsed.text)' 'script output supplies only live text/value data'
qsw_assert_contains "$SERVICE" 'icon: definition.icon' 'icon is owned by profile JSON, not script output'
qsw_assert_contains "$SERVICE" 'color: definition.color' 'color is owned by profile JSON, not script output'
qsw_assert_contains "$SERVICE" 'tooltip: definition.tooltip' 'tooltip is owned by profile JSON, not script output'
qsw_assert_contains "$SERVICE" 'Script output is the live data source' 'collector documents the data/presentation split'
qsw_assert_contains "$SERVICE" 'label: String(item.label || "").slice(0, 64)' 'collector uses profile label metadata'
qsw_assert_contains "$BAR" 'readonly property string iconText: String(modelData.icon || "")' 'Bar icon is read from profile JSON'
qsw_assert_contains "$BAR" 'String(modelData.label || "")' 'Bar combines the profile label with live script data'
qsw_assert_contains "$BAR" 'customWidgetItem.modelData.tooltip || ""' 'Bar tooltip is read from profile JSON'
qsw_assert_contains "$SECTION" 'mapToItem(root.Window.window.contentItem, 0, 0).y - 125' 'JSON editor fills the remaining settings-window height'
qsw_assert_contains "$SECTION" 'ScrollView {' 'JSON editor uses a scrollable container'
qsw_assert_contains "$SECTION" 'ScrollBar.vertical: SettingsScrollBar' 'ScrollView owns the JSON editor vertical scrollbar'
qsw_assert_contains "$SECTION" 'width: customWidgetsScroll.availableWidth' 'JSON TextArea fills the ScrollView content width'
qsw_assert_contains "$SECTION" 'Скрипт — источник динамических данных' 'settings explain that script output is data and profile JSON owns presentation'
printf 'Custom Bar Widgets: bounded UTF-8 streaming, discarded stderr, last-good output, profile settings and layout: OK\n'
