#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
CREATED_IDS=()

# Given
cv_step Given "record baseline user count and create three users" $LINENO
cv_prereq "get baseline user count" $LINENO
cv_http GET /api/users
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "Given failed: baseline GET /api/users returned $CV_HTTP_STATUS" $LINENO
BEFORE_TOTAL="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')"

for i in 1 2 3; do
  cv_prereq "create user $i" $LINENO
  BODY="$(jq -n --arg e "list${i}_${SUFFIX}@example.com" --arg n "List User ${i} ${SUFFIX}" '{email: $e, name: $n, password: "valid-password-1"}')"
  cv_http POST /api/users "$BODY"
  [ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating user $i: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
  uid="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
  [ -n "$uid" ] || cv_fail "Given failed: missing id for user $i" $LINENO
  CREATED_IDS+=("$uid")
done

# When
cv_step When "GET /api/users to list users with paging fields" $LINENO
cv_http GET /api/users
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 200 with items, total, limit, offset and total equals total number of users" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO

SHAPE_OK="$(printf '%s' "$WHEN_BODY" | jq '(.items | type == "array") and (.total | type == "number") and (.limit | type == "number") and (.offset | type == "number")')"
[ "$SHAPE_OK" = "true" ] || cv_fail "expected { items, total, limit, offset } shape got: $WHEN_BODY" $LINENO

EXPECTED_TOTAL=$((BEFORE_TOTAL + 3))
ACTUAL_TOTAL="$(printf '%s' "$WHEN_BODY" | jq -r '.total')"
ACTUAL_LIMIT="$(printf '%s' "$WHEN_BODY" | jq -r '.limit')"
ACTUAL_OFFSET="$(printf '%s' "$WHEN_BODY" | jq -r '.offset')"
[ "$ACTUAL_TOTAL" = "$EXPECTED_TOTAL" ] || cv_fail "expected total=$EXPECTED_TOTAL got total=$ACTUAL_TOTAL" $LINENO
[ "$ACTUAL_OFFSET" = "0" ] || cv_fail "expected default offset=0 got $ACTUAL_OFFSET" $LINENO
[ "$ACTUAL_LIMIT" -ge 1 ] || cv_fail "expected positive limit got $ACTUAL_LIMIT" $LINENO

if [ "$EXPECTED_TOTAL" -le "$ACTUAL_LIMIT" ]; then
  ITEMS_LEN="$(printf '%s' "$WHEN_BODY" | jq '.items | length')"
  [ "$ITEMS_LEN" = "$EXPECTED_TOTAL" ] || cv_fail "expected items length $EXPECTED_TOTAL got $ITEMS_LEN" $LINENO
  for uid in "${CREATED_IDS[@]}"; do
    PRESENT="$(printf '%s' "$WHEN_BODY" | jq --arg id "$uid" '[.items[] | select(.id == $id)] | length')"
    [ "$PRESENT" = "1" ] || cv_fail "expected created user $uid in items: $WHEN_BODY" $LINENO
  done
fi

# Cleanup
cv_step Cleanup "delete created users" $LINENO
for uid in "${CREATED_IDS[@]}"; do
  cv_http DELETE "/api/users/${uid}"
done

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_17"
