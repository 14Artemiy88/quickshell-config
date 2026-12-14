# Timer options selection — KDE manual tests

1. Start at least two timers with different comments and durations.
2. Left-click timer A. Confirm its options card opens with A's values.
3. While A's card is open, left-click timer B. Confirm A completes its configured exit animation before B's card opens; B's data must never appear inside A's outgoing card.
4. Click B again while its card is open. Confirm the card closes and no timer reopens.
5. Open A, click outside the options card, and confirm it closes as before.
6. Open A and click B during A's exit animation. Confirm B is the only card opened afterward.
7. During that exit animation, click C. Confirm the latest requested timer C replaces B.
8. During an exit animation, click the queued target a second time. Confirm the pending reopen is cancelled and the card stays closed.
9. Start an outside-click dismissal, then click the still-selected timer while its exit is running after another timer was queued. Confirm the pending switch is cancelled and the card stays closed.
10. During an A-to-B switch transition, click A again. Confirm the latest click becomes the pending target and A reopens after the outgoing card finishes.
11. Repeat with the Timer Options visibility animation set to None. Switching must still close and then open without a stuck overlay.
12. Repeat while the Comment, Duration, and Color sub-editors are open. The previous editor must close before the next timer's main options card appears.
13. Delete the pending target during an exit if possible; confirm no stale options card opens for the deleted timer.

14. With at least three timers, open options on the first timer and click that same timer again. Confirm the card stays anchored to the first row throughout its exit and does not slide toward the second row.
15. Repeat with the third timer. Confirm its card stays at the third-row position throughout exit and does not slide toward the second row.
16. Repeat both cases with Fade, Slide Up/Down, Slide Left/Right, and None visibility styles.
