#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Shared primitives must remain the source of truth for category-controlled borders.
grep -Fq 'Config.buttonBordersEnabled' "$ROOT/components/primitives/HoverButtonSurface.qml"
grep -Fq 'Config.buttonBordersEnabled' "$ROOT/components/primitives/StyledTextButton.qml"
grep -Fq 'Config.inputBordersEnabled' "$ROOT/components/settings/primitives/SettingsInputField.qml"
grep -Fq 'Config.inputBordersEnabled' "$ROOT/components/settings/primitives/SettingsCheckBox.qml"
grep -Fq 'Config.popupBordersEnabled' "$ROOT/components/settings/primitives/SettingsComboBox.qml"
grep -Fq 'Config.cardBordersEnabled' "$ROOT/components/primitives/ModuleFrame.qml"

# Custom surfaces must use their semantic category, not a generic always-on frame.
grep -Fq 'Config.popupBordersEnabled ? Config.frameBorderWidth : 0' "$ROOT/components/mopidy/MopidyPlaylistDialog.qml"
grep -Fq 'Config.inputBordersEnabled || playlistDialogField.activeFocus' "$ROOT/components/mopidy/MopidyPlaylistDialog.qml"
grep -Fq 'Config.popupBordersEnabled' "$ROOT/components/Dashboard.qml"
grep -Fq 'Config.buttonBordersEnabled' "$ROOT/components/Dashboard.qml"
grep -Fq 'Config.inputBordersEnabled' "$ROOT/components/Dashboard.qml"
grep -Fq 'Config.cardBordersEnabled' "$ROOT/components/Dashboard.qml"
grep -Fq 'Config.popupBordersEnabled' "$ROOT/components/launcher/Launcher.qml"
grep -Fq 'Config.inputBordersEnabled' "$ROOT/components/launcher/Launcher.qml"
grep -Fq 'Config.buttonBordersEnabled' "$ROOT/components/launcher/Launcher.qml"
grep -Fq 'Config.popupBordersEnabled' "$ROOT/components/TimerOptions.qml"
grep -Fq 'Config.popupBordersEnabled' "$ROOT/components/osd/SystemOsd.qml"
grep -Fq 'Config.cardBordersEnabled' "$ROOT/components/notifications/Notifications.qml"
grep -Fq 'Config.inputBordersEnabled' "$ROOT/components/mopidy/MopidyFileBrowser.qml"
grep -Fq 'Config.inputBordersEnabled' "$ROOT/components/mopidy/MopidyLibraryView.qml"

# Intentional exceptions: keyboard-focus outlines and drag/drop indicators remain
# visible independently of decorative border toggles for accessibility.
grep -Fq 'root.keyboardFocused ? 2' "$ROOT/components/primitives/HoverButtonSurface.qml"
grep -Fq 'Math.max(2, root.borderWidth)' "$ROOT/components/settings/primitives/SettingsButton.qml"
grep -Fq 'border.width: !root.borderEnabled ? 0' "$ROOT/components/settings/primitives/SettingsButton.qml"
grep -Fq 'dragHandler.active || root.activeFocus' "$ROOT/components/primitives/DragReorderHandle.qml"
grep -Fq 'root.dropIndicatorBorderWidth' "$ROOT/components/primitives/DragReorderHandle.qml"

# Mopidy hover frames are still governed by the button category and selected hover mode.
grep -Fq 'hovered && Config.buttonBordersEnabled && Config.mopidyHoverMode === "frame"' "$ROOT/components/mopidy/Mopidy.qml"

printf 'Global border category audit: shared primitives, custom surfaces, and intentional focus exceptions: OK\n'
