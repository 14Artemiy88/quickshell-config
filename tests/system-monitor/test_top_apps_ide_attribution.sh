#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "Top Apps IDE attribution: FAIL: $*" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || fail 'jq is required'
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export XDG_RUNTIME_DIR="$TMP/runtime"
export TOP_APPS_PROC_ROOT="$TMP/proc"
export TOP_APPS_PROC_STAT="$TMP/proc/stat"
mkdir -p "$XDG_RUNTIME_DIR" "$TOP_APPS_PROC_ROOT" "$TMP/bin"
source "$ROOT/scripts/system_monitor.d/top_apps.sh"

# argv is NUL-separated in /proc/<pid>/cmdline. Ensure it survives conversion
# and includes the JetBrains product selector used for process attribution.
mkdir -p "$TOP_APPS_PROC_ROOT/401"
printf '%s\0' '/opt/jetbrains/phpstorm/jbr/bin/java' '-Didea.paths.selector=PhpStorm2025.1' 'com.intellij.idea.Main' > "$TOP_APPS_PROC_ROOT/401/cmdline"
read_back="$(read_process_cmdline "$TOP_APPS_PROC_ROOT/401/cmdline")"
[[ "$read_back" == *'-Didea.paths.selector=PhpStorm2025.1'* ]] || fail "could not read JVM selector from cmdline: $read_back"
read_back_direct='not-set'
read_process_cmdline "$TOP_APPS_PROC_ROOT/401/cmdline" read_back_direct
[[ "$read_back_direct" == "$read_back" ]] || fail "direct assignment differs from stdout API: [$read_back_direct] != [$read_back]"
result='not-set'
read_process_cmdline "$TOP_APPS_PROC_ROOT/401/cmdline" result
[[ "$result" == "$read_back" ]] || fail "output variable named result was shadowed: [$result] != [$read_back]"
missing_cmdline='must-reset'
read_process_cmdline "$TOP_APPS_PROC_ROOT/does-not-exist/cmdline" missing_cmdline
[[ -z "$missing_cmdline" ]] || fail "missing cmdline did not clear output variable: $missing_cmdline"

snapshot_body="$(sed -n '/^_get_process_snapshot_unlocked() {/,/^}/p' "$ROOT/scripts/system_monitor.d/top_apps.sh")"
grep -Fq 'calculate_process_cpu_snapshot_from_procfs' <<< "$snapshot_body" || fail 'snapshot collector does not use the direct procfs AWK scanner'
grep -Fq 'is_ide_candidate(comm)' "$ROOT/scripts/system_monitor.d/top_apps.sh" || fail 'AWK scanner does not limit cmdline reads to IDE candidates'
grep -Fq 'read_process_cgroup(pid)' "$ROOT/scripts/system_monitor.d/top_apps.sh" || fail 'AWK scanner does not resolve cgroups from procfs'

