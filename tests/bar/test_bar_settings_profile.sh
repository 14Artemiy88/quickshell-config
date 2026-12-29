#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
META="$ROOT/js/settings/SettingsMetadata.js"
SETTINGS="$ROOT/Settings.qml"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyState.js"
SECTION="$ROOT/components/settings/sections/SettingsModulesSection.qml"
BAR_SECTION="$ROOT/components/settings/sections/SettingsBarSection.qml"
PAGE_CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
SHELL="$ROOT/shell.qml"
QMldir="$ROOT/qmldir"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
RESET="$ROOT/js/settings/SettingsResets.js"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
APPLY_CORE="$ROOT/js/settings/SettingsApplyCore.js"
NAV="$ROOT/components/settings/SettingsNavigationController.qml"
BAR="$ROOT/components/Bar.qml"
PLASMA="$ROOT/components/bar/PlasmaTasksBackend.qml"
BAR_OPTIONS="$ROOT/js/bar/BarSettings.js"
STATUS="$ROOT/services/BarStatus.qml"
SCRIPT="$ROOT/scripts/bar_keyboard_layout"

qsw_assert_contains "$META" 'moduleOverviewNames = moduleNames.concat(["launcher", "bar"])' 'Bar is a first-class geometry-backed row in Modules overview'
qsw_assert_contains "$META" '"bar":true' 'Bar is enabled by default for fresh profiles'
qsw_assert_contains "$SETTINGS" 'property bool bar: true' 'Bar toggle is stored in Settings'
qsw_assert_contains "$PERSIST" 'modules.bar = !!owner.bar' 'Bar toggle is serialized in profile snapshots'
qsw_assert_contains "$APPLY" 'if (modules.bar !== undefined) owner.bar = !!modules.bar' 'Bar toggle restores from existing and future profiles'
qsw_assert_contains "$SECTION" 'settingsSearchId: "module.bar.enabled"' 'Bar toggle is discoverable through Settings search'
qsw_assert_contains "$SECTION" 'saveScope("moduleRow", "bar")' 'Bar state can be saved independently to active profile'
qsw_assert_contains "$SECTION" 'settings.resetModuleRow("bar")' 'Bar state can be reset independently from active profile'
qsw_assert_contains "$SCOPE" 'if (rowName === "bar") {' 'Bar row scope owns module geometry and appearance controls'
qsw_assert_contains "$SCOPE" '["modules", "moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"].indexOf(root) >= 0' 'Modules page scope includes Bar geometry and appearance controls'
qsw_assert_contains "$PROFILES" 'if (rowName === "bar") {' 'Bar row root replacements include geometry and appearance maps'
qsw_assert_not_contains "$PROFILES" 'if (root !== "modules" && overviewName === "bar") continue' 'Modules page root replacements no longer skip Bar geometry and appearance maps'
qsw_assert_contains "$SHELL" 'Bar { layoutEditMode: shell.layoutEditMode; layoutEditor: moduleLayoutEditorWindow }' 'shell connects Bar to the shared Smart Editing controller'
qsw_assert_contains "$BAR" 'ScreenTopology.resolveScreen(' 'the single Bar resolves its configured module monitor'
qsw_assert_contains "$BAR" 'Settings.moduleMonitors || {}).bar' 'Bar honors its per-module monitor assignment'
qsw_assert_contains "$BAR" 'Settings.geometryForLayout("bar")' 'Bar consumes its profile-backed geometry and live drag override'
qsw_assert_contains "$BAR" 'Settings.beginGeometryDrag("bar")' 'Bar begins shared module geometry drags'
qsw_assert_contains "$BAR" 'Settings.endGeometryDrag("bar", monitorName, localX, localY)' 'Bar persists position and target monitor after Smart Editing'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? capsule : (root.applicationListTargetVisible ? appsVisibilitySlot : null) }' 'Bar preserves its application and Gmail input regions outside Smart Editing'
qsw_assert_contains "$SECTION" 'module.bar.geometry.' 'Bar X/Y/Width/Height are searchable from Modules overview'
qsw_assert_contains "$SECTION" 'settings.moduleFrames.bar' 'Bar frame option is wired to Modules overview'
qsw_assert_contains "$SECTION" 'settings.moduleBackgrounds.bar' 'Bar background option is wired to Modules overview'
qsw_assert_contains "$SECTION" 'settings.moduleBlurEnabled.bar' 'Bar blur option is wired to Modules overview'
qsw_assert_contains "$SECTION" 'canSaveScope("moduleRow", "bar")' 'Bar geometry and appearance have independent profile Save'
qsw_assert_contains "$BAR" 'BarSettings.normalize(Settings.barSettings)' 'Bar visual state consumes normalized user preferences'
qsw_assert_not_contains "$BAR" 'Variants {' 'Bar is one PanelWindow rather than one surface per monitor'
[[ "$(grep -c 'PanelWindow {' "$BAR")" -eq 1 ]] || { echo 'Bar must create exactly one PanelWindow' >&2; exit 1; }
qsw_assert_contains "$PLASMA" 'filterMinimized: root.barOptions.showMinimized === false' 'the minimized-window filter follows the Bar preference'
qsw_assert_contains "$PLASMA" 'filterHidden: root.barOptions.showMinimized === false' 'the KDE Wayland hidden/minimized alias follows the same preference'
qsw_assert_contains "$PLASMA" 'TaskManager.TasksModel.GroupDisabled' 'the user can disable application grouping'
qsw_assert_contains "$PLASMA" 'root.barOptions.groupApplications !== false' 'application grouping is profile-backed'
qsw_assert_contains "$BAR_OPTIONS" 'showMinimized: true' 'fresh Bar profiles keep minimized windows visible by default'
qsw_assert_contains "$BAR_OPTIONS" 'currentDesktopOnly: false' 'fresh profiles retain the existing all-desktops view by default'
qsw_assert_contains "$BAR_OPTIONS" 'applicationIconSize: 21' 'fresh profiles retain the established 21px app icon size'
qsw_assert_contains "$BAR_OPTIONS" 'applicationIconSize: [12, 26]' 'app icon size is clamped to a safe range'
qsw_assert_contains "$BAR_SECTION" 'onApplicationIconSizeChanged: write("applicationIconSize", applicationIconSize)' 'app icon size is persisted into the active Bar profile'
qsw_assert_contains "$BAR_SECTION" 'settings.setBarSetting("currentDesktopOnly", checked)' 'current-desktop visibility is saved in the Bar profile'
qsw_assert_contains "$BAR_SECTION" 'enabled: root.plasmaSession' 'current-desktop filtering is disabled where virtual desktop data is unavailable'
qsw_assert_contains "$BAR_SECTION" 'settingsSearchId: "bar-current-desktop-only"' 'current-desktop filtering is discoverable through Settings search'
qsw_assert_contains "$BAR_OPTIONS" 'widgetOrder: ["applications", "separator-1", "systemTray", "separator-2", "keyboard", "updates", "gmail", "custom"]' 'Bar profile defaults preserve the current left-to-right widget arrangement'
qsw_assert_contains "$BAR_OPTIONS" 'function normalizeWidgetOrder(value, source)' 'Bar widget order is validated and completed for all supported widgets'
qsw_assert_contains "$BAR_OPTIONS" 'result.widgetOrder = normalizeWidgetOrder(source.widgetOrder, source)' 'profile loads normalize the saved Bar widget order'
qsw_assert_contains "$BAR_SECTION" 'heading: "Порядок виджетов"' 'Bar settings expose a dedicated drag-reorder group'
qsw_assert_contains "$BAR_SECTION" 'orderIds: root.barOptions.widgetOrder' 'the reorder UI reflects the active Bar profile'
qsw_assert_contains "$BAR_SECTION" 'settings.setBarSetting("widgetOrder", nextOrderIds.slice(0), true)' 'widget order is persisted immediately and remains in the independent Bar profile scope'
qsw_assert_contains "$BAR_OPTIONS" 'showApplications: true' 'fresh Bar profiles show running applications by default'
qsw_assert_contains "$BAR_OPTIONS" 'keyboardIcons: {}' 'Bar profiles store an independent Glyph override for each detected keyboard layout'
qsw_assert_contains "$BAR_OPTIONS" 'keyboardIconFonts: {}' 'Bar profiles store an independent font override for each detected keyboard layout'
qsw_assert_contains "$BAR_OPTIONS" 'function withKeyboardIconFont(current, layoutKey, fontFamily)' 'keyboard layout font overrides are normalized per XKB variant'
qsw_assert_contains "$BAR_OPTIONS" 'function keyboardGlyphFont(current, layoutKey)' 'active layout selects its own optional Glyph font'
qsw_assert_contains "$BAR_OPTIONS" 'if (name === "keyboardIconFonts") return Object.keys(normalizeKeyboardIconFonts(value)).length === 0' 'empty keyboard font maps remain sparse in profile storage'
qsw_assert_contains "$BAR_OPTIONS" 'function withKeyboardIcon(current, layoutKey, glyph)' 'keyboard Glyph edits are normalized by layout code and XKB variant'
qsw_assert_contains "$BAR_OPTIONS" 'function keyboardGlyph(current, layoutKey, fallback)' 'keyboard indicator falls back to the detected layout label when no Glyph is customized'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIcon: "↑"' 'updates indicator keeps its established arrow as the customizable Glyph default'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconEnabled: true' 'updates Glyph visibility is independent from update availability'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconSize: 15' 'updates Glyph has a profile-backed size default'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconColor: ""' 'updates Glyph inherits the current accent by default'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconX: 0' 'updates Glyph has a profile-backed horizontal offset'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconY: 0' 'updates Glyph has a profile-backed vertical offset'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconEnabled' 'updates Glyph visibility participates in boolean normalization'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconSize: [6, 32]' 'updates Glyph size uses the same safe bounds as other Bar Glyphs'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconX: [-10, 10]' 'updates Glyph X offset is bounded'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconY: [-10, 10]' 'updates Glyph Y offset is bounded'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIcon: 32' 'updates Glyph input has a bounded persisted length'
qsw_assert_contains "$BAR_OPTIONS" 'updatesIconColor: 32' 'updates Glyph color has a bounded persisted length'
qsw_assert_contains "$BAR_OPTIONS" 'gmailCountFontSize: 11' 'Gmail count typography has a compact independent default'
qsw_assert_contains "$BAR_OPTIONS" 'gmailIconEnabled: true' 'the Gmail icon can be hidden without hiding its unread count'
qsw_assert_contains "$SCHEMA" 'BarSettings.isDefaultValue(key, normalizedBarSettings[key])' 'empty Bar Glyph maps remain sparse in saved profiles'
qsw_assert_contains "$SETTINGS" 'if (saveNow !== false) root.save()' 'Bar style editors can update profile state without bypassing the page Save button'
qsw_assert_contains "$PERSIST" 'barSettings: BarSettings.normalize(owner.barSettings)' 'Bar detail settings are stored in profile snapshots'
qsw_assert_contains "$PERSIST" 'profileOverrides: overrides' 'unsaved Bar edits are written to disk as overrides before an explicit profile Save'
qsw_assert_contains "$PROFILES" 'var effective = mergeValue(base, overrides)' 'unsaved Bar overrides are reapplied after Quickshell restarts'
qsw_assert_not_contains "$BAR_SECTION" 'setBarSetting(name, value, false)' 'Bar setting editors do not suppress immediate disk persistence'
qsw_assert_contains "$APPLY" 'owner.barSettings = BarSettings.normalize(o.barSettings)' 'Bar detail settings are restored from profile snapshots'
qsw_assert_contains "$SCOPE" 'if (scope === "bar") return root === "barSettings"' 'Bar details have an independent profile Save/Reset scope'
qsw_assert_contains "$REGISTRY" '{ id: "bar", defaultLabel: "Общие", groupId: "bar"' 'Bar is a dedicated navigation folder'
qsw_assert_contains "$REGISTRY" '{ id: "bar", saveScope: "barGeneral", subTabs: [] }' 'Bar page has its own profile save scope'
qsw_assert_contains "$APPLY_CORE" '"launcher", "bar", "barApplications", "barKeyboard"' 'fallback active-page metadata recognizes Bar'
qsw_assert_contains "$APPLY_CORE" 'bar:"Общие"' 'fallback page labels preserve the Bar General page'
qsw_assert_contains "$SCHEMA" 'var ids = ["appearance", "modules", "dashboard", "launcher", "bar", "notifications", "general"]' 'collapsed sidebar preferences include the Bar navigation entry'
qsw_assert_contains "$APPLY_CORE" 'bar: ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"]' 'defensive navigation fallback includes every Bar child page'
qsw_assert_contains "$PROFILES" 'bar: ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"]' 'profile fallback includes every Bar child page'
qsw_assert_contains "$REGISTRY" 'if (savedGroupOrder.indexOf("bar") < 0)' 'older navigation snapshots are upgraded with the Bar page'
qsw_assert_contains "$RESET" 'function resetBarSettings(owner, config)' 'Bar details have an independent profile reset entry point'
qsw_assert_contains "$RESET" 'var source = BarSettings.normalize(profile.barSettings !== undefined ? profile.barSettings : owner.defaultBarSettings)' 'Bar reset restores the active profile or defaults'
qsw_assert_contains "$NAV" 'case "bar":' 'Bar child pages reset their shared profile scope'
qsw_assert_contains "$PAGE_CONTENT" 'objectName: "settings-search-page:" + (root.host && ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"].indexOf(root.host.currentPageId) >= 0 ? root.host.currentPageId : "bar")' 'all Bar child pages are mounted in the shared page host and search index'
qsw_assert_contains "$SECTION" 'saveScope: "modules"' 'Modules page keeps only its own module settings scope'
qsw_assert_contains "$BAR_SECTION" 'heading: "Отображение приложений"' 'Applications subtab has an independent visibility frame'
qsw_assert_contains "$BAR_SECTION" 'heading: "Отображение раскладки"' 'Keyboard subtab has an independent visibility frame'
qsw_assert_contains "$BAR_SECTION" 'heading: "Отображение обновлений"' 'Updates subtab has an independent visibility frame'
qsw_assert_contains "$BAR_SECTION" 'heading: "Отображение Gmail"' 'Gmail subtab has an independent visibility frame'
qsw_assert_contains "$BAR_SECTION" 'heading: "Список приложений"' 'Bar folder separates running application preferences'
qsw_assert_contains "$BAR_SECTION" 'settings.setBarSetting("showMinimized", checked)' 'minimized-window visibility is user-configurable'
qsw_assert_contains "$BAR_SECTION" 'settings.setBarSetting("groupApplications", checked)' 'application grouping is user-configurable'
qsw_assert_contains "$BAR_SECTION" 'settings.setBarSetting("showWindowCount", checked)' 'window count badges are user-configurable'
qsw_assert_contains "$BAR_SECTION" 'settings.setBarSetting("showActiveIndicator", checked)' 'the active-app marker is user-configurable'
qsw_assert_contains "$BAR_SECTION" 'settingsSearchSubTabIndex: 0' 'Applications controls are scoped to the Applications page'
qsw_assert_contains "$BAR_SECTION" 'settingsSearchSubTabIndex: 0' 'Keyboard controls are scoped to the Keyboard page'
qsw_assert_contains "$BAR_SECTION" 'settingsSearchSubTabIndex: 0' 'Updates controls are scoped to the Updates page'
qsw_assert_contains "$BAR_SECTION" 'settingsSearchSubTabIndex: 0' 'Gmail controls are scoped to the Gmail page'
qsw_assert_contains "$BAR_SECTION" 'import "../../primitives"' 'Bar settings use the shared MorphGeometry primitive'
for morph in barApplicationsSettingsMorph barKeyboardSettingsMorph barUpdatesSettingsMorph barGmailSettingsMorph barSystemTraySettingsMorph; do
    qsw_assert_contains "$BAR_SECTION" "id: $morph" "$morph has an independent frame morph"
