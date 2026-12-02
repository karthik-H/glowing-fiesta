#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
EMAIL_LOWER="dup_${SUFFIX}@example.com"
EMAIL_MIXED="DUP_${SUFFIX}@Example.COM"
ORIGINAL_NAME="Original User ${SUFFIX}"
FIRST_ID=""
SECOND_ID=""

# Given
cv_step Given "create a user with email ${EMAIL_LOWER}" $LINENO
CREATE_BODY="$(jq -n --arg e "$EMAIL_LOWER" --arg n "$ORIGINAL_NAME" '{email: $e, name: $n, password: "valid-password-1"}')"
cv_http POST /api/users "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
FIRST_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$FIRST_ID" ] || cv_fail "Given failed: missing id" $LINENO

# When
cv_step When "POST /api/users with the same email in different case" $LINENO
DUP_BODY="$(jq -n --arg e "$EMAIL_MIXED" --arg n "Duplicate User ${SUFFIX}" '{email: $e, name: $n, password: "valid-password-2"}')"
cv_http POST /api/users "$DUP_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"
SECOND_ID="$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty' 2>/dev/null || true)"

# Then
cv_step Then "verify 409 CONFLICT and no second user was created" $LINENO
[ "$WHEN_STATUS" = "409" ] || cv_fail "expected HTTP 409 got $WHEN_STATUS: $WHEN_BODY" $LINENO
ERR_CODE="$(printf '%s' "$WHEN_BODY" | jq -r '.error.code // empty')"
[ "$ERR_CODE" = "CONFLICT" ] || cv_fail "expected error.code CONFLICT got '$ERR_CODE': $WHEN_BODY" $LINENO

cv_http GET "/api/users?search=${EMAIL_LOWER}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users to return 200 got $CV_HTTP_STATUS" $LINENO
TOTAL="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')"
[ "$TOTAL" = "1" ] || cv_fail "expected exactly 1 user with email $EMAIL_LOWER got total=$TOTAL: $CV_HTTP_BODY" $LINENO
ONLY_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.items[0].id // empty')"
[ "$ONLY_ID" = "$FIRST_ID" ] || cv_fail "expected original user id '$FIRST_ID' got '$ONLY_ID'" $LINENO

# Cleanup
cv_step Cleanup "delete created users" $LINENO
if [ -n "$FIRST_ID" ]; then
  cv_http DELETE "/api/users/${FIRST_ID}"
fi
if [ -n "$SECOND_ID" ] && [ "$SECOND_ID" != "$FIRST_ID" ]; then
  cv_http DELETE "/api/users/${SECOND_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_9"
