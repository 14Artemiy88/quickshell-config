# Collect QML member declarations from qml-scope-walker-tsv-v1.
# Output: MEMBER, scope id/kind, member kind, name, declared type, modifiers, line, column.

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

function tok(i, kind, value) {
    return i >= 1 && i <= token_count && token_kind[i] == kind && (value == "" || token_value[i] == value)
}

function member_scope_kind(kind) {
    return kind == "QML_OBJECT" || kind == "QML_INLINE_COMPONENT" || kind == "QML_BEHAVIOR"
}

function declaration_boundary(p, candidate) {
    if (!p) return 1
    # A line break does not end a binding/expression when the previous token
    # is an operator or opener. This prevents named function expressions and
    # continued expressions from being mistaken for QML member declarations.
    if (tok(p, "PUNCT", ":") || tok(p, "PUNCT", ",") ||
        tok(p, "PUNCT", ".") || tok(p, "PUNCT", "(") ||
        tok(p, "PUNCT", "[") || tok(p, "OP", "=") ||
        tok(p, "OP", "=>") || tok(p, "OP", "?") ||
        tok(p, "OP", "??") || tok(p, "OP", "&&") ||
        tok(p, "OP", "||") || tok(p, "OP", "+") ||
        tok(p, "OP", "-") || tok(p, "OP", "*") ||
        tok(p, "OP", "/") || tok(p, "OP", "%") ||
        tok(p, "IDENT", "return") || tok(p, "IDENT", "throw")) return 0
    if (token_line[p] < token_line[candidate]) return 1
    if (tok(p, "PUNCT", ";") || tok(p, "PUNCT", "}")) return 1
    return 0
}

function is_boundary(scope, candidate,    p) {
    p = previous_before[candidate]
    return declaration_boundary(p, candidate)
}

function property_prefix(scope, candidate,    p, modifiers, count) {
    p = previous_before[candidate]
    modifiers = ""
    count = 0
    while (p && token_kind[p] == "IDENT" &&
           (token_value[p] == "readonly" || token_value[p] == "required" || token_value[p] == "default") && count < 3) {
        modifiers = (modifiers == "" ? token_value[p] : token_value[p] "," modifiers)
        count++
        p = previous_before[p]
    }
    if (declaration_boundary(p, candidate)) return modifiers
    return "\034INVALID"
}

function parse_property_type(start,    p, type_text, angle, value, consumed) {
    p = start
    type_text = ""
    if (!tok(p, "IDENT", "")) return ""
    type_text = token_value[p]
    p++
    while (tok(p, "PUNCT", ".") && tok(p + 1, "IDENT", "")) {
        type_text = type_text "." token_value[p + 1]
        p += 2
    }
    if (tok(p, "OP", "<")) {
        angle = 0
        while (p <= token_count) {
            value = token_value[p]
            if (value == "<") angle++
            else if (value == ">") angle--
            else if (value == ">>") angle -= 2
            else if (value == ">>>") angle -= 3
            type_text = type_text value
            p++
            if (angle <= 0) break
        }
        if (angle > 0) return ""
    }
    if (!tok(p, "IDENT", "")) return ""
    return type_text SUBSEP p
}

function emit_member(scope, scope_kind, kind, name, declared_type, modifiers, at,    line, col) {
    line = token_line[at]
    col = token_col[at]
    printf "MEMBER\t%s\t%d\t%s\t%s\t%s\t%s\t%s\t%d\t%d\n", \
        escape_field(input_file), scope, scope_kind, kind, escape_field(name), \
        escape_field(declared_type), escape_field(modifiers), line, col
    member_count++
}

function collect_property(i, scope, scope_kind,    modifiers, p, parsed, parts, type_text, name_idx, name) {
    modifiers = property_prefix(scope, i)
    if (modifiers ~ /^\034/) return
    p = i + 1
    if (tok(p, "IDENT", "alias")) {
        type_text = "alias"
        name_idx = p + 1
    } else {
        parsed = parse_property_type(p)
        if (parsed == "") return
        split(parsed, parts, SUBSEP)
        type_text = parts[1]
        name_idx = parts[2] + 0
    }
    if (!tok(name_idx, "IDENT", "")) return
    name = token_value[name_idx]
    # The property name must terminate before an initializer, statement end,
    # or a later source line. This avoids treating arbitrary expressions as declarations.
    p = name_idx + 1
    if (p <= token_count && token_scope[p] == scope && token_scope_kind[p] == scope_kind &&
        token_line[p] == token_line[name_idx] && !tok(p, "PUNCT", ":") &&
        !tok(p, "PUNCT", ";") && !tok(p, "PUNCT", "}")) return
    emit_member(scope, scope_kind, "PROPERTY", name, type_text, modifiers, i)
}

