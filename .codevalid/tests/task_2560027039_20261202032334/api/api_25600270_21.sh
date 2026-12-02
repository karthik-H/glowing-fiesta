#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
EXISTING_EMAIL="owner_${SUFFIX}@example.com"
EXISTING_NAME="Owner ${SUFFIX}"
FORCED_ID="forced-id-${SUFFIX}"
HIJACKED_ID="hijacked-id-${SUFFIX}"
FORCED_EMAIL="forced_${SUFFIX}@example.com"
EXISTING_ID=""
EXTRA_CREATED_ID=""

# Given
cv_step Given "create an existing legitimate user" $LINENO
CREATE_OWNER_BODY="$(jq -n --arg e "$EXISTING_EMAIL" --arg n "$EXISTING_NAME" '{email: $e, name: $n, password: "valid-password-1"}')"
cv_http POST /api/users "$CREATE_OWNER_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
EXISTING_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$EXISTING_ID" ] || cv_fail "Given failed: missing id" $LINENO
INITIAL_UPDATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt // empty')"

# When
cv_step When "attempt POST and PATCH supplying passwordHash and id directly" $LINENO
POST_ATTACK_BODY="$(jq -n \
  --arg e "$FORCED_EMAIL" \
  --arg n "Attacker ${SUFFIX}" \
  --arg id "$FORCED_ID" \
  '{email: $e, name: $n, password: "valid-password-2", passwordHash: "scrypt$0000$1111", id: $id}')"
cv_http POST /api/users "$POST_ATTACK_BODY"
S_POST="$CV_HTTP_STATUS"; B_POST="$CV_HTTP_BODY"
EXTRA_CREATED_ID="$(printf '%s' "$B_POST" | jq -r '.id // empty' 2>/dev/null || true)"

PATCH_ATTACK_BODY="$(jq -n \
  --arg id "$HIJACKED_ID" \
  '{passwordHash: "scrypt$dead$beef", id: $id}')"
cv_http PATCH "/api/users/${EXISTING_ID}" "$PATCH_ATTACK_BODY"
S_PATCH="$CV_HTTP_STATUS"; B_PATCH="$CV_HTTP_BODY"

# Then
cv_step Then "verify both requests return 400 VALIDATION_ERROR, no user is created, and existing user is unchanged" $LINENO
[ "$S_POST" = "400" ] || cv_fail "POST with passwordHash/id: expected HTTP 400 got $S_POST: $B_POST" $LINENO
POST_CODE="$(printf '%s' "$B_POST" | jq -r '.error.code // empty')"
[ "$POST_CODE" = "VALIDATION_ERROR" ] || cv_fail "POST with passwordHash/id: expected VALIDATION_ERROR got '$POST_CODE': $B_POST" $LINENO

[ "$S_PATCH" = "400" ] || cv_fail "PATCH with passwordHash/id: expected HTTP 400 got $S_PATCH: $B_PATCH" $LINENO
PATCH_CODE="$(printf '%s' "$B_PATCH" | jq -r '.error.code // empty')"
[ "$PATCH_CODE" = "VALIDATION_ERROR" ] || cv_fail "PATCH with passwordHash/id: expected VALIDATION_ERROR got '$PATCH_CODE': $B_PATCH" $LINENO

cv_http GET "/api/users/${FORCED_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "forced id user should not exist, got HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/users?search=forced_${SUFFIX}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected 200 searching forced email" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "POST attack unexpectedly created a user: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/users/${HIJACKED_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "hijacked id should not exist, got HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/users/${EXISTING_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "existing user should still be fetchable at original id: HTTP $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id')" = "$EXISTING_ID" ] || cv_fail "existing user id changed" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email')" = "$EXISTING_EMAIL" ] || cv_fail "existing user email changed" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.name')" = "$EXISTING_NAME" ] || cv_fail "existing user name changed" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt')" = "$INITIAL_UPDATED_AT" ] || cv_fail "existing user updatedAt changed after rejected PATCH" $LINENO

# Cleanup
cv_step Cleanup "delete created users" $LINENO
for uid in "$EXISTING_ID" "$EXTRA_CREATED_ID" "$FORCED_ID" "$HIJACKED_ID"; do
  if [ -n "$uid" ]; then
    cv_http DELETE "/api/users/${uid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_21"
