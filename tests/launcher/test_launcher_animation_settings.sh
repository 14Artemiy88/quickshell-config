#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
need() { grep -Fq -- "$2" "$1" || { echo "missing '$2' in $1" >&2; exit 1; }; }

# Launcher transition choices, easing and duration share Dashboard's model.
need "$ROOT/Config.qml" 'property string launcherEntranceStyle: SettingsDefaults.value("launcherEntranceStyle")'
need "$ROOT/Config.qml" 'property int animationLauncherEntranceDuration: SettingsDefaults.value("animationLauncherEntranceDuration")'
need "$ROOT/Config.qml" 'property string animationLauncherEntranceProfile: SettingsDefaults.value("animationLauncherEntranceProfile")'
need "$ROOT/js/settings/SettingsDefaults.js" 'launcherEntranceStyle: "auto"'
need "$ROOT/js/settings/SettingsDefaults.js" 'animationLauncherEntranceDuration: 300'
need "$ROOT/js/settings/SettingsPersistence.js" 'launcherEntranceStyle: config.launcherEntranceStyle'
need "$ROOT/js/settings/SettingsPersistence.js" 'animationLauncherEntranceProfile: config.animationLauncherEntranceProfile'
need "$ROOT/js/settings/SettingsPersistence.js" 'animationLauncherEntranceDuration: config.animationLauncherEntranceDuration'
need "$ROOT/js/settings/SettingsApplyBehaviour.js" 'var allowedLauncherEntranceStyles = ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]'
need "$ROOT/js/settings/SettingsApplyBehaviour.js" 'Config.animationLauncherEntranceDuration = Math.max(0, Math.min(5000, Math.round(launcherEntranceDuration)))'
need "$ROOT/js/settings/SettingsApplyBehaviour.js" 'applyMorphProfile(Config, o, "animationLauncherEntranceProfile")'
need "$ROOT/js/settings/SettingsSchema.js" 'function normalizeLauncherEntranceSettings(p, isSparse)'
need "$ROOT/js/settings/SettingsSchema.js" 'var allowedStyles = ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]'
need "$ROOT/js/settings/SettingsSchema.js" 'delete p.launcherEntranceDirection'
need "$ROOT/js/settings/SettingsProfiles.js" '"animationLauncherMorphProfile", "animationLauncherEntranceProfile"'
need "$ROOT/components/settings/SettingsNavigationController.qml" 'launcherAnimation: { keys: ["animationLauncherMorphDuration", "animationLauncherMorphProfile", "launcherEntranceStyle", "animationLauncherEntranceDuration", "animationLauncherEntranceProfile"] }'
need "$ROOT/components/settings/sections/SettingsLauncherSection.qml" 'heading: "Появление Launcher"'
need "$ROOT/components/settings/sections/SettingsLauncherSection.qml" 'property var values: ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]'
need "$ROOT/components/settings/sections/SettingsLauncherSection.qml" 'SettingsAnimationCurveControl {'
need "$ROOT/components/settings/sections/SettingsLauncherSection.qml" 'targetProperty: "animationLauncherEntranceDuration"'
need "$ROOT/components/settings/sections/SettingsLauncherSection.qml" 'maximum: 5000'
need "$ROOT/js/settings/SettingsResets.js" '"launcherHiddenApps", "launcherEntranceStyle", "animationLauncherMorphDuration"'
need "$ROOT/js/settings/SettingsResets.js" 'defaults.launcherEntranceStyle'
need "$ROOT/js/settings/SettingsResets.js" 'defaults.animationLauncherEntranceDuration'

