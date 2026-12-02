#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
ADMIN_IDS=()
CUSTOMER_IDS=()

# Given
cv_step Given "record baseline admin count and create two admins and two customers" $LINENO
cv_prereq "get baseline admin count" $LINENO
cv_http GET "/api/users?role=admin"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "Given failed: baseline GET /api/users?role=admin returned $CV_HTTP_STATUS" $LINENO
BEFORE_ADMINS="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')"

for i in 1 2; do
  cv_prereq "create admin $i" $LINENO
  BODY="$(jq -n --arg e "roleadmin${i}_${SUFFIX}@example.com" --arg n "Admin ${i} ${SUFFIX}" '{email: $e, name: $n, password: "valid-password-1", role: "admin"}')"
  cv_http POST /api/users "$BODY"
  [ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating admin $i: HTTP $CV_HTTP_STATUS" $LINENO
  ADMIN_IDS+=("$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id')")

  cv_prereq "create customer $i" $LINENO
  BODY="$(jq -n --arg e "rolecust${i}_${SUFFIX}@example.com" --arg n "Customer ${i} ${SUFFIX}" '{email: $e, name: $n, password: "valid-password-1", role: "customer"}')"
  cv_http POST /api/users "$BODY"
  [ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating customer $i: HTTP $CV_HTTP_STATUS" $LINENO
  CUSTOMER_IDS+=("$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id')")
done

# When
cv_step When "GET /api/users?role=admin to list only admins" $LINENO
cv_http GET "/api/users?role=admin&limit=100"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify only admins are returned and total counts only admins" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO

EXPECTED_TOTAL=$((BEFORE_ADMINS + 2))
ACTUAL_TOTAL="$(printf '%s' "$WHEN_BODY" | jq -r '.total')"
[ "$ACTUAL_TOTAL" = "$EXPECTED_TOTAL" ] || cv_fail "expected admin total=$EXPECTED_TOTAL got $ACTUAL_TOTAL: $WHEN_BODY" $LINENO

NON_ADMINS="$(printf '%s' "$WHEN_BODY" | jq '[.items[] | select(.role != "admin")] | length')"
[ "$NON_ADMINS" = "0" ] || cv_fail "expected only admin items, found $NON_ADMINS non-admin items: $WHEN_BODY" $LINENO

for uid in "${ADMIN_IDS[@]}"; do
  PRESENT="$(printf '%s' "$WHEN_BODY" | jq --arg id "$uid" '[.items[] | select(.id == $id)] | length')"
  [ "$PRESENT" = "1" ] || cv_fail "expected admin $uid in filtered list: $WHEN_BODY" $LINENO
done

for uid in "${CUSTOMER_IDS[@]}"; do
  PRESENT="$(printf '%s' "$WHEN_BODY" | jq --arg id "$uid" '[.items[] | select(.id == $id)] | length')"
  [ "$PRESENT" = "0" ] || cv_fail "customer $uid should not appear in role=admin list: $WHEN_BODY" $LINENO
done

# Cleanup
cv_step Cleanup "delete created admins and customers" $LINENO
for uid in "${ADMIN_IDS[@]}" "${CUSTOMER_IDS[@]}"; do
  cv_http DELETE "/api/users/${uid}"
done

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_18"
