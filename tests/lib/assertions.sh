#!/usr/bin/env bash
# Literal, multi-line-safe source assertions for shell-based tests.

qsw_assert_contains() {
    local file="$1" needle="$2" label="${3:-required source fragment}"
    if [[ ! -f "$file" ]]; then
        printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2
        return 1
    fi
    if [[ "$needle" != *$'\n'* ]]; then
        grep -Fq -- "$needle" "$file" || { printf 'FAIL: %s (missing literal in %s)\n' "$label" "$file" >&2; return 1; }
    else
        QSW_NEEDLE="$needle" awk '
            { content = content $0 "\n" }
            END { exit(index(content, ENVIRON["QSW_NEEDLE"]) ? 0 : 1) }
        ' "$file" || { printf 'FAIL: %s (missing multiline literal in %s)\n' "$label" "$file" >&2; return 1; }
    fi
}

qsw_assert_not_contains() {
    local file="$1" needle="$2" label="forbidden source fragment"
    if [[ ! -f "$file" ]]; then
        printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2
        return 1
    fi
    if [[ "$needle" != *$'\n'* ]]; then
        if grep -Fq -- "$needle" "$file"; then
            printf 'FAIL: %s (unexpected literal in %s)\n' "$label" "$file" >&2
            return 1
        fi
    else
        if QSW_NEEDLE="$needle" awk '
            { content = content $0 "\n" }
            END { exit(index(content, ENVIRON["QSW_NEEDLE"]) ? 0 : 1) }
        ' "$file"; then
            printf 'FAIL: %s (unexpected multiline literal in %s)\n' "$label" "$file" >&2
            return 1
        fi
    fi
}

# Check executable/source text while ignoring same-line // comments, matching
# the legacy Dashboard audit's line-oriented comment stripping.
qsw_assert_code_not_contains() {
    local file="$1" needle="$2" label="${3:-forbidden source code fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    if awk '{ sub(/\/\/.*/, ""); print }' "$file" | grep -Fq -- "$needle"; then
        printf 'FAIL: %s (unexpected code fragment in %s)\n' "$label" "$file" >&2
        return 1
    fi
}

qsw_assert_count() {
    local file="$1" needle="$2" expected="$3" label="${4:-literal occurrence count}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    local actual
    if [[ "$needle" != *$'\n'* ]]; then
        local matches grep_status
        if matches="$(grep -Fo -- "$needle" "$file")"; then
            actual="$(printf '%s\n' "$matches" | wc -l | tr -d '[:space:]')"
        else
            grep_status=$?
            if ((grep_status == 1)); then
                actual=0
            else
                printf 'FAIL: %s (grep failed with exit %s for %s)\n' "$label" "$grep_status" "$file" >&2
                return 1
            fi
        fi
    else
        actual="$(QSW_NEEDLE="$needle" awk '
            { content = content $0 "\n" }
            END {
                needle = ENVIRON["QSW_NEEDLE"]
                if (needle == "") exit 2
                count = 0; rest = content
                while ((position = index(rest, needle)) > 0) {
                    count++; rest = substr(rest, position + length(needle))
                }
                print count
            }
        ' "$file")" || { printf 'FAIL: %s (could not count literals)\n' "$label" >&2; return 1; }
    fi
    [[ "$actual" == "$expected" ]] || { printf 'FAIL: %s (expected %s, got %s in %s)\n' "$label" "$expected" "$actual" "$file" >&2; return 1; }
}

