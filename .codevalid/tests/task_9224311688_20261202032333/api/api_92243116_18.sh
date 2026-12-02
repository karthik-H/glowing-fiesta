#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
TERM_LOWER="quartz${SUFFIX}"
TERM_QUERY="QuArTz${SUFFIX}"
ID_NAME=""
ID_DESC=""
ID_NONE=""

# Given
cv_step Given "create products with search term in name, only in description, and in neither" $LINENO
cv_prereq "create product with term in name" $LINENO
BODY1="$(jq -n --arg name "Vintage ${TERM_LOWER} Watch" --arg sku "SN1-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 5000, description: "Classic timepiece"}')"
cv_http POST /api/products "$BODY1"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating name-match product: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ID_NAME="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$ID_NAME" ] || cv_fail "Given failed: missing id for name-match product" $LINENO

cv_prereq "create product with term only in description" $LINENO
BODY2="$(jq -n --arg sku "SN2-${SUFFIX}" --arg desc "Precision ${TERM_LOWER} movement inside" '{name: "Wall Clock", sku: $sku, priceCents: 3000, description: $desc}')"
cv_http POST /api/products "$BODY2"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating description-match product: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ID_DESC="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$ID_DESC" ] || cv_fail "Given failed: missing id for description-match product" $LINENO

cv_prereq "create product with term in neither name nor description" $LINENO
BODY3="$(jq -n --arg sku "SN3-${SUFFIX}" '{name: "Wooden Spoon", sku: $sku, priceCents: 600, description: "Carved beechwood utensil"}')"
cv_http POST /api/products "$BODY3"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating non-matching product: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ID_NONE="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$ID_NONE" ] || cv_fail "Given failed: missing id for non-matching product" $LINENO

# When
cv_step When "GET /api/products?search=${TERM_QUERY}" $LINENO
cv_http GET "/api/products?search=${TERM_QUERY}"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify both name-matching and description-matching products are returned and non-matching product is excluded" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO

TOTAL="$(printf '%s' "$WHEN_BODY" | jq -r '.total')"
ITEMS_LEN="$(printf '%s' "$WHEN_BODY" | jq '.items | length')"
[ "$TOTAL" = "2" ] || cv_fail "expected total=2 got $TOTAL: $WHEN_BODY" $LINENO
[ "$ITEMS_LEN" = "2" ] || cv_fail "expected 2 items got $ITEMS_LEN: $WHEN_BODY" $LINENO

HAS_NAME="$(printf '%s' "$WHEN_BODY" | jq --arg id "$ID_NAME" '[.items[] | select(.id == $id)] | length')"
HAS_DESC="$(printf '%s' "$WHEN_BODY" | jq --arg id "$ID_DESC" '[.items[] | select(.id == $id)] | length')"
HAS_NONE="$(printf '%s' "$WHEN_BODY" | jq --arg id "$ID_NONE" '[.items[] | select(.id == $id)] | length')"

[ "$HAS_NAME" = "1" ] || cv_fail "expected name-matching product $ID_NAME in results: $WHEN_BODY" $LINENO
[ "$HAS_DESC" = "1" ] || cv_fail "expected description-matching product $ID_DESC in results: $WHEN_BODY" $LINENO
[ "$HAS_NONE" = "0" ] || cv_fail "non-matching product $ID_NONE must be excluded: $WHEN_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created products" $LINENO
for pid in "$ID_NAME" "$ID_DESC" "$ID_NONE"; do
  if [ -n "$pid" ]; then
    cv_http DELETE "/api/products/${pid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_18"
