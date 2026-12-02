#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="pwpatch_${SUFFIX}@example.com"
USER_NAME="Password Patch ${SUFFIX}"
OLD_PASSWORD="old-secret-${SUFFIX}"
NEW_PASSWORD="new-secret-${SUFFIX}"
USER_ID=""

# Given
cv_step Given "create an existing user with known email, name, role and initial password" $LINENO
CREATE_BODY="$(jq -n \
  --arg email "$USER_EMAIL" \
  --arg name "$USER_NAME" \
  --arg password "$OLD_PASSWORD" \
  '{email: $email, name: $name, password: $password, role: "admin"}')"
cv_http POST /api/users "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 creating user got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
USER_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$USER_ID" ] || cv_fail "Given failed: missing id in create response" $LINENO
BEFORE_CREATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.createdAt // empty')"
BEFORE_UPDATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt // empty')"
sleep 0.05

# When
cv_step When "PATCH /api/users/:id with only a new valid password" $LINENO
PATCH_BODY="$(jq -n --arg password "$NEW_PASSWORD" '{password: $password}')"
cv_http PATCH "/api/users/${USER_ID}" "$PATCH_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 200, updatedAt changed, password not exposed, and name/email/role unchanged" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO

HAS_PASS="$(printf '%s' "$WHEN_BODY" | jq 'has("password") or has("passwordHash")')"
[ "$HAS_PASS" = "false" ] || cv_fail "expected no password or passwordHash in PATCH response: $WHEN_BODY" $LINENO
case "$WHEN_BODY" in
  *"$NEW_PASSWORD"*) cv_fail "plain-text new password leaked in PATCH response" $LINENO ;;
esac

AFTER_EMAIL="$(printf '%s' "$WHEN_BODY" | jq -r '.email // empty')"
AFTER_NAME="$(printf '%s' "$WHEN_BODY" | jq -r '.name // empty')"
AFTER_ROLE="$(printf '%s' "$WHEN_BODY" | jq -r '.role // empty')"
AFTER_CREATED_AT="$(printf '%s' "$WHEN_BODY" | jq -r '.createdAt // empty')"
AFTER_UPDATED_AT="$(printf '%s' "$WHEN_BODY" | jq -r '.updatedAt // empty')"

[ "$AFTER_EMAIL" = "$USER_EMAIL" ] || cv_fail "expected email '$USER_EMAIL' unchanged got '$AFTER_EMAIL'" $LINENO
[ "$AFTER_NAME" = "$USER_NAME" ] || cv_fail "expected name '$USER_NAME' unchanged got '$AFTER_NAME'" $LINENO
[ "$AFTER_ROLE" = "admin" ] || cv_fail "expected role 'admin' unchanged got '$AFTER_ROLE'" $LINENO
[ "$AFTER_CREATED_AT" = "$BEFORE_CREATED_AT" ] || cv_fail "expected createdAt unchanged" $LINENO
[ "$AFTER_UPDATED_AT" != "$BEFORE_UPDATED_AT" ] || cv_fail "expected updatedAt to advance after password update (both '$AFTER_UPDATED_AT')" $LINENO

cv_http GET "/api/users/${USER_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users/$USER_ID to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.email')" = "$USER_EMAIL" ] || cv_fail "stored email changed unexpectedly" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.name')" = "$USER_NAME" ] || cv_fail "stored name changed unexpectedly" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.role')" = "admin" ] || cv_fail "stored role changed unexpectedly" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt')" = "$AFTER_UPDATED_AT" ] || cv_fail "stored updatedAt does not match PATCH response" $LINENO

# Cleanup
cv_step Cleanup "delete created user" $LINENO
if [ -n "$USER_ID" ]; then
  cv_http DELETE "/api/users/${USER_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_5"
