#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="admin_${SUFFIX}@example.com"
USER_NAME="Admin User ${SUFFIX}"
USER_PASSWORD="admin-pass-${SUFFIX}"
CREATED_ID=""

# Given
cv_step Given "prepare create-user payload with role admin" $LINENO
CREATE_BODY="$(jq -n \
  --arg email "$USER_EMAIL" \
  --arg name "$USER_NAME" \
  --arg password "$USER_PASSWORD" \
  '{email: $email, name: $name, password: $password, role: "admin"}')"

# When
cv_step When "POST /api/users with role admin" $LINENO
cv_http POST /api/users "$CREATE_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"
CREATED_ID="$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty' 2>/dev/null || true)"

# Then
cv_step Then "verify 201 response and persisted user have role admin" $LINENO
[ "$WHEN_STATUS" = "201" ] || cv_fail "expected HTTP 201 got $WHEN_STATUS: $WHEN_BODY" $LINENO
[ -n "$CREATED_ID" ] || cv_fail "expected non-empty id in response: $WHEN_BODY" $LINENO

ACTUAL_ROLE="$(printf '%s' "$WHEN_BODY" | jq -r '.role // empty')"
[ "$ACTUAL_ROLE" = "admin" ] || cv_fail "expected role 'admin' got '$ACTUAL_ROLE'" $LINENO

cv_http GET "/api/users/${CREATED_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users/$CREATED_ID to return 200 got $CV_HTTP_STATUS" $LINENO
FETCHED_ROLE="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.role // empty')"
[ "$FETCHED_ROLE" = "admin" ] || cv_fail "expected stored role 'admin' got '$FETCHED_ROLE'" $LINENO

# Cleanup
cv_step Cleanup "delete created admin user" $LINENO
if [ -n "$CREATED_ID" ]; then
  cv_http DELETE "/api/users/${CREATED_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_2"
