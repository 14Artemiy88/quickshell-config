#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"

# Terminal-oriented commands must leave a shell open after the command exits,
# so one-shot programs (for example fastfetch) do not close the terminal and
# erase their output immediately.
grep -Fq 'exec foot -- zsh -ic "$1; exec zsh -i"' "$LAUNCHER"
for command in fastfetch btop htop nvim; do
    grep -Fq "\"$command\"" "$LAUNCHER"
done

# Window entrance is now driven by the shared Dashboard transition helper,
# not the removed standalone Translate animation.
grep -Fq 'DashboardAnimation.resolveVisibilityStyle(' "$LAUNCHER"
grep -Fq 'DashboardAnimation.hiddenY(' "$LAUNCHER"
echo 'launcher terminal persistence and shared visibility animation: OK'
