#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="patchname_${SUFFIX}@example.com"
OLD_NAME="Original Name ${SUFFIX}"
NEW_NAME="Updated Name ${SUFFIX}"
USER_ID=""

# Given
cv_step Given "create an existing admin user" $LINENO
CREATE_BODY="$(jq -n --arg e "$USER_EMAIL" --arg n "$OLD_NAME" '{email: $e, name: $n, password: "valid-password-1", role: "admin"}')"
cv_http POST /api/users "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
USER_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$USER_ID" ] || cv_fail "Given failed: missing id" $LINENO
CREATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.createdAt // empty')"
BEFORE_UPDATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt // empty')"
sleep 0.05

# When
cv_step When "PATCH /api/users/:id with only a new name" $LINENO
PATCH_BODY="$(jq -n --arg n "$NEW_NAME" '{name: $n}')"
cv_http PATCH "/api/users/${USER_ID}" "$PATCH_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 200 with updated name and unchanged email, role and createdAt" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty')" = "$USER_ID" ] || cv_fail "id changed: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.name // empty')" = "$NEW_NAME" ] || cv_fail "expected name '$NEW_NAME' got: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.email // empty')" = "$USER_EMAIL" ] || cv_fail "email changed unexpectedly: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.role // empty')" = "admin" ] || cv_fail "role changed unexpectedly: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.createdAt // empty')" = "$CREATED_AT" ] || cv_fail "createdAt changed unexpectedly: $WHEN_BODY" $LINENO
AFTER_UPDATED_AT="$(printf '%s' "$WHEN_BODY" | jq -r '.updatedAt // empty')"
[ "$AFTER_UPDATED_AT" != "$BEFORE_UPDATED_AT" ] || cv_fail "expected updatedAt to advance after PATCH" $LINENO

cv_http GET "/api/users/${USER_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users/$USER_ID to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.name')" = "$NEW_NAME" ] || cv_fail "persisted name mismatch" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email')" = "$USER_EMAIL" ] || cv_fail "persisted email mismatch" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.role')" = "admin" ] || cv_fail "persisted role mismatch" $LINENO

# Cleanup
cv_step Cleanup "delete created user" $LINENO
if [ -n "$USER_ID" ]; then
  cv_http DELETE "/api/users/${USER_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_13"
