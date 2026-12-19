# QML member-analysis coverage review — v2150

## Scope and method

This is a read-only coverage review of the v2149 tokenizer → scope walker →
member collector → duplicate scan pipeline. The review covered all 133
production `*.qml` files outside `tests/`, compared direct QML-scope declaration
introducers with emitted member records, reviewed intentionally duplicated and
scope-isolation fixtures, and separately audited qualified attached-property
handler assignments. No QML/JS source was changed.

The attached-handler inventory is preserved in
`qml-attached-handlers-v2150.tsv`. Each row contains the file, QML scope ID,
scope kind, fully qualified attached-property path, handler name, and source
coordinates. The audit intentionally does not convert these records into
member declarations yet; that is the v2151 collector correction.

## Direct declaration coverage

| Source pattern | Token occurrences | Collector records | Review result |
|---|---:|---:|---|
| `property` | 3,854 | 3,830 | 24 occurrences are `property:` binding keys (animation/property-action values), not QML member declarations |
| `signal` | 74 | 74 | All reviewed occurrences collected |
| `function` | 1,616 | 1,380 | 236 uncollected occurrences are anonymous inline function expressions/callbacks, not named QML member declarations |
| Unqualified `onX:` handlers | 997 | 997 | All reviewed occurrences collected |
| Qualified attached handlers | 156 | 0 | Known false-negative family; not supported by v2149 collector |

All 133 production files completed tokenization and scope walking without
errors. No named QML `function name(...)` declaration was found among the
uncollected `function` tokens; the uncollected tokens were anonymous function
expressions.

## Attached-handler inventory

The 156 qualified assignments are distributed as follows:

| Attached namespace | Count |
|---|---:|
| `Component` | 73 |
| `Keys` | 50 |
| `Accessible` | 31 |
| `ListView` | 2 |
| **Total** | **156** |

Most frequent full paths:

| Qualified path | Count |
|---|---:|
| `Component.onCompleted` | 52 |
| `Keys.onPressed` | 42 |
| `Accessible.onPressAction` | 27 |
| `Component.onDestruction` | 21 |

Grouping this inventory by `(file, QML scope ID, qualified path)` found zero
same-scope repeated qualified paths. That is an observation for this inventory,
not a substitute for adding attached handlers to the primary collector.

## Fixture accuracy

The v2148 corpus contains five intentionally duplicated groups: repeated
property, signal, function, handler, and a cross-kind property/function name.
The v2149 duplicate scanner reports all five groups (10 member rows). Its
scope-isolation and JavaScript-shadowing negative fixtures produce no false
candidate groups. Thus the detector has 5/5 recall and 5/5 precision on the
currently designed duplicate fixtures. These fixture-scoped rates must not be
presented as project-wide recall: qualified attached handlers were absent from
the collector and therefore outside the scanner's detection coverage.

## Revised interpretation of v2149

The v2149 report's `duplicate_groups=0` means no duplicate groups were found
among member forms currently emitted by the collector. It does **not** mean
all QML handler forms were covered. The 156 qualified attached-property
handlers are a confirmed coverage gap and will be added as fully qualified
member records in v2151. No production duplicate has been confirmed by this
review.

## Next step

In v2151, extend the member collector to emit attached handlers with their full
qualified names (for example `Component.onCompleted`, `Keys.onPressed`,
`Accessible.onPressAction`) while preserving distinct QML scopes and ignoring
JavaScript object-literal lookalikes. Re-run the complete production scan and
re-evaluate duplicate candidates before enabling any CHECK reporting gate.
