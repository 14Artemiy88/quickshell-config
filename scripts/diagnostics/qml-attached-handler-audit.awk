# Independently audit qualified attached-property handler bindings. The main
# member collector also emits these; this tool remains a separate coverage oracle.
# Output records retain the full attached-property path (e.g. Component.onCompleted).

function unescape_field(value,    i, c, n, out) {
    out = ""
    for (i = 1; i <= length(value); i++) {
        c = substr(value, i, 1)
        if (c == "\\" && i < length(value)) {
            n = substr(value, i + 1, 1)
            if (n == "\\") { out = out "\\"; i++ }
            else if (n == "t") { out = out "\t"; i++ }
            else if (n == "n") { out = out "\n"; i++ }
            else if (n == "r") { out = out "\r"; i++ }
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

{
    if ($0 ~ /^# qml-scope-walker-tsv-v1/ || $0 ~ /^# tokens=/) next
    n = split($0, f, "\t")
    if (f[1] == "SCOPE") next
    if (n < 10 || f[1] != "TOKEN") {
        printf "%s: malformed scope-walker token record at input line %d\n", input_file, NR > "/dev/stderr"
        failed = 1
        next
    }
    count++
    scope[count] = f[2] + 0
    scope_kind[count] = f[3]
    token_kind[count] = f[5]
    line[count] = f[6] + 0
    column[count] = f[7] + 0
    value[count] = unescape_field(f[10])
}

END {
    if (failed) exit 2
    for (i = 3; i < count; i++) {
        if (token_kind[i] != "IDENT" || value[i] !~ /^on[A-Z][A-Za-z0-9_]*$/) continue
        if (scope_kind[i] != "QML_OBJECT" && scope_kind[i] != "QML_INLINE_COMPONENT" && scope_kind[i] != "QML_BEHAVIOR") continue
        if (scope[i - 2] != scope[i] || scope[i - 1] != scope[i] || scope[i + 1] != scope[i]) continue
        if (scope_kind[i - 2] != scope_kind[i] || scope_kind[i - 1] != scope_kind[i] || scope_kind[i + 1] != scope_kind[i]) continue
        if (token_kind[i - 2] != "IDENT" || token_kind[i - 1] != "PUNCT" || value[i - 1] != ".") continue
        if (token_kind[i + 1] != "PUNCT" || value[i + 1] != ":") continue
        path = value[i - 2] "." value[i]
        printf "ATTACHED_HANDLER\t%s\t%d\t%s\t%s\t%s\t%d\t%d\n", \
            escape_field(input_file), scope[i], scope_kind[i], escape_field(path), \
            escape_field(value[i]), line[i], column[i]
        found++
    }
    printf "# attached_handlers=%d\n", found
}
