#!/usr/bin/env bash
set -euo pipefail

app_id=${1:-}
launcher_url=${2:-}
task_title=${3:-}
[[ -n "$app_id" ]] || exit 2

command -v dbus-send >/dev/null 2>&1 || {
    printf '%s\n' 'Bar: dbus-send is required for the KWin activation fallback' >&2
    exit 127
}
command -v jq >/dev/null 2>&1 || {
    printf '%s\n' 'Bar: jq is required for the KWin activation fallback' >&2
    exit 127
}

runtime_dir=${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}
[[ -d "$runtime_dir" && -w "$runtime_dir" ]] || runtime_dir=/tmp
script_file=$(mktemp "${runtime_dir%/}/qsw-bar-activate-XXXXXX.js")
plugin_name="quickshell-bar-activate-$$"
loaded=false

cleanup() {
    if [[ "$loaded" == true ]]; then
        dbus-send --session --dest=org.kde.KWin --type=method_call \
            /Scripting org.kde.kwin.Scripting.unloadScript "string:$plugin_name" \
            >/dev/null 2>&1 || true
    fi
    rm -f -- "$script_file"
}
trap cleanup EXIT

request_json=$(jq -cn --arg appId "$app_id" --arg launcherUrl "$launcher_url" \
    --arg taskTitle "$task_title" '{appId: $appId, launcherUrl: $launcherUrl, taskTitle: $taskTitle}')

cat > "$script_file" <<KWIN_PAYLOAD
(function () {
    var request = $request_json;

    // AppId is already the KService storage ID. Preserve a meaningful
    // trailing ".desktop" there; strip it only from desktop-file paths.
    function canonicalIdentity(value) {
        var result = String(value || "").trim().toLowerCase();
        if (result.indexOf("applications:") === 0)
            result = result.slice("applications:".length);
        var query = result.indexOf("?");
        if (query >= 0) result = result.slice(0, query);
        var hash = result.indexOf("#");
        if (hash >= 0) result = result.slice(0, hash);
        var slash = result.lastIndexOf("/");
        if (slash >= 0) result = result.slice(slash + 1);
        try { result = decodeURIComponent(result); } catch (error) {}
        return result;
    }

    function canonicalDesktopFile(value) {
        var result = String(value || "").trim().toLowerCase();
        var fromApplicationsUrl = result.indexOf("applications:") === 0;
        if (fromApplicationsUrl)
            result = result.slice("applications:".length);
        var query = result.indexOf("?");
        if (query >= 0) result = result.slice(0, query);
        var hash = result.indexOf("#");
        if (hash >= 0) result = result.slice(0, hash);
        var hasPath = result.indexOf("/") >= 0;
        if (hasPath) result = result.slice(result.lastIndexOf("/") + 1);
        try { result = decodeURIComponent(result); } catch (error) {}
        // A path or applications: URL includes the filename extension. A
        // pathless KWin desktopFileName is already the basename without it;
        // preserve a legitimate application ID such as org.telegram.desktop.
        if ((fromApplicationsUrl || hasPath) && result.slice(-8) === ".desktop")
            result = result.slice(0, -8);
        return result;
    }

    var wantedId = canonicalIdentity(request.appId);
    var wantedLauncher = canonicalDesktopFile(request.launcherUrl);
    var wantedTitle = String(request.taskTitle || "").trim().toLowerCase();
    var shortIdSource = wantedId.slice(-8) === ".desktop" ? wantedId.slice(0, -8) : wantedId;
    var shortId = shortIdSource.indexOf(".") >= 0
        ? shortIdSource.slice(shortIdSource.lastIndexOf(".") + 1) : shortIdSource;

    var windows = workspace.stackingOrder || [];
    var matches = [];
    var bestScore = 0;

    function scoreWindow(window) {
        var identityScore = 0;
        var titleScore = 0;
        var current = window;
        var visited = [];
        while (current && visited.indexOf(current) < 0) {
            visited.push(current);
            var desktopId = canonicalDesktopFile(current.desktopFileName);
            var resourceClass = canonicalIdentity(current.resourceClass);
            var resourceName = canonicalIdentity(current.resourceName);
            var caption = String(current.caption || "").trim().toLowerCase();

            if (desktopId && (desktopId === wantedId || (wantedLauncher && desktopId === wantedLauncher)))
                identityScore = Math.max(identityScore, 4);
            if (resourceClass && (resourceClass === wantedId || (wantedLauncher && resourceClass === wantedLauncher)))
                identityScore = Math.max(identityScore, 3);
            if (resourceName && (resourceName === wantedId || (wantedLauncher && resourceName === wantedLauncher)))
                identityScore = Math.max(identityScore, 3);
            if (shortId && (resourceClass === shortId || resourceName === shortId))
                identityScore = Math.max(identityScore, 2);

            // Titles only disambiguate windows after app identity is confirmed;
            // a matching caption alone must never activate another application.
            if (wantedTitle && caption === wantedTitle) titleScore = Math.max(titleScore, 2);
            else if (wantedTitle && caption.indexOf(wantedTitle) === 0) titleScore = Math.max(titleScore, 1);
            current = current.transientFor;
        }
        return identityScore > 0 ? identityScore + titleScore * 10 : 0;
    }

    for (var i = 0; i < windows.length; ++i) {
        var window = windows[i];
        if (!window || window.deleted || window.specialWindow) continue;
        var score = scoreWindow(window);
        if (score > bestScore) {
            bestScore = score;
            matches = [window];
        } else if (score > 0 && score === bestScore) {
            matches.push(window);
        }
    }

    if (matches.length === 0) {
        print("Quickshell Bar: KWin found no existing window for " + request.appId);
        return;
    }

    var selected = null;
    for (var ai = 0; ai < matches.length; ++ai) {
        if (matches[ai].active) {
            selected = matches[ai];
            break;
        }
    }
    if (!selected) {
        for (var ri = matches.length - 1; ri >= 0; --ri) {
            if (!matches[ri].minimized) {
                selected = matches[ri];
                break;
            }
        }
    }
    if (!selected) selected = matches[matches.length - 1];
    if (selected.minimized) selected.minimized = false;
    workspace.activeWindow = selected;
})();
KWIN_PAYLOAD

load_reply=$(dbus-send --session --dest=org.kde.KWin --type=method_call --print-reply=literal \
    /Scripting org.kde.kwin.Scripting.loadScript \
    "string:$script_file" "string:$plugin_name")
script_id=$(awk 'NF { value=$NF } END { print value }' <<<"$load_reply")
[[ "$script_id" =~ ^[0-9]+$ ]] || {
    printf 'Bar: KWin did not return a valid activation script ID: %s\n' "$load_reply" >&2
    exit 1
}
loaded=true

dbus-send --session --dest=org.kde.KWin --type=method_call \
    "/Scripting/Script${script_id}" org.kde.kwin.Script.run >/dev/null
