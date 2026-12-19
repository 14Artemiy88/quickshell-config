# QML cross-module duplicate-scan audit — v2153

## Scope

This report records the v2153 read-only audit of the static QML duplicate-analysis pipeline. It does not claim semantic proof that every possible QML duplicate is invalid. Candidate groups remain diagnostic and report-only.

## Production inventory

- Production QML files scanned: **133** (all `*.qml` outside `tests/`).
- Member declarations collected: **6,437**.
- Qualified attached-property handlers: **156**.
- Duplicate candidate groups: **0**.
- Candidate member rows: **0**.

## Cross-module isolation

A synthetic two-file project gives both files root object scope ID `1`. The first file declares `sharedAcrossFiles` twice; the second declares it once. The scanner reports only the two declarations from the first file as one same-file/same-scope group. The second file does not get merged into that candidate. This verifies that grouping includes file identity in addition to scope ID and member name.

## Determinism

Two consecutive full production scans produced byte-for-byte identical TSV reports, including headers, inventory summary and candidate rows.

## Independent attached-handler reconciliation

The main member collector and the separate `qml-attached-handler-audit` were run across all production QML files. After normalizing the intentionally different column anchors, both inventories contained **156** records and matched exactly by:

- relative file path;
- QML scope ID and scope kind;
- fully qualified handler name;
- source line.

The duplicate group count for attached handlers also agreed between the two tools: **0**.

## Read-only guarantee

SHA-256 hashes of every production QML source file were captured before and after the full scans and compared. No production QML source content changed.

## Validation

- Tokenizer, scope walker, member collector, fixture corpus, duplicate-scan fixtures, report-only integration, attached-handler audit and cross-module audit: PASS.
- Existing QML delimiter balance: PASS.
- CHECK registration consistency: **738/738** categorized shell tests registered exactly once.
- CI coverage: **738/738** shell tests wired exactly once into `CHECK.sh`.
- CHECK runner finalization-order regression: PASS.
- Shell syntax for the updated runner, audit test and diagnostic wrappers: PASS.
- A separate broad `test_test_audit_inventory.sh` invocation exceeded the execution time limit in this environment; it is not counted as passed. Registration consistency and CI coverage were independently verified by their dedicated tests.
- Full global CHECK and live KDE/Quickshell runtime were not run.

## Interpretation and remaining limits

The audit demonstrates deterministic output, file/scope isolation, read-only behavior, and complete agreement for the attached-handler subset. It does not establish full QML semantic correctness. Existing parser limits and the candidate report-only policy remain in force; v2154 will review the final stage boundary and document manual smoke cases.
