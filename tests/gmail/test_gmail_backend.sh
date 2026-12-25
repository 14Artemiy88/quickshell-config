#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf -- "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/config" XDG_DATA_HOME="$TMP_ROOT/share" XDG_STATE_HOME="$TMP_ROOT/state" XDG_CACHE_HOME="$TMP_ROOT/cache" XDG_RUNTIME_DIR="$TMP_ROOT/runtime"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$TMP_ROOT/bin"
SETTINGS="$ROOT/scripts/settings"
GMAIL="$ROOT/scripts/gmail"
SECRETS="$XDG_CONFIG_HOME/quickshell-widgets/secrets.json"
fail() { printf 'Gmail backend test failed: %s\n' "$1" >&2; exit 1; }

# Gmail credentials share secrets.json with existing integrations and must not
# be copied into the portable settings snapshot or lost during weather writes.
"$SETTINGS" gmail-client-id '12345678901234567890.apps.googleusercontent.com'
MOCK_CLIENT_SECRET='GOCSPX-mock-client-secret-0123456789'
printf '%s\n' "$MOCK_CLIENT_SECRET" | "$GMAIL" client-secret >/dev/null || fail 'client secret stdin setup failed'
jq -e --arg secret "$MOCK_CLIENT_SECRET" '.gmail.clientId == "12345678901234567890.apps.googleusercontent.com" and .gmail.clientSecret == $secret' "$SECRETS" >/dev/null || fail 'OAuth client ID/secret were not stored'
[[ "$(stat -c '%a' "$SECRETS")" == 600 ]] || fail 'secrets file is not private'
"$SETTINGS" get > "$TMP_ROOT/settings.json"
jq -e 'has("gmail") | not' "$TMP_ROOT/settings.json" >/dev/null || fail 'Gmail credentials leaked into settings output'
printf '%s\n' '{"clientId":"12345678901234567890.apps.googleusercontent.com","refreshToken":"test-refresh-token-abcdefghijklmnopqrstuvwxyz"}' | "$SETTINGS" gmail-store
jq -e --arg secret "$MOCK_CLIENT_SECRET" '.gmail.clientSecret == $secret' "$SECRETS" >/dev/null || fail 'storing refresh credentials discarded the OAuth client secret'
"$SETTINGS" token 'weather-token-kept'
jq -e '.weatherToken == "weather-token-kept" and .gmail.refreshToken == "test-refresh-token-abcdefghijklmnopqrstuvwxyz"' "$SECRETS" >/dev/null || fail 'weather token update discarded Gmail credentials'
jq -e '.gmail.refreshToken == "test-refresh-token-abcdefghijklmnopqrstuvwxyz"' "$XDG_CONFIG_HOME/quickshell-widgets/.secrets.json.bak" >/dev/null || fail 'test did not exercise Gmail credentials in the secret backup'
"$SETTINGS" gmail-clear
jq -e '.weatherToken == "weather-token-kept" and (has("gmail") | not)' "$SECRETS" >/dev/null || fail 'Gmail disconnect discarded another integration secret'
if [[ -f "$XDG_CONFIG_HOME/quickshell-widgets/.secrets.json.bak" ]]; then
    jq -e 'has("gmail") | not' "$XDG_CONFIG_HOME/quickshell-widgets/.secrets.json.bak" >/dev/null || fail 'Gmail disconnect left credentials in the secret backup'
fi