# The rendered Launcher surface follows the exact Dashboard visibility helpers.
need "$ROOT/components/launcher/Launcher.qml" 'import "../../js/dashboard/DashboardAnimation.js" as DashboardAnimation'
need "$ROOT/components/launcher/Launcher.qml" 'property bool launcherOpen: false'
need "$ROOT/components/launcher/Launcher.qml" 'property bool keepWindowDuringClose: false'
need "$ROOT/components/launcher/Launcher.qml" 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.launcherTargetScreen) && (root.launcherOpen || root.keepWindowDuringClose || root.layoutEditMode)'
need "$ROOT/components/launcher/Launcher.qml" 'mask: Region { item: root.layoutEditMode || root.launcherOpen ? launcherInputRegion : null }'
need "$ROOT/components/launcher/Launcher.qml" 'DashboardAnimation.geometryReady('
need "$ROOT/components/launcher/Launcher.qml" 'DashboardAnimation.resolveVisibilityStyle('
need "$ROOT/components/launcher/Launcher.qml" 'DashboardAnimation.hiddenX('
need "$ROOT/components/launcher/Launcher.qml" 'DashboardAnimation.hiddenY('
need "$ROOT/components/launcher/Launcher.qml" 'DashboardAnimation.usesFade(visibilityStyle)'
need "$ROOT/components/launcher/Launcher.qml" 'DashboardAnimation.transitionDuration(launcherBox.visibilityStyle, Config.animationLauncherEntranceDuration)'
need "$ROOT/components/launcher/Launcher.qml" 'easing.type: Config.animationEasingType(Config.animationLauncherEntranceProfile, "enter")'
need "$ROOT/components/launcher/Launcher.qml" 'easing.bezierCurve: Config.animationBezierCurve(Config.animationLauncherEntranceProfile, "enter")'
need "$ROOT/components/launcher/Launcher.qml" 'Behavior on opacity {'
need "$ROOT/components/launcher/Launcher.qml" 'suppressScreenMigrationTransition'
need "$ROOT/components/launcher/Launcher.qml" '&& !root.suppressScreenMigrationTransition'
need "$ROOT/components/launcher/Launcher.qml" 'root.suppressScreenMigrationTransition = false'
need "$ROOT/components/launcher/Launcher.qml" 'root.visibilityAnimationReady || root.suppressScreenMigrationTransition'
need "$ROOT/components/launcher/Launcher.qml" 'root.layoutEditMode || root.suppressScreenMigrationTransition ? 1'
qsw_assert_count "$ROOT/components/launcher/Launcher.qml" 'enabled: !root.layoutEditMode && !root.suppressScreenMigrationTransition' 3 'x/y/opacity transitions are suppressed during an output migration'
qsw_assert_section_contains "$ROOT/components/launcher/Launcher.qml" \
    'id: closeWindowTimer' 'id: launcherFocusLossTimer' 'onTriggered: {' \
    'Launcher close timer has an explicit trigger handler'
qsw_assert_section_contains "$ROOT/components/launcher/Launcher.qml" \
    'id: closeWindowTimer' 'id: launcherFocusLossTimer' 'root.keepWindowDuringClose = false' \
    'Launcher window is released after the closing transition' 
need "$ROOT/components/launcher/Launcher.qml" 'root.launcherOpen = false'
need "$ROOT/components/launcher/Launcher.qml" 'root.launcherOpen = true'
if grep -Eq 'root\.visible[[:space:]]*=' "$ROOT/components/launcher/Launcher.qml"; then
    echo 'Launcher logical visibility must not imperatively overwrite the PanelWindow visible binding' >&2
    exit 1
fi
if grep -Eq 'entranceReady|entranceTimer|launcherEntranceUses(Scale|Slide|Fade)|launcherEntranceDistance|launcherEntranceScale' "$ROOT/components/launcher/Launcher.qml"; then
    echo 'the experimental bespoke Launcher transform animation remains' >&2
    exit 1
fi
if grep -Eq 'launcherEntrance(Direction|Distance|Scale)' "$ROOT/Config.qml" "$ROOT/js/settings/SettingsDefaults.js" "$ROOT/js/settings/SettingsPersistence.js" "$ROOT/components/settings/sections/SettingsLauncherSection.qml"; then
    echo 'obsolete custom entrance controls remain in the active settings model' >&2
    exit 1
fi

# Keep existing internal item morph settings independent from window visibility.
need "$ROOT/components/launcher/Launcher.qml" 'readonly property int interactionAnimationDuration: Config.animationDurationForProfile('
need "$ROOT/components/launcher/Launcher.qml" 'Behavior on x {'
need "$ROOT/components/launcher/Launcher.qml" 'highlight: launcherSelectionHighlight'
# Opening either overlay must preserve the Settings visibility state.
qsw_assert_section_not_contains "$ROOT/shell.qml" \
    'function showDashboard() {' 'function showLauncherMode(modeName)' 'settingsVisible = false' \
    'opening Dashboard does not close Settings'
qsw_assert_section_not_contains "$ROOT/shell.qml" \
    'function showLauncherMode(modeName)' 'function toggleLauncher()' 'settingsVisible = false' \
    'opening Launcher does not close Settings'
need "$ROOT/shell.qml" 'normalWlrLayer: (shell.dashboardVisible || shell.powerWindowVisible) ? WlrLayer.Top'
need "$ROOT/shell.qml" '? WlrLayer.Bottom : WlrLayer.Overlay'
need "$ROOT/shell.qml" 'launcherLoader.item && launcherLoader.item.launcherOpen'
need "$ROOT/shell.qml" 'launcherLoader.item && launcherLoader.item.visible'
need "$ROOT/CHECK.sh" 'test_launcher_animation_settings.sh'
echo 'Launcher visibility animation now follows Dashboard geometry, style, easing, open/close lifecycle and settings behavior'
