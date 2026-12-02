#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PW_7="1234567"
PW_8="12345678"
PW_128="$(printf 'a%.0s' $(seq 1 128))"
PW_129="$(printf 'a%.0s' $(seq 1 129))"
EMAIL_7="pw7_${SUFFIX}@example.com"
EMAIL_8="pw8_${SUFFIX}@example.com"
EMAIL_128="pw128_${SUFFIX}@example.com"
EMAIL_129="pw129_${SUFFIX}@example.com"
CREATED_IDS=()

# Given
cv_step Given "prepare create payloads with 7, 8, 128 and 129 character passwords" $LINENO
BODY_7="$(jq -n --arg e "$EMAIL_7" --arg p "$PW_7" '{email: $e, name: "User 7", password: $p}')"
BODY_8="$(jq -n --arg e "$EMAIL_8" --arg p "$PW_8" '{email: $e, name: "User 8", password: $p}')"
BODY_128="$(jq -n --arg e "$EMAIL_128" --arg p "$PW_128" '{email: $e, name: "User 128", password: $p}')"
BODY_129="$(jq -n --arg e "$EMAIL_129" --arg p "$PW_129" '{email: $e, name: "User 129", password: $p}')"

# When
cv_step When "POST /api/users with 7, 129, 8 and 128 character passwords" $LINENO
cv_http POST /api/users "$BODY_7"
S_7="$CV_HTTP_STATUS"; B_7="$CV_HTTP_BODY"
id7="$(printf '%s' "$B_7" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$id7" ] && CREATED_IDS+=("$id7")

cv_http POST /api/users "$BODY_129"
S_129="$CV_HTTP_STATUS"; B_129="$CV_HTTP_BODY"
id129="$(printf '%s' "$B_129" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$id129" ] && CREATED_IDS+=("$id129")

cv_http POST /api/users "$BODY_8"
S_8="$CV_HTTP_STATUS"; B_8="$CV_HTTP_BODY"
ID_8="$(printf '%s' "$B_8" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$ID_8" ] && CREATED_IDS+=("$ID_8")

cv_http POST /api/users "$BODY_128"
S_128="$CV_HTTP_STATUS"; B_128="$CV_HTTP_BODY"
ID_128="$(printf '%s' "$B_128" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$ID_128" ] && CREATED_IDS+=("$ID_128")

# Then
cv_step Then "verify 7 and 129 char passwords return 400 VALIDATION_ERROR on password, and 8 and 128 return 201" $LINENO
for label_status_body in "7|${S_7}|${B_7}" "129|${S_129}|${B_129}"; do
  lbl="${label_status_body%%|*}"
  rest="${label_status_body#*|}"
  st="${rest%%|*}"
  bd="${rest#*|}"
  [ "$st" = "400" ] || cv_fail "${lbl}-char password: expected HTTP 400 got $st: $bd" $LINENO
  code="$(printf '%s' "$bd" | jq -r '.error.code // empty')"
  [ "$code" = "VALIDATION_ERROR" ] || cv_fail "${lbl}-char password: expected VALIDATION_ERROR got '$code': $bd" $LINENO
  has_pw="$(printf '%s' "$bd" | jq '[.error.details[]? | select(.path == "password")] | length > 0')"
  [ "$has_pw" = "true" ] || cv_fail "${lbl}-char password: expected error.details on password field: $bd" $LINENO
done

[ "$S_8" = "201" ] || cv_fail "8-char password: expected HTTP 201 got $S_8: $B_8" $LINENO
[ -n "$ID_8" ] || cv_fail "8-char password: expected non-empty id" $LINENO
[ "$S_128" = "201" ] || cv_fail "128-char password: expected HTTP 201 got $S_128: $B_128" $LINENO
[ -n "$ID_128" ] || cv_fail "128-char password: expected non-empty id" $LINENO

cv_http GET "/api/users?search=pw7_${SUFFIX}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected 200 searching pw7 user" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "7-char password user should not have been created" $LINENO

cv_http GET "/api/users?search=pw129_${SUFFIX}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected 200 searching pw129 user" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "129-char password user should not have been created" $LINENO

cv_http GET "/api/users/${ID_8}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected 8-char password user to be persisted" $LINENO
cv_http GET "/api/users/${ID_128}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected 128-char password user to be persisted" $LINENO

# Cleanup
cv_step Cleanup "delete created users" $LINENO
for uid in "${CREATED_IDS[@]}"; do
  cv_http DELETE "/api/users/${uid}"
done

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_6"
