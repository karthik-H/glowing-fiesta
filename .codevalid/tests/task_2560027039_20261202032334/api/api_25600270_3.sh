#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
USER_EMAIL="missing_${SUFFIX}@example.com"
USER_NAME="Missing Field ${SUFFIX}"
USER_PASSWORD="valid-pass-${SUFFIX}"
CREATED_IDS=()

# Given
cv_step Given "prepare create payloads omitting email, name, and password respectively" $LINENO
NO_EMAIL_BODY="$(jq -n --arg name "$USER_NAME" --arg password "$USER_PASSWORD" '{name: $name, password: $password}')"
NO_NAME_BODY="$(jq -n --arg email "$USER_EMAIL" --arg password "$USER_PASSWORD" '{email: $email, password: $password}')"
NO_PASSWORD_BODY="$(jq -n --arg email "$USER_EMAIL" --arg name "$USER_NAME" '{email: $email, name: $name}')"

# When
cv_step When "POST /api/users with each required field omitted" $LINENO
cv_http POST /api/users "$NO_EMAIL_BODY"
S_NO_EMAIL="$CV_HTTP_STATUS"; B_NO_EMAIL="$CV_HTTP_BODY"
id1="$(printf '%s' "$B_NO_EMAIL" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$id1" ] && CREATED_IDS+=("$id1")

cv_http POST /api/users "$NO_NAME_BODY"
S_NO_NAME="$CV_HTTP_STATUS"; B_NO_NAME="$CV_HTTP_BODY"
id2="$(printf '%s' "$B_NO_NAME" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$id2" ] && CREATED_IDS+=("$id2")

cv_http POST /api/users "$NO_PASSWORD_BODY"
S_NO_PASS="$CV_HTTP_STATUS"; B_NO_PASS="$CV_HTTP_BODY"
id3="$(printf '%s' "$B_NO_PASS" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$id3" ] && CREATED_IDS+=("$id3")

# Then
cv_step Then "verify each returns 400 VALIDATION_ERROR naming the missing field and no user is created" $LINENO
assert_missing_field() {
  local status="$1" body="$2" field="$3" line="$4"
  [ "$status" = "400" ] || cv_fail "missing $field: expected HTTP 400 got $status: $body" "$line"
  local code
  code="$(printf '%s' "$body" | jq -r '.error.code // empty')"
  [ "$code" = "VALIDATION_ERROR" ] || cv_fail "missing $field: expected error.code VALIDATION_ERROR got '$code': $body" "$line"
  local has_detail
  has_detail="$(printf '%s' "$body" | jq --arg f "$field" '[.error.details[]? | select(.path == $f)] | length > 0')"
  [ "$has_detail" = "true" ] || cv_fail "missing $field: expected error.details entry with path '$field': $body" "$line"
}

assert_missing_field "$S_NO_EMAIL" "$B_NO_EMAIL" "email" $LINENO
assert_missing_field "$S_NO_NAME" "$B_NO_NAME" "name" $LINENO
assert_missing_field "$S_NO_PASS" "$B_NO_PASS" "password" $LINENO

cv_http GET "/api/users?search=${SUFFIX}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users?search=${SUFFIX} to return 200 got $CV_HTTP_STATUS" $LINENO
TOTAL="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')"
[ "$TOTAL" = "0" ] || cv_fail "expected 0 users created for suffix $SUFFIX got total=$TOTAL: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "remove any accidentally created users" $LINENO
for uid in "${CREATED_IDS[@]}"; do
  cv_http DELETE "/api/users/${uid}"
done

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_3"
