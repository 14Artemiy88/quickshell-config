#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/mopidy/library.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"
export MOPIDY_DROP_STATE="$TMP/state.json"
export MOPIDY_DROP_LOG="$TMP/calls.log"

cat > "$TMP/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
payload=""
while (($#)); do
    case "$1" in
        -d) payload="${2:-}"; shift 2 ;;
        *) shift ;;
    esac
done
method="$(jq -r '.method // empty' <<< "$payload")"
params="$(jq -c '.params // {}' <<< "$payload")"
printf '%s\t%s\n' "$method" "$params" >> "$MOPIDY_DROP_LOG"
state="$(cat "$MOPIDY_DROP_STATE")"
response='{}'
case "$method" in
    core.library.browse)
        uri="$(jq -r '.uri // empty' <<< "$params")"
        case "$uri" in
            file:///music/Folder)
                response='{"jsonrpc":"2.0","id":1,"result":[{"type":"track","uri":"file:///music/Folder/one%20song.flac"},{"type":"directory","uri":"file:///music/Folder/Sub"},{"type":"directory","uri":"file:///music/Folder/Broken"}]}' ;;
            file:///music/Folder/Broken)
                response='{"jsonrpc":"2.0","id":1,"error":{"message":"directory scan failed"}}' ;;
            file:///music/Folder/Sub)
                response='{"jsonrpc":"2.0","id":1,"result":[{"type":"track","uri":"file:///music/Folder/Sub/two.mp3"}]}' ;;
            *) response='{"jsonrpc":"2.0","id":1,"result":[]}' ;;
        esac
        ;;
    core.library.lookup)
        uris="$(jq -c '.uris // []' <<< "$params")"
        result='{}'
        while IFS= read -r uri; do
            [[ -n "$uri" ]] || continue
            case "$uri" in
                file:///music/single%20song.flac)
                    result="$(jq -cn --arg uri "$uri" --argjson current "$result" '$current + {($uri):[{uri:$uri,name:"single song"}]}')" ;;
                *)
                    result="$(jq -cn --arg uri "$uri" --argjson current "$result" '$current + {($uri):[]}')" ;;
            esac
        done < <(jq -r '.[]' <<< "$uris")
        response="$(jq -cn --argjson result "$result" '{jsonrpc:"2.0",id:1,result:$result}')"
        ;;
    core.tracklist.get_tl_tracks)
        result="$(jq -c '[.queue[] | {tlid:.tlid,track:{uri:.uri}}]' <<< "$state")"
        response="$(jq -cn --argjson result "$result" '{jsonrpc:"2.0",id:1,result:$result}')"
        ;;
    core.tracklist.add)
        if [[ "$(jq -r '.fail_add // false' <<< "$state")" == true ]]; then
            response='{"jsonrpc":"2.0","id":1,"error":{"message":"add failed"}}'
        else
            uris="$(jq -c '.uris // []' <<< "$params")"
            added='[]'
            next="$(jq -r '.next_tlid // 100' <<< "$state")"
            while IFS= read -r uri; do
                [[ -n "$uri" ]] || continue
                added="$(jq -cn --argjson current "$added" --argjson tlid "$next" --arg uri "$uri" '$current + [{tlid:$tlid,track:{uri:$uri}}]')"
                state="$(jq --argjson tlid "$next" --arg uri "$uri" '.queue += [{tlid:$tlid,uri:$uri}] | .next_tlid = ($tlid + 1)' <<< "$state")"
                next=$((next + 1))
            done < <(jq -r '.[]' <<< "$uris")
            printf '%s\n' "$state" > "$MOPIDY_DROP_STATE"
            response="$(jq -cn --argjson result "$added" '{jsonrpc:"2.0",id:1,result:$result}')"
        fi
        ;;
    core.tracklist.remove)
        if [[ "$(jq -r '.fail_remove // false' <<< "$state")" == true ]]; then
            response='{"jsonrpc":"2.0","id":1,"error":{"message":"remove failed"}}'
        else
            tlids="$(jq -c '.criteria.tlid // []' <<< "$params")"
            if [[ "$(jq -r '.partial_remove // false' <<< "$state")" == true ]]; then
                first_tlid="$(jq -r --argjson tlids "$tlids" '[.queue[] | select(.tlid as $id | ($tlids | index($id)) != null)][0].tlid // empty' <<< "$state")"
                removed="$(jq --argjson tlid "${first_tlid:-null}" '[.queue[] | select(.tlid == $tlid)]' <<< "$state")"
                state="$(jq --argjson tlid "${first_tlid:-null}" '.queue = [.queue[] | select(.tlid != $tlid)]' <<< "$state")"
            else
                removed="$(jq --argjson tlids "$tlids" '[.queue[] | select(.tlid as $id | ($tlids | index($id)) != null)]' <<< "$state")"
                state="$(jq --argjson tlids "$tlids" '.queue = [.queue[] | select(.tlid as $id | ($tlids | index($id)) == null)]' <<< "$state")"
            fi
            printf '%s\n' "$state" > "$MOPIDY_DROP_STATE"
            response="$(jq -cn --argjson result "$removed" '{jsonrpc:"2.0",id:1,result:$result}')"
        fi
        ;;
    *)
        response="$(jq -cn --arg method "$method" '{jsonrpc:"2.0",id:1,error:{message:("unexpected method: " + $method)}}')" ;;
esac
printf '%s\n' "$response"
MOCK
chmod +x "$TMP/bin/curl"
export PATH="$TMP/bin:$PATH"