qsw_assert_before() {
    local file="$1" first="$2" second="$3" label="${4:-source ordering}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_FIRST="$first" QSW_SECOND="$second" awk '
        { content = content $0 "\n" }
        END {
            a = index(content, ENVIRON["QSW_FIRST"])
            b = index(content, ENVIRON["QSW_SECOND"])
            if (a > 0 && b > 0 && a < b) exit 0
            exit 1
        }
    ' "$file" || { printf 'FAIL: %s (expected first fragment before second in %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_section_contains() {
    local file="$1" start_marker="$2" end_marker="$3" needle="$4" label="${5:-section contains required source fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_START="$start_marker" QSW_END="$end_marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            start = index(content, ENVIRON["QSW_START"])
            if (!start) exit 1
            tail = substr(content, start + length(ENVIRON["QSW_START"]))
            ending = index(tail, ENVIRON["QSW_END"])
            if (!ending) exit 1
            section = substr(content, start, length(ENVIRON["QSW_START"]) + ending + length(ENVIRON["QSW_END"]) - 1)
            exit(index(section, ENVIRON["QSW_NEEDLE"]) ? 0 : 1)
        }
    ' "$file" || { printf 'FAIL: %s (fragment missing from delimited section in %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_section_not_contains() {
    local file="$1" start_marker="$2" end_marker="$3" needle="$4" label="${5:-section excludes forbidden source fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_START="$start_marker" QSW_END="$end_marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            start = index(content, ENVIRON["QSW_START"])
            if (!start) exit 1
            tail = substr(content, start + length(ENVIRON["QSW_START"]))
            ending = index(tail, ENVIRON["QSW_END"])
            if (!ending) exit 1
            section = substr(content, start, length(ENVIRON["QSW_START"]) + ending - 1)
            exit(index(section, ENVIRON["QSW_NEEDLE"]) ? 1 : 0)
        }
    ' "$file" || { printf 'FAIL: %s (forbidden fragment found or delimiters missing in %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_section_before() {
    local file="$1" start_marker="$2" end_marker="$3" first="$4" second="$5" label="${6:-section source ordering}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_START="$start_marker" QSW_END="$end_marker" QSW_FIRST="$first" QSW_SECOND="$second" awk '
        { content = content $0 "\n" }
        END {
            start = index(content, ENVIRON["QSW_START"])
            if (!start) exit 1
            tail = substr(content, start + length(ENVIRON["QSW_START"]))
            ending = index(tail, ENVIRON["QSW_END"])
            if (!ending) exit 1
            section = substr(tail, 1, ending - 1)
            a = index(section, ENVIRON["QSW_FIRST"])
            b = index(section, ENVIRON["QSW_SECOND"])
            if (a > 0 && b > 0 && a < b) exit 0
            exit 1
        }
    ' "$file" || { printf 'FAIL: %s (expected fragments in order inside delimited section of %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_section_count() {
    local file="$1" start_marker="$2" end_marker="$3" needle="$4" expected="$5" label="${6:-section occurrence count}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    local actual
    actual="$(QSW_START="$start_marker" QSW_END="$end_marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            start = index(content, ENVIRON["QSW_START"])
            if (!start) exit 2
            tail = substr(content, start + length(ENVIRON["QSW_START"]))
            ending = index(tail, ENVIRON["QSW_END"])
            if (!ending) exit 2
            section = substr(tail, 1, ending - 1)
            needle = ENVIRON["QSW_NEEDLE"]
            if (needle == "") exit 2
            count = 0
            rest = section
            while ((position = index(rest, needle)) > 0) {
                count++
                rest = substr(rest, position + length(needle))
            }
            print count
        }
    ' "$file")" || { printf 'FAIL: %s (section markers missing in %s)\n' "$label" "$file" >&2; return 1; }
    [[ "$actual" == "$expected" ]] || { printf 'FAIL: %s (expected %s, got %s in %s)\n' "$label" "$expected" "$actual" "$file" >&2; return 1; }
}

qsw_assert_window_contains() {
    local file="$1" marker="$2" window="$3" needle="$4" label="${5:-source window contains required fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_MARKER="$marker" QSW_WINDOW="$window" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            start = index(content, ENVIRON["QSW_MARKER"])
            if (!start) exit 1
            chunk = substr(content, start, ENVIRON["QSW_WINDOW"] + 0)
            exit(index(chunk, ENVIRON["QSW_NEEDLE"]) ? 0 : 1)
        }
    ' "$file" || { printf 'FAIL: %s (fragment missing within %s bytes after marker in %s)\n' "$label" "$window" "$file" >&2; return 1; }
}

qsw_assert_window_not_contains() {
    local file="$1" marker="$2" window="$3" needle="$4" label="${5:-source window excludes forbidden fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_MARKER="$marker" QSW_WINDOW="$window" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            start = index(content, ENVIRON["QSW_MARKER"])
            if (!start) exit 1
            chunk = substr(content, start, ENVIRON["QSW_WINDOW"] + 0)
            exit(index(chunk, ENVIRON["QSW_NEEDLE"]) ? 1 : 0)
        }
    ' "$file" || { printf 'FAIL: %s (forbidden fragment found or marker missing in %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_regex_count() {
    local file="$1" pattern="$2" expected="$3" label="${4:-regex occurrence count}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    local actual
    actual="$(QSW_PATTERN="$pattern" awk '
        {
            rest = $0
            while (match(rest, ENVIRON["QSW_PATTERN"])) {
                count++
                rest = substr(rest, RSTART + RLENGTH)
            }
        }
        END { print count + 0 }
    ' "$file")" || return 1
    [[ "$actual" == "$expected" ]] || { printf 'FAIL: %s (expected %s, got %s in %s)\n' "$label" "$expected" "$actual" "$file" >&2; return 1; }
}

# Balanced QML/JavaScript delimiters while ignoring quoted strings and comments.
# This mirrors the lightweight source-contract check; it is not a full language parser.
qsw_assert_delimiter_balance() {
    local file="$1" label="${2:-QML delimiter balance}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    awk -v file="$file" '
        {
            line = NR
            lineLen = length($0)
            for (i = 1; i <= lineLen + 1; i++) {
                c = (i <= lineLen ? substr($0, i, 1) : "\n")
                nextc = (i < lineLen ? substr($0, i + 1, 1) : "")
                if (c == "\n") {
                    if (lineComment) lineComment = 0
                    continue
                }
                if (lineComment) continue
                if (blockComment) {
                    if (c == "*" && nextc == "/") { blockComment = 0; i++ }
                    continue
                }
                if (quote != "") {
                    if (escaped) escaped = 0
                    else if (c == "\\") escaped = 1
                    else if (c == quote) quote = ""
                    continue
                }
                if (c == "/" && nextc == "/") { lineComment = 1; i++; continue }
                if (c == "/" && nextc == "*") { blockComment = 1; i++; continue }
                if (c == "\047" || c == "\"" || c == "`") { quote = c; continue }
                if (c == "(" || c == "[" || c == "{") {
                    depth++; stack[depth] = c; stackLine[depth] = line; continue
                }
                if (c == ")" || c == "]" || c == "}") {
                    expected = (c == ")" ? "(" : (c == "]" ? "[" : "{"))
                    if (depth == 0 || stack[depth] != expected) {
                        printf "%s: unexpected %s at line %d\n", file, c, line > "/dev/stderr"
                        failed = 1; break
                    }
                    delete stack[depth]; delete stackLine[depth]; depth--
                }
            }
            if (failed) exit 1
        }
        END {
            if (!failed && quote != "") { printf "%s: unterminated string\n", file > "/dev/stderr"; failed = 1 }
            if (!failed && blockComment) { printf "%s: unterminated block comment\n", file > "/dev/stderr"; failed = 1 }
            if (!failed && depth > 0) { printf "%s: unclosed %s opened at line %d\n", file, stack[depth], stackLine[depth] > "/dev/stderr"; failed = 1 }
            exit failed
        }
    ' "$file" || { printf 'FAIL: %s (%s)\n' "$label" "$file" >&2; return 1; }
}

# Assert that a literal fragment belongs to the nearest ancestor object of a marker.
# object_open is the literal opening line (for example, "MorphGeometry {").
qsw_assert_ancestor_object_contains() {
    local file="$1" object_open="$2" marker="$3" needle="$4" label="${5:-ancestor object contains required source fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_OBJECT_OPEN="$object_open" QSW_MARKER="$marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            marker = index(content, ENVIRON["QSW_MARKER"])
            if (!marker) exit 1
            prefix = substr(content, 1, marker)
            rest = prefix
            offset = 0
            objectStart = 0
            while ((found = index(rest, ENVIRON["QSW_OBJECT_OPEN"])) > 0) {
                objectStart = offset + found
                offset += found + length(ENVIRON["QSW_OBJECT_OPEN"]) - 1
                rest = substr(rest, found + length(ENVIRON["QSW_OBJECT_OPEN"]))
            }
            if (!objectStart) exit 1
            braceOffset = index(substr(content, objectStart), "{")
            if (!braceOffset) exit 1
            open = objectStart + braceOffset - 1
            depth = 0; quote = ""; escaped = 0; lineComment = 0; blockComment = 0; end = 0
            size = length(content)
            for (i = open; i <= size; i++) {
                c = substr(content, i, 1)
                nextc = (i < size ? substr(content, i + 1, 1) : "")
                if (lineComment) { if (c == "\n") lineComment = 0; continue }
                if (blockComment) {
                    if (c == "*" && nextc == "/") { blockComment = 0; i++ }
                    continue
                }
                if (quote != "") {
                    if (escaped) escaped = 0
                    else if (c == "\\") escaped = 1
                    else if (c == quote) quote = ""
                    continue
                }
                if (c == "/" && nextc == "/") { lineComment = 1; i++; continue }
                if (c == "/" && nextc == "*") { blockComment = 1; i++; continue }
                if (c == "\047" || c == "\"" || c == "`") { quote = c; continue }
                if (c == "{") depth++
                else if (c == "}") {
                    depth--
                    if (depth == 0) { end = i; break }
                    if (depth < 0) exit 1
                }
            }
            if (!end) exit 1
            block = substr(content, objectStart, end - objectStart + 1)
            exit(index(block, ENVIRON["QSW_NEEDLE"]) ? 0 : 1)
        }
    ' "$file" || { printf 'FAIL: %s (fragment missing from nearest object in %s)\n' "$label" "$file" >&2; return 1; }
}

# Assert that a fragment occurs in the portion of the nearest ancestor
# object before a marker. This preserves source-order checks scoped to a QML
# container without relying on a fixed byte window.
qsw_assert_ancestor_prefix_contains() {
    local file="$1" object_open="$2" marker_text="$3" needle="$4" label="${5:-ancestor object prefix contains required fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_OBJECT_OPEN="$object_open" QSW_MARKER="$marker_text" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            marker = index(content, ENVIRON["QSW_MARKER"])
            if (!marker) exit 1
            prefix = substr(content, 1, marker)
            rest = prefix; offset = 0; objectStart = 0
            while ((found = index(rest, ENVIRON["QSW_OBJECT_OPEN"])) > 0) {
                objectStart = offset + found
                offset += found + length(ENVIRON["QSW_OBJECT_OPEN"]) - 1
                rest = substr(rest, found + length(ENVIRON["QSW_OBJECT_OPEN"]))
            }
            if (!objectStart || objectStart >= marker) exit 1
            blockPrefix = substr(content, objectStart, marker - objectStart)
            exit(index(blockPrefix, ENVIRON["QSW_NEEDLE"]) ? 0 : 1)
        }
    ' "$file" || { printf 'FAIL: %s (fragment missing before marker in nearest object of %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_ancestor_object_not_contains() {
    local file="$1" object_open="$2" marker="$3" needle="$4" label="${5:-ancestor object excludes forbidden source fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_OBJECT_OPEN="$object_open" QSW_MARKER="$marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            marker = index(content, ENVIRON["QSW_MARKER"])
            if (!marker) exit 1
            prefix = substr(content, 1, marker)
            rest = prefix; offset = 0; objectStart = 0
            while ((found = index(rest, ENVIRON["QSW_OBJECT_OPEN"])) > 0) {
                objectStart = offset + found
                offset += found + length(ENVIRON["QSW_OBJECT_OPEN"]) - 1
                rest = substr(rest, found + length(ENVIRON["QSW_OBJECT_OPEN"]))
            }
            if (!objectStart) exit 1
            braceOffset = index(substr(content, objectStart), "{")
            if (!braceOffset) exit 1
            open = objectStart + braceOffset - 1
            depth = 0; quote = ""; escaped = 0; lineComment = 0; blockComment = 0; end = 0
            size = length(content)
            for (i = open; i <= size; i++) {
                c = substr(content, i, 1); nextc = (i < size ? substr(content, i + 1, 1) : "")
                if (lineComment) { if (c == "\n") lineComment = 0; continue }
                if (blockComment) { if (c == "*" && nextc == "/") { blockComment = 0; i++ }; continue }
                if (quote != "") {
                    if (escaped) escaped = 0
                    else if (c == "\\") escaped = 1
                    else if (c == quote) quote = ""
                    continue
                }
                if (c == "/" && nextc == "/") { lineComment = 1; i++; continue }
                if (c == "/" && nextc == "*") { blockComment = 1; i++; continue }
                if (c == "\047" || c == "\"" || c == "`") { quote = c; continue }
                if (c == "{") depth++
                else if (c == "}") { depth--; if (depth == 0) { end = i; break } if (depth < 0) exit 1 }
            }
            if (!end) exit 1
            block = substr(content, objectStart, end - objectStart + 1)
            exit(index(block, ENVIRON["QSW_NEEDLE"]) ? 1 : 0)
        }
    ' "$file" || { printf 'FAIL: %s (forbidden fragment found or nearest object missing in %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_ancestor_object_count() {
    local file="$1" object_open="$2" marker="$3" needle="$4" expected="$5" label="${6:-ancestor object literal count}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    local actual minimum
    actual="$(QSW_OBJECT_OPEN="$object_open" QSW_MARKER="$marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            marker = index(content, ENVIRON["QSW_MARKER"])
            if (!marker) exit 2
            prefix = substr(content, 1, marker)
            rest = prefix; offset = 0; objectStart = 0
            while ((found = index(rest, ENVIRON["QSW_OBJECT_OPEN"])) > 0) {
                objectStart = offset + found
                offset += found + length(ENVIRON["QSW_OBJECT_OPEN"]) - 1
                rest = substr(rest, found + length(ENVIRON["QSW_OBJECT_OPEN"]))
            }
            if (!objectStart) exit 2
            braceOffset = index(substr(content, objectStart), "{")
            if (!braceOffset) exit 2
            open = objectStart + braceOffset - 1
            depth = 0; quote = ""; escaped = 0; lineComment = 0; blockComment = 0; end = 0
            size = length(content)
            for (i = open; i <= size; i++) {
                c = substr(content, i, 1); nextc = (i < size ? substr(content, i + 1, 1) : "")
                if (lineComment) { if (c == "\n") lineComment = 0; continue }
                if (blockComment) { if (c == "*" && nextc == "/") { blockComment = 0; i++ }; continue }
                if (quote != "") {
                    if (escaped) escaped = 0
                    else if (c == "\\") escaped = 1
                    else if (c == quote) quote = ""
                    continue
                }
                if (c == "/" && nextc == "/") { lineComment = 1; i++; continue }
                if (c == "/" && nextc == "*") { blockComment = 1; i++; continue }
                if (c == "\\047" || c == "\"" || c == "`") { quote = c; continue }
                if (c == "{") depth++
                else if (c == "}") { depth--; if (depth == 0) { end = i; break } if (depth < 0) exit 2 }
            }
            if (!end) exit 2
            block = substr(content, objectStart, end - objectStart + 1)
            needle = ENVIRON["QSW_NEEDLE"]
            if (needle == "") exit 2
            count = 0; rest = block
            while ((found = index(rest, needle)) > 0) {
                count++
                rest = substr(rest, found + length(needle))
            }
            print count
        }
    ' "$file")" || { printf 'FAIL: %s (could not isolate nearest object in %s)\n' "$label" "$file" >&2; return 1; }
    if [[ "$expected" == \>\=* ]]; then
        minimum="${expected#>=}"
        [[ "$minimum" =~ ^[0-9]+$ && "$actual" =~ ^[0-9]+$ && "$actual" -ge "$minimum" ]] || { printf 'FAIL: %s (expected at least %s, got %s in nearest object of %s)\n' "$label" "$minimum" "$actual" "$file" >&2; return 1; }
    else
        [[ "$actual" == "$expected" ]] || { printf 'FAIL: %s (expected %s, got %s in nearest object of %s)\n' "$label" "$expected" "$actual" "$file" >&2; return 1; }
    fi
}

# Assert that a literal fragment occurs within a byte window immediately before a marker.
qsw_assert_preceding_window_contains() {
    local file="$1" marker="$2" window="$3" needle="$4" label="${5:-preceding source window contains required fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_MARKER="$marker" QSW_WINDOW="$window" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            marker = index(content, ENVIRON["QSW_MARKER"])
            if (!marker) exit 1
            start = marker - (ENVIRON["QSW_WINDOW"] + 0)
            if (start < 1) start = 1
            chunk = substr(content, start, marker - start)
            exit(index(chunk, ENVIRON["QSW_NEEDLE"]) ? 0 : 1)
        }
    ' "$file" || { printf 'FAIL: %s (fragment missing within %s bytes before marker in %s)\n' "$label" "$window" "$file" >&2; return 1; }
}


# Assert that a literal fragment is absent from the source prefix before a marker.
qsw_assert_prefix_not_contains() {
    local file="$1" marker="$2" needle="$3" label="${4:-source prefix excludes forbidden fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_MARKER="$marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            marker = index(content, ENVIRON["QSW_MARKER"])
            if (!marker) exit 1
            prefix = substr(content, 1, marker - 1)
            exit(index(prefix, ENVIRON["QSW_NEEDLE"]) ? 1 : 0)
        }
    ' "$file" || { printf 'FAIL: %s (forbidden fragment found before marker in %s)\n' "$label" "$file" >&2; return 1; }
}

# Start a quiet Unix-domain listener for tests that need to model an existing
# mpv IPC socket without introducing a JavaScript runtime dependency.
qsw_start_unix_socket_listener() {
    local socket_path="$1" socat_bin="${2:-$(command -v socat || true)}"
    if [[ -z "$socat_bin" || ! -x "$socat_bin" ]]; then
        printf 'FAIL: socat is required to create Unix socket fixture %s\n' "$socket_path" >&2
        return 1
    fi
    if [[ -S "$socket_path" ]]; then
        printf 'FAIL: refusing to reuse existing socket fixture %s\n' "$socket_path" >&2
        return 1
    fi
    "$socat_bin" "UNIX-LISTEN:$socket_path,fork" STDOUT >/dev/null 2>&1 &
    QSW_UNIX_SOCKET_PID=$!
    local attempt
    for attempt in {1..50}; do
        [[ -S "$socket_path" ]] && return 0
        if ! kill -0 "$QSW_UNIX_SOCKET_PID" 2>/dev/null; then
            wait "$QSW_UNIX_SOCKET_PID" 2>/dev/null || true
            QSW_UNIX_SOCKET_PID=""
            printf 'FAIL: socat exited before creating Unix socket %s\n' "$socket_path" >&2
            return 1
        fi
        sleep 0.02
    done
    qsw_stop_unix_socket_listener
    printf 'FAIL: timed out creating Unix socket fixture %s\n' "$socket_path" >&2
    return 1
}

qsw_stop_unix_socket_listener() {
    if [[ -n "${QSW_UNIX_SOCKET_PID:-}" ]]; then
        kill "$QSW_UNIX_SOCKET_PID" 2>/dev/null || true
        wait "$QSW_UNIX_SOCKET_PID" 2>/dev/null || true
        QSW_UNIX_SOCKET_PID=""
    fi
}

# Require every object block introduced by a literal marker to contain a
# contract fragment. The scanner ignores braces inside strings and comments.
qsw_assert_all_brace_blocks_contain() {
    local file="$1" marker="$2" needle="$3" label="${4:-all matching object blocks contain required source fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_MARKER="$marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            marker = ENVIRON["QSW_MARKER"]
            needle = ENVIRON["QSW_NEEDLE"]
            if (marker == "" || needle == "") exit 2
            cursor = 1; blocks = 0
            while (cursor <= length(content)) {
                rest = substr(content, cursor)
                found = index(rest, marker)
                if (!found) break
                start = cursor + found - 1
                braceOffset = index(substr(content, start), "{")
                if (!braceOffset) exit 2
                open = start + braceOffset - 1
                depth = 0; quote = ""; escaped = 0; lineComment = 0; blockComment = 0; end = 0
                size = length(content)
                for (i = open; i <= size; i++) {
                    c = substr(content, i, 1)
                    nextc = (i < size ? substr(content, i + 1, 1) : "")
                    if (lineComment) { if (c == "\n") lineComment = 0; continue }
                    if (blockComment) { if (c == "*" && nextc == "/") { blockComment = 0; i++ }; continue }
                    if (quote != "") {
                        if (escaped) escaped = 0
                        else if (c == "\\") escaped = 1
                        else if (c == quote) quote = ""
                        continue
                    }
                    if (c == "/" && nextc == "/") { lineComment = 1; i++; continue }
                    if (c == "/" && nextc == "*") { blockComment = 1; i++; continue }
                    if (c == "\047" || c == "\"" || c == "`") { quote = c; continue }
                    if (c == "{") depth++
                    else if (c == "}") {
                        depth--
                        if (depth == 0) { end = i; break }
                        if (depth < 0) exit 2
                    }
                }
                if (!end) exit 2
                block = substr(content, start, end - start + 1)
                blocks++
                if (index(block, needle) == 0) {
                    printf "matching block %d lacks required fragment: %s\n", blocks, needle > "/dev/stderr"
                    exit 1
                }
                cursor = end + 1
            }
            if (blocks == 0) exit 2
            print blocks
        }
    ' "$file" >/dev/null || { printf 'FAIL: %s (matching block missing, malformed, or lacks fragment in %s)\n' "$label" "$file" >&2; return 1; }
}

# Require every object block introduced by a literal marker to exclude a
# forbidden fragment. Used for scoped audits such as Text width contracts.
qsw_assert_all_brace_blocks_not_contains() {
    local file="$1" marker="$2" needle="$3" label="${4:-all matching object blocks exclude forbidden source fragment}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    QSW_MARKER="$marker" QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            marker = ENVIRON["QSW_MARKER"]; needle = ENVIRON["QSW_NEEDLE"]
            if (marker == "" || needle == "") exit 2
            cursor = 1; blocks = 0
            while (cursor <= length(content)) {
                rest = substr(content, cursor); found = index(rest, marker)
                if (!found) break
                start = cursor + found - 1
                braceOffset = index(substr(content, start), "{")
                if (!braceOffset) exit 2
                open = start + braceOffset - 1
                depth = 0; quote = ""; escaped = 0; lineComment = 0; blockComment = 0; end = 0
                size = length(content)
                for (i = open; i <= size; i++) {
                    c = substr(content, i, 1); nextc = (i < size ? substr(content, i + 1, 1) : "")
                    if (lineComment) { if (c == "\n") lineComment = 0; continue }
                    if (blockComment) { if (c == "*" && nextc == "/") { blockComment = 0; i++ }; continue }
                    if (quote != "") {
                        if (escaped) escaped = 0
                        else if (c == "\\") escaped = 1
                        else if (c == quote) quote = ""
                        continue
                    }
                    if (c == "/" && nextc == "/") { lineComment = 1; i++; continue }
                    if (c == "/" && nextc == "*") { blockComment = 1; i++; continue }
                    if (c == "\047" || c == "\"" || c == "`") { quote = c; continue }
                    if (c == "{") depth++
                    else if (c == "}") { depth--; if (depth == 0) { end = i; break }; if (depth < 0) exit 2 }
                }
                if (!end) exit 2
                block = substr(content, start, end - start + 1); blocks++
                if (index(block, needle) > 0) {
                    printf "matching block %d contains forbidden fragment: %s\n", blocks, needle > "/dev/stderr"
                    exit 1
                }
                cursor = end + 1
            }
            print blocks
        }
    ' "$file" >/dev/null || { printf 'FAIL: %s (malformed block or forbidden fragment in %s)\n' "$label" "$file" >&2; return 1; }
}

# Delimiter check for QML/JavaScript sources that contain regular-expression
# literals. Slash is treated as a regex opener only in expression-start
# contexts or after JavaScript keywords that permit an expression.
qsw_assert_qml_js_delimiter_balance() {
    local file="$1" label="${2:-QML/JavaScript delimiter balance}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    awk -v file="$file" '
        function is_word(c) { return c ~ /[A-Za-z0-9_$]/ }
        function regex_allowed() {
            return index("=(:,[!&|?{};", previous) > 0 ||
                lastWord == "return" || lastWord == "throw" || lastWord == "case" ||
                lastWord == "delete" || lastWord == "typeof" || lastWord == "void" ||
                lastWord == "new" || lastWord == "in" || lastWord == "of" ||
                lastWord == "instanceof" || lastWord == "yield" || lastWord == "await"
        }
        {
            line = NR
            n = length($0)
            for (i = 1; i <= n; i++) {
                c = substr($0, i, 1)
                nextc = (i < n ? substr($0, i + 1, 1) : "")
                if (lineComment) continue
                if (blockComment) {
                    if (c == "*" && nextc == "/") { blockComment = 0; i++ }
                    continue
                }
                if (regex) {
                    if (regexEscaped) regexEscaped = 0
                    else if (c == "\\") regexEscaped = 1
                    else if (c == "[") regexClass = 1
                    else if (c == "]") regexClass = 0
                    else if (c == "/" && !regexClass) {
                        regex = 0
                        while (i < n && substr($0, i + 1, 1) ~ /[A-Za-z]/) i++
                        previous = "x"; lastWord = ""
                    }
                    continue
                }
                if (quote != "") {
                    if (escaped) escaped = 0
                    else if (c == "\\") escaped = 1
                    else if (c == quote) { quote = ""; previous = "x"; lastWord = "" }
                    continue
                }
                if (is_word(c)) { word = word c; previous = c; continue }
                if (word != "") { lastWord = word; word = "" }
                if (c ~ /[[:space:]]/) continue
                if (c == "/" && nextc == "/") { lineComment = 1; continue }
                if (c == "/" && nextc == "*") { blockComment = 1; i++; continue }
                if (c == "/" && regex_allowed()) { regex = 1; regexClass = 0; regexEscaped = 0; continue }
                if (c == "\047" || c == "\"" || c == "`") { quote = c; continue }
                if (c == "(" || c == "[" || c == "{") {
                    depth++; stack[depth] = c; stackLine[depth] = line; previous = c; continue
                }
                if (c == ")" || c == "]" || c == "}") {
                    expected = (c == ")" ? "(" : (c == "]" ? "[" : "{"))
                    if (depth == 0 || stack[depth] != expected) {
                        printf "%s: unexpected %s at line %d\n", file, c, line > "/dev/stderr"
                        failed = 1; break
                    }
                    delete stack[depth]; delete stackLine[depth]; depth--; previous = c; continue
                }
                previous = c
            }
            if (lineComment) lineComment = 0
            if (failed) exit 1
            if (word != "") { lastWord = word; word = "" }
        }
        END {
            if (!failed && quote != "") { printf "%s: unterminated string\n", file > "/dev/stderr"; failed = 1 }
            if (!failed && blockComment) { printf "%s: unterminated block comment\n", file > "/dev/stderr"; failed = 1 }
            if (!failed && regex) { printf "%s: unterminated regex\n", file > "/dev/stderr"; failed = 1 }
            if (!failed && depth > 0) { printf "%s: unclosed %s opened at line %d\n", file, stack[depth], stackLine[depth] > "/dev/stderr"; failed = 1 }
            exit failed
        }
    ' "$file" || { printf 'FAIL: %s (%s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_min_count() {
    local file="$1" needle="$2" minimum="$3" label="${4:-minimum literal occurrence count}"
    [[ -f "$file" ]] || { printf 'FAIL: %s (file not found: %s)\n' "$label" "$file" >&2; return 1; }
    local actual
    actual="$(QSW_NEEDLE="$needle" awk '
        { content = content $0 "\n" }
        END {
            needle = ENVIRON["QSW_NEEDLE"]
            if (needle == "") exit 2
            count = 0
            rest = content
            while ((position = index(rest, needle)) > 0) {
                count++
                rest = substr(rest, position + length(needle))
            }
            print count
        }
    ' "$file")" || { printf 'FAIL: %s (could not count literals)\n' "$label" >&2; return 1; }
    (( actual >= minimum )) || { printf 'FAIL: %s (expected at least %s, got %s in %s)\n' "$label" "$minimum" "$actual" "$file" >&2; return 1; }
}

# Extract the first lexical brace block introduced by a source marker. The
# scanner ignores braces inside comments and quoted/template strings. This is
# intended for balanced QML/JavaScript source-contract tests, not full parsing.
qsw_extract_brace_block() {
    local file="$1" marker="$2"
    [[ -f "$file" ]] || { printf 'FAIL: source block file not found: %s\n' "$file" >&2; return 1; }
    QSW_MARKER="$marker" awk '
        { content = content $0 "\n" }
        END {
            marker = ENVIRON["QSW_MARKER"]
            start = index(content, marker)
            if (!start) exit 2
            rest = substr(content, start)
            offset = index(rest, "{")
            if (!offset) exit 2
            open = start + offset - 1
            depth = 0; quote = ""; escaped = 0; lineComment = 0; blockComment = 0
            size = length(content)
            for (i = open; i <= size; i++) {
                c = substr(content, i, 1)
                nextc = (i < size ? substr(content, i + 1, 1) : "")
                if (lineComment) { if (c == "\n") lineComment = 0; continue }
                if (blockComment) { if (c == "*" && nextc == "/") { blockComment = 0; i++ }; continue }
                if (quote != "") {
                    if (escaped) escaped = 0
                    else if (c == "\\") escaped = 1
                    else if (c == quote) quote = ""
                    continue
                }
                if (c == "/" && nextc == "/") { lineComment = 1; i++; continue }
                if (c == "/" && nextc == "*") { blockComment = 1; i++; continue }
                if (c == "\047" || c == "\"" || c == "`") { quote = c; continue }
                if (c == "{") depth++
                else if (c == "}") {
                    depth--
                    if (depth == 0) { print substr(content, start, i - start + 1); exit 0 }
                    if (depth < 0) exit 2
                }
            }
            exit 2
        }
    ' "$file"
}

# Assert within the lexical brace block beginning at an exact source marker.
# Prefer this over a broad object-name search when identical QML object types
# are nested or repeated in a single component.
qsw_assert_marked_block_contains() {
    local file="$1" marker="$2" needle="$3" label="${4:-marked QML block contains required fragment}"
    local block
    block="$(qsw_extract_brace_block "$file" "$marker")" || { printf 'FAIL: %s (marked block not found or unterminated in %s)\n' "$label" "$file" >&2; return 1; }
    [[ "$block" == *"$needle"* ]] || { printf 'FAIL: %s (fragment missing from marked block in %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_marked_block_not_contains() {
    local file="$1" marker="$2" needle="$3" label="${4:-marked QML block excludes forbidden fragment}"
    local block
    block="$(qsw_extract_brace_block "$file" "$marker")" || { printf 'FAIL: %s (marked block not found or unterminated in %s)\n' "$label" "$file" >&2; return 1; }
    [[ "$block" != *"$needle"* ]] || { printf 'FAIL: %s (forbidden fragment found in marked block of %s)\n' "$label" "$file" >&2; return 1; }
}

qsw_assert_marked_block_count() {
    local file="$1" marker="$2" needle="$3" expected="$4" label="${5:-marked block literal count}"
    local block tmp
    block="$(qsw_extract_brace_block "$file" "$marker")" || { printf 'FAIL: %s (marked block not found or unterminated in %s)\n' "$label" "$file" >&2; return 1; }
    tmp="$(mktemp)" || return 1
    printf '%s\n' "$block" > "$tmp"
    local status=0
    qsw_assert_count "$tmp" "$needle" "$expected" "$label" || status=$?
    rm -f "$tmp"
    return "$status"
}

qsw_assert_function_contains() {
    local file="$1" name="$2" needle="$3" label="${4:-function source contract}"
    local block
    block="$(qsw_extract_brace_block "$file" "function $name(")" || { printf 'FAIL: %s (function %s not found or unterminated in %s)\n' "$label" "$name" "$file" >&2; return 1; }
    [[ "$block" == *"$needle"* ]] || { printf 'FAIL: %s (function %s missing %s)\n' "$label" "$name" "$needle" >&2; return 1; }
}

qsw_assert_function_not_contains() {
    local file="$1" name="$2" needle="$3" label="${4:-function source exclusion}"
    local block
    block="$(qsw_extract_brace_block "$file" "function $name(")" || { printf 'FAIL: %s (function %s not found or unterminated in %s)\n' "$label" "$name" "$file" >&2; return 1; }
    [[ "$block" != *"$needle"* ]] || { printf 'FAIL: %s (function %s unexpectedly contains %s)\n' "$label" "$name" "$needle" >&2; return 1; }
}

qsw_assert_function_before() {
    local file="$1" name="$2" first="$3" second="$4" label="${5:-function source ordering}"
    qsw_extract_brace_block "$file" "function $name(" | QSW_FIRST="$first" QSW_SECOND="$second" awk '
        { content = content $0 "\n" }
        END {
            a = index(content, ENVIRON["QSW_FIRST"])
            b = index(content, ENVIRON["QSW_SECOND"])
            exit (a > 0 && b > 0 && a < b) ? 0 : 1
        }
    ' || { printf 'FAIL: %s (expected %s before %s inside %s in %s)\n' "$label" "$first" "$second" "$name" "$file" >&2; return 1; }
}
