# Conservative structural walker over qml-tokenizer-tsv-v1.
# Emits SCOPE open/close events and TOKEN records annotated with curly scope.

function unescape_field(value,    i, c, nextc, out) {
    out = ""
    for (i = 1; i <= length(value); i++) {
        c = substr(value, i, 1)
        if (c == "\\" && i < length(value)) {
            nextc = substr(value, i + 1, 1)
            if (nextc == "\\") { out = out "\\"; i++ }
            else if (nextc == "t") { out = out "\t"; i++ }
            else if (nextc == "n") { out = out "\n"; i++ }
            else if (nextc == "r") { out = out "\r"; i++ }
            else out = out c
        } else out = out c
    }
    return out
}

function escape_field(value,    i, c, out) {
    out = ""
    for (i = 1; i <= length(value); i++) {
        c = substr(value, i, 1)
        if (c == "\\") out = out "\\\\"
        else if (c == "\t") out = out "\\t"
        else if (c == "\n") out = out "\\n"
        else if (c == "\r") out = out "\\r"
        else out = out c
    }
    return out
}

function token_is(idx, kind, value) {
    return idx >= 1 && tk[idx] == kind && (value == "" || tv[idx] == value)
}

function type_path_start(idx,    p) {
    p = idx
    if (!token_is(p, "IDENT", "")) return 0
    while (token_is(p - 1, "PUNCT", ".") && token_is(p - 2, "IDENT", "")) p -= 2
    return p
}

function type_path_label(first, last,    p, label) {
    label = ""
    for (p = first; p <= last; p++) label = label (p == first ? "" : "") tv[p]
    return label
}

function statement_start(idx, line,    p) {
    p = idx
    while (p > 1 && tl[p - 1] == line) {
        if (token_is(p - 1, "PUNCT", ";") || token_is(p - 1, "PUNCT", "{") ||
            token_is(p - 1, "PUNCT", "}") || token_is(p - 1, "PUNCT", ",") ||
            token_is(p - 1, "PUNCT", "[")) break
        p--
    }
    return p
}

function is_statement_boundary(idx, current_line, parent_id, candidate_col,    parent_col) {
    if (idx < 1) return 1
    if (tl[idx] < current_line) {
        parent_col = scope_col[parent_id]
        return candidate_col >= parent_col
    }
    return token_is(idx, "PUNCT", ";") || token_is(idx, "PUNCT", "}") ||
        token_is(idx, "PUNCT", "]") || token_is(idx, "PUNCT", "{")
}

