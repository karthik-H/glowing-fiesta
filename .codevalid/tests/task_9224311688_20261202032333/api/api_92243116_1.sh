#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PROD_NAME="Ceramic Mug ${SUFFIX}"
PROD_SKU="MUG-${SUFFIX}"
PROD_PRICE=1499
CREATED_ID=""

# Given
cv_step Given "prepare product payload with only required fields name, sku and priceCents" $LINENO
CREATE_BODY="$(jq -n \
  --arg name "$PROD_NAME" \
  --arg sku "$PROD_SKU" \
  --argjson priceCents "$PROD_PRICE" \
  '{name: $name, sku: $sku, priceCents: $priceCents}')"

# When
cv_step When "POST /api/products with only required fields" $LINENO
cv_http POST /api/products "$CREATE_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"
CREATED_ID="$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty' 2>/dev/null || true)"

# Then
cv_step Then "verify 201 response with generated id, timestamps, and default description, currency, stock and active" $LINENO
[ "$WHEN_STATUS" = "201" ] || cv_fail "expected HTTP 201 got $WHEN_STATUS: $WHEN_BODY" $LINENO
[ -n "$CREATED_ID" ] || cv_fail "expected non-empty generated id: $WHEN_BODY" $LINENO

[ "$(printf '%s' "$WHEN_BODY" | jq -r '.name // empty')" = "$PROD_NAME" ] || cv_fail "expected name '$PROD_NAME': $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.sku // empty')" = "$PROD_SKU" ] || cv_fail "expected sku '$PROD_SKU': $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.priceCents == 1499')" = "true" ] || cv_fail "expected priceCents 1499: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.description == ""')" = "true" ] || cv_fail "expected default description \"\": $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.currency == "USD"')" = "true" ] || cv_fail "expected default currency \"USD\": $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.stock == 0')" = "true" ] || cv_fail "expected default stock 0: $WHEN_BODY" $LINENO
[ "$(printf '%s' "$WHEN_BODY" | jq -r '.active == true')" = "true" ] || cv_fail "expected default active true: $WHEN_BODY" $LINENO

CREATED_AT="$(printf '%s' "$WHEN_BODY" | jq -r '.createdAt // empty')"
UPDATED_AT="$(printf '%s' "$WHEN_BODY" | jq -r '.updatedAt // empty')"
[ -n "$CREATED_AT" ] || cv_fail "expected non-empty createdAt: $WHEN_BODY" $LINENO
[ -n "$UPDATED_AT" ] || cv_fail "expected non-empty updatedAt: $WHEN_BODY" $LINENO

cv_http GET "/api/products/${CREATED_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products/$CREATED_ID to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.description == "" and .currency == "USD" and .stock == 0 and .active == true')" = "true" ] || cv_fail "stored product defaults mismatch: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created product" $LINENO
if [ -n "$CREATED_ID" ]; then
  cv_http DELETE "/api/products/${CREATED_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_1"
