#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DIALOG="$ROOT/components/mopidy/MopidyPlaylistDialog.qml"

# The custom overlay exposes a named dialog to assistive technology.
grep -Fq 'Accessible.role: Accessible.Dialog' "$DIALOG"
grep -Fq 'Accessible.name: controller.playlistDialogMode === "create" ? "Создать плейлист"' "$DIALOG"
grep -Fq 'Accessible.description: controller.playlistDialogMode === "delete"' "$DIALOG"
grep -Fq 'Accessible.name: "Название плейлиста"' "$DIALOG"

# The destructive mode starts on the safe Cancel button, never on the hidden field.
grep -Fq 'if (controller.playlistDialogMode === "delete") {' "$DIALOG"
grep -Fq 'playlistDialogCancelButton.forceActiveFocus()' "$DIALOG"
grep -Fq 'playlistDialogField.forceActiveFocus()' "$DIALOG"

# Focus returns to the control that opened the dialog after the exit transition.
grep -Fq 'returnFocusItem = Window.window.activeFocusItem' "$DIALOG"
grep -Fq 'target.forceActiveFocus()' "$DIALOG"

# Both actions have explicit labels and screen-reader activation routes.
grep -Fq 'Accessible.name: "Отмена"' "$DIALOG"
grep -Fq 'Accessible.onPressAction: controller.closePlaylistDialog()' "$DIALOG"
grep -Fq 'Accessible.name: text' "$DIALOG"
grep -Fq 'Accessible.onPressAction: controller.submitPlaylistDialog()' "$DIALOG"

# Escape works from every focusable dialog action; Tab wraps at the final action.
grep -Fq 'event.key === Qt.Key_Escape' "$DIALOG"
grep -Fq 'event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier)' "$DIALOG"
grep -Fq 'playlistDialogField.forceActiveFocus()' "$DIALOG"
grep -Fq 'playlistDialogCancelButton.forceActiveFocus()' "$DIALOG"

echo 'Mopidy playlist dialog accessibility: OK'
