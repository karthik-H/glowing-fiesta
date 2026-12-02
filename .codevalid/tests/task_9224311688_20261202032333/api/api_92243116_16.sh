#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
CREATED_IDS=()

# Given
cv_step Given "create 3 products so limit boundaries and offset slicing can be verified" $LINENO
for i in 1 2 3; do
  cv_prereq "create product $i" $LINENO
  BODY="$(jq -n --arg name "BoundProd_${SUFFIX}_${i}" --arg sku "BND-${SUFFIX}-${i}" --argjson price "$((500 * i))" '{name: $name, sku: $sku, priceCents: $price}')"
  cv_http POST /api/products "$BODY"
  [ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating product $i: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
  PID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
  [ -n "$PID" ] || cv_fail "Given failed: missing id for product $i" $LINENO
  CREATED_IDS+=("$PID")
done

# When
cv_step When "GET /api/products with limit=1, limit=100, limit=0, limit=101, and limit=2&offset=1" $LINENO
cv_http GET "/api/products?limit=1"
S_L1="$CV_HTTP_STATUS"; B_L1="$CV_HTTP_BODY"

cv_http GET "/api/products?limit=100"
S_L100="$CV_HTTP_STATUS"; B_L100="$CV_HTTP_BODY"

cv_http GET "/api/products?limit=0"
S_L0="$CV_HTTP_STATUS"; B_L0="$CV_HTTP_BODY"

cv_http GET "/api/products?limit=101"
S_L101="$CV_HTTP_STATUS"; B_L101="$CV_HTTP_BODY"

cv_http GET "/api/products?limit=2&offset=1"
S_OFF="$CV_HTTP_STATUS"; B_OFF="$CV_HTTP_BODY"

# Then
cv_step Then "verify limit=1 and limit=100 succeed, limit=0 and limit=101 return 400, and offset slices items while keeping full total" $LINENO
[ "$S_L1" = "200" ] || cv_fail "limit=1: expected HTTP 200 got $S_L1: $B_L1" $LINENO
[ "$(printf '%s' "$B_L1" | jq -r '.limit')" = "1" ] || cv_fail "limit=1: expected limit=1 in response: $B_L1" $LINENO
[ "$(printf '%s' "$B_L1" | jq '.items | length')" = "1" ] || cv_fail "limit=1: expected 1 item: $B_L1" $LINENO

[ "$S_L100" = "200" ] || cv_fail "limit=100: expected HTTP 200 got $S_L100: $B_L100" $LINENO
[ "$(printf '%s' "$B_L100" | jq -r '.limit')" = "100" ] || cv_fail "limit=100: expected limit=100 in response: $B_L100" $LINENO
FULL_TOTAL="$(printf '%s' "$B_L100" | jq -r '.total')"
[ "$FULL_TOTAL" -ge 3 ] || cv_fail "limit=100: expected total >= 3 got $FULL_TOTAL: $B_L100" $LINENO

[ "$S_L0" = "400" ] || cv_fail "limit=0: expected HTTP 400 got $S_L0: $B_L0" $LINENO
[ "$(printf '%s' "$B_L0" | jq -r '.error.code // empty')" = "VALIDATION_ERROR" ] || cv_fail "limit=0: expected VALIDATION_ERROR: $B_L0" $LINENO

[ "$S_L101" = "400" ] || cv_fail "limit=101: expected HTTP 400 got $S_L101: $B_L101" $LINENO
[ "$(printf '%s' "$B_L101" | jq -r '.error.code // empty')" = "VALIDATION_ERROR" ] || cv_fail "limit=101: expected VALIDATION_ERROR: $B_L101" $LINENO

[ "$S_OFF" = "200" ] || cv_fail "offset=1: expected HTTP 200 got $S_OFF: $B_OFF" $LINENO
[ "$(printf '%s' "$B_OFF" | jq -r '.offset')" = "1" ] || cv_fail "offset=1: expected offset=1 in response: $B_OFF" $LINENO
[ "$(printf '%s' "$B_OFF" | jq -r '.limit')" = "2" ] || cv_fail "offset=1: expected limit=2 in response: $B_OFF" $LINENO
[ "$(printf '%s' "$B_OFF" | jq -r '.total')" = "$FULL_TOTAL" ] || cv_fail "offset=1: expected total=$FULL_TOTAL got $(printf '%s' "$B_OFF" | jq -r '.total'): $B_OFF" $LINENO
[ "$(printf '%s' "$B_OFF" | jq '.items | length')" = "2" ] || cv_fail "offset=1: expected 2 items: $B_OFF" $LINENO

EXPECTED_ID_1="$(printf '%s' "$B_L100" | jq -r '.items[1].id')"
EXPECTED_ID_2="$(printf '%s' "$B_L100" | jq -r '.items[2].id')"
ACTUAL_ID_1="$(printf '%s' "$B_OFF" | jq -r '.items[0].id')"
ACTUAL_ID_2="$(printf '%s' "$B_OFF" | jq -r '.items[1].id')"
[ "$ACTUAL_ID_1" = "$EXPECTED_ID_1" ] || cv_fail "offset=1 item[0] mismatch: expected $EXPECTED_ID_1 got $ACTUAL_ID_1" $LINENO
[ "$ACTUAL_ID_2" = "$EXPECTED_ID_2" ] || cv_fail "offset=1 item[1] mismatch: expected $EXPECTED_ID_2 got $ACTUAL_ID_2" $LINENO

# Cleanup
cv_step Cleanup "delete created products" $LINENO
for pid in "${CREATED_IDS[@]:-}"; do
  if [ -n "$pid" ]; then
    cv_http DELETE "/api/products/${pid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_16"
