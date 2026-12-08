#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
COMPONENT="$ROOT/components/settings/primitives/SettingsSortOrder.qml"
SECTION="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
source "$ROOT/tests/lib/assertions.sh"

for file in "$COMPONENT" "$SECTION" "$CONFIG" "$DEFAULTS" "$PERSIST" "$RESETS"; do
    test -f "$file"
done

# The reusable settings primitive is based on the project's existing drag-sort behavior.
for token in 'property var items: []' 'property var orderIds: []' 'signal reordered(var nextOrderIds)' \
    'function normalizedOrderIds()' 'function orderedItems()' 'function moveItem(fromIndex, toIndex)' \
    'Primitives.DragReorderHandle {' 'listRepeater: orderRepeater' 'dropIndicatorHost: root.dropIndicatorHost ? root.dropIndicatorHost : root' \
    'dropOnRowTarget: true' 'onReorderRequested:' 'property var moveHandler: null' 'root.moveHandler(from, to, next.slice(0))' 'SettingsSearchHighlight {' 'settingsSearchable: true'; do
    qsw_assert_contains "$COMPONENT" "$token" "sort primitive contains $token"
done
qsw_assert_delimiter_balance "$COMPONENT" 'SettingsSortOrder QML delimiter balance'

# Network order now uses the generic primitive and retains the established boolean Config contract.
qsw_assert_contains "$SECTION" 'heading: "Порядок строк"' 'network row order group remains'
qsw_assert_contains "$SECTION" 'id: networkRowOrderSettingsGroup' 'network order group provides a stable drag overlay host'
qsw_assert_contains "$SECTION" 'dropIndicatorHost: networkRowOrderSettingsGroup' 'network sort uses the containing settings group as drag host'
qsw_assert_contains "$SECTION" 'SettingsSortOrder {' 'network row order uses sort primitive'
qsw_assert_contains "$SECTION" '{ id: "upload", label: "Upload" }' 'upload sortable entry exists'
qsw_assert_contains "$SECTION" '{ id: "download", label: "Download" }' 'download sortable entry exists'
qsw_assert_contains "$SECTION" 'orderIds: Config.networkUploadFirst ? ["upload", "download"] : ["download", "upload"]' 'legacy boolean seeds the order'
qsw_assert_contains "$SECTION" 'moveHandler: function(fromIndex, toIndex, nextOrderIds)' 'network sort commits through direct index callback'
qsw_assert_contains "$SECTION" 'currentOrder.splice(fromIndex, 1)' 'network sort removes the dragged item from current order'
qsw_assert_contains "$SECTION" 'currentOrder.splice(toIndex, 0, movedId)' 'network sort inserts the dragged item at destination'
qsw_assert_contains "$SECTION" 'Config.networkUploadFirst = uploadFirst' 'drag order writes established boolean key'
qsw_assert_contains "$SECTION" 'root.settings.save()' 'drag order persists changes'
qsw_assert_not_contains "$SECTION" 'networkOrderBox' 'old combo is removed'
qsw_assert_contains "$CONFIG" 'property bool networkUploadFirst:' 'network boolean Config remains'
qsw_assert_contains "$DEFAULTS" 'networkUploadFirst:' 'network boolean default remains'
qsw_assert_contains "$PERSIST" 'networkUploadFirst:' 'network boolean persistence remains'
qsw_assert_contains "$RESETS" '"networkUploadFirst"' 'network boolean Reset remains'
qsw_assert_delimiter_balance "$SECTION" 'Network settings QML delimiter balance'

printf 'Network row ordering uses reusable drag-sort primitive: OK\n'
