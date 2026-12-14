#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/settings/primitives/SettingsGroup.qml"

qsw_assert_contains "$FILE" 'property bool hideWhenDescriptionsHidden: false' 'description-only groups can opt into collapsing with the global descriptions setting'
qsw_assert_contains "$FILE" 'root.hideWhenDescriptionsHidden && !Config.settingsShowDescriptions' 'the empty-group state follows the global descriptions preference'
qsw_assert_contains "$FILE" 'implicitHeight: root.hiddenByDescriptionPreference ? 0 :' 'hidden description-only groups reserve no vertical space'
qsw_assert_contains "$FILE" 'visible: root.showFrame && !root.hiddenByDescriptionPreference' 'empty description-only groups hide their frame'
qsw_assert_contains "$FILE" 'visible: root.hasHeading && !root.hiddenByDescriptionPreference' 'empty description-only groups hide their heading'
qsw_assert_contains "$FILE" 'highlighted: root.settingsSearchHighlighted && !root.hiddenByDescriptionPreference' 'search highlight remains conditional while description-only group is hidden'
highlightBlock=$(awk '/SettingsSearchHighlight \{/ { capture=1 } capture { print } capture && /^[[:space:]]*}/ { exit }' "$FILE")
if grep -Fq 'visible:' <<<"$highlightBlock"; then
    printf 'FAIL: SettingsGroup overrides the reusable highlight visibility binding\n' >&2
    exit 1
fi
qsw_assert_contains "$FILE" 'var candidate = items[0]' 'first direct Text is the reactive title source'
qsw_assert_contains "$FILE" 'candidate.text === undefined' 'candidate must be a Text-like item'
qsw_assert_contains "$FILE" 'candidate.parent = root' 'title source is detached from layout'
qsw_assert_contains "$FILE" 'candidate.opacity = 0' 'title source is hidden without deleting bindings'
qsw_assert_contains "$FILE" 'candidate.width = 0' 'hidden title source has zero width'
qsw_assert_contains "$FILE" 'candidate.height = 0' 'hidden title source has zero height'
qsw_assert_contains "$FILE" 'id: headingLabel' 'visible legend uses a separate Text item'
qsw_assert_contains "$FILE" 'text: root.renderedHeading' 'legend renders the computed heading'
qsw_assert_contains "$FILE" 'if (root.heading.trim().length > 0)' 'explicit headings bypass child-order inference'
qsw_assert_contains "$FILE" 'color: Config.settingsSubheading' 'legend color follows mini-heading color'
qsw_assert_contains "$FILE" 'readonly property bool hasHeading' 'heading visibility is computed once'
qsw_assert_contains "$FILE" 'root.renderedHeading.trim().length > 0' 'empty rendered headings are excluded'
qsw_assert_contains "$FILE" 'root.headingSource.visible' 'hidden source headings are excluded'
qsw_assert_contains "$FILE" 'visible: root.hasHeading' 'legend visibility follows hasHeading'
qsw_assert_contains "$FILE" '(root.hasHeading ? root.headingContentGap : 0)' 'empty/hidden headings reserve no gap'
qsw_assert_contains "$FILE" 'TextMetrics {' 'legend width uses text metrics'
qsw_assert_contains "$FILE" 'headingMetrics.advanceWidth,' 'measured text width is used'
qsw_assert_contains "$FILE" 'root.width - root.padding * 2 - 16' 'legend width is constrained by group width'
qsw_assert_not_contains "$FILE" 'root.parent ? root.parent.width' 'legend width does not depend on parent width'
qsw_assert_contains "$FILE" 'anchors.topMargin: root.hasHeading ? 8 : 0' 'frame cutout margin follows heading visibility'
qsw_assert_contains "$FILE" 'id: headingBorderCutout' 'frame has a dedicated heading cutout'
qsw_assert_contains "$FILE" 'color: root.headingBackgroundColor' 'cutout uses the heading surface color'
qsw_assert_contains "$FILE" 'y: 8 - root.borderWidth' 'cutout overlaps the top frame edge'
qsw_assert_contains "$FILE" 'property color backgroundColor: Config.transparent' 'groups default to transparent surfaces'
qsw_assert_contains "$FILE" 'color: root.backgroundColor' 'group uses configured surface color'
qsw_assert_contains "$FILE" 'border.color: root.borderColor' 'frame outline color remains configurable'
qsw_assert_contains "$FILE" 'border.width: (Config.cardBordersEnabled || root.forceFrameBorder) ? root.borderWidth : 0' 'frame outline respects global and forced visibility'
qsw_assert_contains "$FILE" 'root.padding + (root.hasHeading ? root.headingContentGap : 0)' 'content offset exists only below a visible heading'
qsw_assert_contains "$FILE" 'if (!root.showFrame || root.headingSource || root.adoptingHeading)' 'no-frame groups retain their previous behavior'

printf 'SettingsGroup fieldset legend, source adoption, width, spacing and frame behavior: OK\n'