function collect_signal(i, scope, scope_kind,    name_idx, name) {
    if (!is_boundary(scope, i)) return
    name_idx = i + 1
    if (!tok(name_idx, "IDENT", "") || !tok(name_idx + 1, "PUNCT", "(")) return
    name = token_value[name_idx]
    emit_member(scope, scope_kind, "SIGNAL", name, "", "", i)
}

function collect_function(i, scope, scope_kind,    name_idx, p, return_type, depth) {
    if (!is_boundary(scope, i)) return
    name_idx = i + 1
    if (!tok(name_idx, "IDENT", "") || !tok(name_idx + 1, "PUNCT", "(")) return
    p = name_idx + 1
    depth = 0
    # Skip the complete parameter list; an optional QML return annotation follows it.
    while (p <= token_count) {
        if (tok(p, "PUNCT", "(")) depth++
        else if (tok(p, "PUNCT", ")")) {
            depth--
            if (depth == 0) break
        }
        p++
    }
    return_type = ""
    if (tok(p + 1, "PUNCT", ":") && tok(p + 2, "IDENT", "")) return_type = token_value[p + 2]
    if (token_value[name_idx] ~ /^on[A-Z][A-Za-z0-9_]*$/)
        emit_member(scope, scope_kind, "HANDLER", token_value[name_idx], "function", "", i)
    else
        emit_member(scope, scope_kind, "FUNCTION", token_value[name_idx], return_type, "", i)
}

function collect_handler(i, scope, scope_kind,    name) {
    if (!is_boundary(scope, i)) return
    name = token_value[i]
    if (name !~ /^on[A-Z][A-Za-z0-9_]*$/ || !tok(i + 1, "PUNCT", ":")) return
    emit_member(scope, scope_kind, "HANDLER", name, "", "", i)
}

function collect_attached_handler(i, scope, scope_kind,    prefix_index, path) {
    # Attached signal handlers are qualified QML bindings such as
    # Component.onCompleted: or Keys.onPressed: function(event) { ... }.
    # Keep the full qualified name so unrelated attached namespaces never
    # collapse into the same generic onX handler.
    if (i < 3 || !tok(i - 1, "PUNCT", ".") || !tok(i - 2, "IDENT", "")) return
    if (token_scope[i - 1] != scope || token_scope[i - 2] != scope ||
        token_scope_kind[i - 1] != scope_kind || token_scope_kind[i - 2] != scope_kind) return
    if (!tok(i + 1, "PUNCT", ":")) return
    prefix_index = i - 2
    if (!is_boundary(scope, prefix_index)) return
    path = token_value[prefix_index] "." token_value[i]
    emit_member(scope, scope_kind, "ATTACHED_HANDLER", path, "attached", "", prefix_index)
}

BEGIN {
    print "# qml-member-collector-tsv-v2; fields: MEMBER, file, scope_id, scope_kind, member_kind, name, declared_type, modifiers, line, byte_column; ATTACHED_HANDLER names are fully qualified"
}

{
    if ($0 ~ /^# qml-scope-walker-tsv-v1/ || $0 ~ /^# tokens=/) next
    n = split($0, f, "\t")
    if (n == 0) next
    if (f[1] != "TOKEN") next
    if (n < 10) {
        printf "%s: malformed scope-walker token record at input line %d\n", input_file, NR > "/dev/stderr"
        failed = 1
        next
    }
    scope = f[2] + 0
    scope_kind = f[3]
    token_count++
    token_scope[token_count] = scope
    token_scope_kind[token_count] = scope_kind
    token_kind[token_count] = f[5]
    token_line[token_count] = f[6] + 0
    token_col[token_count] = f[7] + 0
    token_end_line[token_count] = f[8] + 0
    token_end_col[token_count] = f[9] + 0
    token_value[token_count] = unescape_field(f[10])
    previous_before[token_count] = previous_in_scope[scope]
    previous_in_scope[scope] = token_count
}

END {
    if (failed) exit 2
    # Process tokens in source order. Scope annotation makes JS bodies and object literals
    # transparent to collection: only direct tokens of QML member scopes are considered.
    for (i = 1; i <= token_count; i++) {
        scope = token_scope[i]
        scope_kind = token_scope_kind[i]
        if (!member_scope_kind(scope_kind)) continue
        if (token_kind[i] != "IDENT") continue
        if (token_value[i] == "property") collect_property(i, scope, scope_kind)
        else if (token_value[i] == "signal") collect_signal(i, scope, scope_kind)
        else if (token_value[i] == "function") collect_function(i, scope, scope_kind)
        else if (token_value[i] ~ /^on[A-Z][A-Za-z0-9_]*$/) {
            if (tok(i - 1, "PUNCT", ".")) collect_attached_handler(i, scope, scope_kind)
            else collect_handler(i, scope, scope_kind)
        }
    }
    printf "# members=%d\n", member_count
}