# Reconnect test credentials, then drive the real polling code through a curl
# stub. The stub observes curl config on stdin, matching the production secret
# transport and proving tokens are not present in curl argv.
printf '%s\n' '{"clientId":"12345678901234567890.apps.googleusercontent.com","refreshToken":"test-refresh-token-abcdefghijklmnopqrstuvwxyz"}' | "$SETTINGS" gmail-store
printf '%s\n' "$MOCK_CLIENT_SECRET" | "$GMAIL" client-secret >/dev/null || fail 'client secret restore after disconnect failed'
export GMAIL_CURL_LOG="$TMP_ROOT/curl.log" GMAIL_MOCK_API_401_MARKER="$TMP_ROOT/api-401-once"
REAL_CURL="$(command -v curl)"
export REAL_CURL
cat > "$TMP_ROOT/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
config=$(</dev/stdin)
printf 'ARGS:%s\nCONFIG:%s\n' "$*" "$config" >> "$GMAIL_CURL_LOG"
case "$config" in
  *oauth2.googleapis.com/token*)
    if [[ "$config" == *'grant_type=authorization_code'* ]]; then
      [[ "$config" == *'client_secret=GOCSPX-mock-client-secret-0123456789'* ]] || exit 38
      [[ "$config" == *'code=oauth-code-test-1234567890'* ]] || exit 34
      [[ "$config" == *'code_verifier='* && "$config" == *'redirect_uri=http://127.0.0.1:'* ]] || exit 36
      if [[ "${GMAIL_MOCK_AUTH_EXCHANGE_ERROR:-0}" == 1 ]]; then
        printf '%s' '{"error":"invalid_grant","error_description":"Code challenge does not match."}'
        printf '\n__QS_HTTP_STATUS:400'
      else
        printf '%s\n' '{"access_token":"oauth-access-token-1234567890","refresh_token":"oauth-refresh-token-abcdefghijklmnopqrstuvwxyz","expires_in":3600,"token_type":"Bearer"}'
        printf '\n__QS_HTTP_STATUS:200'
      fi
    elif [[ "${GMAIL_MOCK_INVALID_GRANT:-0}" == 1 ]]; then
      printf '%s\n' '{"error":"invalid_grant","error_description":"Token has been expired or revoked."}'
    else
      [[ "$config" == *'client_secret=GOCSPX-mock-client-secret-0123456789'* ]] || exit 39
      [[ "$config" == *'refresh_token=test-refresh-token-abcdefghijklmnopqrstuvwxyz'* ]] || exit 31
      printf '%s\n' '{"access_token":"fake-access-token-1234567890","expires_in":3600,"token_type":"Bearer","scope":"https://www.googleapis.com/auth/gmail.labels"}'
    fi
    ;;
  *gmail.googleapis.com/gmail/v1/users/me/labels/INBOX*)
    [[ "$config" == *'Authorization: Bearer fake-access-token-1234567890'* || "$config" == *'Authorization: Bearer oauth-access-token-1234567890'* ]] || exit 32
    if [[ "${GMAIL_MOCK_API_SCOPE_ERROR:-0}" == 1 ]]; then
      printf '%s' '{"error":{"code":403,"message":"Request had insufficient authentication scopes.","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"ACCESS_TOKEN_SCOPE_INSUFFICIENT","domain":"googleapis.com"}],"status":"PERMISSION_DENIED"}}'
      printf '\n__QS_HTTP_STATUS:403'
      exit 0
    fi
    if [[ "${GMAIL_MOCK_API_FORBIDDEN:-0}" == 1 ]]; then
      printf '%s' '{"error":{"code":403,"message":"Gmail API has not been used in project 123456789 before or it is disabled. Enable it by visiting Google Cloud Console.","errors":[{"domain":"usageLimits","reason":"accessNotConfigured","message":"Gmail API has not been used in project 123456789 before or it is disabled."}],"status":"PERMISSION_DENIED"}}'
      printf '\n__QS_HTTP_STATUS:403'
      exit 0
    fi
    if [[ "${GMAIL_MOCK_API_401_ONCE:-0}" == 1 && ! -e "$GMAIL_MOCK_API_401_MARKER" ]]; then
      : > "$GMAIL_MOCK_API_401_MARKER"
      printf '%s' '{"error":{"code":401,"status":"UNAUTHENTICATED"}}'
      printf '\n__QS_HTTP_STATUS:401'
      exit 0
    fi
    printf '%s\n' '{"id":"INBOX","name":"INBOX","messagesUnread":9,"threadsUnread":4}'
    printf '\n__QS_HTTP_STATUS:200'
    ;;
  *) exit 33 ;;
