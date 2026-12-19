# Diagnostic tools inventory — v2178

## Decision

The inventory found **no diagnostic script that could be safely classified as unused or redundant**. No executable or AWK implementation was deleted. Removing a script solely to reduce file count would discard distinct troubleshooting or regression coverage.

A version-neutral catalog was added at `scripts/diagnostics/TOOLS.md` so each tool's scope, consumers and reason for retention are discoverable.

## Inventory and disposition

| Tool | Category | Disposition | Evidence / unique role |
|---|---|---|---|
| `benchmark-system-monitor` | System Monitor | Keep | Three focused test files plus cadence/clock compatibility coverage; broad collector-combination benchmark. |
| `check-network-cache-cadence` | Networks | Keep | `test_system_monitor_network_cache_cadence.sh`; simulates effective profile cadence, cache TTL/hits/refreshes and `nmcli` launches. |
| `network-interface-accounting` | Networks troubleshooting | Keep | `test_network_interface_accounting_diagnostic.sh`, Settings help text and `test_settings_description_toggle.sh`. |
| `profile-network-collectors` | Networks profiling | Keep | `test_system_monitor_network_collector_profiling.sh`; reports Network Stat and NetworkManager stage costs. |
| `profile-quickshell-runtime` | Runtime profiling | Keep | `test_quickshell_runtime_profiler.sh` and both project READMEs; read-only process-tree profiler. |
| `profile-top-apps-combined` | Top Apps profiling | Keep | `test_top_apps_combined_profile.sh`; measures the production CPU+RAM shared snapshot and JSON path. |
| `profile-top-apps-cpu` | Top Apps profiling | Keep | `test_top_apps_cpu_profile.sh`, `test_diagnostic_clock_compat.sh` and opt-in hooks in `top_apps.sh`; CPU-only drill-down. |
| `profile-top-apps-ram` | Top Apps profiling | Keep | `test_top_apps_ram_profile.sh`; RAM-only drill-down, distinct from the combined production path. |
| `profile-volume-collector` | Volumes profiling | Keep | `test_system_monitor_volume_collector_profiling.sh`; volume-specific collector timing. |
| `qml-tokenizer` + `.awk` | QML static analysis | Keep | `test_qml_tokenizer.sh`, scope-walker tests and the downstream scanner pipeline. |
| `qml-scope-walker` + `.awk` | QML static analysis | Keep | `test_qml_scope_walker.sh`, collector/corpus/attached-handler tests and downstream scanner pipeline. |
| `qml-member-collector` + `.awk` | QML static analysis | Keep | Member collector/corpus tests, attached-handler audit and cross-module audit. |
| `qml-duplicate-scan` + `.awk` | QML CHECK diagnostic | Keep | Fixture, report-only, attached-handler integration and cross-module audit tests; report-only CHECK integration remains active. |
| `qml-attached-handler-audit` + `.awk` | QML coverage oracle | Keep | `test_qml_attached_handler_audit.sh`, cross-module audit and manual guard procedure; independent coverage oracle. |

## Duplicate / supersession review

- `profile-top-apps-combined` does not supersede CPU-only and RAM-only profiling: it measures the actual combined production call and shared snapshot, while the two focused profilers exercise distinct isolated paths.
- `benchmark-system-monitor` does not supersede network, volume or Top Apps profilers: it compares collector combinations but does not expose all subsystem-specific stages.
- `network-interface-accounting` and `check-network-cache-cadence` answer different questions: interface inclusion/default-route diagnostics versus repeated cache/TTL behavior.
- QML tokenizer, scope walker, member collector, duplicate scan and attached-handler audit are pipeline stages / independent oracle, not duplicates.

## Safety / scope

- No runtime production code, instrumentation hook, CHECK/CI test, dependency, user-facing diagnostic command or README was removed.
- No test coverage counts or registrations changed.
- The audit did not run the full CHECK; it remains reserved for v2200.
