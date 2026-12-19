# Calendar note viewer/editor — KDE manual checks

Run with Calendar enabled and visible in a live KDE Plasma session.

1. Save a note for a date. Left-click that date: only a read-only note viewer should open. It must contain no Edit, Delete, or Mark-day action; close it with the title-bar ×.
2. Right-click the same date: the editor should open with the saved text. Change it and Save; the stored note should update.
3. Right-click a date without a note: an empty editor should open. Save a new note, or close with × to discard the draft.
4. In the editor, confirm Mark day is a single full-width control. It should read “Отметить день” when unmarked and “Снять отметку дня” when marked, and update the calendar date color immediately.
5. Confirm Delete appears only for a date with an existing saved note. Deleting removes the note; the marked-day state remains independent.
6. In the viewer, verify the note text uses the available overlay height and cannot be edited by typing. In the editor, verify the text area leaves room for the mark and save/delete controls.
7. Close Calendar while either mode is open, then reopen it. The overlay must remain closed and the keyboard focus must not return to the discarded editor.

Left-click is strictly view-only. Right-click is the only entry point for note creation and editing; marking a date is also kept inside that editor.