# The live snapshot collector reads cmdline only for candidate IDE roots, and
# transports it as optional row metadata without changing the first five fields.
cat > "$TMP/bin/ps" <<'PS'
#!/usr/bin/env bash
printf '401 1 4096 java\n402 1 8192 php\n403 900 2048 ide-helper-parent\n404 403 1024 ide-helper-leaf\n'
PS
chmod +x "$TMP/bin/ps"
export PATH="$TMP/bin:$PATH"
cat > "$TOP_APPS_PROC_ROOT/401/stat" <<'STAT'
401 (java) S 1 401 401 0 0 0 0 0 0 0 100 0 0 0 20 0 1 0 1 8192 4
STAT
printf '0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-phpstorm.scope\n' > "$TOP_APPS_PROC_ROOT/401/cgroup"
mkdir -p "$TOP_APPS_PROC_ROOT/402"
printf '0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-phpstorm.scope\n' > "$TOP_APPS_PROC_ROOT/402/cgroup"
cat > "$TOP_APPS_PROC_ROOT/402/stat" <<'STAT'
402 (php) S 401 402 401 0 0 0 0 0 0 0 100 0 0 0 20 0 1 0 1 8192 4
STAT
mkdir -p "$TOP_APPS_PROC_ROOT/403" "$TOP_APPS_PROC_ROOT/404"
printf '0::/system.slice/helper-subreeper.service\n' > "$TOP_APPS_PROC_ROOT/403/cgroup"
printf '403 (ide-helper-parent) S 900 403 401 0 0 0 0 0 0 0 100 0 0 0 20 0 1 0 1 8192 4\n' > "$TOP_APPS_PROC_ROOT/403/stat"
printf '404 (ide-helper-leaf) S 403 404 401 0 0 0 0 0 0 0 100 0 0 0 20 0 1 0 1 8192 4\n' > "$TOP_APPS_PROC_ROOT/404/stat"
printf '0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-phpstorm.scope\n' > "$TOP_APPS_PROC_ROOT/404/cgroup"
printf 'cpu 100 0 100 100 0 0 0 0 0 0\n' > "$TOP_APPS_PROC_STAT"
export TOP_APPS_PROFILE_FILE="$TMP/profile.tsv"
export TOP_APPS_PROFILE_RUN_ID=ide-cgroup
snapshot="$(get_process_snapshot 1)" || fail 'CPU process snapshot failed'
unset TOP_APPS_PROFILE_FILE TOP_APPS_PROFILE_RUN_ID
printf '%s\n' "$snapshot" | awk -F '\t' '$1 == "java" && $6 ~ /app-phpstorm[.]scope/ && $7 ~ /idea[.]paths[.]selector=PhpStorm/ { found=1 } END { exit !found }' || fail "JVM commandline/cgroup did not survive snapshot: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' '$1 == "php" && $6 ~ /app-phpstorm[.]scope/ { found=1 } END { exit !found }' || fail "PID-1 detached helper lost its cgroup fallback: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' '$1 == "ide-helper-parent" && $6 ~ /helper-subreeper[.]service/ { found=1 } END { exit !found }' || fail "intermediate subreaper cgroup metadata was not preserved: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' '$1 == "ide-helper-leaf" && $6 ~ /app-phpstorm[.]scope/ { found=1 } END { exit !found }' || fail "detached leaf lost its distinct IDE cgroup fallback: $snapshot"
[[ "$(awk -F '\t' '$2 == "cgroup_lookups" { print $3; exit }' "$TMP/profile.tsv")" == 4 ]] || fail "cgroup lookup count did not cover each valid process stat row: $(cat "$TMP/profile.tsv")"
detached_snapshot="$(printf '%s\n' "$snapshot" | awk -F '\t' 'BEGIN { OFS="\t" } { $2=1; print }')"
detached_groups="$(printf '%s\n' "$detached_snapshot" | aggregate_process_rows cpu 5)" || fail 'detached subreaper process grouping failed'
phpstorm_detached="$(printf '%s\n' "$detached_groups" | awk -F '\t' '$1 == "phpstorm" { print; exit }')"
[[ -n "$phpstorm_detached" ]] || fail "IDE cgroup fallback did not identify the detached leaf: $detached_groups"
IFS=$'\t' read -r name cpu count pid <<< "$phpstorm_detached"
[[ "$count" == 3 ]] || fail "detached leaf was not grouped with its IDE after reparenting to an outside subreaper (count=$count): $detached_groups"

