#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PROD_NAME="Desk Lamp ${SUFFIX}"
PROD_SKU="LAMP-${SUFFIX}"
PRODUCT_ID=""
CREATED_BODY=""

# Given
cv_step Given "create a product to fetch by id" $LINENO
CREATE_BODY="$(jq -n \
  --arg name "$PROD_NAME" \
  --arg sku "$PROD_SKU" \
  '{name: $name, sku: $sku, priceCents: 3299, description: "LED desk lamp", currency: "USD", stock: 7, category: "Lighting", active: true}')"
cv_http POST /api/products "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
CREATED_BODY="$CV_HTTP_BODY"
PRODUCT_ID="$(printf '%s' "$CREATED_BODY" | jq -r '.id // empty')"
[ -n "$PRODUCT_ID" ] || cv_fail "Given failed: missing product id" $LINENO

# When
cv_step When "GET /api/products/:id for the created product" $LINENO
cv_http GET "/api/products/${PRODUCT_ID}"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 200 response matches the created product data" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO
EQUAL="$(jq -n --argjson a "$CREATED_BODY" --argjson b "$WHEN_BODY" '$a == $b')"
[ "$EQUAL" = "true" ] || cv_fail "fetched product does not match created product: expected $CREATED_BODY got $WHEN_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created product" $LINENO
if [ -n "$PRODUCT_ID" ]; then
  cv_http DELETE "/api/products/${PRODUCT_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_4"
