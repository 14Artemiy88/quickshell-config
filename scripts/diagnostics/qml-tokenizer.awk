# Lightweight lexical tokenizer for QML/embedded JavaScript source.
# Output: kind, start line, start byte-column, end line, end byte-column, raw lexeme.
# End coordinates are exclusive. Comments and whitespace are omitted.

function fail_at(at, message,    i, line, column, c) {
    line = 1
    column = 1
    for (i = 1; i < at && i <= source_length; i++) {
        c = substr(source, i, 1)
        if (c == "\n") { line++; column = 1 }
        else column++
    }
    printf "%s:%d:%d: %s\n", input_file, line, column, message > "/dev/stderr"
    failed = 1
}

function advance_to(target,    c) {
    while (position < target) {
        c = substr(source, position, 1)
        if (c == "\n") { current_line++; current_column = 1 }
        else current_column++
        position++
    }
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

function emit_token(kind, target,    start_line, start_column, end_line, end_column, raw) {
    start_line = current_line
    start_column = current_column
    raw = substr(source, position, target - position)
    advance_to(target)
    end_line = current_line
    end_column = current_column
    printf "%s\t%d\t%d\t%d\t%d\t%s\n", kind, start_line, start_column, end_line, end_column, escape_field(raw)
    last_kind = kind
    last_value = raw
    regex_allowed = regex_can_follow(kind, raw)
}

function regex_can_follow(kind, value) {
    if (kind == "IDENT") {
        return value ~ /^(return|throw|case|delete|void|typeof|new|in|instanceof|of|yield|await|else|do)$/
    }
    if (kind == "OP") {
        if (value == "/") return 1
        return value ~ /^(=|==|===|!=|!==|!|\?|:|=>|&&|\|\||\?\?|\+|-|\*|%|&|\||\^|~|<|>|<=|>=|<<|>>|>>>|\+=|-=|\*=|\/=|%=|&=|\|=|\^=)$/
    }
    if (kind == "PUNCT") return value ~ /^(\(|\[|\{|,|;|:)$/
    return 0
}

function is_identifier_start(c) { return c ~ /^[A-Za-z_$]$/ }
function is_identifier_part(c)  { return c ~ /^[A-Za-z0-9_$]$/ }
function is_digit(c)             { return c ~ /^[0-9]$/ }

function scan_number(start,    p, c, has_fraction, has_exponent, exp_pos, digits) {
    p = start
    has_fraction = 0
    has_exponent = 0
    if (substr(source, p, 2) ~ /^0[xX]$/) {
        p += 2
        while (p <= source_length && substr(source, p, 1) ~ /^[0-9A-Fa-f_]$/) p++
        if (substr(source, p, 1) == "n") p++
        return p
    }
    if (substr(source, p, 2) ~ /^0[bB]$/) {
        p += 2
        while (p <= source_length && substr(source, p, 1) ~ /^[01_]$/) p++
        if (substr(source, p, 1) == "n") p++
        return p
    }
    if (substr(source, p, 2) ~ /^0[oO]$/) {
        p += 2
        while (p <= source_length && substr(source, p, 1) ~ /^[0-7_]$/) p++
        if (substr(source, p, 1) == "n") p++
        return p
    }
    if (substr(source, p, 1) == ".") {
        has_fraction = 1
        p++
        while (p <= source_length && substr(source, p, 1) ~ /^[0-9_]$/) p++
    } else {
        while (p <= source_length && substr(source, p, 1) ~ /^[0-9_]$/) p++
        if (substr(source, p, 1) == "." && substr(source, p + 1, 1) != ".") {
            has_fraction = 1
            p++
            while (p <= source_length && substr(source, p, 1) ~ /^[0-9_]$/) p++
        }
    }
    c = substr(source, p, 1)
    if (c == "e" || c == "E") {
        exp_pos = p + 1
        c = substr(source, exp_pos, 1)
        if (c == "+" || c == "-") exp_pos++
        digits = exp_pos
        while (exp_pos <= source_length && substr(source, exp_pos, 1) ~ /^[0-9_]$/) exp_pos++
        if (exp_pos > digits) { p = exp_pos; has_exponent = 1 }
    }
    if (!has_fraction && !has_exponent && substr(source, p, 1) == "n") p++
    return p
}

function skip_quoted(start, quote,    p, c, nextc) {
    p = start + 1
    while (p <= source_length) {
        c = substr(source, p, 1)
        if (c == "\\") {
            if (p == source_length) { fail_at(p, "unterminated escape in string"); return 0 }
            nextc = substr(source, p + 1, 1)
            if (nextc == "\n") p += 2
            else if (nextc == "\r" && substr(source, p + 2, 1) == "\n") p += 3
            else if (nextc == "\r") p += 2
            else p += 2
            continue
        }
        if (c == quote) return p + 1
        if (c == "\n" || c == "\r") { fail_at(p, "unescaped line break in quoted string"); return 0 }
        p++
    }
    fail_at(start, "unterminated quoted string")
    return 0
}

function skip_line_comment(start,    p, c) {
    p = start + 2
    while (p <= source_length) {
        c = substr(source, p, 1)
        if (c == "\n") break
        p++
    }
    return p
}

function skip_block_comment(start,    p) {
    p = start + 2
    while (p < source_length) {
        if (substr(source, p, 2) == "*/") return p + 2
        p++
    }
    fail_at(start, "unterminated block comment")
    return 0
}

function skip_regex(start,    p, c, escaped, in_class) {
    p = start + 1
    escaped = 0
    in_class = 0
    while (p <= source_length) {
        c = substr(source, p, 1)
        if (c == "\n" || c == "\r") { fail_at(p, "line break in regular-expression literal"); return 0 }
        if (escaped) { escaped = 0; p++; continue }
        if (c == "\\") { escaped = 1; p++; continue }
        if (c == "[") { in_class = 1; p++; continue }
        if (c == "]" && in_class) { in_class = 0; p++; continue }
        if (c == "/" && !in_class) {
            p++
            while (p <= source_length && substr(source, p, 1) ~ /^[A-Za-z]$/) p++
            return p
        }
        p++
    }
    fail_at(start, "unterminated regular-expression literal")
    return 0
}

function skip_template_expression(start,    p, depth, c, nextc, quote_end, regex_ok, prev_kind, prev_value, token_end) {
    p = start
    depth = 1
    regex_ok = 1
    prev_kind = ""
    prev_value = ""
    while (p <= source_length) {
        c = substr(source, p, 1)
        nextc = (p < source_length ? substr(source, p + 1, 1) : "")
        if (c ~ /^[ \t\r\n\f]$/) { p++; continue }
        if (c == "/" && nextc == "/") { p = skip_line_comment(p); continue }
        if (c == "/" && nextc == "*") {
            token_end = skip_block_comment(p)
            if (!token_end) return 0
            p = token_end
            continue
        }
        if (c == "'" || c == "\"") {
            token_end = skip_quoted(p, c)
            if (!token_end) return 0
            p = token_end; prev_kind = "STRING"; prev_value = ""; regex_ok = 0
            continue
        }
        if (c == "`") {
            token_end = skip_template(p)
            if (!token_end) return 0
            p = token_end; prev_kind = "TEMPLATE"; prev_value = ""; regex_ok = 0
            continue
        }
        if (c == "/" && regex_ok && nextc != "=" && nextc != "" ) {
            token_end = skip_regex(p)
            if (!token_end) return 0
            p = token_end; prev_kind = "REGEX"; prev_value = ""; regex_ok = 0
            continue
        }
        if (c == "{") { depth++; p++; prev_kind = "PUNCT"; prev_value = "{"; regex_ok = 1; continue }
        if (c == "}") {
            depth--; p++
            if (depth == 0) return p
            prev_kind = "PUNCT"; prev_value = "}"; regex_ok = 0
            continue
        }
        if (is_identifier_start(c)) {
            token_end = p + 1
            while (token_end <= source_length && is_identifier_part(substr(source, token_end, 1))) token_end++
            prev_value = substr(source, p, token_end - p)
            prev_kind = "IDENT"
            regex_ok = regex_can_follow(prev_kind, prev_value)
            p = token_end
            continue
        }
        if (is_digit(c) || (c == "." && is_digit(nextc))) {
            token_end = scan_number(p)
            prev_kind = "NUMBER"; prev_value = ""; regex_ok = 0; p = token_end
            continue
        }
        if (c == "(" || c == "[" || c == "," || c == ";" || c == ":") {
            prev_kind = "PUNCT"; prev_value = c; regex_ok = 1; p++; continue
        }
        if (c == ")" || c == "]") { prev_kind = "PUNCT"; prev_value = c; regex_ok = 0; p++; continue }
        if (c == "/") { prev_kind = "OP"; prev_value = "/"; regex_ok = 1; p++; continue }
        prev_kind = "OP"; prev_value = c
        regex_ok = regex_can_follow(prev_kind, prev_value)
        p++
    }
    fail_at(start, "unterminated template interpolation")
    return 0
}

function skip_template(start,    p, c, nextc, token_end) {
    p = start + 1
    while (p <= source_length) {
        c = substr(source, p, 1)
        nextc = (p < source_length ? substr(source, p + 1, 1) : "")
        if (c == "\\") {
            if (p == source_length) { fail_at(p, "unterminated escape in template literal"); return 0 }
            if (nextc == "\r" && substr(source, p + 2, 1) == "\n") p += 3
            else p += 2
            continue
        }
        if (c == "`") return p + 1
        if (c == "$" && nextc == "{") {
            token_end = skip_template_expression(p + 2)
            if (!token_end) return 0
            p = token_end
            continue
        }
        p++
    }
    fail_at(start, "unterminated template literal")
    return 0
}

BEGIN {
    if (input_file == "") { print "qml-tokenizer: input file is required" > "/dev/stderr"; exit 2 }
    while ((read_status = getline chunk < input_file) > 0) source = source chunk "\n"
    close(input_file)
    if (read_status < 0) { printf "qml-tokenizer: could not read %s\n", input_file > "/dev/stderr"; exit 2 }
    source_length = length(source)
    position = 1
    current_line = 1
    current_column = 1
    regex_allowed = 1

    print "# qml-tokenizer-tsv-v1; columns are 1-based byte offsets; end positions are exclusive"

    while (position <= source_length && !failed) {
        c = substr(source, position, 1)
        nextc = (position < source_length ? substr(source, position + 1, 1) : "")

        if (c ~ /^[ \t\r\n\f]$/) { advance_to(position + 1); continue }
        if (c == "/" && nextc == "/") { advance_to(skip_line_comment(position)); continue }
        if (c == "/" && nextc == "*") {
            token_end = skip_block_comment(position)
            if (!token_end) break
            advance_to(token_end)
            continue
        }
        if (c == "'" || c == "\"") {
            token_end = skip_quoted(position, c)
            if (!token_end) break
            emit_token("STRING", token_end)
            continue
        }
        if (c == "`") {
            token_end = skip_template(position)
            if (!token_end) break
            emit_token("TEMPLATE", token_end)
            continue
        }
        if (c == "/" && regex_allowed && nextc != "=" && nextc != "") {
            token_end = skip_regex(position)
            if (!token_end) break
            emit_token("REGEX", token_end)
            continue
        }
        if (is_identifier_start(c)) {
            token_end = position + 1
            while (token_end <= source_length && is_identifier_part(substr(source, token_end, 1))) token_end++
            emit_token("IDENT", token_end)
            continue
        }
        if (is_digit(c) || (c == "." && is_digit(nextc))) {
            token_end = scan_number(position)
            emit_token("NUMBER", token_end)
            continue
        }

        token_end = position + 1
        if (substr(source, position, 4) == ">>>=") token_end = position + 4
        else if (substr(source, position, 3) ~ /^(===|!==|>>>|<<=|>>=|\*\*=|\.\.\.)$/) token_end = position + 3
        else if (substr(source, position, 2) ~ /^(=>|==|!=|<=|>=|\+\+|--|&&|\|\||\?\?|\?\.|\+=|-=|\*=|\/=|%=|&=|\|=|\^=|<<|>>|\*\*)$/) token_end = position + 2
        if (c == "{" || c == "}" || c == "[" || c == "]" || c == "(" || c == ")" || c == ";" || c == "," || c == "." || c == "@" || c == ":") emit_token("PUNCT", token_end)
        else emit_token("OP", token_end)
    }
    if (failed) exit 2
}
