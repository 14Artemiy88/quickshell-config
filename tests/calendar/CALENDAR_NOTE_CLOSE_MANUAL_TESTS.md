# Calendar note overlay close behavior — KDE manual checks

Run in a live KDE Plasma session with Calendar enabled and visible.

1. Right-click a date to open the note editor, type a draft, then close the Calendar with its normal hotkey/toggle. The note overlay must disappear with the calendar.
2. Reopen Calendar. The previous editor must not reappear, and the calendar must not retain keyboard focus.
3. Repeat with the left-click note viewer. Hiding Calendar must close the viewer as well.
4. Disable Calendar in Settings → Modules while its note editor is open. The overlay must close and keyboard focus must return to the desktop.
5. Re-enable Calendar. Existing saved notes and marked dates must remain intact. Unsaved draft text must not be silently restored.
6. With Calendar Always Visible enabled, confirm that toggling the ordinary Calendar hotkey does not close an overlay while the calendar itself remains visible.
