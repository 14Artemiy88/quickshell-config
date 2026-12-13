#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { printf 'Top Apps lazy IDE cgroup resolution: FAIL: %s\n' "$1" >&2; exit 1; }
source "$ROOT/scripts/system_monitor.d/top_apps.sh"

goland_cgroup='/user.slice/user-1000.slice/app.slice/app-goland.scope'
phpstorm_cgroup='/user.slice/user-1000.slice/app.slice/app-phpstorm.scope'
shared_cgroup='/user.slice/user-1000.slice/app.slice/app-shared.scope'
fixture=$'java\t18.5000\t12000\t501\t1\t'"$goland_cgroup"$'\t/opt/GoLand/jbr/bin/java -Didea.paths.selector=GoLand2025.1 com.intellij.idea.Main\n'\
$'go\t22.2500\t9000\t502\t501\t'"$goland_cgroup"$'\t-\n'\
$'compile\t11.2500\t7000\t503\t900\t'"$goland_cgroup"$'\t-\n'\
$'worker\t8.7500\t5000\t504\t1\t'"$goland_cgroup"$'\t-\n'\
$'java\t13.0000\t10000\t601\t1\t'"$phpstorm_cgroup"$'\t/opt/PhpStorm/jbr/bin/java -Didea.paths.selector=PhpStorm2025.1 com.intellij.idea.Main\n'\
$'php\t7.0000\t6000\t602\t601\t'"$phpstorm_cgroup"$'\t-\n'\
$'java\t4.0000\t8000\t701\t1\t'"$shared_cgroup"$'\t/opt/GoLand/jbr/bin/java -Didea.paths.selector=GoLand2025.1 com.intellij.idea.Main\n'\
$'java\t3.0000\t7500\t702\t1\t'"$shared_cgroup"$'\t/opt/PhpStorm/jbr/bin/java -Didea.paths.selector=PhpStorm2025.1 com.intellij.idea.Main\n'\
$'orphan\t2.5000\t3000\t703\t1\t'"$shared_cgroup"$'\t-\n'\
$'firefox\t9.0000\t20000\t801\t1\t-\t-\n'\
$'Isolated Web Co\t5.0000\t5000\t802\t801\t-\t-\n'\
$'misc service\t1.5000\t2500\t901\t1\t-\t-'

run_variant() {
    local lazy="$1" remainder="${2:-72}"
    printf '%s\n' "$fixture" | aggregate_process_payload_rows 5 800 "$remainder" 'System remainder' 64000 0 1 "$lazy"
}
current="$(run_variant 0)" || fail 'precomputed aggregation failed'
lazy="$(run_variant 1)" || fail 'lazy aggregation failed'
[[ "$lazy" == "$current" ]] || fail "lazy output differs from precomputed output:\ncurrent:\n$current\nlazy:\n$lazy"

# A GoLand cgroup descendant reparented outside the IDE must remain attributable.
goland_row="$(printf '%s\n' "$lazy" | awk -F '\t' '$1 == "C" && $2 == "goland" { print; exit }')"
[[ -n "$goland_row" ]] || fail "GoLand aggregation row missing: $lazy"
IFS=$'\t' read -r section name label pid count ratio <<< "$goland_row"
[[ "$count" == 5 ]] || fail "GoLand cgroup-only descendants lost (count=$count): $goland_row"

# A cgroup shared by different IDE roots is ambiguous; unrelated members must
# not be pulled into either IDE merely because the cgroup name matches.
phpstorm_row="$(printf '%s\n' "$lazy" | awk -F '\t' '$1 == "C" && $2 == "phpstorm" { print; exit }')"
[[ -n "$phpstorm_row" ]] || fail "PhpStorm row missing: $lazy"
IFS=$'\t' read -r section name label pid count ratio <<< "$phpstorm_row"
[[ "$count" == 3 ]] || fail "ambiguous shared cgroup was incorrectly inherited (count=$count): $phpstorm_row"
orphan_row="$(printf '%s\n' "$lazy" | awk -F '\t' '$1 == "C" && $2 == "orphan" { print; exit }')"
[[ -n "$orphan_row" ]] || fail "unrelated shared-cgroup process was lost: $lazy"

without_remainder_current="$(run_variant 0 '')"
without_remainder_lazy="$(run_variant 1 '')"
[[ "$without_remainder_lazy" == "$without_remainder_current" ]] || fail 'lazy resolution changed output when remainder was disabled'
empty_current="$(printf '\n' | aggregate_process_payload_rows 4 800 '' 'System remainder' 64000 0 1 0)"
empty_lazy="$(printf '\n' | aggregate_process_payload_rows 4 800 '' 'System remainder' 64000 0 1 1)"
[[ "$empty_lazy" == "$empty_current" ]] || fail 'lazy resolution changed empty-snapshot output'
printf 'Top Apps lazy cached IDE cgroup resolution equivalence: OK\n'
