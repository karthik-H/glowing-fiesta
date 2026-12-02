#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="sec_${SUFFIX}@example.com"
USER_NAME="Security User ${SUFFIX}"
PASS_1="initial-secret-${SUFFIX}"
PASS_2="updated-secret-${SUFFIX}"
USER_ID=""

# Given
cv_step Given "prepare unique user payload and updated password" $LINENO
CREATE_BODY="$(jq -n --arg e "$USER_EMAIL" --arg n "$USER_NAME" --arg p "$PASS_1" '{email: $e, name: $n, password: $p}')"
PATCH_BODY="$(jq -n --arg p "$PASS_2" '{password: $p}')"

# When
cv_step When "create, fetch, update password, and list the user" $LINENO
cv_http POST /api/users "$CREATE_BODY"
S_CREATE="$CV_HTTP_STATUS"; B_CREATE="$CV_HTTP_BODY"
USER_ID="$(printf '%s' "$B_CREATE" | jq -r '.id // empty' 2>/dev/null || true)"

S_GET=""; B_GET=""
S_PATCH=""; B_PATCH=""
S_LIST=""; B_LIST=""
if [ -n "$USER_ID" ]; then
  cv_http GET "/api/users/${USER_ID}"
  S_GET="$CV_HTTP_STATUS"; B_GET="$CV_HTTP_BODY"

  cv_http PATCH "/api/users/${USER_ID}" "$PATCH_BODY"
  S_PATCH="$CV_HTTP_STATUS"; B_PATCH="$CV_HTTP_BODY"

  cv_http GET "/api/users?search=${SUFFIX}"
  S_LIST="$CV_HTTP_STATUS"; B_LIST="$CV_HTTP_BODY"
fi

# Then
cv_step Then "verify none of create, get, update, or list responses expose password or passwordHash" $LINENO
[ "$S_CREATE" = "201" ] || cv_fail "create failed: HTTP $S_CREATE: $B_CREATE" $LINENO
[ -n "$USER_ID" ] || cv_fail "create returned empty id" $LINENO
[ "$S_GET" = "200" ] || cv_fail "get failed: HTTP $S_GET: $B_GET" $LINENO
[ "$S_PATCH" = "200" ] || cv_fail "patch failed: HTTP $S_PATCH: $B_PATCH" $LINENO
[ "$S_LIST" = "200" ] || cv_fail "list failed: HTTP $S_LIST: $B_LIST" $LINENO

assert_no_secret_fields() {
  local label="$1" body="$2" line="$3"
  local leaked
  leaked="$(printf '%s' "$body" | jq 'has("password") or has("passwordHash")')"
  [ "$leaked" = "false" ] || cv_fail "${label} response exposed password or passwordHash: $body" "$line"
  case "$body" in
    *"$PASS_1"*|*"$PASS_2"*|*'scrypt$'*) cv_fail "${label} response exposed password value or hash: $body" "$line" ;;
  esac
}

assert_no_secret_fields "POST /api/users" "$B_CREATE" $LINENO
assert_no_secret_fields "GET /api/users/:id" "$B_GET" $LINENO
assert_no_secret_fields "PATCH /api/users/:id" "$B_PATCH" $LINENO

LIST_COUNT="$(printf '%s' "$B_LIST" | jq '.items | length')"
[ "$LIST_COUNT" -ge 1 ] || cv_fail "expected created user in list response: $B_LIST" $LINENO
LIST_LEAKED="$(printf '%s' "$B_LIST" | jq '[.items[] | select(has("password") or has("passwordHash"))] | length')"
[ "$LIST_LEAKED" = "0" ] || cv_fail "GET /api/users list exposed password or passwordHash in $LIST_LEAKED item(s): $B_LIST" $LINENO
case "$B_LIST" in
  *"$PASS_1"*|*"$PASS_2"*|*'scrypt$'*) cv_fail "GET /api/users list exposed password value or hash: $B_LIST" $LINENO ;;
esac

# Cleanup
cv_step Cleanup "delete created user" $LINENO
if [ -n "$USER_ID" ]; then
  cv_http DELETE "/api/users/${USER_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_20"
