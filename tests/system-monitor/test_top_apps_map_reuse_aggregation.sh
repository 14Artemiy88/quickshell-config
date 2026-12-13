#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { printf 'Top Apps map reuse aggregation: FAIL: %s\n' "$1" >&2; exit 1; }
source "$ROOT/scripts/system_monitor.d/top_apps.sh"

goland_cgroup='/user.slice/user-1000.slice/app.slice/app-goland.scope'
phpstorm_cgroup='/user.slice/user-1000.slice/app.slice/app-phpstorm.scope'
shared_cgroup='/user.slice/user-1000.slice/app.slice/app-shared.scope'
fixture=$'java\t18.5000\t12000\t501\t1\t'"$goland_cgroup"$'\t/opt/GoLand/jbr/bin/java -Didea.paths.selector=GoLand2025.1 com.intellij.idea.Main\n'\
$'go\t22.2500\t9000\t502\t501\t'"$goland_cgroup"$'\t-\n'\
$'compile\t11.2500\t7000\t503\t900\t'"$goland_cgroup"$'\t-\n'\
$'java\t13.0000\t10000\t601\t1\t'"$phpstorm_cgroup"$'\t/opt/PhpStorm/jbr/bin/java -Didea.paths.selector=PhpStorm2025.1 com.intellij.idea.Main\n'\
$'php\t7.0000\t6000\t602\t601\t'"$phpstorm_cgroup"$'\t-\n'\
$'java\t4.0000\t8000\t701\t1\t'"$shared_cgroup"$'\t/opt/GoLand/jbr/bin/java -Didea.paths.selector=GoLand2025.1 com.intellij.idea.Main\n'\
$'java\t3.0000\t7500\t702\t1\t'"$shared_cgroup"$'\t/opt/PhpStorm/jbr/bin/java -Didea.paths.selector=PhpStorm2025.1 com.intellij.idea.Main\n'\
$'firefox\t9.0000\t20000\t801\t1\t-\t-\n'\
$'Isolated Web Co\t5.0000\t5000\t802\t801\t-\t-\n'\
$'worker\t0.0000\t4000\t901\t1\t-\t-\n'\
$'misc service\t2.5000\t3000\t902\t1\t-\t-'

current="$(printf '%s\n' "$fixture" | aggregate_process_payload_rows 4 800 72 'System remainder' 64000 0)" \
    || fail 'current combined aggregation failed'
reused="$(printf '%s\n' "$fixture" | aggregate_process_payload_rows 4 800 72 'System remainder' 64000 1)" \
    || fail 'map-reuse aggregation failed'
[[ "$reused" == "$current" ]] || fail "map-reuse output changed:\ncurrent:\n$current\nreused:\n$reused"

current_no_remainder="$(printf '%s\n' "$fixture" | aggregate_process_payload_rows 5 800 '' ignored 64000 0)"
reused_no_remainder="$(printf '%s\n' "$fixture" | aggregate_process_payload_rows 5 800 '' ignored 64000 1)"
[[ "$reused_no_remainder" == "$current_no_remainder" ]] || fail 'map reuse changed output with remainder disabled'

empty_current="$(printf '\n' | aggregate_process_payload_rows 4 800 '' 'System remainder' 64000 0)"
empty_reused="$(printf '\n' | aggregate_process_payload_rows 4 800 '' 'System remainder' 64000 1)"
[[ "$empty_reused" == "$empty_current" ]] || fail 'map reuse changed empty-snapshot output'

printf 'Top Apps shared PID/PPID map reuse equivalence: OK\n'
