# QML duplicate-member guard — manual acceptance

This stage changes only offline diagnostics, tests and reports. No visible
widget behavior is expected to change. These checks are intended as a short
KDE Plasma smoke test, not as a replacement for the automated fixture suite.

## KDE / Quickshell smoke

1. Install the candidate using the project's normal update procedure and start
   Quickshell in the existing Plasma session.
2. Confirm the shell loads normally and the existing widgets/settings/Launcher
   behave as before. There should be no new runtime process, window, popup or
   preference created by the QML diagnostics.
3. Inspect the Quickshell log for new QML load or binding errors. There should
   be none attributable to this stage; production QML/JS was not modified.

## Diagnostic CLI smoke

4. From the project root, run `scripts/diagnostics/qml-duplicate-scan`. Confirm
   the completion summary covers all production QML files and prints candidate
   details only when groups exist. Current expected snapshot: 133 files,
   6,437 declarations, zero candidate groups.
5. Run the command a second time and compare output with the first run using
   `cmp`. The reports should be byte-for-byte identical when the source tree is
   unchanged.
6. Run `scripts/diagnostics/qml-attached-handler-audit` and confirm its
   inventory contains 156 attached handlers, matching the primary collector by
   file, scope, qualified name and source line.

## Report-only behavior

7. In a disposable temporary project (never in the installed production tree),
   add a QML object with the same property declared twice and run
   `qml-duplicate-scan <temporary-project>`. It should exit successfully and
   report one candidate group with two members; this must not be treated as a
   confirmed QML error or rewritten automatically.
8. In another disposable temporary project, add a malformed QML file with an
   unterminated scope/string. The scan must fail with a diagnostic and must not
   publish a successful completion summary for a partial inventory.
9. Run the registered CHECK entry or the full `CHECK.sh` when appropriate.
   The successful report-only scan should be visible in the log, but a candidate
   group by itself must not fail CHECK. Parser/inventory/report failures must
   still fail their test.

The automated tests already exercise positive/negative fixtures, malformed
input, deterministic reports, cross-file scope isolation, independent
attached-handler reconciliation, source immutability, report-only exit status,
and CHECK runner finalization. No manual source edits are required.
