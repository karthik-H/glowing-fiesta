#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
CREATED_IDS=()

# Given
cv_step Given "prepare invalid create payloads for malformed email, invalid role, and unknown field" $LINENO
BAD_EMAIL_BODY="$(jq -n --arg name "BadEmail ${SUFFIX}" '{email: "not-a-valid-email", name: $name, password: "valid-password-1"}')"
BAD_ROLE_BODY="$(jq -n --arg email "badrole_${SUFFIX}@example.com" --arg name "BadRole ${SUFFIX}" '{email: $email, name: $name, password: "valid-password-1", role: "superadmin"}')"
EXTRA_FIELD_BODY="$(jq -n --arg email "extra_${SUFFIX}@example.com" --arg name "Extra ${SUFFIX}" '{email: $email, name: $name, password: "valid-password-1", unknownExtraField: "nope"}')"

# When
cv_step When "POST /api/users with malformed email, invalid role, and unknown field" $LINENO
cv_http POST /api/users "$BAD_EMAIL_BODY"
S_EMAIL="$CV_HTTP_STATUS"; B_EMAIL="$CV_HTTP_BODY"
id1="$(printf '%s' "$B_EMAIL" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$id1" ] && CREATED_IDS+=("$id1")

cv_http POST /api/users "$BAD_ROLE_BODY"
S_ROLE="$CV_HTTP_STATUS"; B_ROLE="$CV_HTTP_BODY"
id2="$(printf '%s' "$B_ROLE" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$id2" ] && CREATED_IDS+=("$id2")

cv_http POST /api/users "$EXTRA_FIELD_BODY"
S_EXTRA="$CV_HTTP_STATUS"; B_EXTRA="$CV_HTTP_BODY"
id3="$(printf '%s' "$B_EXTRA" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$id3" ] && CREATED_IDS+=("$id3")

# Then
cv_step Then "verify each returns 400 VALIDATION_ERROR naming the offending field and no user is created" $LINENO
assert_validation_field() {
  local status="$1" body="$2" field="$3" line="$4"
  [ "$status" = "400" ] || cv_fail "$field: expected HTTP 400 got $status: $body" "$line"
  local code
  code="$(printf '%s' "$body" | jq -r '.error.code // empty')"
  [ "$code" = "VALIDATION_ERROR" ] || cv_fail "$field: expected VALIDATION_ERROR got '$code': $body" "$line"
  local found
  found="$(printf '%s' "$body" | jq --arg f "$field" '[.error.details[]? | select((.path // "") == $f or ((.message // "") | contains($f)))] | length > 0')"
  [ "$found" = "true" ] || cv_fail "$field: expected error.details to name '$field': $body" "$line"
}

assert_validation_field "$S_EMAIL" "$B_EMAIL" "email" $LINENO
assert_validation_field "$S_ROLE" "$B_ROLE" "role" $LINENO
assert_validation_field "$S_EXTRA" "$B_EXTRA" "unknownExtraField" $LINENO

cv_http GET "/api/users?search=${SUFFIX}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/users?search=${SUFFIX} to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "expected 0 users created got: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "remove any accidentally created users" $LINENO
for uid in "${CREATED_IDS[@]}"; do
  cv_http DELETE "/api/users/${uid}"
done

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_7"