# Deterministic process-tree fixture: GoLand and PhpStorm run JVM roots whose
# children have generic names. Descendants are attributed through PPID; a
# helper reparented to PID 1 remains attributable through its unique cgroup.
# Unrelated Java and compiler processes remain separate.
goland_cgroup=/user.slice/user-1000.slice/user@1000.service/app.slice/app-goland.scope
phpstorm_cgroup=/user.slice/user-1000.slice/user@1000.service/app.slice/app-phpstorm.scope
other_cgroup=/user.slice/user-1000.slice/user@1000.service/app.slice/app-other.scope
fixture=$'java\t10.0000\t1000\t501\t1\t'"$goland_cgroup"$'\t/opt/GoLand/jbr/bin/java -Didea.paths.selector=GoLand2025.1 com.intellij.idea.Main\n'\
$'go\t7.0000\t2000\t502\t501\t'"$goland_cgroup"$'\t-\n'\
$'compile\t37.0000\t3000\t503\t502\t'"$goland_cgroup"$'\t-\n'\
$'link\t11.0000\t1000\t504\t501\t'"$goland_cgroup"$'\t-\n'\
$'java\t8.0000\t1000\t601\t1\t'"$phpstorm_cgroup"$'\t/opt/PhpStorm/jbr/bin/java -Didea.paths.selector=PhpStorm2025.1 com.intellij.idea.Main\n'\
$'php\t28.0000\t2000\t602\t601\t'"$phpstorm_cgroup"$'\t-\n'\
$'node\t16.0000\t2500\t603\t601\t'"$phpstorm_cgroup"$'\t-\n'\
$'worker\t6.0000\t700\t604\t1\t'"$phpstorm_cgroup"$'\t-\n'\
$'java\t4.0000\t1000\t701\t1\t'"$other_cgroup"$'\t/usr/lib/jvm/java app.Main\n'\
$'compile\t9.0000\t500\t702\t1\t'"$other_cgroup"$'\t-\n'\
$'compile\t12.0000\t500\t703\t1\t/user.slice/user-1000.slice/user@1000.service\t-'
groups="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 5)" || fail 'IDE process grouping failed'
goland="$(printf '%s\n' "$groups" | awk -F '\t' '$1 == "goland" { print; exit }')"
phpstorm="$(printf '%s\n' "$groups" | awk -F '\t' '$1 == "phpstorm" { print; exit }')"
[[ -n "$goland" ]] || fail "GoLand JVM group missing: $groups"
[[ -n "$phpstorm" ]] || fail "PhpStorm JVM group missing: $groups"
IFS=$'\t' read -r name cpu count pid <<< "$goland"
[[ "$cpu" == "65.0000" && "$count" == 4 ]] || fail "GoLand descendants not fully grouped (cpu=$cpu count=$count)"
IFS=$'\t' read -r name cpu count pid <<< "$phpstorm"
[[ "$cpu" == "58.0000" && "$count" == 4 ]] || fail "PhpStorm descendants not fully grouped (cpu=$cpu count=$count)"
[[ "$(printf '%s\n' "$groups" | awk -F '\t' '$1 == "compile" {print $2}')" == "21.0000" ]] || fail 'compile workers outside the owning app scope were incorrectly attributed to an IDE'
[[ "$(printf '%s\n' "$groups" | awk -F '\t' '$1 == "java" {print $2}')" == "4.0000" ]] || fail 'unrelated Java process was attributed to an IDE'


# Cgroup metadata on an intermediate parent must be promoted into the parent
# map so a descendant with missing cgroup metadata still inherits IDE ownership.
subreaper_fixture=$'java\t10.0000\t1000\t801\t1\t'"$goland_cgroup"$'\t/opt/GoLand/jbr/bin/java -Didea.paths.selector=GoLand2025.1 com.intellij.idea.Main\n'\
$'helper-parent\t7.0000\t900\t802\t900\t'"$goland_cgroup"$'\t-\n'\
$'helper-leaf\t11.0000\t800\t803\t802\t-\t-'
subreaper_groups="$(printf '%s\n' "$subreaper_fixture" | aggregate_process_rows cpu 5)" || fail 'subreaper cgroup propagation failed'
goland_subreaper="$(printf '%s\n' "$subreaper_groups" | awk -F '\t' '$1 == "goland" { print; exit }')"
[[ -n "$goland_subreaper" ]] || fail "cgroup-mapped parent/leaf were not grouped into GoLand: $subreaper_groups"
IFS=$'\t' read -r name cpu count pid <<< "$goland_subreaper"
[[ "$cpu" == "28.0000" && "$count" == 3 ]] || fail "leaf did not inherit the cgroup-mapped parent attribution (cpu=$cpu count=$count)"

# Regular RAM ranking deliberately keeps its existing process-name grouping;
# the IDE ancestry optimization is for CPU attribution only.
ram_groups="$(printf '%s\n' "$fixture" | aggregate_process_rows mem 0)" || fail 'RAM aggregation failed'
[[ "$(printf '%s\n' "$ram_groups" | awk -F '\t' '$1 == "java" {print $2; exit}')" == "3000.0000" ]] || fail 'RAM grouping unexpectedly changed due to CPU IDE attribution'

echo 'Top Apps IDE attribution: OK'
