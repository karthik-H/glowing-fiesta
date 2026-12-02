#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
SKU_UPPER="ABC-${SUFFIX}"
SKU_LOWER="abc-${SUFFIX}"
FIRST_NAME="FirstSkuProd_${SUFFIX}"
SECOND_NAME="SecondSkuProd_${SUFFIX}"
FIRST_ID=""
SECOND_ID=""

# Given
cv_step Given "create an existing product with uppercase SKU ${SKU_UPPER}" $LINENO
FIRST_BODY="$(jq -n --arg name "$FIRST_NAME" --arg sku "$SKU_UPPER" '{name: $name, sku: $sku, priceCents: 1000}')"
cv_http POST /api/products "$FIRST_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
FIRST_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$FIRST_ID" ] || cv_fail "Given failed: missing product id" $LINENO

# When
cv_step When "POST /api/products with the same SKU in lowercase (${SKU_LOWER})" $LINENO
SECOND_BODY="$(jq -n --arg name "$SECOND_NAME" --arg sku "$SKU_LOWER" '{name: $name, sku: $sku, priceCents: 2000}')"
cv_http POST /api/products "$SECOND_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"
SECOND_ID="$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty' 2>/dev/null || true)"

# Then
cv_step Then "verify 409 CONFLICT and that no second product was stored" $LINENO
[ "$WHEN_STATUS" = "409" ] || cv_fail "expected HTTP 409 got $WHEN_STATUS: $WHEN_BODY" $LINENO
ERR_CODE="$(printf '%s' "$WHEN_BODY" | jq -r '.error.code // empty')"
[ "$ERR_CODE" = "CONFLICT" ] || cv_fail "expected error.code CONFLICT got '$ERR_CODE': $WHEN_BODY" $LINENO

cv_http GET "/api/products?search=${SECOND_NAME}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "conflicting product was stored unexpectedly: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/products/${FIRST_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected original product to remain fetchable: HTTP $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.sku // empty')" = "$SKU_UPPER" ] || cv_fail "original product SKU changed: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created products" $LINENO
if [ -n "$FIRST_ID" ]; then
  cv_http DELETE "/api/products/${FIRST_ID}"
fi
if [ -n "$SECOND_ID" ] && [ "$SECOND_ID" != "$FIRST_ID" ]; then
  cv_http DELETE "/api/products/${SECOND_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_10"
