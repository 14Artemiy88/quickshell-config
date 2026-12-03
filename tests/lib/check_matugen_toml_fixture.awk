BEGIN {
    section = ""
    wallpaper = 0
    command = 0
    set_false = 0
    templates = 0
    template_members = 0
}
{
    line = $0
    sub(/^[[:space:]]+/, "", line)
    sub(/[[:space:]]+$/, "", line)
}
/^\[config\.wallpaper\]$/ { section = "wallpaper"; wallpaper++; next }
/^\[templates\]$/ { section = "templates"; templates++; next }
/^\[/ { section = "other"; next }
section == "wallpaper" && line == "command = \"true\"" { command++ }
section == "wallpaper" && line == "set = false" { set_false++ }
section == "templates" && line ~ /=/ { template_members++ }
END {
    if (wallpaper == 1 && command == 1 && set_false == 1 && templates == 1 && template_members == 0)
        exit 0
    print "invalid generated TOML fixture" > "/dev/stderr"
    exit 1
}