esac
MOCK
chmod 755 "$TMP_ROOT/bin/curl"
PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" poll > "$TMP_ROOT/poll1.json" || fail 'first poll failed'
jq -e '.state == "connected" and .connected == true and .unreadCount == 4 and .unreadThreads == 4 and .unreadMessages == 9 and .stale == false' "$TMP_ROOT/poll1.json" >/dev/null || fail 'poll did not publish Gmail unread counters'
[[ "$(grep -c 'oauth2.googleapis.com/token' "$GMAIL_CURL_LOG")" -eq 1 ]] || fail 'refresh token endpoint was not called once'
[[ "$(grep -c 'gmail.googleapis.com/gmail/v1/users/me/labels/INBOX' "$GMAIL_CURL_LOG")" -eq 1 ]] || fail 'Inbox label endpoint was not called once'
! grep '^ARGS:.*test-refresh-token\|^ARGS:.*fake-access-token\|^ARGS:.*GOCSPX-mock-client-secret' "$GMAIL_CURL_LOG" >/dev/null || fail 'OAuth credential leaked into curl argv'
grep -q '^ARGS:--disable ' "$GMAIL_CURL_LOG" || fail 'curl did not ignore user .curlrc configuration'
grep -F "GMAIL_SCOPE='https://www.googleapis.com/auth/gmail.labels'" "$ROOT/scripts/gmail.d/common.sh" >/dev/null || fail 'minimum Gmail labels scope was not selected'
! grep -E 'users/me/messages|format=full|format=raw' "$GMAIL_CURL_LOG" >/dev/null || fail 'mail contents endpoint was used'

# A fresh access token is reused until near expiry; only the label count is
# fetched on the next poll.
PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" poll > "$TMP_ROOT/poll2.json" || fail 'second poll failed'
[[ "$(grep -c 'oauth2.googleapis.com/token' "$GMAIL_CURL_LOG")" -eq 1 ]] || fail 'cached access token was unnecessarily refreshed'
[[ "$(grep -c 'gmail.googleapis.com/gmail/v1/users/me/labels/INBOX' "$GMAIL_CURL_LOG")" -eq 2 ]] || fail 'second poll did not fetch the current Inbox label'

# A 403 is not always an OAuth scope failure: the API may simply be disabled
# in the Google Cloud project. Preserve the last good count and publish Google's
# machine-readable error reason/message for both CLI diagnostics and the Bar.
GMAIL_MOCK_API_FORBIDDEN=1 PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" poll > "$TMP_ROOT/api-disabled.json" 2> "$TMP_ROOT/api-disabled.stderr" || fail 'API setup error did not preserve the last good counter'
jq -e '.state == "connected" and .connected == true and .unreadCount == 4 and .stale == true and .lastError == "gmail_api_not_enabled" and .apiErrorReason == "accessNotConfigured" and .apiHttpStatus == 403 and (.apiErrorMessage | contains("Gmail API has not been used"))' "$TMP_ROOT/api-disabled.json" >/dev/null || fail '403 API-disabled reason/message was not preserved in status JSON'
grep -q 'Gmail API не включён' "$TMP_ROOT/api-disabled.stderr" || fail 'API-disabled error did not print actionable setup guidance'
GMAIL_MOCK_API_SCOPE_ERROR=1 PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" poll > "$TMP_ROOT/api-scope.json" 2> "$TMP_ROOT/api-scope.stderr" || fail 'scope error did not preserve the last good counter'
jq -e '.state == "connected" and .unreadCount == 4 and .stale == true and .lastError == "gmail_scope_not_granted" and .apiErrorReason == "ACCESS_TOKEN_SCOPE_INSUFFICIENT" and .apiHttpStatus == 403' "$TMP_ROOT/api-scope.json" >/dev/null || fail 'Google RPC ErrorInfo scope reason was not recognized'
grep -q 'gmail.labels' "$TMP_ROOT/api-scope.stderr" || fail 'scope error did not print actionable OAuth guidance'

# A server-side token revocation can precede the cached expiry. One 401 should
# invalidate the access-token cache, refresh once, and retry the label request.
GMAIL_MOCK_API_401_ONCE=1 PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" poll > "$TMP_ROOT/api-401-retry.json" || fail '401 token refresh retry failed'
jq -e '.state == "connected" and .unreadCount == 4 and .stale == false' "$TMP_ROOT/api-401-retry.json" >/dev/null || fail '401 retry did not recover the unread counter'
[[ "$(grep -c 'oauth2.googleapis.com/token' "$GMAIL_CURL_LOG")" -eq 2 ]] || fail '401 did not cause exactly one access-token refresh'
[[ "$(grep -c 'gmail.googleapis.com/gmail/v1/users/me/labels/INBOX' "$GMAIL_CURL_LOG")" -eq 6 ]] || fail '401 retry did not make exactly one label request retry'
PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" status > "$TMP_ROOT/status.json"
jq -e '.state == "connected" and .unreadCount == 4 and .stale == true' "$TMP_ROOT/status.json" >/dev/null || fail 'status did not expose the last known count as stale'
[[ "$(stat -c '%a' "$XDG_CACHE_HOME/quickshell-widgets/gmail/access-token.json")" == 600 ]] || fail 'access token cache is not private'

