#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
UNKNOWN_ID="missing-patch-${SUFFIX}"
GHOST_NAME="Ghost_${SUFFIX}"

# Given
cv_step Given "prepare an unknown user id and a valid PATCH payload" $LINENO
PATCH_BODY="$(jq -n --arg n "$GHOST_NAME" '{name: $n}')"

# When
cv_step When "PATCH /api/users/:id for the unknown id" $LINENO
cv_http PATCH "/api/users/${UNKNOWN_ID}" "$PATCH_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 404 NOT_FOUND and that no user was created" $LINENO
[ "$WHEN_STATUS" = "404" ] || cv_fail "expected HTTP 404 got $WHEN_STATUS: $WHEN_BODY" $LINENO
ERR_CODE="$(printf '%s' "$WHEN_BODY" | jq -r '.error.code // empty')"
[ "$ERR_CODE" = "NOT_FOUND" ] || cv_fail "expected error.code NOT_FOUND got '$ERR_CODE': $WHEN_BODY" $LINENO

cv_http GET "/api/users/${UNKNOWN_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected GET /api/users/$UNKNOWN_ID to return 404 got $CV_HTTP_STATUS" $LINENO

cv_http GET "/api/users?search=${GHOST_NAME}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users?search=${GHOST_NAME} to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "expected no user created by PATCH on unknown id: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "no resources to clean up" $LINENO
echo "no resources created"

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_15"
