#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APP_MODEL="$ROOT/components/launcher/models/AppModel.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
APP_SEARCH="$ROOT/js/launcher/LauncherAppSearch.js"
SCORING="$ROOT/js/launcher/LauncherSearchScoring.js"
APP_SEARCH_CORE="$ROOT/js/utils/ApplicationSearch.js"
source "$ROOT/tests/lib/assertions.sh"
for pair in \
 "$LAUNCHER|LauncherKeyboardLayout.js" \
 "$APP_MODEL|LauncherAppSearch.buildApplicationEntries(" \
 "$APP_SEARCH|../utils/ApplicationSearch.js" \
 "$APP_SEARCH|ApplicationSearch.fuzzyScore(text, query, fuzzyEnabled)" \
 "$APP_SEARCH_CORE|KeyboardLayout.scoreWithLayout(" \
 "$SCORING|KeyboardLayout.scoreWithLayout(" \
 "$LAUNCHER|LauncherKeyboardLayout.scoreWithLayout(" \
 "$LAUNCHER|const alternateQuery = LauncherKeyboardLayout.alternateLayoutQuery(query)" \
 "$LAUNCHER|searchable.includes(alternateQuery)" \
 "$LAUNCHER|LauncherKeyboardLayout.alternateLayoutQuery(normalizedQuery)" \
 "$LAUNCHER|LauncherKeyboardLayout.bestMatchingQuery(" \
 "$LAUNCHER|LauncherSearchScoring.fuzzyScoreNative(searchText, searchQuery, true)" \
 "$LAUNCHER|root.fuzzyNetworkScoreCore(searchText, searchQuery)"; do
 file="${pair%%|*}"; needle="${pair#*|}"
 qsw_assert_contains "$file" "$needle" "Launcher keyboard-layout search: $needle"
done
echo 'Launcher wrong-keyboard-layout search integration: OK'
