# Group QML member declarations by (file, QML object scope ID, member name).
# This emits candidates only; semantic validity is deliberately not inferred.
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

BEGIN {
    FS = "\t"
    OFS = "\t"
}

$1 == "MEMBER" {
    if (NF < 10) {
        printf "qml-duplicate-scan: malformed member record at input line %d\n", NR > "/dev/stderr"
        failed = 1
        next
    }
    file = unescape_field($2)
    scope = $3 + 0
    scope_kind = $4
    member_kind = $5
    name = unescape_field($6)
    key = file SUBSEP scope SUBSEP name
    n = ++group_count[key]
    row_file[key, n] = file
    row_scope[key, n] = scope
    row_scope_kind[key, n] = scope_kind
    row_name[key, n] = name
    row_member_kind[key, n] = member_kind
    row_type[key, n] = $7
    row_modifiers[key, n] = $8
    row_line[key, n] = $9 + 0
    row_col[key, n] = $10 + 0
}

END {
    if (failed) exit 2
    for (key in group_count) {
        if (group_count[key] < 2) continue
        for (i = 1; i <= group_count[key]; i++) {
            printf "CANDIDATE\t%s\t%d\t%s\t%s\t%d\t%s\t%s\t%s\t%d\t%d\n", \
                row_file[key, i], row_scope[key, i], row_scope_kind[key, i], \
                row_name[key, i], group_count[key], row_member_kind[key, i], \
                row_type[key, i], row_modifiers[key, i], row_line[key, i], row_col[key, i]
        }
    }
}
