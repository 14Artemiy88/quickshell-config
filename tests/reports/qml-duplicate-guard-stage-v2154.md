# QML duplicate-member guard — stage closure (v2154)

## Decision

The static QML duplicate-member analysis stage is complete as a **diagnostic,
report-only toolchain**. The production scan remains non-blocking for candidate
groups. Tokenization, scope/member collection failures, incomplete inventories,
and report-integrity failures remain test failures. No automatic source edits are
performed.

This is not a full QML compiler or semantic validator and must not be described
as one. The scanner reports same-file, same-QML-object-scope, same-member-name
candidate groups for manual review.

## Final production snapshot

| Measure | Result |
|---|---:|
| Production QML files (`*.qml` outside `tests/`) | 133 |
| Collected member declarations | 6,437 |
| Qualified attached-property handlers | 156 |
| Duplicate candidate groups | 0 |
| Candidate member rows | 0 |
| Tokenizer/scope/member collection errors | 0 |
| Production source files modified by analysis | 0 |

The duplicate report header and inventory summary are:

```text
# qml-duplicate-scan-tsv-v1; candidates only, not confirmed QML errors
# files_scanned=133 members_collected=6437 duplicate_groups=0 candidate_members=0
```

The 156 attached-handler rows from the main member collector agree with the
independent `qml-attached-handler-audit` by file, scope ID, scope kind,
fully-qualified handler name, and source line. The two tools intentionally use
different column anchors: the primary collector anchors at the attached type
qualifier; the independent audit anchors at the `onX` token.

## Completed implementation stages

| Release | Delivered scope |
|---|---|
| v2145 | AWK tokenizer for QML/embedded JS with strings, templates, regex, operators, coordinates and malformed-input diagnostics |
| v2146 | Conservative scope walker for QML objects, nested objects, group properties, inline components, Behavior and JS scopes |
| v2147 | Member collector for properties, signals, functions, unqualified handlers and declaration metadata |
| v2148 | Positive/negative fixture corpus for duplicate groups, scope isolation, cross-kind names and JavaScript lookalikes |
| v2149 | First full production read-only scan |
| v2150 | Coverage audit; discovered 156 qualified attached handlers missing from the collector |
| v2151 | Added fully-qualified `ATTACHED_HANDLER` records; reconciled all 156 against independent audit |
| v2152 | Integrated the production scanner into CHECK in report-only mode |
| v2153 | Cross-file scope-ID isolation, repeated-run determinism, independent attached-handler reconciliation and source-hash read-only audit |
| v2154 | Consolidated coverage, limits and manual acceptance guidance; no runtime changes |

## Coverage and validation contract

The following contracts are covered by registered tests:

- lexical handling of comments, quoted strings, escapes, multiline strings,
  nested template literals/interpolations, regex literals and numeric/operator
  tokens;
- source coordinates, deterministic token output and malformed-input errors;
- QML object-scope parentage and separation from JS blocks/object literals;
- property modifiers/types, aliases, signals, functions, unqualified handlers,
  both handler syntaxes, and qualified attached handlers;
- intentional duplicate fixtures across properties/signals/functions/handlers,
  including cross-kind collisions;
- equal names in independent QML scopes and same numeric scope IDs in
  different files;
- production file coverage, report schema, candidate/group totals and
  rejection of partial reports;
- candidate groups remain non-fatal, while tokenizer/collector/inventory/report
  failures remain fatal;
- repeated production reports are byte-identical;
- independent attached-handler inventory agrees with the primary collector;
- production QML source hashes remain unchanged by analysis.

Latest targeted validation:

- QML tokenizer, scope walker, member collector, fixture corpus, duplicate scan,
  report-only scan and cross-module audit: PASS.
- CHECK inventory consistency: **738/738** categorized shell tests registered
  exactly once.
- CI coverage: **738/738** categorized shell tests wired exactly once into
  `CHECK.sh`.
- CHECK runner finalization-order test: PASS.
- Broad shell test-audit inventory and exact-duplicate guard: PASS.
- Production scan: **133 files / 6,437 declarations / 0 candidate groups**.
- Attached-handler reconciliation: **156/156**.
- No production QML/JS source changes.

Full global CHECK was not run; the next scheduled full CHECK remains v2200.
Live KDE/Quickshell runtime validation was not run because this stage changes
only offline diagnostics, tests and reports, not runtime QML/JS.

## Explicit limitations

1. **Heuristic parser, not a compiler.** The tokenizer and scope walker are
   purpose-built AWK tools, not the official QML/ECMAScript grammar or Qt
   compiler. New language constructs or unusual formatting may require explicit
   fixtures and classifier updates.
2. **Conservative brace classification.** The walker only promotes confidently
   identified QML constructs to QML scopes. Ambiguous JavaScript braces are
   treated conservatively; current production sources produce no unknown scope
   classifications, but future syntax can require new rules.
3. **No inherited-member resolution.** The scan groups declarations within one
   source file and QML object scope. It does not resolve base types, imported
   metaobjects, inherited properties/signals or runtime type metadata.
4. **IDs are out of scope.** QML `id` uniqueness has distinct component rules
   and is not part of this member collector.
5. **No semantic type validation.** The scanner does not validate alias targets,
   property type compatibility, attached namespace API availability, signal
   parameter compatibility or whether a handler is valid for its runtime type.
6. **Candidates are intentionally broad.** Same-name declarations across
   member kinds are preserved as candidates (for example a property and a
   function sharing a name). Candidate output is not, by itself, proof of a
   QML load error.
7. **Group-property contents are not members.** Group-property scopes such as
   `anchors { ... }` contain assignments, not declarations owned by the parent
   object; they are intentionally excluded from the member inventory.
8. **No automated repairs or blocking gate.** Candidate groups stay report-only
   until a separate, evidence-based policy decision. The scanner never rewrites
   production source.
9. **AWK portability/performance.** System AWK is used for full production
   scans. BusyBox AWK compatibility is covered on focused fixtures; a full
   BusyBox scan exceeded the earlier execution time budget and is not claimed
   as a validated production workflow.

## Stage decision

Keep the scanner in CHECK as a report-only diagnostic. Do not promote candidate
findings to a blocking gate in this stage. Reopen parser coverage only when a
new production syntax form, confirmed false negative/positive, or specific QML
load-time defect demonstrates a concrete gap.
