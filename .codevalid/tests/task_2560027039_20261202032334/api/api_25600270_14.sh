#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="emptypatch_${SUFFIX}@example.com"
USER_NAME="Empty Patch ${SUFFIX}"
USER_ID=""

# Given
cv_step Given "create an existing user" $LINENO
CREATE_BODY="$(jq -n --arg e "$USER_EMAIL" --arg n "$USER_NAME" '{email: $e, name: $n, password: "valid-password-1"}')"
cv_http POST /api/users "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
USER_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$USER_ID" ] || cv_fail "Given failed: missing id" $LINENO
INITIAL_UPDATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt // empty')"

# When
cv_step When "PATCH /api/users/:id with an empty JSON body" $LINENO
cv_http PATCH "/api/users/${USER_ID}" '{}'
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 400 response and that the user is unchanged" $LINENO
[ "$WHEN_STATUS" = "400" ] || cv_fail "expected HTTP 400 got $WHEN_STATUS: $WHEN_BODY" $LINENO
ERR_CODE="$(printf '%s' "$WHEN_BODY" | jq -r '.error.code // empty')"
[ "$ERR_CODE" = "VALIDATION_ERROR" ] || cv_fail "expected error.code VALIDATION_ERROR got '$ERR_CODE': $WHEN_BODY" $LINENO

cv_http GET "/api/users/${USER_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users/$USER_ID to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email')" = "$USER_EMAIL" ] || cv_fail "email changed after empty PATCH" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.name')" = "$USER_NAME" ] || cv_fail "name changed after empty PATCH" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.role')" = "customer" ] || cv_fail "role changed after empty PATCH" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt')" = "$INITIAL_UPDATED_AT" ] || cv_fail "updatedAt changed after empty PATCH" $LINENO

# Cleanup
cv_step Cleanup "delete created user" $LINENO
if [ -n "$USER_ID" ]; then
  cv_http DELETE "/api/users/${USER_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_14"
