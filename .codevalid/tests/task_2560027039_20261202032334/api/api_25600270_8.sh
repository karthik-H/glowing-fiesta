#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="badpatch_${SUFFIX}@example.com"
USER_NAME="Bad Patch ${SUFFIX}"
USER_ID=""

# Given
cv_step Given "create an existing valid user" $LINENO
CREATE_BODY="$(jq -n --arg e "$USER_EMAIL" --arg n "$USER_NAME" '{email: $e, name: $n, password: "valid-password-1"}')"
cv_http POST /api/users "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
USER_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$USER_ID" ] || cv_fail "Given failed: missing user id" $LINENO
INITIAL_UPDATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt // empty')"

# When
cv_step When "PATCH /api/users/:id with invalid email, short password, invalid role, and unknown field" $LINENO
cv_http PATCH "/api/users/${USER_ID}" '{"email":"not-an-email"}'
S_EMAIL="$CV_HTTP_STATUS"; B_EMAIL="$CV_HTTP_BODY"

cv_http PATCH "/api/users/${USER_ID}" '{"password":"short"}'
S_PASS="$CV_HTTP_STATUS"; B_PASS="$CV_HTTP_BODY"

cv_http PATCH "/api/users/${USER_ID}" '{"role":"moderator"}'
S_ROLE="$CV_HTTP_STATUS"; B_ROLE="$CV_HTTP_BODY"

cv_http PATCH "/api/users/${USER_ID}" '{"unexpectedKey":"value"}'
S_EXTRA="$CV_HTTP_STATUS"; B_EXTRA="$CV_HTTP_BODY"

# Then
cv_step Then "verify each returns 400 VALIDATION_ERROR with details and stored user is unchanged" $LINENO
assert_patch_validation() {
  local status="$1" body="$2" field="$3" line="$4"
  [ "$status" = "400" ] || cv_fail "PATCH $field: expected HTTP 400 got $status: $body" "$line"
  local code
  code="$(printf '%s' "$body" | jq -r '.error.code // empty')"
  [ "$code" = "VALIDATION_ERROR" ] || cv_fail "PATCH $field: expected VALIDATION_ERROR got '$code': $body" "$line"
  local found
  found="$(printf '%s' "$body" | jq --arg f "$field" '[.error.details[]? | select((.path // "") == $f or ((.message // "") | contains($f)))] | length > 0')"
  [ "$found" = "true" ] || cv_fail "PATCH $field: expected error.details naming '$field': $body" "$line"
}

assert_patch_validation "$S_EMAIL" "$B_EMAIL" "email" $LINENO
assert_patch_validation "$S_PASS" "$B_PASS" "password" $LINENO
assert_patch_validation "$S_ROLE" "$B_ROLE" "role" $LINENO
assert_patch_validation "$S_EXTRA" "$B_EXTRA" "unexpectedKey" $LINENO

cv_http GET "/api/users/${USER_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users/$USER_ID to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email')" = "$USER_EMAIL" ] || cv_fail "stored email changed" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.name')" = "$USER_NAME" ] || cv_fail "stored name changed" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.role')" = "customer" ] || cv_fail "stored role changed" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt')" = "$INITIAL_UPDATED_AT" ] || cv_fail "stored updatedAt changed after rejected PATCHes" $LINENO

# Cleanup
cv_step Cleanup "delete created user" $LINENO
if [ -n "$USER_ID" ]; then
  cv_http DELETE "/api/users/${USER_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_8"
