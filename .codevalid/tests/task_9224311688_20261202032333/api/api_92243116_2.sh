#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PROD_NAME="Espresso Maker ${SUFFIX}"
PROD_SKU="ESP-${SUFFIX}"
PROD_PRICE=4599
PROD_CURRENCY="EUR"
PROD_STOCK=25
PROD_DESC="Stainless steel espresso maker ${SUFFIX}"
PROD_CATEGORY="Appliances"
CREATED_ID=""

# Given
cv_step Given "prepare product payload with all fields set to non-default values" $LINENO
CREATE_BODY="$(jq -n \
  --arg name "$PROD_NAME" \
  --arg sku "$PROD_SKU" \
  --argjson priceCents "$PROD_PRICE" \
  --arg currency "$PROD_CURRENCY" \
  --argjson stock "$PROD_STOCK" \
  --arg description "$PROD_DESC" \
  --arg category "$PROD_CATEGORY" \
  '{name: $name, sku: $sku, priceCents: $priceCents, currency: $currency, stock: $stock, description: $description, category: $category, active: false}')"

# When
cv_step When "POST /api/products with all fields supplied" $LINENO
cv_http POST /api/products "$CREATE_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"
CREATED_ID="$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty' 2>/dev/null || true)"

# Then
cv_step Then "verify 201 response and later GET by id preserve all supplied field values" $LINENO
[ "$WHEN_STATUS" = "201" ] || cv_fail "expected HTTP 201 got $WHEN_STATUS: $WHEN_BODY" $LINENO
[ -n "$CREATED_ID" ] || cv_fail "expected non-empty generated id: $WHEN_BODY" $LINENO

assert_fields() {
  local label="$1" body="$2" line="$3"
  [ "$(printf '%s' "$body" | jq -r '.name // empty')" = "$PROD_NAME" ] || cv_fail "$label: name mismatch: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.sku // empty')" = "$PROD_SKU" ] || cv_fail "$label: sku mismatch: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r --argjson p "$PROD_PRICE" '.priceCents == $p')" = "true" ] || cv_fail "$label: priceCents mismatch: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.currency // empty')" = "$PROD_CURRENCY" ] || cv_fail "$label: currency mismatch: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r --argjson s "$PROD_STOCK" '.stock == $s')" = "true" ] || cv_fail "$label: stock mismatch: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.description // empty')" = "$PROD_DESC" ] || cv_fail "$label: description mismatch: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.category // empty')" = "$PROD_CATEGORY" ] || cv_fail "$label: category mismatch: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.active == false')" = "true" ] || cv_fail "$label: expected active=false: $body" "$line"
}

assert_fields "POST /api/products" "$WHEN_BODY" $LINENO

cv_http GET "/api/products/${CREATED_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products/$CREATED_ID to return 200 got $CV_HTTP_STATUS" $LINENO
assert_fields "GET /api/products/:id" "$CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created product" $LINENO
if [ -n "$CREATED_ID" ]; then
  cv_http DELETE "/api/products/${CREATED_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_2"
