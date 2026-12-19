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
17. Open a timer whose text is using a non-white custom color, then click the same timer to close its options. Confirm the outgoing options card keeps that timer's configured color for the entire exit animation (it must not flash to the theme text color). Repeat by closing through an outside click and by switching to another timer.

18. Start timers A and B, open A's options, then middle-click B's row. Confirm B is deleted, A's options card remains open without starting its exit animation, and A's selection/data/color stay unchanged.
19. Open A's options and middle-click A's own row. Confirm A is deleted and the options card closes through its normal configured exit animation.
20. Repeat both cases with the fullscreen options overlay active (the normal popup-open state); confirm the overlay routes the middle click to the timer row instead of treating it as an outside dismissal.


21. Start timers A and B, open A's options, then right-click B. Confirm B receives the usual random-color action and A's options remain open without an exit animation.
22. Open A's options and right-click A. Confirm A receives the usual random-color action and its options card closes through the configured exit animation.
23. Repeat both right-click cases while the fullscreen options overlay is active. Confirm the overlay routes the action to the timer row under the pointer instead of dismissing the card as an outside click.
24. Repeat with different random color modes/ranges and with an active color editor. Confirm the selected timer's outgoing options card closes normally and another timer's color change does not modify the open card's selected timer.


## v2174 — right-click never dismisses Timer Options

1. Open Timer Options for timer A, then right-click timer B. Confirm B receives its normal random-color update and A's options remain open.
2. Open Timer Options for timer A, then right-click timer A itself. Confirm A receives its normal random-color update and its options remain open (no exit animation).
3. Repeat both cases when the click is intercepted by the full-screen Timer Options overlay.
4. Right-click outside all timer rows. Confirm the options card still dismisses normally.
5. Confirm left-click switching and middle-click deletion retain their existing behavior.
