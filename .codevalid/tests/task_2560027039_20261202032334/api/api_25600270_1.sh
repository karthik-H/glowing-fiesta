#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
RAW_EMAIL="  Alice.${SUFFIX}@Example.COM  "
EXPECTED_EMAIL="alice.${SUFFIX}@example.com"
USER_NAME="Alice Example ${SUFFIX}"
USER_PASSWORD="correct-horse-${SUFFIX}"
CREATED_ID=""

# Given
cv_step Given "prepare create-user payload with mixed-case padded email and no role" $LINENO
CREATE_BODY="$(jq -n \
  --arg email "$RAW_EMAIL" \
  --arg name "$USER_NAME" \
  --arg password "$USER_PASSWORD" \
  '{email: $email, name: $name, password: $password}')"

# When
cv_step When "POST /api/users with padded mixed-case email, name and password" $LINENO
cv_http POST /api/users "$CREATE_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"
CREATED_ID="$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty' 2>/dev/null || true)"

# Then
cv_step Then "verify 201 response with generated id, timestamps, normalized email and default customer role" $LINENO
[ "$WHEN_STATUS" = "201" ] || cv_fail "expected HTTP 201 got $WHEN_STATUS: $WHEN_BODY" $LINENO
[ -n "$CREATED_ID" ] || cv_fail "expected generated non-empty id in response: $WHEN_BODY" $LINENO

ACTUAL_EMAIL="$(printf '%s' "$WHEN_BODY" | jq -r '.email // empty')"
[ "$ACTUAL_EMAIL" = "$EXPECTED_EMAIL" ] || cv_fail "expected trimmed lower-case email '$EXPECTED_EMAIL' got '$ACTUAL_EMAIL'" $LINENO

ACTUAL_NAME="$(printf '%s' "$WHEN_BODY" | jq -r '.name // empty')"
[ "$ACTUAL_NAME" = "$USER_NAME" ] || cv_fail "expected name '$USER_NAME' got '$ACTUAL_NAME'" $LINENO

ACTUAL_ROLE="$(printf '%s' "$WHEN_BODY" | jq -r '.role // empty')"
[ "$ACTUAL_ROLE" = "customer" ] || cv_fail "expected default role 'customer' got '$ACTUAL_ROLE'" $LINENO

CREATED_AT="$(printf '%s' "$WHEN_BODY" | jq -r '.createdAt // empty')"
UPDATED_AT="$(printf '%s' "$WHEN_BODY" | jq -r '.updatedAt // empty')"
[ -n "$CREATED_AT" ] || cv_fail "expected non-empty createdAt timestamp in response: $WHEN_BODY" $LINENO
[ -n "$UPDATED_AT" ] || cv_fail "expected non-empty updatedAt timestamp in response: $WHEN_BODY" $LINENO

cv_http GET "/api/users/${CREATED_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users/$CREATED_ID to return 200 got $CV_HTTP_STATUS" $LINENO
FETCHED_EMAIL="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email // empty')"
FETCHED_ROLE="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.role // empty')"
[ "$FETCHED_EMAIL" = "$EXPECTED_EMAIL" ] || cv_fail "expected stored email '$EXPECTED_EMAIL' got '$FETCHED_EMAIL'" $LINENO
[ "$FETCHED_ROLE" = "customer" ] || cv_fail "expected stored role 'customer' got '$FETCHED_ROLE'" $LINENO

# Cleanup
cv_step Cleanup "delete created user" $LINENO
if [ -n "$CREATED_ID" ]; then
  cv_http DELETE "/api/users/${CREATED_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_1"
