#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
BOOK1_ID=""
BOOK2_ID=""
TOY_ID=""

# Given
cv_step Given "create products in categories Books and Toys" $LINENO
cv_prereq "create first Books product" $LINENO
BODY1="$(jq -n --arg name "Novel_${SUFFIX}" --arg sku "BK1-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 1500, category: "Books"}')"
cv_http POST /api/products "$BODY1"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating Books product 1: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
BOOK1_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$BOOK1_ID" ] || cv_fail "Given failed: missing book1 id" $LINENO

cv_prereq "create second Books product" $LINENO
BODY2="$(jq -n --arg name "Guide_${SUFFIX}" --arg sku "BK2-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 2200, category: "Books"}')"
cv_http POST /api/products "$BODY2"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating Books product 2: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
BOOK2_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$BOOK2_ID" ] || cv_fail "Given failed: missing book2 id" $LINENO

cv_prereq "create Toys product" $LINENO
BODY3="$(jq -n --arg name "Puzzle_${SUFFIX}" --arg sku "TY1-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 1200, category: "Toys"}')"
cv_http POST /api/products "$BODY3"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating Toys product: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
TOY_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$TOY_ID" ] || cv_fail "Given failed: missing toy id" $LINENO

# When
cv_step When "GET /api/products?category=books using lowercase category filter" $LINENO
cv_http GET "/api/products?category=books"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify only Books products are returned and total counts only matching products" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO

TOTAL="$(printf '%s' "$WHEN_BODY" | jq -r '.total')"
ITEMS_LEN="$(printf '%s' "$WHEN_BODY" | jq '.items | length')"
[ "$TOTAL" = "2" ] || cv_fail "expected total=2 for category=books got $TOTAL: $WHEN_BODY" $LINENO
[ "$ITEMS_LEN" = "2" ] || cv_fail "expected 2 items got $ITEMS_LEN: $WHEN_BODY" $LINENO

HAS_B1="$(printf '%s' "$WHEN_BODY" | jq --arg id "$BOOK1_ID" '[.items[] | select(.id == $id)] | length')"
HAS_B2="$(printf '%s' "$WHEN_BODY" | jq --arg id "$BOOK2_ID" '[.items[] | select(.id == $id)] | length')"
HAS_TOY="$(printf '%s' "$WHEN_BODY" | jq --arg id "$TOY_ID" '[.items[] | select(.id == $id)] | length')"
[ "$HAS_B1" = "1" ] || cv_fail "expected Books product $BOOK1_ID in results: $WHEN_BODY" $LINENO
[ "$HAS_B2" = "1" ] || cv_fail "expected Books product $BOOK2_ID in results: $WHEN_BODY" $LINENO
[ "$HAS_TOY" = "0" ] || cv_fail "Toys product $TOY_ID must not appear in category=books results: $WHEN_BODY" $LINENO

NON_BOOKS="$(printf '%s' "$WHEN_BODY" | jq '[.items[] | select(((.category // "") | ascii_downcase) != "books")] | length')"
[ "$NON_BOOKS" = "0" ] || cv_fail "non-Books item found in category=books response: $WHEN_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created products" $LINENO
for pid in "$BOOK1_ID" "$BOOK2_ID" "$TOY_ID"; do
  if [ -n "$pid" ]; then
    cv_http DELETE "/api/products/${pid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_17"
