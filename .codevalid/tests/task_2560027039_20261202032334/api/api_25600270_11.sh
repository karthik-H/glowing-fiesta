#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="getone_${SUFFIX}@example.com"
USER_NAME="Get One ${SUFFIX}"
USER_ID=""

# Given
cv_step Given "create an existing user" $LINENO
CREATE_BODY="$(jq -n --arg e "$USER_EMAIL" --arg n "$USER_NAME" '{email: $e, name: $n, password: "valid-password-1", role: "customer"}')"
cv_http POST /api/users "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
USER_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$USER_ID" ] || cv_fail "Given failed: missing id" $LINENO
CREATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.createdAt // empty')"
UPDATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt // empty')"

# When
cv_step When "GET /api/users/:id for the existing user" $LINENO
cv_http GET "/api/users/${USER_ID}"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 200 with matching id, email, name, role and timestamps" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty')" = "$USER_ID" ] || cv_fail "id mismatch: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.email // empty')" = "$USER_EMAIL" ] || cv_fail "email mismatch: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.name // empty')" = "$USER_NAME" ] || cv_fail "name mismatch: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.role // empty')" = "customer" ] || cv_fail "role mismatch: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.createdAt // empty')" = "$CREATED_AT" ] || cv_fail "createdAt mismatch: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.updatedAt // empty')" = "$UPDATED_AT" ] || cv_fail "updatedAt mismatch: $WHEN_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created user" $LINENO
if [ -n "$USER_ID" ]; then
  cv_http DELETE "/api/users/${USER_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_11"