done
qsw_assert_count "$BAR_SECTION" 'opacity: normalizedProgress' 5 'all conditional Bar frames fade in sync with their geometry morph'
for group in barApplicationsSettingsGroup barKeyboardSettingsGroup barUpdatesSettingsGroup barGmailSettingsGroup; do
    qsw_assert_contains "$BAR_SECTION" "id: $group" "$group provides its content-driven morph target height"
done
qsw_assert_contains "$BAR_SECTION" 'root.barOptions.showApplications !== false || normalizedProgress > 0.001)' 'application frame remains mounted only while its exit morph is visible'
qsw_assert_contains "$BAR_SECTION" 'root.barOptions.showKeyboardLayout !== false || normalizedProgress > 0.001)' 'keyboard frame remains mounted only while its exit morph is visible'
qsw_assert_contains "$BAR_SECTION" 'root.barOptions.showUpdates !== false || normalizedProgress > 0.001)' 'updates frame remains mounted only while its exit morph is visible'
qsw_assert_contains "$BAR_SECTION" 'root.barOptions.showGmail !== false || normalizedProgress > 0.001)' 'Gmail frame remains mounted only while its exit morph is visible'
qsw_assert_contains "$BAR_SECTION" 'root.barOptions.showSystemTray !== false || normalizedProgress > 0.001)' 'System Tray menu settings remain mounted only while their exit morph is visible'
qsw_assert_contains "$BAR_SECTION" 'toGeometry: Qt.rect(0, 0, parent.width, barApplicationsSettingsGroup.implicitHeight)' 'application frame morph uses the actual group height'
qsw_assert_contains "$BAR_SECTION" 'toGeometry: Qt.rect(0, 0, parent.width, barKeyboardSettingsGroup.implicitHeight)' 'keyboard frame morph uses the actual group height'
qsw_assert_contains "$BAR_SECTION" 'toGeometry: Qt.rect(0, 0, parent.width, barUpdatesSettingsGroup.implicitHeight)' 'updates frame morph uses the actual group height'
qsw_assert_contains "$BAR_SECTION" 'toGeometry: Qt.rect(0, 0, parent.width, barGmailSettingsGroup.implicitHeight)' 'Gmail frame morph uses the actual group height'
qsw_assert_contains "$BAR_SECTION" 'toGeometry: Qt.rect(0, 0, parent.width, barSystemTraySettingsColumn.implicitHeight)' 'System Tray controls morph to the full presentation editor height'
qsw_assert_contains "$BAR_SECTION" 'animationDuration: Config.animationDuration(180, "appearance")' 'Bar frame morphs use shared appearance animation timing'
qsw_assert_contains "$BAR_SECTION" 'animationEasing: Config.animationEasingType("ease-out"' 'Bar frame morphs use shared enter/exit easing'
qsw_assert_contains "$BAR_SECTION" 'clip: true' 'Bar frame morphs clip content while their geometry collapses'
qsw_assert_contains "$BAR_SECTION" 'iconVariants: root.keyboardIconVariants' 'keyboard layout Glyph rows use the shared icon-variant primitive'
qsw_assert_contains "$BAR_SECTION" 'iconProperty: "updatesIcon"' 'updates indicator Glyph uses the shared Icon primitive'
qsw_assert_contains "$BAR_SECTION" 'enabledProperty: "updatesIconEnabled"' 'updates Glyph visibility is editable through the Icon primitive'
qsw_assert_contains "$BAR_SECTION" 'colorFallback: Config.accent' 'updates Glyph inherits the theme accent when its custom color is empty'
qsw_assert_contains "$BAR_SECTION" 'keyboardIconVariants: root.availableKeyboardLayouts.map' 'all KDE-configured layouts are represented as editable icon variants'
qsw_assert_contains "$BAR_SECTION" 'iconVariantValueReader: function(variant)' 'keyboard Glyph values resolve from the per-layout profile map'
qsw_assert_contains "$BAR_SECTION" 'iconVariantValueWriter: function(variant, glyph)' 'keyboard Glyph edits write to the matching layout and XKB variant'
qsw_assert_contains "$BAR_SECTION" 'fontVariantValueReader: function(variant)' 'keyboard Glyph font values resolve per layout'
qsw_assert_contains "$BAR_SECTION" 'fontVariantValueWriter: function(variant, fontFamily)' 'keyboard Glyph font edits write to the matching layout and XKB variant'
qsw_assert_contains "$BAR_SECTION" 'SettingsIconStyleEditor {' 'Bar reuses the shared icon-style primitive for status glyphs'
qsw_assert_contains "$BAR_SECTION" 'SettingsTextStyleEditor {' 'Gmail unread count reuses the shared text-style primitive'
qsw_assert_contains "$BAR_SECTION" 'settings.setBarSetting("keyboardIcons", next.keyboardIcons, true)' 'keyboard glyph edits persist immediately and remain in the independent Bar profile scope'
qsw_assert_contains "$BAR_SECTION" 'root.settings.setBarSetting(name, value, true)' 'all Bar style-field edits are persisted without requiring a profile Save'
qsw_assert_contains "$BAR_SECTION" 'property string updatesIcon: "↑"' 'updates Glyph is synchronized through the Bar style target'
qsw_assert_contains "$BAR_SECTION" 'updatesIcon = options.updatesIcon' 'updates Glyph restores from the active profile'
qsw_assert_contains "$BAR_SECTION" 'onUpdatesIconChanged: write("updatesIcon", updatesIcon)' 'updates Glyph edits write into barSettings without bypassing scoped Save'
qsw_assert_contains "$BAR_SECTION" 'property bool syncing: false' 'Bar style target synchronization avoids recursive setting writes'
qsw_assert_contains "$BAR_SECTION" 'showOutlineSettings: true' 'Gmail count text editor exposes its own outline controls'
qsw_assert_contains "$BAR_SECTION" 'text: "Показывать запущенные приложения"' 'running-app visibility can be toggled independently from its settings frame'
qsw_assert_not_contains "$SECTION" 'barIndicatorsSettingsGroup' 'Bar detail groups were removed from Modules page'
qsw_assert_contains "$STATUS" 'function optionEnabled(name)' 'provider work follows the selected Bar indicators'
qsw_assert_contains "$STATUS" 'property var keyboardLayouts: []' 'Bar status exposes the list of enabled keyboard layouts'
qsw_assert_contains "$STATUS" 'keyboardLayoutKey = String(value.key || keyboardCode)' 'active layout code and XKB variant form a stable Glyph lookup key'
qsw_assert_contains "$SCRIPT" 'getLayoutsList' 'the keyboard helper queries every layout configured in KDE'
qsw_assert_contains "$SCRIPT" 'layouts:$layouts' 'the keyboard helper returns the discovered layout catalog as JSON'
qsw_assert_contains "$STATUS" 'function onBarSettingsChanged()' 'provider processes start and stop when indicator preferences change'

qsw_assert_contains "$QMldir" 'singleton BarStatus 1.0 services/BarStatus.qml' 'Bar status service is registered as one shared singleton'
if grep -Eq 'var moduleNames = .*"bar"' "$META"; then
    echo 'Bar must remain outside the ordinary widget moduleNames catalog' >&2
    exit 1
fi
qsw_assert_delimiter_balance "$SECTION" 'Modules Settings delimiters after Bar page extraction'
qsw_assert_delimiter_balance "$BAR_SECTION" 'Bar Settings section delimiters'
qsw_assert_delimiter_balance "$PAGE_CONTENT" 'Bar page content registration delimiters'
qsw_assert_delimiter_balance "$SHELL" 'Bar shell surface delimiters'
qsw_assert_delimiter_balance "$BAR" 'single Bar PanelWindow delimiters'
qsw_assert_delimiter_balance "$PLASMA" 'Plasma settings-bound task model delimiters'
qsw_assert_delimiter_balance "$STATUS" 'Bar provider option lifecycle delimiters'
printf 'Bar Settings/profile integration: geometry-backed Modules row, shared Smart Editing, scoped profile persistence, and Gmail input isolation: OK\n'
