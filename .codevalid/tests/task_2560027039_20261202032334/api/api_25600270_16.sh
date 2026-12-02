#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="delete_${SUFFIX}@example.com"
USER_NAME="Delete Me ${SUFFIX}"
USER_ID=""

# Given
cv_step Given "create an existing user to delete" $LINENO
CREATE_BODY="$(jq -n --arg e "$USER_EMAIL" --arg n "$USER_NAME" '{email: $e, name: $n, password: "valid-password-1"}')"
cv_http POST /api/users "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
USER_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$USER_ID" ] || cv_fail "Given failed: missing id" $LINENO

# When
cv_step When "DELETE /api/users/:id for the existing user" $LINENO
cv_http DELETE "/api/users/${USER_ID}"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 204, subsequent GET returns 404, and user no longer appears in list" $LINENO
[ "$WHEN_STATUS" = "204" ] || cv_fail "expected HTTP 204 got $WHEN_STATUS: $WHEN_BODY" $LINENO

cv_http GET "/api/users/${USER_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected GET after DELETE to return 404 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/users?search=${SUFFIX}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users?search=${SUFFIX} to return 200 got $CV_HTTP_STATUS" $LINENO
FOUND="$(printf '%s' "$CV_HTTP_BODY" | jq --arg id "$USER_ID" '[.items[] | select(.id == $id)] | length')"
[ "$FOUND" = "0" ] || cv_fail "deleted user $USER_ID still appears in list: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "ensure deleted user does not remain" $LINENO
if [ -n "$USER_ID" ]; then
  cv_http DELETE "/api/users/${USER_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_16"
