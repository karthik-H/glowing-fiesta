#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PROD_NAME="PatchValidProd_${SUFFIX}"
PROD_SKU="PV-${SUFFIX}"
PRODUCT_ID=""
INITIAL_BODY=""

# Given
cv_step Given "create an existing product before attempting invalid PATCH requests" $LINENO
CREATE_BODY="$(jq -n --arg name "$PROD_NAME" --arg sku "$PROD_SKU" '{name: $name, sku: $sku, priceCents: 1200, stock: 15}')"
cv_http POST /api/products "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
INITIAL_BODY="$CV_HTTP_BODY"
PRODUCT_ID="$(printf '%s' "$INITIAL_BODY" | jq -r '.id // empty')"
[ -n "$PRODUCT_ID" ] || cv_fail "Given failed: missing product id" $LINENO

# When
cv_step When "PATCH /api/products/:id with negative stock and with an unknown field" $LINENO
cv_http PATCH "/api/products/${PRODUCT_ID}" '{"stock": -5}'
S_NEG="$CV_HTTP_STATUS"
B_NEG="$CV_HTTP_BODY"

cv_http PATCH "/api/products/${PRODUCT_ID}" '{"bogusField": "nope"}'
S_UNK="$CV_HTTP_STATUS"
B_UNK="$CV_HTTP_BODY"

# Then
cv_step Then "verify both PATCH requests return 400 VALIDATION_ERROR with details and the product is unchanged" $LINENO
[ "$S_NEG" = "400" ] || cv_fail "negative stock PATCH: expected HTTP 400 got $S_NEG: $B_NEG" $LINENO
[ "$(printf '%s' "$B_NEG" | jq -r '.error.code // empty')" = "VALIDATION_ERROR" ] || cv_fail "negative stock PATCH: expected VALIDATION_ERROR: $B_NEG" $LINENO
HAS_STOCK="$(printf '%s' "$B_NEG" | jq '[.error.details[]? | select(.path == "stock")] | length')"
[ "$HAS_STOCK" -ge 1 ] || cv_fail "negative stock PATCH: expected details identifying 'stock': $B_NEG" $LINENO

[ "$S_UNK" = "400" ] || cv_fail "unknown field PATCH: expected HTTP 400 got $S_UNK: $B_UNK" $LINENO
[ "$(printf '%s' "$B_UNK" | jq -r '.error.code // empty')" = "VALIDATION_ERROR" ] || cv_fail "unknown field PATCH: expected VALIDATION_ERROR: $B_UNK" $LINENO
HAS_UNK="$(printf '%s' "$B_UNK" | jq '[.error.details[]? | select(.path == "bogusField" or ((.message // "") | contains("bogusField")))] | length')"
[ "$HAS_UNK" -ge 1 ] || cv_fail "unknown field PATCH: expected details naming 'bogusField': $B_UNK" $LINENO

cv_http GET "/api/products/${PRODUCT_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products/$PRODUCT_ID to return 200 got $CV_HTTP_STATUS" $LINENO
UNCHANGED="$(jq -n --argjson a "$INITIAL_BODY" --argjson b "$CV_HTTP_BODY" '$a == $b')"
[ "$UNCHANGED" = "true" ] || cv_fail "product changed after rejected PATCHes: expected $INITIAL_BODY got $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created product" $LINENO
if [ -n "$PRODUCT_ID" ]; then
  cv_http DELETE "/api/products/${PRODUCT_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_13"
