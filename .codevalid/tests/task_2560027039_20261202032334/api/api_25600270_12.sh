#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
UNKNOWN_ID="nonexistent-user-${SUFFIX}"

# Given
cv_step Given "prepare an unknown user id that does not exist" $LINENO
echo "using unknown id: ${UNKNOWN_ID}"

# When
cv_step When "GET /api/users/:id with the unknown id" $LINENO
cv_http GET "/api/users/${UNKNOWN_ID}"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 404 NOT_FOUND" $LINENO
[ "$WHEN_STATUS" = "404" ] || cv_fail "expected HTTP 404 got $WHEN_STATUS: $WHEN_BODY" $LINENO
ERR_CODE="$(printf '%s' "$WHEN_BODY" | jq -r '.error.code // empty')"
[ "$ERR_CODE" = "NOT_FOUND" ] || cv_fail "expected error.code NOT_FOUND got '$ERR_CODE': $WHEN_BODY" $LINENO

# Cleanup
cv_step Cleanup "no resources to clean up" $LINENO
echo "no resources created"

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_12"
