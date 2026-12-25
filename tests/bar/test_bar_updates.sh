#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin"
for tool in bash jq awk date timeout; do
    resolved="$(command -v "$tool")"
    ln -s "$resolved" "$TMP_DIR/bin/$tool"
done

cat > "$TMP_DIR/bin/pkcon" <<'MOCK'
#!/usr/bin/env bash
printf 'Getting updates\nNormal: firefox;1.0;x86_64;repo;browser\nSecurity: openssl;3.0;x86_64;repo;crypto\nEnhancement: gtk;4.0;x86_64;repo;ui\nBug fix: kernel;6.0;x86_64;repo;system\n'
MOCK
chmod +x "$TMP_DIR/bin/pkcon"
output="$(PATH="$TMP_DIR/bin" /bin/bash "$ROOT/scripts/bar_updates")"
[[ "$(jq -r '.state' <<< "$output")" == available ]] || { echo 'PackageKit updates were not detected' >&2; exit 1; }
[[ "$(jq -r '.count' <<< "$output")" == 4 ]] || { echo 'PackageKit update count is incorrect' >&2; exit 1; }

# A successful PackageKit query with no rows is not conclusive on apt-based
# systems. The APT cache can still contain upgradable packages (as on Ubuntu).
cat > "$TMP_DIR/bin/pkcon" <<'MOCK'
#!/usr/bin/env bash
printf 'No packages require updating\n'
MOCK
cat > "$TMP_DIR/bin/apt" <<'MOCK'
#!/usr/bin/env bash
printf 'Listing...\nfirefox/stable 1.1 amd64 [upgradable from: 1.0]\nopenssl/stable 3.1 amd64 [upgradable from: 3.0]\n'
MOCK
chmod +x "$TMP_DIR/bin/pkcon" "$TMP_DIR/bin/apt"
output="$(PATH="$TMP_DIR/bin" /bin/bash "$ROOT/scripts/bar_updates")"
[[ "$(jq -r '.state' <<< "$output")" == available && "$(jq -r '.provider' <<< "$output")" == apt ]] || {
    echo 'APT updates were not detected when PackageKit returned an empty result' >&2; exit 1;
}
[[ "$(jq -r '.count' <<< "$output")" == 2 ]] || { echo 'APT update count is incorrect' >&2; exit 1; }

rm -f "$TMP_DIR/bin/pkcon"
output="$(PATH="$TMP_DIR/bin" /bin/bash "$ROOT/scripts/bar_updates")"
[[ "$(jq -r '.state' <<< "$output")" == available && "$(jq -r '.provider' <<< "$output")" == apt && "$(jq -r '.count' <<< "$output")" == 2 ]] || {
    echo 'APT backend was not detected when PackageKit is unavailable' >&2; exit 1;
}

cat > "$TMP_DIR/bin/pkcon" <<'MOCK'
#!/usr/bin/env bash
printf 'No packages require updating\n'
MOCK
chmod +x "$TMP_DIR/bin/pkcon"

cat > "$TMP_DIR/bin/apt" <<'MOCK'
#!/usr/bin/env bash
printf 'Listing...\n'
MOCK
chmod +x "$TMP_DIR/bin/apt"
output="$(PATH="$TMP_DIR/bin" /bin/bash "$ROOT/scripts/bar_updates")"
[[ "$(jq -r '.state' <<< "$output")" == current && "$(jq -r '.provider' <<< "$output")" == packagekit && "$(jq -r '.count' <<< "$output")" == 0 ]] || {
    echo 'PackageKit current-state response was not preserved when APT also reported no updates' >&2; exit 1;
}

cat > "$TMP_DIR/bin/pkcon" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
cat > "$TMP_DIR/bin/apt" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
cat > "$TMP_DIR/bin/checkupdates" <<'MOCK'
#!/usr/bin/env bash
printf 'firefox 1.0 -> 1.1\nopenssl 3.0 -> 3.1\n'
MOCK
chmod +x "$TMP_DIR/bin/pkcon" "$TMP_DIR/bin/apt" "$TMP_DIR/bin/checkupdates"
output="$(PATH="$TMP_DIR/bin" /bin/bash "$ROOT/scripts/bar_updates")"
[[ "$(jq -r '.provider' <<< "$output")" == checkupdates && "$(jq -r '.count' <<< "$output")" == 2 ]] || {
    echo 'Arch checkupdates fallback did not count available packages' >&2; exit 1;
}

cat > "$TMP_DIR/bin/checkupdates" <<'MOCK'
#!/usr/bin/env bash
exit 2
MOCK
chmod +x "$TMP_DIR/bin/checkupdates"
output="$(PATH="$TMP_DIR/bin" /bin/bash "$ROOT/scripts/bar_updates")"
[[ "$(jq -r '.state' <<< "$output")" == current && "$(jq -r '.count' <<< "$output")" == 0 ]] || {
    echo 'Arch checkupdates no-update exit code was not handled' >&2; exit 1;
}

rm -f "$TMP_DIR/bin/pkcon" "$TMP_DIR/bin/apt" "$TMP_DIR/bin/checkupdates"
output="$(PATH="$TMP_DIR/bin" /bin/bash "$ROOT/scripts/bar_updates")"
[[ "$(jq -r '.state' <<< "$output")" == unsupported ]] || { echo 'Unsupported package backend was not hidden' >&2; exit 1; }

printf 'Bar updates: PackageKit, APT fallback, Arch checkupdates, no-updates, and unsupported backends: OK\n'
