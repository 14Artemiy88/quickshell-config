# Launcher close lifecycle and Run history deletion — KDE manual checks

1. Open Launcher, type a distinctive query, select an application/result and press Enter. Confirm the query remains visible throughout the exit animation, then is cleared after the Launcher surface closes.
2. Repeat with a fade entrance/exit style and with a slide style.
3. Close Launcher and immediately reopen it before the exit animation finishes. Confirm the pending reset is cancelled and the existing query remains available in the still-continuous session.
4. Open Launcher → Run with an empty query. Confirm persisted history entries show a small delete control, while the current shell suggestions do not.
5. Click the delete control on one history entry. Confirm only that command disappears, the Run list remains open, and the entry stays deleted after closing/reopening Launcher.
6. Click the body of a history row. Confirm it still copies the command into the search field and does not delete it.
7. Confirm Delete still removes the selected history entry and Ctrl+Delete still clears all Run history.
8. Confirm no delete control appears for shell suggestions or a typed command that has not been saved to history.


## Delete-button appearance and stable selection/model continuity

9. Hover the delete cross on a saved Run-history row. Confirm its glyph becomes the same red used by other destructive controls; move away and confirm the normal muted color returns.
10. Delete a middle history row. Confirm the next row takes the active highlight and remains at the deleted row's visible position; there must be no brief highlight on the first row.
11. Delete the first visible history row. Confirm its successor stays selected and the list does not jump to the top.
12. Delete the last visible row. Confirm the previous row becomes active; deleting the only visible row leaves no selection unless the same command independently remains as a matching shell completion.
13. Scroll well below the top, then delete a row near the middle. Confirm the scrollbar/content position does not jump to the beginning and the selected neighbor remains visible.
14. Repeat middle-row deletion with keyboard Delete while the row is selected. Confirm the same next/previous-row behavior and no row-zero flash.
15. With a filtered Run list where a saved history command also exists in shell completions, delete that history row. Confirm it may remain as a `shell` suggestion, without recreating the history delete control.
16. Open Launcher immediately after startup and enter Run while history loading is still in progress. Delete a row before the history read settles, then let it finish. Confirm the deleted command stays absent, the selected neighbor is preserved, and no full-list reset occurs.
17. Confirm row click-to-fill, command execution, Delete, Ctrl+Delete, history persistence after reopening, and empty-result messaging remain unchanged.
