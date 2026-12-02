#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PROD_NAME="EmptyPatchProd ${SUFFIX}"
PROD_SKU="EP-${SUFFIX}"
PRODUCT_ID=""
INITIAL_BODY=""

# Given
cv_step Given "create an existing product" $LINENO
CREATE_BODY="$(jq -n \
  --arg name "$PROD_NAME" \
  --arg sku "$PROD_SKU" \
  '{name: $name, sku: $sku, priceCents: 1800, description: "Original desc", currency: "GBP", stock: 5, category: "Home", active: false}')"
cv_http POST /api/products "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
INITIAL_BODY="$CV_HTTP_BODY"
PRODUCT_ID="$(printf '%s' "$INITIAL_BODY" | jq -r '.id // empty')"
[ -n "$PRODUCT_ID" ] || cv_fail "Given failed: missing product id" $LINENO

# When
cv_step When "PATCH /api/products/:id with an empty JSON object" $LINENO
cv_http PATCH "/api/products/${PRODUCT_ID}" '{}'
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 400 response and that the product is unchanged" $LINENO
[ "$WHEN_STATUS" = "400" ] || cv_fail "expected HTTP 400 got $WHEN_STATUS: $WHEN_BODY" $LINENO
ERR_CODE="$(printf '%s' "$WHEN_BODY" | jq -r '.error.code // empty')"
[ "$ERR_CODE" = "VALIDATION_ERROR" ] || cv_fail "expected error.code VALIDATION_ERROR got '$ERR_CODE': $WHEN_BODY" $LINENO

cv_http GET "/api/products/${PRODUCT_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products/$PRODUCT_ID to return 200 got $CV_HTTP_STATUS" $LINENO
UNCHANGED="$(jq -n --argjson a "$INITIAL_BODY" --argjson b "$CV_HTTP_BODY" '$a == $b')"
[ "$UNCHANGED" = "true" ] || cv_fail "product changed after empty PATCH: expected $INITIAL_BODY got $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created product" $LINENO
if [ -n "$PRODUCT_ID" ]; then
  cv_http DELETE "/api/products/${PRODUCT_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_7"