# Expired/revoked refresh tokens preserve the last good unread count and record
# the reconnect requirement durably for the future Bar status reader.
jq '.expiresAt = 1' "$XDG_CACHE_HOME/quickshell-widgets/gmail/access-token.json" > "$TMP_ROOT/expired-access-token.json"
install -m 600 "$TMP_ROOT/expired-access-token.json" "$XDG_CACHE_HOME/quickshell-widgets/gmail/access-token.json"
GMAIL_MOCK_INVALID_GRANT=1 PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" poll > "$TMP_ROOT/revoked.json" || fail 'poll did not preserve the last good counter after refresh-token revocation'
jq -e '.state == "connected" and .unreadCount == 4 and .stale == true and .lastError == "reauthorization_required"' "$TMP_ROOT/revoked.json" >/dev/null || fail 'revoked token was not exposed as a reconnect-required stale state'
PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" status > "$TMP_ROOT/revoked-status.json"
jq -e '.state == "connected" and .unreadCount == 4 and .stale == true and .lastError == "reauthorization_required"' "$TMP_ROOT/revoked-status.json" >/dev/null || fail 'status cache did not preserve the reconnect-required state'
[[ ! -e "$XDG_CACHE_HOME/quickshell-widgets/gmail/access-token.json" ]] || fail 'revoked access token cache was not cleared'

# Callback handler requires both the exact loopback Host and matching OAuth
# state; percent-encoded authorization codes are decoded before atomic write.
export QS_GMAIL_CALLBACK_FILE="$TMP_ROOT/callback.json" QS_GMAIL_CALLBACK_PORT=43821 QS_GMAIL_EXPECTED_STATE='state-test-123'
printf 'GET /?code=code%%2Fpart%%3D1&state=state-test-123 HTTP/1.1\r\nHost: 127.0.0.1:43821\r\nConnection: close\r\n\r\n' \
  | "$ROOT/scripts/gmail.d/oauth-callback" > "$TMP_ROOT/callback-response.txt"
jq -e '.code == "code/part=1" and .state == "state-test-123"' "$TMP_ROOT/callback.json" >/dev/null || fail 'valid callback was not safely captured'
rm -f "$TMP_ROOT/callback.json"
printf 'GET /?code=should-not-save&state=wrong-state HTTP/1.1\r\nHost: 127.0.0.1:43821\r\n\r\n' \
  | "$ROOT/scripts/gmail.d/oauth-callback" > "$TMP_ROOT/callback-invalid-response.txt"
[[ ! -e "$TMP_ROOT/callback.json" ]] || fail 'callback accepted an incorrect OAuth state'
printf 'GET /?code=should-not-save&state=state-test-123 HTTP/1.1\r\nHost: 127.0.0.1:43822\r\n\r\n' \
  | "$ROOT/scripts/gmail.d/oauth-callback" > "$TMP_ROOT/callback-invalid-host-response.txt" || true
[[ ! -e "$TMP_ROOT/callback.json" ]] || fail 'callback accepted a non-matching loopback Host header'

# Disconnect only removes Gmail auth and leaves the unrelated weather secret.
"$GMAIL" disconnect > "$TMP_ROOT/disconnect.json"
jq -e '.weatherToken == "weather-token-kept" and (has("gmail") | not)' "$SECRETS" >/dev/null || fail 'disconnect damaged existing secrets'
jq -e '.state == "not_configured" and .connected == false' "$TMP_ROOT/disconnect.json" >/dev/null || fail 'disconnect did not return the unconfigured state'

# Exercise the full Desktop OAuth/PKCE/callback/token-exchange path locally.
# No Google account or external network request is used; only the loopback
# callback is real, and the token/API endpoints remain mocked.
if command -v socat >/dev/null 2>&1; then
    "$SETTINGS" gmail-client-id '12345678901234567890.apps.googleusercontent.com'
    printf '%s\n' "$MOCK_CLIENT_SECRET" | "$GMAIL" client-secret >/dev/null
    cat > "$TMP_ROOT/bin/xdg-open" <<'MOCK_OPEN'
