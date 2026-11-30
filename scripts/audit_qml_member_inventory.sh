#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if (($# > 1)); then
  printf 'usage: audit_qml_member_inventory.sh [project-root]\n' >&2
  exit 2
fi
if (($# == 1)); then
  ROOT="$(cd -- "$1" 2>/dev/null && pwd)" || {
    printf 'QML inventory: root is not a directory: %s\n' "$1" >&2
    exit 2
  }
fi

mapfile -d '' QML_FILES < <(find "$ROOT" -type f -name '*.qml' -print0 | sort -z)
if ((${#QML_FILES[@]} == 0)); then
  printf 'QML inventory: no .qml files found under %s\n' "$ROOT" >&2
  exit 2
fi

# Line-anchored report only. This deliberately does not parse QML scopes or
# produce duplicate findings. awk keeps the project check dependency-free
# from Python while preserving the v1661 inventory's intentionally broad counts.
awk -v files_count="${#QML_FILES[@]}" '
function inc(name) { counts[name]++ }
{
  lines++
  if ($0 ~ /^[[:space:]]*((default|readonly|required)[[:space:]]+)*property[[:space:]]+(alias|[A-Za-z_][A-Za-z0-9_.]*([[:space:]]*<[^>]+>)?)[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*:/) inc("property declarations")
  if ($0 ~ /^[[:space:]]*signal[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(/) inc("signal declarations")
  if ($0 ~ /^[[:space:]]*function[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(/) inc("function declarations")
  if ($0 ~ /^[[:space:]]*on[A-Z][A-Za-z0-9_]*[[:space:]]*:/) inc("handler bindings")
  if ($0 ~ /^[[:space:]]*id[[:space:]]*:/) inc("id declarations")
  if ($0 ~ /^[[:space:]]*Connections[[:space:]]*\{/) inc("Connections objects")
  if ($0 ~ /^[[:space:]]*Component[[:space:]]*\{/) inc("Component objects")
  if ($0 ~ /^[[:space:]]*QtObject[[:space:]]*\{/) inc("QtObject objects")
  if ($0 ~ /^[[:space:]]*Timer[[:space:]]*\{/) inc("Timer objects")
  if ($0 ~ /^[[:space:]]*Repeater[[:space:]]*\{/) inc("Repeater objects")
  if ($0 ~ /^[[:space:]]*Instantiator[[:space:]]*\{/) inc("Instantiator objects")
  if ($0 ~ /^[[:space:]]*Loader[[:space:]]*\{/) inc("Loader objects")
  if ($0 ~ /^[[:space:]]*Behavior[[:space:]]+on[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\{/) inc("Behavior on objects")
  if ($0 ~ /^[[:space:]]*delegate[[:space:]]*:/) inc("delegate bindings")
  if ($0 ~ /^[[:space:]]*inline[[:space:]]+component([[:space:]]|$)/) inc("inline component declarations")
  if ($0 ~ /^[[:space:]]*readonly[[:space:]]+property([[:space:]]|$)/) inc("readonly property modifiers")
  if ($0 ~ /^[[:space:]]*required[[:space:]]+property([[:space:]]|$)/) inc("required property modifiers")
  if ($0 ~ /^[[:space:]]*default[[:space:]]+property([[:space:]]|$)/) inc("default property modifiers")
  if ($0 ~ /^[[:space:]]*((default|readonly|required)[[:space:]]+)*property[[:space:]]+alias([[:space:]]|$)/) inc("property alias declarations")
  if ($0 ~ /^[[:space:]]*function[[:space:]]+on[A-Z][A-Za-z0-9_]*[[:space:]]*\(/) inc("function declarations named onX")

  if (match($0, /^[[:space:]]*[A-Za-z_][A-Za-z0-9_.]*[[:space:]]*:/)) {
    name = substr($0, RSTART, RLENGTH)
    sub(/^[[:space:]]*/, "", name)
    sub(/[[:space:]]*:$/, "", name)
    if (name != "default" && name != "enum" && name != "function" && name != "id" && name != "import" && name != "pragma" && name != "property" && name != "readonly" && name != "required" && name != "signal") {
      colon_lines++
      colon_names[name] = 1
    }
  }
}
END {
  print "QML member syntax inventory — v1661 baseline"
  print "Mode: report-only, line-anchored; no tokenization, scope resolution, or duplicate detection"
  printf "Files: %d | Lines: %d\n", files_count, lines
  print "\nMember-shaped declarations:"
  for (i = 1; i <= 6; i++) {
    split("property declarations|signal declarations|function declarations|handler bindings|id declarations|function declarations named onX", labels, "|")
    printf "  %s: %d\n", labels[i], counts[labels[i]]
  }
  print "\nScope/context markers (not parsed object-scope counts):"
  split("Connections objects|Component objects|QtObject objects|Timer objects|Repeater objects|Instantiator objects|Loader objects|Behavior on objects|delegate bindings|inline component declarations", labels, "|")
  for (i = 1; i <= 10; i++) printf "  %s: %d\n", labels[i], counts[labels[i]]
  print "\nProperty declaration modifiers:"
  split("readonly property modifiers|required property modifiers|default property modifiers|property alias declarations", labels, "|")
  for (i = 1; i <= 4; i++) printf "  %s: %d\n", labels[i], counts[labels[i]]
  for (name in colon_names) unique_colon_names++
  printf "\nRaw identifier-colon lines: %d lines across %d names (includes JavaScript/object-literal noise; not a QML binding count)\n", colon_lines, unique_colon_names
  print "\nNo duplicate verdicts are produced by this inventory."
}
' "${QML_FILES[@]}"
