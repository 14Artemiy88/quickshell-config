#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/top_apps.sh"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export XDG_RUNTIME_DIR="$TMP/runtime"
mkdir -p "$XDG_RUNTIME_DIR"
state_file="$XDG_RUNTIME_DIR/quickshell-top-apps-cpu-${UID}.tsv"

fail() { printf 'Top Apps loading state: FAIL: %s\n' "$*" >&2; exit 1; }

get_process_snapshot() {
    printf 'fixture-app\t12.5000\t2048\t321\t1\t-\t-\n'
}
get_cpu_capacity_percent() { printf -v "$1" '%s' '800.0000'; }
get_total_memory_kib() { printf -v "$1" '%s' '16384'; }

# A first CPU poll has only established the baseline: there is no L record yet.
printf 'T\t1000\nC\t100\nS\t10\t20\n' > "$state_file"
first="$(get_top_apps 1 1 0)" || fail 'first CPU/RAM poll failed'
jq -e '.cpu_ready == false and .mem_ready == true and (.cpu | type) == "array" and (.mem | length) == 1' \
    <<< "$first" >/dev/null || fail "first sample readiness is wrong: $first"

# A subsequent system CPU delta record confirms that CPU ranking is ready.
printf 'T\t2000\nC\t100\nS\t18\t30\nL\t40.0000\n' > "$state_file"
second="$(get_top_apps 1 1 0)" || fail 'second CPU/RAM poll failed'
jq -e '.cpu_ready == true and .mem_ready == true' <<< "$second" >/dev/null \
    || fail "subsequent sample did not become ready: $second"

# RAM-only mode is ready after its first successful snapshot and never claims
# that its disabled CPU section is ready.
ram_only="$(get_top_apps 0 1 0)" || fail 'RAM-only poll failed'
jq -e '.cpu_ready == false and .mem_ready == true' <<< "$ram_only" >/dev/null \
    || fail "RAM-only readiness is wrong: $ram_only"

# The compatibility formatter keeps its historical schema unless readiness
# metadata is explicitly requested by the live Top Apps poll.
legacy_payload="$(format_top_apps_payload_json '' '')"
[[ "$legacy_payload" == '{"cpu":[],"mem":[]}' ]] \
    || fail "legacy helper schema changed unexpectedly: $legacy_payload"

ui="$ROOT/components/TopApps.qml"
grep -Fq 'readonly property bool sectionDataReady:' "$ui" \
    || fail 'TopApps does not expose section-specific readiness'
grep -Fq 'readonly property bool sectionActive: root.parent && root.parent.active !== undefined' "$ui" \
    || fail 'TopApps does not consume the module host active state'
grep -Fq 'text: "Сбор данных"' "$ui" \
    || fail 'TopApps loading message is missing'
grep -Fq 'visible: root.sectionActive && !root.sectionDataReady' "$ui" \
    || fail 'loading message remains visible while its module is disabled'
grep -Fq 'anchors.centerIn: parent' "$ui" \
    || fail 'loading message is not centered in the complete module block'
grep -Fq 'property var lastReadySectionEntries: []' "$ui" \
    || fail 'last successful section rows are not retained for the exit transition'
grep -Fq 'onSectionEntriesChanged: rememberReadySectionSnapshot()' "$ui" \
    || fail 'successful row snapshots are not refreshed when entries change'
grep -Fq 'onSectionDataReadyChanged: rememberReadySectionSnapshot()' "$ui" \
    || fail 'successful row snapshots are not refreshed when readiness changes'
grep -Fq 'onSectionActiveChanged: handleSectionActiveChanged()' "$ui" \
    || fail 'module disable does not freeze the last rendered section snapshot'
grep -Fq 'root.exitSnapshotLocked = true' "$ui" \
    || fail 'exit transition does not lock the rendered snapshot'
grep -Fq 'model: root.displayedSectionDataReady ? root.displayedSectionEntries : []' "$ui" \
    || fail 'process rows do not use the frozen display snapshot during module exit'

printf 'Top Apps loading state: CPU baseline, RAM immediate readiness, and loading presentation OK\n'
