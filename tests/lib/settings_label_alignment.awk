# Lexical QML source audit for Settings-section label geometry.
# Tracks brace nesting while ignoring strings and comments. This intentionally
# mirrors the legacy source-only contract; it is not a full QML parser.

function trailing_identifier(prefix,    value) {
    if (!match(prefix, /[A-Za-z_][A-Za-z0-9_]*[[:space:]]*$/)) return ""
    value = substr(prefix, RSTART, RLENGTH)
    sub(/[[:space:]]*$/, "", value)
    return value
}

function report_violation(message) {
    violations++
    printf "%s\n", message > "/dev/stderr"
}

function process_row(row_id, block,    i,label,font_expr,font_size,height_value,line_no,exclude) {
    if (!match(block, /(^|[^[:alnum:]_])(SettingsTextField|SettingsInputField|SettingsNumberField|SettingsColorField|SettingsComboBox|SettingsCheckBox|TextField|ComboBox|SpinBox|CheckBox)[[:space:]]*\{/)) return
    for (i = 1; i <= row_text_count[row_id]; i++) {
        label = row_text[row_id SUBSEP i]
        if (!match(label, /(^|[^[:alnum:]_])width[[:space:]]*:/)) continue
        if (!match(label, /font[.]pixelSize[[:space:]]*:[[:space:]]*Config[.]settingsUiSize[[:space:]]*[(][[:space:]]*[0-9]+[[:space:]]*[)]/)) continue
        font_expr = substr(label, RSTART, RLENGTH)
        sub(/^.*[(][[:space:]]*/, "", font_expr)
        sub(/[[:space:]]*[)].*$/, "", font_expr)
        font_size = font_expr + 0
        if (font_size > 12) continue
        exclude = index(label, "root.currentPageTitle") || index(label, "modelData.title") || \
                  index(label, "profileSavedMark") || index(label, "Сбросить все настройки") || \
                  index(label, "Модули и их расположение")
        if (exclude) continue
        checked_total++
        line_no = row_text_line[row_id SUBSEP i]
        if (!match(label, /(^|[^[:alnum:]_])height[[:space:]]*:[^;\n]*/)) {
            report_violation(file_name ":" line_no ": expected label height: 30")
            continue
        }
        height_value = substr(label, RSTART, RLENGTH)
        sub(/^.*:[[:space:]]*/, "", height_value)
        sub(/[[:space:]]*$/, "", height_value)
        if (height_value != "30") report_violation(file_name ":" line_no ": expected label height: 30 (got " height_value ")")
    }
}

function process_settings_row(block, line_no,    has_label,has_height,has_label_height) {
    has_label = match(block, /(^|\n)[[:space:]]*label[[:space:]]*:[[:space:]]*\"/) > 0
    if (!has_label) return
    checked_total++
    has_height = match(block, /(^|[^[:alnum:]_])height[[:space:]]*:[[:space:]]*30([[:space:]]*[;\n])/) > 0
    has_label_height = match(block, /(^|\n)[[:space:]]*labelHeight[[:space:]]*:[[:space:]]*30([^0-9]|$)/) > 0
    if (!has_height && !has_label_height && !row_primitive_default)
        report_violation(file_name ":" line_no ": SettingsRow must retain a centered 30px label box")
}

function process_file(src,    i,n,c,nextc,state,escaped,depth,line_no,typ,prefix,word_start,
                               row_id,parent_row,block,stack_type,stack_start,stack_line,
                               stack_row,text_parent,d,k) {
    if (src == "") return
    delete stack_type; delete stack_start; delete stack_line; delete stack_row; delete stack_text_parent
    delete nearest_row; delete row_depth; delete row_text_count; delete row_text; delete row_text_line
    next_row_id = 0
    depth = 0; line_no = 1; state = "normal"; escaped = 0; n = length(src)
    for (i = 1; i <= n; i++) {
        c = substr(src, i, 1)
        nextc = (i < n ? substr(src, i + 1, 1) : "")
        if (state == "line-comment") {
            if (c == "\n") { state = "normal"; line_no++ }
            continue
        }
        if (state == "block-comment") {
            if (c == "*" && nextc == "/") { state = "normal"; i++ }
            else if (c == "\n") line_no++
            continue
        }
        if (state == "quote") {
            if (escaped) escaped = 0
            else if (c == "\\") escaped = 1
            else if (c == quote_char) state = "normal"
            if (c == "\n") line_no++
            continue
        }
        if (c == "/" && nextc == "/") { state = "line-comment"; i++; continue }
        if (c == "/" && nextc == "*") { state = "block-comment"; i++; continue }
        if (c == "\047" || c == "\"" || c == "`") { state = "quote"; quote_char = c; continue }
        if (c == "\n") { line_no++; continue }
        if (c == "{") {
            prefix = substr(src, 1, i - 1)
            typ = trailing_identifier(prefix)
            depth++
            stack_type[depth] = typ
            stack_line[depth] = line_no
            stack_start[depth] = i
            parent_row = nearest_row[depth - 1]
            stack_row[depth] = parent_row
            stack_text_parent[depth] = 0
            if (typ == "Row") {
                next_row_id++
                stack_row[depth] = next_row_id
                row_depth[next_row_id] = depth
                row_line[next_row_id] = line_no
                row_start[next_row_id] = i
                row_text_count[next_row_id] = 0
            } else if (typ == "Text" && parent_row > 0 && row_depth[parent_row] == depth - 1) {
                stack_text_parent[depth] = parent_row
                stack_start[depth] = i
            } else if (typ == "SettingsRow") {
                settings_row_start[depth] = i
            }
            nearest_row[depth] = (typ == "Row" ? stack_row[depth] : parent_row)
            continue
        }
        if (c == "}") {
            if (depth <= 0) continue
            typ = stack_type[depth]
            if (typ == "Text" && stack_text_parent[depth] > 0) {
                row_id = stack_text_parent[depth]
                k = ++row_text_count[row_id]
                row_text[row_id SUBSEP k] = substr(src, stack_start[depth], i - stack_start[depth] + 1)
                row_text_line[row_id SUBSEP k] = stack_line[depth]
            } else if (typ == "Row") {
                row_id = stack_row[depth]
                block = substr(src, row_start[row_id], i - row_start[row_id] + 1)
                process_row(row_id, block)
            } else if (typ == "SettingsRow") {
                block = substr(src, stack_start[depth], i - stack_start[depth] + 1)
                process_settings_row(block, stack_line[depth])
            }
            delete nearest_row[depth]
            delete stack_type[depth]; delete stack_start[depth]; delete stack_line[depth]
            delete stack_row[depth]; delete stack_text_parent[depth]
            depth--
        }
    }
    if (depth != 0) report_violation(file_name ": unbalanced object braces in settings label scan")
}

FNR == 1 {
    if (NR > 1) process_file(source_text)
    source_text = ""
    file_name = FILENAME
}
{ source_text = source_text $0 "\n" }
END {
    process_file(source_text)
    if (checked_total < 190) report_violation("Audit covered too few setting labels: " checked_total)
    if (violations) exit 1
    printf "settings input-label vertical alignment: OK (%d labels, shared 30px label boxes)\n", checked_total
}
