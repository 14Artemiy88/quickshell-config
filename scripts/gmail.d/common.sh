#!/usr/bin/env bash

GMAIL_COMMON_PATH="${BASH_SOURCE[0]}"
if [[ "$GMAIL_COMMON_PATH" == */* ]]; then
    GMAIL_SCRIPT_DIR="${GMAIL_COMMON_PATH%/*}/.."
else
    GMAIL_SCRIPT_DIR=".."
fi
source "$GMAIL_SCRIPT_DIR/env"
unset GMAIL_COMMON_PATH

GMAIL_SETTINGS="$GMAIL_SCRIPT_DIR/settings"
GMAIL_CACHE_DIR="$QS_CACHE_DIR/gmail"
GMAIL_ACCESS_CACHE="$GMAIL_CACHE_DIR/access-token.json"
GMAIL_STATUS_CACHE="$GMAIL_CACHE_DIR/status.json"
GMAIL_SCOPE='https://www.googleapis.com/auth/gmail.labels'
GMAIL_TOKEN_ENDPOINT='https://oauth2.googleapis.com/token'
GMAIL_LABEL_ENDPOINT='https://gmail.googleapis.com/gmail/v1/users/me/labels/INBOX?fields=id,name,messagesUnread,threadsUnread'
GMAIL_CURL_CONNECT_TIMEOUT=5
GMAIL_CURL_MAX_TIME=15

# Return a JSON string suitable for curl's config-file syntax. Secrets are fed
# to curl on stdin instead of being placed in its argv or environment.
gmail_json_quote() {
    jq -nr --arg value "$1" '$value | @json'
}

gmail_curl_quote() {
    # curl config strings are emitted without spawning jq with the credential
    # in argv. Reject controls, then escape the two config-string metacharacters.
    local value="$1"
    local LC_ALL=C
    [[ "$value" != *[[:cntrl:]]* ]] || return 1
    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"
    printf '"%s"' "$value"
}

gmail_now() {
    if [[ "${EPOCHSECONDS+x}" == x && "$EPOCHSECONDS" =~ ^[0-9]{1,12}$ ]]; then
        printf '%s\n' "$EPOCHSECONDS"
    else
        date +%s
    fi
}

gmail_credentials() {
    # Follow the weather service pattern: poll the atomically published secret
    # document directly, without entering the settings read/write transaction.
    jq -rs 'def safe_string: if type == "string" and (explode | all(. >= 32 and . != 127)) then . else "" end;
        if length == 1 and (.[0] | type) == "object" then
          {clientId:((.[0].gmail.clientId // "") | safe_string),
           clientSecret:((.[0].gmail.clientSecret // "") | safe_string),
           refreshToken:((.[0].gmail.refreshToken // "") | safe_string)}
        else {clientId:"",clientSecret:"",refreshToken:""} end' \
        "$QS_CONFIG_DIR/secrets.json" 2>/dev/null || printf '{"clientId":"","clientSecret":"","refreshToken":""}\n'
}

gmail_cache_write() {
    local destination="$1" payload="$2" stage
    mkdir -p "$GMAIL_CACHE_DIR" || return 1
    stage=$(mktemp "$GMAIL_CACHE_DIR/.gmail-cache.XXXXXX") || return 1
    if ! printf '%s\n' "$payload" > "$stage" || ! jq -e 'type == "object"' "$stage" >/dev/null 2>&1; then
        rm -f -- "$stage"
        return 1
    fi
    chmod 600 "$stage" || { rm -f -- "$stage"; return 1; }
    mv -f -- "$stage" "$destination" || { rm -f -- "$stage"; return 1; }
}

gmail_get_access_token() {
    local credentials client_id client_secret refresh_token now cached_token cached_expiry response access_token expires_in expires_at error
    credentials=$(gmail_credentials) || return 1
    client_id=$(jq -r '.clientId // empty' <<< "$credentials")
    client_secret=$(jq -r '.clientSecret // empty' <<< "$credentials")
    refresh_token=$(jq -r '.refreshToken // empty' <<< "$credentials")
    [[ -n "$client_id" && -n "$refresh_token" ]] || {
        GMAIL_ERROR='not_configured'
        return 1
    }
    [[ -n "$client_secret" ]] || {
        GMAIL_ERROR='oauth_client_secret_missing'
        return 1
    }

    now=$(gmail_now) || return 1
    if [[ -s "$GMAIL_ACCESS_CACHE" ]] && jq -e 'type == "object" and (.accessToken | type == "string") and (.expiresAt | type == "number")' "$GMAIL_ACCESS_CACHE" >/dev/null 2>&1; then
        cached_token=$(jq -r '.accessToken' "$GMAIL_ACCESS_CACHE")
        cached_expiry=$(jq -r '.expiresAt' "$GMAIL_ACCESS_CACHE")
        if [[ "$cached_expiry" =~ ^[0-9]{1,12}$ ]] && (( cached_expiry > now + 60 )) && [[ -n "$cached_token" ]]; then
            GMAIL_ACCESS_TOKEN="$cached_token"
            return 0
        fi
    fi

    response=$(
        {
            printf 'url = %s\n' "$(gmail_json_quote "$GMAIL_TOKEN_ENDPOINT")"
            printf 'request = %s\n' '"POST"'
            printf 'header = %s\n' '"Content-Type: application/x-www-form-urlencoded"'
            printf 'data-urlencode = %s\n' "$(gmail_curl_quote "client_id=$client_id")"
            printf 'data-urlencode = %s\n' "$(gmail_curl_quote "client_secret=$client_secret")"
            printf 'data-urlencode = %s\n' "$(gmail_curl_quote "refresh_token=$refresh_token")"
            printf 'data-urlencode = %s\n' '"grant_type=refresh_token"'
            printf 'silent\nshow-error\nmax-time = %s\n' "$GMAIL_CURL_MAX_TIME"
        } | curl --disable --config - --connect-timeout "$GMAIL_CURL_CONNECT_TIMEOUT" 2>/dev/null
    ) || {
        GMAIL_ERROR='token_refresh_failed'
        return 1
    }

    error=$(jq -r '.error // empty' <<< "$response" 2>/dev/null || true)
    case "$error" in
        invalid_grant)
            rm -f -- "$GMAIL_ACCESS_CACHE"
            GMAIL_ERROR='reauthorization_required'
            return 1
            ;;
        invalid_client)
            GMAIL_ERROR='oauth_client_error'
            return 1
            ;;
        invalid_scope)
            GMAIL_ERROR='scope_not_granted'
            return 1
            ;;
    esac
    if ! jq -e '(.access_token | type == "string" and length >= 16 and length <= 4096 and (explode | all(. >= 33 and . <= 126))) and (.expires_in | type == "number" and floor == .)' <<< "$response" >/dev/null 2>&1; then
        GMAIL_ERROR='invalid_token_response'
        return 1
    fi
    access_token=$(jq -r '.access_token' <<< "$response")
    expires_in=$(jq -r '.expires_in' <<< "$response")
    if [[ ! "$expires_in" =~ ^[0-9]{1,8}$ ]] || (( expires_in < 60 || expires_in > 86400 )); then
        GMAIL_ERROR='invalid_token_response'
        return 1
    fi
    expires_at=$((now + expires_in))
    local token_cache_payload
    token_cache_payload=$(printf '%s' "$access_token" | jq -Rs --argjson expiresAt "$expires_at" '{accessToken:.,expiresAt:$expiresAt}') || return 1
    gmail_cache_write "$GMAIL_ACCESS_CACHE" "$token_cache_payload" || return 1
    GMAIL_ACCESS_TOKEN="$access_token"
}

gmail_fetch_inbox_label() {
    local access_token="$1"
    {
        printf 'url = %s\n' "$(gmail_curl_quote "$GMAIL_LABEL_ENDPOINT")"
        printf 'header = %s\n' "$(gmail_curl_quote "Authorization: Bearer $access_token")"
        printf 'silent\nshow-error\nmax-time = %s\n' "$GMAIL_CURL_MAX_TIME"
    } | curl --disable --config - --connect-timeout "$GMAIL_CURL_CONNECT_TIMEOUT" \
        --write-out $'\n__QS_HTTP_STATUS:%{http_code}' 2>/dev/null
}

gmail_publish_status() {
    local payload="$1"
    gmail_cache_write "$GMAIL_STATUS_CACHE" "$payload" || return 1
    printf '%s\n' "$payload"
}
