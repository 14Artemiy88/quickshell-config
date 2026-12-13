                function split_record(line, field,    i, c, nextc, n) {
                    field[1] = field[2] = field[3] = ""
                    n = 1
                    for (i = 1; i <= length(line); i++) {
                        c = substr(line, i, 1)
                        if (c == "\\" && i < length(line)) {
                            nextc = substr(line, i + 1, 1)
                            if (nextc == ":" || nextc == "\\") {
                                field[n] = field[n] nextc
                                i++
                            } else {
                                field[n] = field[n] c
                            }
                        } else if (c == ":" && n < 3) {
                            n++
                        } else {
                            field[n] = field[n] c
                        }
                    }
                    return n
                }
                function json_quote(value, result,    i, c) {
                    result = "\""
                    for (i = 1; i <= length(value); i++) {
                        c = substr(value, i, 1)
                        if (c == "\\") result = result "\\\\"
                        else if (c == "\"") result = result "\\\""
                        else if (c == "\b") result = result "\\b"
                        else if (c == "\f") result = result "\\f"
                        else if (c == "\n") result = result "\\n"
                        else if (c == "\r") result = result "\\r"
                        else if (c == "\t") result = result "\\t"
                        else if (c in control_escape) result = result control_escape[c]
                        else result = result c
                    }
                    return result "\""
                }
                function emit_connection(name, conn_type, device,    icon, status) {
                    if (name == "" || conn_type == "") return 0
                    if (conn_type == "tun" || conn_type == "bridge" || conn_type == "loopback") return 0
                    icon = ""
                    if (conn_type == "vpn") icon = "󰒘"
                    else if (conn_type == "802-3-ethernet") icon = "󰈀"
                    else if (conn_type == "wifi") icon = "󰖩"
                    else if (conn_type == "802-11-wireless") icon = ""
                    else if (conn_type == "bluetooth") icon = ""
                    else if (conn_type == "wireguard") icon = "󰠥"
                    if (device == "--") device = ""
                    status = (device != "" ? "on" : "off")
                    if (count++) printf ","
                    printf "{\"name\":%s,\"type\":%s,\"kind\":%s,\"status\":%s,\"device\":%s}", \
                        json_quote(name), json_quote(icon), json_quote(conn_type), json_quote(status), json_quote(device)
                    return 1
                }
                BEGIN {
                    for (i = 1; i < 32; i++) {
                        c = sprintf("%c", i)
                        if (!(c in control_escape)) control_escape[c] = sprintf("\\u%04x", i)
                    }
                    control_escape["\b"] = "\\b"
                    control_escape["\f"] = "\\f"
                    control_escape["\n"] = "\\n"
                    control_escape["\r"] = "\\r"
                    control_escape["\t"] = "\\t"
                    printf "["
                }
                {
                    delete fields
                    if (split_record($0, fields) == 3)
                        emit_connection(fields[1], fields[2], fields[3])
                }
                END {
                    printf "]\n%d", count
                }