function classify_open(idx,    parent_id, parent_kind, parent_col, first, type_label, before,
                       before_line, current_line, start_kind, start_label, start_type,
                       p, inline_name, behavior_name, root_candidate, boundary) {
    parent_id = (depth > 0 ? stack_id[depth] : 0)
    parent_kind = (depth > 0 ? scope_kind[parent_id] : "OUTSIDE")
    current_line = tl[idx]
    before = idx - 1
    start_kind = "JS_BLOCK"
    start_label = ""
    start_type = ""
    classified_col = 0
    function_return_type = 0

    # A QML object scope may only be nested directly in another QML scope,
    # or be the first root object in the file. JavaScript scopes are barriers.
    if (parent_kind == "QML_OBJECT" || parent_kind == "QML_GROUP" ||
        parent_kind == "QML_INLINE_COMPONENT" || parent_kind == "QML_BEHAVIOR" || parent_kind == "OUTSIDE") {
        # Behavior on <property> { ... } is a dedicated QML object form.
        first = type_path_start(idx - 1)
        if (first > 2 && token_is(first - 1, "IDENT", "on") &&
            token_is(first - 2, "IDENT", "Behavior")) {
            if (parent_kind != "OUTSIDE") {
                start_kind = "QML_BEHAVIOR"
                start_type = "Behavior"
                start_label = "Behavior on " type_path_label(first, idx - 1)
                classified_col = tc[first - 2]
            }
        }

        # Inline component: component Name: Type { ... }
        if (start_kind == "JS_BLOCK") {
            first = type_path_start(idx - 1)
            if (first > 0 && token_is(first - 1, "PUNCT", ":") &&
                token_is(first - 2, "IDENT", "") && token_is(first - 3, "IDENT", "component")) {
                if (parent_kind != "OUTSIDE") {
                    start_kind = "QML_INLINE_COMPONENT"
                    start_type = type_path_label(first, idx - 1)
                    start_label = tv[first - 2]
                    classified_col = tc[first - 3]
                }
            }
        }

        # Typed QML object instantiation, including constructors used as
        # property values and entries in QML object arrays.
        if (start_kind == "JS_BLOCK") {
            first = type_path_start(idx - 1)
            if (first > 0 && token_is(first - 1, "PUNCT", ":") &&
                token_is(first - 2, "PUNCT", ")"))
                function_return_type = 1
            if (first > 0 && !function_return_type) {
                type_label = type_path_label(first, idx - 1)
                before = first - 1
                if (parent_kind == "OUTSIDE") {
                    # QML files have imports/pragmas followed by one root object.
                    # The root starts at top-level and is not a JS expression.
                    if (depth == 0 && type_label != "" &&
                        (before == 0 || tl[before] < tl[first])) {
                        start_kind = "QML_OBJECT"
                        start_type = type_label
                        start_label = type_label
                        classified_col = tc[first]
                    }
                } else if (token_is(before, "PUNCT", ":") ||
                           token_is(before, "PUNCT", "[") ||
                           token_is(before, "PUNCT", ",") ||
                           token_is(before, "PUNCT", ";") ||
                           token_is(before, "PUNCT", "}") ||
                           is_statement_boundary(before, current_line, parent_id, tc[first]) ||
                           token_is(before, "PUNCT", "{")) {
                    classified_col = tc[statement_start(first, current_line)]
                    if (first == idx - 1 && type_label !~ /[A-Z]/ && type_label ~ /^[a-z_$]/ &&
                        !token_is(before, "PUNCT", ":") && !token_is(before, "PUNCT", "[") &&
                        !token_is(before, "PUNCT", ",")) {
                        start_kind = "QML_GROUP"
                        start_type = ""
                        start_label = type_label
                    } else {
                        start_kind = "QML_OBJECT"
                        start_type = type_label
                        start_label = type_label
                    }
                }
            }
        }

        # Group properties (e.g. anchors { ... }) have no type constructor.
        # Only accept them at a new member line in a direct QML object scope.
        if (start_kind == "JS_BLOCK" && parent_kind != "OUTSIDE" &&
            token_is(idx - 1, "IDENT", "") &&
            is_statement_boundary(idx - 2, current_line, parent_id) &&
            tl[idx - 1] == current_line && tc[idx - 1] > scope_col[parent_id]) {
            start_kind = "QML_GROUP"
            start_type = ""
            start_label = tv[idx - 1]
            classified_col = tc[statement_start(idx - 1, current_line)]
        }
    }

    # JavaScript blocks are recognized from their syntactic introducers.
    # Anything else not confidently identified as QML is a JS/unknown brace,
    # never promoted to a QML scope merely because its contents look similar.
    if (start_kind == "JS_BLOCK") {
        if (function_return_type)
            start_kind = "JS_BLOCK"
        else if (token_is(idx - 1, "PUNCT", ":") && parent_kind ~ /^QML_/ &&
            token_is(idx - 2, "IDENT", "") && tv[idx - 2] ~ /^on[A-Z]/)
            start_kind = "JS_BLOCK"
        else if (token_is(idx - 1, "OP", "=") || token_is(idx - 1, "OP", "||") ||
            token_is(idx - 1, "OP", "&&") || token_is(idx - 1, "OP", "??") ||
            token_is(idx - 1, "OP", "?") || token_is(idx - 1, "PUNCT", "(") ||
            token_is(idx - 1, "PUNCT", "[") || token_is(idx - 1, "PUNCT", ":") ||
            token_is(idx - 1, "PUNCT", ",") || token_is(idx - 1, "IDENT", "return") ||
            token_is(idx - 1, "IDENT", "throw"))
            start_kind = "JS_OBJECT"
        else if (token_is(idx - 1, "IDENT", "try") || token_is(idx - 1, "IDENT", "else") ||
                 token_is(idx - 1, "IDENT", "finally") || token_is(idx - 1, "IDENT", "do"))
            start_kind = "JS_BLOCK"
        else if (token_is(idx - 1, "OP", "=>") || token_is(idx - 1, "PUNCT", ")"))
            start_kind = "JS_BLOCK"
        else
            start_kind = "JS_UNKNOWN"
    }

    return start_kind SUBSEP start_type SUBSEP start_label SUBSEP classified_col
}

