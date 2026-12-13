#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/diagnostics/compare-network-connections-cache-temp"
fail() { printf 'System monitor Networks cache temp diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
[[ -x "$SCRIPT" ]] || fail 'cache temp diagnostic is missing or not executable'
help_output="$("$SCRIPT" --help)"
[[ "$help_output" == *'random mktemp'* && "$help_output" == *'PID-qualified O_EXCL'* ]] || fail 'diagnostic help does not describe both variants'
[[ "$help_output" == *'XDG_RUNTIME_DIR'* && "$help_output" == *'atomic mv'* ]] || fail 'diagnostic help omits storage/atomicity contract'
[[ "$help_output" == *'production default'* && "$help_output" == *'NETWORK_CONNECTIONS_CACHE_TEMP_MODE=mktemp'* ]] || fail 'diagnostic help omits the new default and rollback mode' 
if "$SCRIPT" unexpected-argument >/dev/null 2>&1; then
    fail 'diagnostic accepted an unexpected argument'
fi

# Run a short end-to-end comparison against a deterministic nmcli stub so the
# diagnostic is exercised even in containers without NetworkManager installed.
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/runtime"
cat > "$TMP/bin/nmcli" <<'NMCLI'
#!/usr/bin/env bash
printf '%s\n' 'Home WiFi:wifi:wlan0' 'Work VPN:wireguard:'
NMCLI
chmod +x "$TMP/bin/nmcli"
output="$(PATH="$TMP/bin:$PATH" XDG_RUNTIME_DIR="$TMP/runtime" \
    NETWORK_CONNECTIONS_CACHE_TEMP_COMPARE_RUNS=3 \
    NETWORK_CONNECTIONS_CACHE_TEMP_COMPARE_WARMUPS=1 \
    "$SCRIPT")" || fail 'diagnostic failed with deterministic nmcli snapshot'
[[ "$output" == *'mktemp'* && "$output" == *'pid'* ]] || fail 'diagnostic omitted comparison variants'
[[ "$output" == *'Output equivalence: byte-for-byte identical'* ]] || fail 'diagnostic did not report byte-identical output'
[[ "$output" == *'connections_cache_pid_temp=1.0'* ]] || fail 'PID temp event was not measured'
echo 'System monitor Networks cache temp A/B diagnostic contract and end-to-end run: OK'