reset_state() {
    printf '%s\n' '{"queue":[{"tlid":11,"uri":"file:///old/old-a.mp3"},{"tlid":22,"uri":"file:///old/old-b.mp3"}],"next_tlid":100,"fail_add":false,"fail_remove":false}' > "$MOPIDY_DROP_STATE"
    : > "$MOPIDY_DROP_LOG"
}
queue_uris() {
    jq -c '[.queue[].uri]' "$MOPIDY_DROP_STATE"
}

reset_state
out="$("$SCRIPT" add_dropped file:///music/Folder file:///music/single%20song.flac file:///music/not-audio.txt https://example.org/audio.mp3)"
[[ "$(jq -r '.ok' <<< "$out")" == true ]] || { echo "add drop failed: $out" >&2; exit 1; }
[[ "$(jq -r '.added' <<< "$out")" == 3 ]] || { echo "expected three tracks added: $out" >&2; exit 1; }
[[ "$(jq -r '.skipped' <<< "$out")" == 3 ]] || { echo "expected two unsupported sources and one inaccessible nested folder skipped: $out" >&2; exit 1; }
[[ "$(queue_uris)" == '["file:///old/old-a.mp3","file:///old/old-b.mp3","file:///music/Folder/one%20song.flac","file:///music/Folder/Sub/two.mp3","file:///music/single%20song.flac"]' ]] || {
    echo "folder recursion/order or URI lookup is incorrect: $(queue_uris)" >&2; exit 1;
}
grep -Fq 'core.library.browse' "$MOPIDY_DROP_LOG"
grep -Fq 'core.library.lookup' "$MOPIDY_DROP_LOG"

# Replace appends successfully resolved tracks first, then removes only the
# queue entries that existed before the drop.
out="$("$SCRIPT" replace_dropped file:///music/single%20song.flac)"
[[ "$(jq -r '.ok' <<< "$out")" == true && "$(jq -r '.mode' <<< "$out")" == replace ]] || {
    echo "replace drop failed: $out" >&2; exit 1;
}
[[ "$(jq -r '.added' <<< "$out")" == 1 && "$(jq -r '.removed' <<< "$out")" == 5 ]] || {
    echo "replace did not report added/removed counts: $out" >&2; exit 1;
}
[[ "$(queue_uris)" == '["file:///music/single%20song.flac"]' ]] || {
    echo "replace did not leave only the new playlist: $(queue_uris)" >&2; exit 1;
}

# If the new tracks cannot be added, the existing playlist remains untouched.
reset_state
jq '.fail_add=true' "$MOPIDY_DROP_STATE" > "$TMP/state.next" && mv "$TMP/state.next" "$MOPIDY_DROP_STATE"
out="$("$SCRIPT" replace_dropped file:///music/single%20song.flac)"
[[ "$(jq -r '.error' <<< "$out")" == tracklist_add_failed ]] || { echo "expected add failure: $out" >&2; exit 1; }
[[ "$(queue_uris)" == '["file:///old/old-a.mp3","file:///old/old-b.mp3"]' ]] || {
    echo 'replace changed the old queue after a failed add' >&2; exit 1;
}
! grep -Fxq $'core.tracklist.remove\t{"criteria":{"tlid":[11,22]}}' "$MOPIDY_DROP_LOG"

# If Mopidy refuses to remove the original queue, report the partial replace
# explicitly and preserve all pre-drop entries rather than claiming success.
reset_state
jq '.fail_remove=true' "$MOPIDY_DROP_STATE" > "$TMP/state.next" && mv "$TMP/state.next" "$MOPIDY_DROP_STATE"
out="$("$SCRIPT" replace_dropped file:///music/single%20song.flac)"
[[ "$(jq -r '.error' <<< "$out")" == old_queue_remove_failed ]] || { echo "expected visible old-queue removal failure: $out" >&2; exit 1; }
[[ "$(jq -r '.added' <<< "$out")" == 1 ]] || { echo "partial replace did not report inserted tracks: $out" >&2; exit 1; }
[[ "$(queue_uris)" == '["file:///old/old-a.mp3","file:///old/old-b.mp3","file:///music/single%20song.flac"]' ]] || {
    echo "old queue was not preserved after failed removal: $(queue_uris)" >&2; exit 1;
}

# A partial removal response must not be reported as a complete replacement.
reset_state
jq '.partial_remove=true' "$MOPIDY_DROP_STATE" > "$TMP/state.next" && mv "$TMP/state.next" "$MOPIDY_DROP_STATE"
out="$("$SCRIPT" replace_dropped file:///music/single%20song.flac)"
[[ "$(jq -r '.error' <<< "$out")" == old_queue_remove_failed ]] || { echo "expected partial old-queue removal warning: $out" >&2; exit 1; }
[[ "$(jq -r '.removed' <<< "$out")" == 1 ]] || { echo "partial old-queue removal count was not retained: $out" >&2; exit 1; }
[[ "$(queue_uris)" == '["file:///old/old-b.mp3","file:///music/single%20song.flac"]' ]] || {
    echo "partial remove modified the wrong queue entries: $(queue_uris)" >&2; exit 1;
}

# Empty or unsupported drops never mutate the queue, even in replace mode.
reset_state
out="$("$SCRIPT" replace_dropped https://example.org/audio.mp3)"
[[ "$(jq -r '.error' <<< "$out")" == no_playable_files ]] || { echo "expected no-playable-files error: $out" >&2; exit 1; }
[[ "$(queue_uris)" == '["file:///old/old-a.mp3","file:///old/old-b.mp3"]' ]]
! grep -Fq 'core.tracklist.add' "$MOPIDY_DROP_LOG"
! grep -Fq 'core.tracklist.remove' "$MOPIDY_DROP_LOG"

echo 'Mopidy external file/folder drop resolution, queue append/replace, skip and failure safety: OK'