#!/usr/bin/env bash
set -euo pipefail
url="$1"
redirect="${url#*redirect_uri=}"
redirect="${redirect%%&*}"
redirect="${redirect//%3A/:}"
redirect="${redirect//%2F//}"
[[ "$redirect" =~ ^http://127\.0\.0\.1:[0-9]+$ ]] || exit 35
[[ "$url" == *'prompt=consent'* && "$url" == *'access_type=offline'* ]] || exit 37
state="${url##*&state=}"
exec "$REAL_CURL" -fsS "$redirect/?code=oauth-code-test-1234567890&state=$state" >/dev/null
MOCK_OPEN
    chmod 755 "$TMP_ROOT/bin/xdg-open"
    PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" authorize '12345678901234567890.apps.googleusercontent.com' > "$TMP_ROOT/authorize.json" || fail 'mocked OAuth Desktop authorization flow failed'
    jq -e '.state == "connected" and .unreadCount == 4 and .stale == false' "$TMP_ROOT/authorize.json" >/dev/null || fail 'OAuth flow did not complete the first unread-count poll'
    jq -e '.gmail.refreshToken == "oauth-refresh-token-abcdefghijklmnopqrstuvwxyz"' "$SECRETS" >/dev/null || fail 'OAuth refresh token was not saved to machine-local secrets'
    PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" disconnect >/dev/null

    "$SETTINGS" gmail-client-id '12345678901234567890.apps.googleusercontent.com'
    if missing_secret_output=$(PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" authorize 2>&1); then
        fail 'authorize unexpectedly proceeded without an OAuth client secret'
    fi
    [[ "$missing_secret_output" == *'scripts/gmail client-secret'* ]] || fail 'missing client secret did not produce setup guidance'
    "$SETTINGS" gmail-clear

    # HTTP token errors must surface Google's safe OAuth error fields, while
    # never exposing the one-time code or PKCE verifier in terminal output.
    "$SETTINGS" gmail-client-id '12345678901234567890.apps.googleusercontent.com'
    printf '%s\n' "$MOCK_CLIENT_SECRET" | "$GMAIL" client-secret >/dev/null
    if token_error_output=$(GMAIL_MOCK_AUTH_EXCHANGE_ERROR=1 PATH="$TMP_ROOT/bin:$PATH" \
        "$GMAIL" authorize 2>&1); then
        fail 'authorize unexpectedly succeeded after a mocked token endpoint HTTP 400'
    fi
    [[ "$token_error_output" == *'HTTP 400, invalid_grant'* && "$token_error_output" == *'Code challenge does not match.'* ]] || \
        fail 'authorize did not expose the safe Google OAuth error description'
    [[ "$token_error_output" != *'oauth-code-test-1234567890'* ]] || fail 'authorize leaked the one-time authorization code in diagnostics'
    PATH="$TMP_ROOT/bin:$PATH" "$GMAIL" disconnect >/dev/null

    # Failed listener startup must retain socat's actionable diagnostic rather
    # than collapsing every bind/option error into a generic port message.
    "$SETTINGS" gmail-client-id '12345678901234567890.apps.googleusercontent.com'
    printf '%s\n' "$MOCK_CLIENT_SECRET" | "$GMAIL" client-secret >/dev/null
    mkdir -p "$TMP_ROOT/failing-socat-bin"
    cat > "$TMP_ROOT/failing-socat-bin/socat" <<'MOCK_SOCAT'
#!/usr/bin/env bash
printf 'simulated loopback bind failure\n' >&2
exit 1
MOCK_SOCAT
    chmod 755 "$TMP_ROOT/failing-socat-bin/socat"
    if output=$(PATH="$TMP_ROOT/failing-socat-bin:$TMP_ROOT/bin:$PATH" "$GMAIL" authorize 2>&1); then
        fail 'authorize unexpectedly succeeded when socat could not start'
    fi
    [[ "$output" == *'simulated loopback bind failure'* ]] || fail 'authorize hid the socat listener startup diagnostic'
else
    printf 'Gmail backend: SKIP full loopback OAuth flow (socat unavailable)\n'
fi

printf 'Gmail backend: minimum-scope polling, private token handling, shared secret preservation, OAuth callback validation, loopback listener readiness, startup diagnostics, and Desktop OAuth flow: OK\n'
