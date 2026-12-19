# Notification sender activation — KDE manual tests

## v2189 automated/source review

The notification body/leading-avatar click path is connected to the sender's
protocol `default` action. Telegram is identified only from its stable desktop
entry or declared startup class. For Telegram, the existing window is queued for
KWin activation first and the conversation-specific `default` action is invoked
when that bridge exits; other applications retain the established action-first,
post-action raise order. Generic DesktopEntry fallback remains lazy. Sender
resolution rejects ambiguous and unknown identities. The 19-case QML suite is
registered. Focused activation/KWin tests and the full notification test group
(except one independently reproduced v2188 baseline mismatch) passed; live
Telegram composer-focus acceptance remains pending.

**Live KDE status: NOT RUN in the build environment.** Neither Quickshell nor
`qs` is available there, and it cannot access the user's Plasma notification
bus or running Telegram/Element instances. Do not interpret source checks or
QML registration as proof of actual D-Bus activation.

Record target-machine observations below when running the checks; do not mark a
case PASS based only on the presence of a test or source assertion.

| Application / case | Default action present? | Expected target | Foreground / focus | Observed result / logs | Status |
|---|---|---|---|---|---|
| Telegram chat notification | | Originating chat | Existing Telegram window is raised and receives focus when KWin policy permits | | Pending |
| Element room/thread notification | | Originating room/thread, when supplied | Existing Element window is raised and receives focus when KWin policy permits | | Pending |
| Generic DesktopEntry fallback, app running | No | Sender application | Existing matching window is raised if found | | Pending |
| Generic DesktopEntry fallback, app closed | No | Sender application starts | New window may appear after launch; no duplicate launch is issued by focus helper | | Pending |
| App minimized | Yes | Originating chat | Matching window is unminimized and activation is requested | | Pending |
| App on another virtual desktop | Yes | Originating chat | KWin switches to the window's desktop if activation is allowed | | Pending |
| Ambiguous / unknown sender | No usable identity | No application launch | No unrelated window is raised | | Pending |
| `replacesId` sender identity update | Either | Updated sender/action | Focus request uses current notification identity | | Pending |

## Manual procedure

1. **Default action / exact conversation:** receive a Telegram, Element, or
   other messaging notification that includes a `default` action. Click the
   notification body. The application-provided action should open the specific
   chat/conversation/item; the generic desktop launcher must not run first.
2. **Application fallback:** send a test notification from an application that
   supplies no `default` action but has an installed desktop entry. Clicking
   the card should execute that desktop entry and dismiss the card.
3. **App is not running:** click a notification from a known installed sender
   while the application is closed. Its desktop entry should start it.
4. **Ambiguous display name:** exercise a notification whose `appName` is shared
   by two observed senders and has no `desktopEntry`. Clicking must not launch
   either arbitrary application.
5. **Unknown sender:** click a notification with neither a resolvable desktop
   entry nor a unique app-name match. It must not execute a shell command or
   launch an unrelated application.
6. **Existing card interactions:** hyperlinks, close controls, text selection,
   explicit content controls, right-click dismissal, and notification expiry
   must keep their existing behavior.
7. **Sender refresh:** receive a `replacesId` update that adds or changes
   `desktopEntry` / `appName`, then click the updated card. Activation must use
   the latest sender identity.
8. **Window focus:** place another application above Telegram/Element, then click
   the messenger notification avatar/body. For Telegram, KWin should raise the
   existing Telegram window before the protocol action switches to the exact chat.
   On KDE Wayland, when `wtype` or an already-running `ydotoold` is available, the
   optional helper sends Escape after the chat deep-link settles to exit Telegram's
   global search and return focus to the message composer. Verify that focus ends
   in the composer rather than the search field; without either optional injector,
   only window/chat activation is performed. Element keeps its existing behavior.
   Repeat while Telegram is minimized and on another virtual desktop. Element and
   other senders keep the action-first, post-action raise path. KWin may still deny
   focus according to its configured focus-stealing policy.
9. **No accidental match:** keep two unrelated applications open and verify that
   unknown or ambiguous identities do not activate either. The helper matches
   only exact desktop ID / declared startup class / KWin window identity values;
   it does not match the notification's display `appName`.

The KDE-only bridge uses a temporary KWin script loaded over the KWin scripting
D-Bus interface. It enumerates `workspace.stackingOrder`, then requests the
normal `workspace.activeWindow` activation path. The bridge does not launch the
application a second time. Its D-Bus loader is an internal KWin interface and
must be covered by the target Plasma acceptance after KWin updates.

A supplied `default` action is the only portable way to request a specific
conversation or tab. The generic XDG desktop-entry activation can ask the app
or its D-Bus activation service to present itself, but cannot guarantee a
particular internal window on every application/compositor.


## Telegram focus acceptance

The Telegram-specific ordering is a best-effort integration mitigation. Telegram
Desktop has also exhibited a client-side notification-focus regression in which
the correct chat opens but focus moves to search. Source/QML tests cannot prove
that the running Telegram build will focus its composer; complete the live KDE
check in case 8 before marking this behavior accepted.
