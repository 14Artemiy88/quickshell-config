#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
BAR="$ROOT/components/Bar.qml"
SHELL="$ROOT/shell.qml"
SECTION="$ROOT/components/settings/sections/SettingsModulesSection.qml"
META="$ROOT/js/settings/SettingsMetadata.js"
SETTINGS="$ROOT/Settings.qml"
APPLY="$ROOT/js/settings/SettingsApplyState.js"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
QML_SUITE="$ROOT/tests/qml/settings/modules_reset_scope.qml"

qsw_assert_contains "$META" '"bar":[-999999,4,0,34]' 'Bar geometry has an auto-width default anchored to the right'
qsw_assert_contains "$META" '"bar":true' 'Bar frame and background defaults are enabled'
qsw_assert_contains "$SETTINGS" 'property var barRuntimeGeometry: [0, 4, 360, 34]' 'Bar exposes live resolved geometry for the Modules overview'
qsw_assert_contains "$SETTINGS" 'bar: [-999999,4,0,34]' 'Bar geometry is included in the persistent Settings map'
qsw_assert_contains "$APPLY" 'if (savedFrames.bar !== undefined) frames.bar = !!savedFrames.bar' 'profile loading restores Bar frame state'
qsw_assert_contains "$APPLY" 'if (savedBackgrounds.bar !== undefined) backgrounds.bar = !!savedBackgrounds.bar' 'profile loading restores Bar background state'
qsw_assert_contains "$APPLY" 'if (savedMonitors.bar !== undefined' 'profile loading restores Bar monitor assignment'
qsw_assert_contains "$APPLY" 'var blurNames = moduleNames.concat(["launcher", "bar", "settings"])' 'profile loading restores Bar blur state'
qsw_assert_contains "$SHELL" 'Bar { layoutEditMode: shell.layoutEditMode; layoutEditor: moduleLayoutEditorWindow }' 'Bar receives the shared layout-edit state and proxy controller'
qsw_assert_contains "$BAR" 'Settings.geometryForLayout("bar")' 'Bar reads persistent and transient Smart Editing geometry'
qsw_assert_contains "$BAR" 'Settings.moduleMonitors || {}).bar' 'Bar targets its configured module monitor'
qsw_assert_contains "$BAR" 'implicitWidth: Math.max(1, capsuleWidth)' 'Bar surface width follows the configured/automatic capsule width'
qsw_assert_contains "$BAR" 'implicitHeight: Math.max(1, capsuleHeight)' 'Bar surface height follows the configured geometry'
qsw_assert_contains "$BAR" 'Settings.beginGeometryDrag("bar")' 'Smart Editing starts the shared geometry transaction'
qsw_assert_contains "$BAR" 'Settings.updateGeometryDrag("bar", root.capsuleLeft, root.capsuleTop)' 'Smart Editing normalizes current auto coordinates before dragging'
qsw_assert_contains "$BAR" 'Settings.endGeometryDrag("bar", monitorName, localX, localY)' 'Smart Editing persists the final coordinates and screen'
qsw_assert_contains "$BAR" 'Settings.cancelGeometryDrag("bar")' 'Smart Editing cancels uncommitted Bar movement'
qsw_assert_contains "$BAR" 'visible: root.layoutEditMode' 'Bar exposes a dedicated drag handle only in Smart Editing'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? capsule : (root.applicationListTargetVisible ? appsVisibilitySlot : null) }' 'Bar expands its input region only while editing and preserves app-icon and Gmail input regions otherwise'
qsw_assert_contains "$BAR" 'Settings.moduleFrames.bar' 'Bar frame setting controls its visible border'
qsw_assert_contains "$BAR" 'Settings.moduleBackgrounds.bar' 'Bar background setting controls its capsule fill'
qsw_assert_contains "$BAR" 'Settings.moduleBlurEnabled.bar' 'Bar blur setting controls its blur region'
qsw_assert_contains "$SECTION" 'function barGeometryValue(index)' 'Modules overview resolves the current auto Bar coordinates'
qsw_assert_contains "$SECTION" 'function writeBarGeometry(index, value)' 'Modules overview persists edited Bar geometry'
qsw_assert_contains "$SECTION" 'return isFinite(height) && height >= 0 ? Math.min(100, Math.round(height)) : 34' 'Bar geometry preserves explicit zero as automatic thickness'
qsw_assert_contains "$SECTION" 'next = Math.max(0, Math.min(100, Math.round(next)))' 'Bar height editor accepts zero'
qsw_assert_contains "$SECTION" 'minimum: index < 2 ? -10000 : 0' 'Bar width and height fields have zero lower bound'
qsw_assert_contains "$BAR" 'configuredCapsuleHeight === 0 ? automaticCapsuleHeight : configuredCapsuleHeight' 'zero Bar height selects content-driven thickness'
qsw_assert_contains "$BAR" 'BarModel.barWidgetCrossSize' 'automatic horizontal thickness follows the visible child cross-size'
qsw_assert_section_contains "$BAR" 'readonly property real automaticCapsuleHeight:' 'readonly property real capsulePreferredHeight:' '}), widgetVisibilityProgress) + 20 * capsuleInsetProgress' 'automatic horizontal thickness uses current animated visibility progress'
qsw_assert_section_not_contains "$BAR" 'readonly property real automaticCapsuleHeight:' 'readonly property real capsulePreferredHeight:' 'targetWidgetProgress' 'automatic horizontal thickness must not use target visibility progress'
qsw_assert_contains "$SECTION" 'model: ["X", "Y", "Width", "Height"]' 'Bar overview exposes all four standard geometry fields'
qsw_assert_contains "$SECTION" 'settings.moduleFrames.bar' 'Bar frame toggle is wired to the module overview'
qsw_assert_contains "$SECTION" 'settings.moduleBackgrounds.bar' 'Bar background toggle is wired to the module overview'
qsw_assert_contains "$SECTION" 'settings.moduleBlurEnabled.bar' 'Bar blur toggle is wired to the module overview'
qsw_assert_contains "$SECTION" 'saveScope("moduleRow", "bar")' 'Bar geometry and appearance have independent profile Save'
qsw_assert_contains "$SECTION" 'settings.resetModuleRow("bar")' 'Bar geometry and appearance have independent profile Reset'
qsw_assert_contains "$SCOPE" 'rowName === "bar"' 'Bar row scope recognizes its module-specific controls'
qsw_assert_contains "$PROFILES" 'if (root === "modules" && overviewName === "launcher") continue' 'page-level root replacement retains normal Launcher exclusions'
qsw_assert_not_contains "$PROFILES" 'if (root !== "modules" && overviewName === "bar") continue' 'page-level Modules persistence no longer skips Bar geometry/appearance'
qsw_assert_contains "$RESETS" 'function resetModuleRowImplementation(owner, config, moduleName)' 'Bar uses the generic profile-backed module-row reset implementation'
qsw_assert_contains "$QML_SUITE" 'Bar row Reset and Save own its complete geometry and appearance' 'Bar row geometry/appearance Save and Reset are covered'
qsw_assert_contains "$QML_SUITE" 'page-level Modules Save includes Bar geometry' 'page-level Modules Save includes Bar geometry'
qsw_assert_delimiter_balance "$BAR" 'Bar geometry/Smart Editing QML delimiters'
qsw_assert_delimiter_balance "$SECTION" 'Modules geometry settings QML delimiters'
qsw_assert_delimiter_balance "$SHELL" 'Shell Smart Editing wiring delimiters'
qsw_assert_delimiter_balance "$APPLY" 'Settings profile-apply delimiters'
printf 'Bar geometry and Smart Editing integration: configured monitor, profile scope, shared drag proxy, and appearance: OK\n'