function push_scope(kind, type, label, line, col, base_col,    id, parent_id) {
    id = ++scope_count
    parent_id = (depth > 0 ? stack_id[depth] : 0)
    scope_kind[id] = kind
    scope_type[id] = type
    scope_label[id] = label
    scope_parent[id] = parent_id
    scope_line[id] = line
    scope_col[id] = (base_col > 0 ? base_col : col)
    stack_id[++depth] = id
    printf "SCOPE\tOPEN\t%d\t%d\t%s\t%s\t%s\t%d\t%d\n", id, parent_id, kind, type, label, line, col
}

function pop_scope(line, col,    id) {
    if (depth <= 0) {
        printf "%s:%d:%d: unmatched closing brace in scope stream\n", input_file, line, col > "/dev/stderr"
        failed = 1
        return
    }
    id = stack_id[depth]
    printf "SCOPE\tCLOSE\t%d\t%d\t%d\n", id, line, col
    delete stack_id[depth]
    depth--
}

function current_scope_id() { return depth > 0 ? stack_id[depth] : 0 }
function nearest_qml_scope(    d, id) {
    for (d = depth; d > 0; d--) {
        id = stack_id[d]
        if (scope_kind[id] ~ /^QML_/) return id
    }
    return 0
}

BEGIN {
    print "# qml-scope-walker-tsv-v1; scope events and token annotations; source coordinates are 1-based byte offsets"
}

{
    if ($0 ~ /^# qml-tokenizer-tsv-v1/) next
    n = split($0, f, "\t")
    if (n < 6) {
        printf "%s: malformed tokenizer record at input line %d\n", input_file, NR > "/dev/stderr"
        failed = 1
        next
    }
    tk[++count] = f[1]
    tl[count] = f[2] + 0
    tc[count] = f[3] + 0
    te_line[count] = f[4] + 0
    te_col[count] = f[5] + 0
    tv[count] = unescape_field(f[6])
}

END {
    if (failed) exit 2
    printf "# tokens=%d\n", count
    for (i = 1; i <= count; i++) {
        active_id = current_scope_id()
        active_kind = (active_id ? scope_kind[active_id] : "OUTSIDE")
        qml_id = nearest_qml_scope()
        printf "TOKEN\t%d\t%s\t%d\t%s\t%d\t%d\t%d\t%d\t%s\n", \
            active_id, active_kind, qml_id, tk[i], tl[i], tc[i], te_line[i], te_col[i], escape_field(tv[i])

        if (token_is(i, "PUNCT", "{")) {
            classification = classify_open(i)
            split(classification, parts, SUBSEP)
            push_scope(parts[1], parts[2], parts[3], tl[i], tc[i], parts[4] + 0)
            delete parts
        } else if (token_is(i, "PUNCT", "}")) {
            pop_scope(tl[i], tc[i])
        }
    }
    if (depth > 0) {
        id = stack_id[depth]
        printf "%s:%d:%d: unclosed %s scope opened at %d:%d\n", input_file, tl[count], tc[count], scope_kind[id], scope_line[id], scope_col[id] > "/dev/stderr"
        failed = 1
    }
    if (failed) exit 2
}
