#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
NEEDLE_LOWER="needle${SUFFIX}"
NEEDLE_QUERY="NeEdLe${SUFFIX}"
ID_NAME_MATCH=""
ID_EMAIL_MATCH=""
ID_NO_MATCH=""

# Given
cv_step Given "create users matching by name, matching by email, and matching neither" $LINENO
cv_prereq "create user matching by name" $LINENO
BODY1="$(jq -n --arg e "first_${SUFFIX}@example.com" --arg n "Prefix ${NEEDLE_LOWER} Suffix" '{email: $e, name: $n, password: "valid-password-1"}')"
cv_http POST /api/users "$BODY1"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating name-match user: HTTP $CV_HTTP_STATUS" $LINENO
ID_NAME_MATCH="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id')"

cv_prereq "create user matching by email" $LINENO
BODY2="$(jq -n --arg e "mail.${NEEDLE_LOWER}.end@example.com" --arg n "Second Person" '{email: $e, name: $n, password: "valid-password-1"}')"
cv_http POST /api/users "$BODY2"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating email-match user: HTTP $CV_HTTP_STATUS" $LINENO
ID_EMAIL_MATCH="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id')"

cv_prereq "create user matching neither" $LINENO
BODY3="$(jq -n --arg e "other_${SUFFIX}@example.com" --arg n "Unrelated Person" '{email: $e, name: $n, password: "valid-password-1"}')"
cv_http POST /api/users "$BODY3"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating non-matching user: HTTP $CV_HTTP_STATUS" $LINENO
ID_NO_MATCH="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id')"

# When
cv_step When "GET /api/users?search=${NEEDLE_QUERY} with mixed-case search term" $LINENO
cv_http GET "/api/users?search=${NEEDLE_QUERY}"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify both name-matching and email-matching users are returned and non-matching user is excluded" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO

TOTAL="$(printf '%s' "$WHEN_BODY" | jq -r '.total')"
[ "$TOTAL" = "2" ] || cv_fail "expected total=2 got total=$TOTAL: $WHEN_BODY" $LINENO

ITEMS_LEN="$(printf '%s' "$WHEN_BODY" | jq '.items | length')"
[ "$ITEMS_LEN" = "2" ] || cv_fail "expected 2 items got $ITEMS_LEN: $WHEN_BODY" $LINENO

HAS_NAME="$(printf '%s' "$WHEN_BODY" | jq --arg id "$ID_NAME_MATCH" '[.items[] | select(.id == $id)] | length')"
[ "$HAS_NAME" = "1" ] || cv_fail "expected name-matching user $ID_NAME_MATCH in search results: $WHEN_BODY" $LINENO

HAS_EMAIL="$(printf '%s' "$WHEN_BODY" | jq --arg id "$ID_EMAIL_MATCH" '[.items[] | select(.id == $id)] | length')"
[ "$HAS_EMAIL" = "1" ] || cv_fail "expected email-matching user $ID_EMAIL_MATCH in search results: $WHEN_BODY" $LINENO

HAS_OTHER="$(printf '%s' "$WHEN_BODY" | jq --arg id "$ID_NO_MATCH" '[.items[] | select(.id == $id)] | length')"
[ "$HAS_OTHER" = "0" ] || cv_fail "non-matching user $ID_NO_MATCH should not appear in search results: $WHEN_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created users" $LINENO
for uid in "$ID_NAME_MATCH" "$ID_EMAIL_MATCH" "$ID_NO_MATCH"; do
  if [ -n "$uid" ]; then
    cv_http DELETE "/api/users/${uid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_19"
