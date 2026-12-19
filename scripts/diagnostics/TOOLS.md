# Diagnostic tools catalog

This directory contains opt-in diagnostics and the QML static-analysis pipeline.
None of these tools is started automatically by the Quickshell runtime.

## Desktop and System Monitor profiling

| Tool | Purpose | Why it is retained |
|---|---|---|
| `profile-quickshell-runtime` | Read-only sampling of the Quickshell process tree (CPU, RSS and optional memory detail). | Primary runtime profiler; documented for users in the project README. |
| `benchmark-system-monitor` | Compares System Monitor collector combinations and the saved active configuration. | Broad end-to-end benchmark; does not replace subsystem stage breakdowns. |
| `profile-network-collectors` | Profiles Network Stat and NetworkManager connection collection stages. | Provides network-specific stage timing and command counts. |
| `profile-volume-collector` | Profiles the Volumes collector. | Exposes volume/PipeWire collector stages not isolated by the broad benchmark. |

## Networks troubleshooting

| Tool | Purpose | Why it is retained |
|---|---|---|
| `network-interface-accounting` | Shows included/excluded interfaces and whether the default route uses an excluded interface. | Directly referenced by the Network Stat Settings explanation and its regression test. |
| `check-network-cache-cadence` | Replays Networks cache reads at the effective saved System Monitor cadence and reports cache refreshes / `nmcli` calls. | Tests the real cache/TTL policy using isolated temporary state; not covered by the general benchmark. |

## Top Apps profiling

| Tool | Purpose | Why it is retained |
|---|---|---|
| `profile-top-apps-combined` | Profiles the production CPU+RAM path, shared process snapshot and combined JSON encoder. | Measures the actual combined production call. |
| `profile-top-apps-cpu` | Profiles CPU-only collection and its stage-level work. | Isolates CPU-only behavior; intentionally not equivalent to the combined production path. |
| `profile-top-apps-ram` | Profiles RAM-only collection and its stage-level work. | Isolates RAM-only behavior; intentionally not equivalent to the combined production path. |

The CPU-only and RAM-only tools are not duplicates of the combined profiler: they exercise different collector paths and are useful for separating regressions by metric.

## QML static analysis and duplicate-candidate audit

These tools are separate stages, not interchangeable copies:

1. `qml-tokenizer` plus `qml-tokenizer.awk` produce the lexical token stream.
2. `qml-scope-walker` plus `qml-scope-walker.awk` classify QML object and JavaScript scopes.
3. `qml-member-collector` plus `qml-member-collector.awk` collect declarations within each QML scope.
4. `qml-duplicate-scan` plus `qml-duplicate-scan.awk` group same-scope duplicate candidates for the report-only CHECK audit.
5. `qml-attached-handler-audit` plus `qml-attached-handler-audit.awk` independently inventory qualified attached-property handlers as a coverage oracle.

The pipeline is exercised by infrastructure tests and the report-only CHECK integration. The independent attached-handler audit is deliberately retained as a separate oracle rather than merged into the member collector.

## Maintenance rule

Before removing a diagnostic, check its direct callers, tests, CHECK/CI registration, Settings or README references, and whether it measures a distinct path. A tool is not obsolete merely because another tool has a broader name or output. Remove associated tests and instrumentation only when the diagnostic's contract is genuinely retired.
