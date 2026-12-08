# QML runner lifecycle audit

The shared QML runner is `tests/lib/run_quickshell_qml_test.sh`. It stages the
project under an isolated config root, starts one Quickshell process for the
suite, waits for an explicit result marker, and shuts down only that process
through `quickshell kill --pid` (or the resolved `qs` binary's equivalent).

## Runner contract

- `--resolve` checks that Quickshell and the `timeout` utility are available.
  Missing runtime returns `77` in portable mode and `1` when
  `QSW_REQUIRE_QUICKSHELL=1` is set.
- Relative suite arguments are normalized to an absolute path before import and
  FileView rebasing. Generated QML paths safely escape special characters in
  `TMPDIR` (spaces, quotes, ampersands, backslashes, and the sed delimiter).
- A suite must emit an explicit `QML_TEST_RESULT: PASS` or
  `QML_TEST_RESULT: FAIL` marker. A clean process exit without either marker is
  a failure; a failure marker takes precedence over a pass marker.
- A suite that does not report a result within `QSW_QML_TIMEOUT_SECONDS`
  (default `20`) is stopped and returns `124`.
- Runtime shutdown is scoped to the launched PID. The runner prefers
  Quickshell's own IPC, then escalates through TERM and KILL if necessary.
- EXIT, INT, TERM, and HUP paths share the same PID-specific cleanup, and the
  staged config root and temporary log are removed on exit.
- Timeout configuration is validated before staging or starting the runtime.

## v1770 changes

The audit found that an invalid timeout was previously detected only after the
Quickshell process had started. It also found that the EXIT cleanup path used a
separate, weaker shutdown sequence than normal marker handling. Validation now
happens before process launch, and cleanup reuses the same `stop_runtime`
function. Explicit INT, TERM, and HUP handlers route signals through EXIT
cleanup. A second staging edge case surfaced during adversarial-path checks: a
relative suite argument did not get the correct project-relative import prefix,
and a `TMPDIR` containing a sed delimiter broke generated paths. Suite paths are
now normalized and staging paths are escaped for both QML and sed syntax.

The lifecycle guard now checks invalid-timeout no-launch behavior and an
external TERM while a mock runtime is active. It verifies that IPC targets the
exact child PID, the runtime receives shutdown, and its staged directory is
removed. The staging guard also checks a relative suite argument and a temporary
directory containing spaces, quotes, ampersands, and `#`. Existing guards continue to cover PASS, FAIL, missing markers,
watchdog timeout, runtime exit status, config-root staging, and required-runtime
behavior.

## Execution boundary

The mock executable tests validate the runner protocol and process lifecycle;
they do not substitute for a real Quickshell launch. Actual QML suite execution
requires `quickshell` or `qs` on the target Plasma environment. A portable
`SKIP` is not reported as a successful QML runtime execution.
