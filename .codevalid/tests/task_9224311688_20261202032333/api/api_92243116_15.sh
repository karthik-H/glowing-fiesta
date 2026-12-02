#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
CREATED_IDS=()
BASE_TOTAL=0

# Given
cv_step Given "seed more than 20 products so default pagination is exercised" $LINENO
cv_prereq "read baseline product total" $LINENO
cv_http GET /api/products
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "Given failed reading baseline total: HTTP $CV_HTTP_STATUS" $LINENO
BASE_TOTAL="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')"

cv_prereq "create 22 products" $LINENO
for i in $(seq 1 22); do
  BODY="$(jq -n --arg name "PageProd_${SUFFIX}_${i}" --arg sku "PG-${SUFFIX}-${i}" --argjson price "$((1000 + i))" '{name: $name, sku: $sku, priceCents: $price}')"
  cv_http POST /api/products "$BODY"
  [ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating product $i: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
  PID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
  [ -n "$PID" ] || cv_fail "Given failed: missing id for product $i" $LINENO
  CREATED_IDS+=("$PID")
done
EXPECTED_TOTAL=$((BASE_TOTAL + 22))

# When
cv_step When "GET /api/products with no query parameters" $LINENO
cv_http GET /api/products
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 200 response with items capped at 20, full total, limit 20 and offset 0" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO

ITEMS_LEN="$(printf '%s' "$WHEN_BODY" | jq '.items | length')"
TOTAL="$(printf '%s' "$WHEN_BODY" | jq -r '.total')"
LIMIT="$(printf '%s' "$WHEN_BODY" | jq -r '.limit')"
OFFSET="$(printf '%s' "$WHEN_BODY" | jq -r '.offset')"

[ "$LIMIT" = "20" ] || cv_fail "expected default limit 20 got $LIMIT: $WHEN_BODY" $LINENO
[ "$OFFSET" = "0" ] || cv_fail "expected default offset 0 got $OFFSET: $WHEN_BODY" $LINENO
[ "$TOTAL" = "$EXPECTED_TOTAL" ] || cv_fail "expected total $EXPECTED_TOTAL got $TOTAL: $WHEN_BODY" $LINENO
[ "$ITEMS_LEN" = "20" ] || cv_fail "expected 20 items in default page got $ITEMS_LEN: $WHEN_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete all 22 created products" $LINENO
for pid in "${CREATED_IDS[@]:-}"; do
  if [ -n "$pid" ]; then
    cv_http DELETE "/api/products/${pid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_15"
