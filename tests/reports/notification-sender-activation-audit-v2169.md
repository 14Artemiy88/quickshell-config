# Notification sender activation — source and automated audit v2169

## Result

The notification sender-activation implementation from v2155 is already wired
into the live notification-card click path. This release did not reimplement or
change production activation code. The source and focused automated audit passed;
real Telegram/Element activation in KDE remains a target-machine acceptance item.

## Verified implementation

- `components/notifications/Notifications.qml` extracts only the action whose
  identifier is `default` and passes it to the shared activation helper.
- Clicking the notification body calls `activateNotification()`, which invokes
  the protocol-provided default action first. A working default action prevents
  generic desktop lookup and launch.
- When there is no callable default action, or invocation throws, the helper
  resolves and executes a `DesktopEntry` fallback lazily.
- A successful generic desktop launch dismisses the tracked notification card;
  a successful protocol default action leaves lifecycle/dismissal to the
  notification service/application.
- Sender lookup prefers an explicit protocol `desktopEntry`, then a unique
  observed sender identity, then one exact installed display-name match.
  Ambiguous identities and unknown senders do not launch arbitrary apps.
- Activation does not construct shell commands from notification strings.
- The manual acceptance notes correctly distinguish a portable default action
  (which may open a conversation/item) from generic XDG DesktopEntry activation
  (which can present the application but cannot guarantee a particular chat).

## Automated evidence

Focused notification checks passed:

- `test_notifications_app_icon.sh`
- `test_notifications_app_icon_fallback.sh`
- `test_notifications_app_name_visibility.sh`
- `test_notifications_default_timeout.sh`
- `test_notifications_known_applications_policy.sh`
- `test_notifications_panel_mapping.sh`
- `test_notifications_server_lifecycle.sh`
- `test_notifications_sender_activation.sh`
- `test_notifications_default_action_click.sh`
- `test_notifications_server_stage1.sh`
- `test_notifications_text_copy_no_action_buttons.sh`
- `test_notifications_right_click_dismiss.sh`
- `test_notifications_sender_activation_qml_suite.sh` source/registration guard

The QML suite registers 14 cases covering explicit ID preference, unique sender
aliases, ambiguous/duplicate-name rejection, exact installed-name lookup,
missing identity, successful default action, fallback after default-action
failure, lazy/pre-resolved lookup, invalid entry replacement, unknown senders,
and desktop launch failure.

Infrastructure checks passed:

- Test inventory consistency: 739/739, registered exactly once.
- CI test coverage: all 739 tests wired exactly once into `CHECK.sh`.
- Test audit inventory: PASS.
- `bash -n CHECK.sh`: PASS.

## Runtime limitation / acceptance status

The current build environment has neither `quickshell` nor `qs`, and it does
not provide the user's live KDE session or Telegram/Element notification bus.
Therefore the QML suite's actual execution is **SKIP**, and no live application
activation is claimed as passed in v2169.

Required target-machine checks remain:

1. Telegram notification with a `default` action opens the originating chat.
2. Element notification with a `default` action opens the originating room/thread
   when the payload supplies that action.
3. A notification without `default` launches its uniquely resolved desktop
   application; verify both running and closed-app cases.
4. Ambiguous and unknown senders do not launch an arbitrary app.
5. A `replacesId` update changing sender identity is reflected by the clicked
   card; existing links, text selection, close, right-click and expiry behavior
   remain unchanged.

No per-app result, D-Bus payload, or KDE log was supplied to this audit. The
existing implementation should remain unchanged unless one of these live checks
produces a reproducible failure.

## Scope

No production QML/JavaScript, notification protocol handling, dependencies,
settings schema, README, or test inventory changed. The existing coverage-matrix
row was already accurate; this release updates only the release report,
manual acceptance notes, and current roadmap.
