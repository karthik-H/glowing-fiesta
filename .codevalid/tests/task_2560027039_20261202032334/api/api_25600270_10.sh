#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
EMAIL_A="usera_${SUFFIX}@example.com"
EMAIL_A_ALT="USERA_${SUFFIX}@Example.COM"
EMAIL_B="userb_${SUFFIX}@example.com"
EMAIL_B_ALT="USERB_${SUFFIX}@Example.COM"
ID_A=""
ID_B=""

# Given
cv_step Given "create user A and user B with distinct emails" $LINENO
cv_prereq "create user A" $LINENO
BODY_A="$(jq -n --arg e "$EMAIL_A" '{email: $e, name: "User A", password: "valid-password-1"}')"
cv_http POST /api/users "$BODY_A"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating user A: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ID_A="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$ID_A" ] || cv_fail "Given failed: missing id for user A" $LINENO

cv_prereq "create user B" $LINENO
BODY_B="$(jq -n --arg e "$EMAIL_B" '{email: $e, name: "User B", password: "valid-password-2"}')"
cv_http POST /api/users "$BODY_B"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating user B: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ID_B="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$ID_B" ] || cv_fail "Given failed: missing id for user B" $LINENO

# When
cv_step When "PATCH user B with user A's email in different case, then PATCH user B with own email in different case" $LINENO
PATCH_CONFLICT_BODY="$(jq -n --arg e "$EMAIL_A_ALT" '{email: $e}')"
cv_http PATCH "/api/users/${ID_B}" "$PATCH_CONFLICT_BODY"
S_CONFLICT="$CV_HTTP_STATUS"
B_CONFLICT="$CV_HTTP_BODY"

PATCH_SELF_BODY="$(jq -n --arg e "$EMAIL_B_ALT" '{email: $e}')"
cv_http PATCH "/api/users/${ID_B}" "$PATCH_SELF_BODY"
S_SELF="$CV_HTTP_STATUS"
B_SELF="$CV_HTTP_BODY"

# Then
cv_step Then "verify 409 CONFLICT for user A's email, 200 for own email in different case, and emails remain intact" $LINENO
[ "$S_CONFLICT" = "409" ] || cv_fail "updating B to A's email: expected HTTP 409 got $S_CONFLICT: $B_CONFLICT" $LINENO
CONFLICT_CODE="$(printf '%s' "$B_CONFLICT" | jq -r '.error.code // empty')"
[ "$CONFLICT_CODE" = "CONFLICT" ] || cv_fail "expected error.code CONFLICT got '$CONFLICT_CODE': $B_CONFLICT" $LINENO

[ "$S_SELF" = "200" ] || cv_fail "updating B to B's own email in different case: expected HTTP 200 got $S_SELF: $B_SELF" $LINENO
SELF_EMAIL="$(printf '%s' "$B_SELF" | jq -r '.email // empty')"
[ "$SELF_EMAIL" = "$EMAIL_B" ] || cv_fail "expected B's email '$EMAIL_B' got '$SELF_EMAIL'" $LINENO

cv_http GET "/api/users/${ID_B}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET user B to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email')" = "$EMAIL_B" ] || cv_fail "user B email was modified unexpectedly" $LINENO

cv_http GET "/api/users/${ID_A}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET user A to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email')" = "$EMAIL_A" ] || cv_fail "user A email was modified unexpectedly" $LINENO

# Cleanup
cv_step Cleanup "delete user A and user B" $LINENO
if [ -n "$ID_A" ]; then
  cv_http DELETE "/api/users/${ID_A}"
fi
if [ -n "$ID_B" ]; then
  cv_http DELETE "/api/users/${ID_B}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_10"
