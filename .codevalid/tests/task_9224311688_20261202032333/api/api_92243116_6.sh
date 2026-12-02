#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PROD_NAME="Mechanical Keyboard ${SUFFIX}"
PROD_SKU="KB-${SUFFIX}"
PROD_DESC="Tactile switches ${SUFFIX}"
PROD_CURRENCY="EUR"
PROD_STOCK=42
PROD_CATEGORY="Electronics"
INITIAL_PRICE=1500
NEW_PRICE=2999
PRODUCT_ID=""
INITIAL_CREATED_AT=""

# Given
cv_step Given "create an existing product with non-default values for all fields" $LINENO
CREATE_BODY="$(jq -n \
  --arg name "$PROD_NAME" \
  --arg sku "$PROD_SKU" \
  --argjson priceCents "$INITIAL_PRICE" \
  --arg description "$PROD_DESC" \
  --arg currency "$PROD_CURRENCY" \
  --argjson stock "$PROD_STOCK" \
  --arg category "$PROD_CATEGORY" \
  '{name: $name, sku: $sku, priceCents: $priceCents, description: $description, currency: $currency, stock: $stock, category: $category, active: false}')"
cv_http POST /api/products "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
PRODUCT_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
INITIAL_CREATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.createdAt // empty')"
[ -n "$PRODUCT_ID" ] || cv_fail "Given failed: missing product id" $LINENO

# When
cv_step When "PATCH /api/products/:id with only a new priceCents" $LINENO
PATCH_BODY="$(jq -n --argjson p "$NEW_PRICE" '{priceCents: $p}')"
cv_http PATCH "/api/products/${PRODUCT_ID}" "$PATCH_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 200 response updates priceCents and preserves all omitted fields including non-defaults" $LINENO
[ "$WHEN_STATUS" = "200" ] || cv_fail "expected HTTP 200 got $WHEN_STATUS: $WHEN_BODY" $LINENO

assert_partial_result() {
  local label="$1" body="$2" line="$3"
  [ "$(printf '%s' "$body" | jq -r '.id // empty')" = "$PRODUCT_ID" ] || cv_fail "$label: id changed: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r --argjson p "$NEW_PRICE" '.priceCents == $p')" = "true" ] || cv_fail "$label: expected priceCents $NEW_PRICE: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.name // empty')" = "$PROD_NAME" ] || cv_fail "$label: name changed: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.sku // empty')" = "$PROD_SKU" ] || cv_fail "$label: sku changed: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.description // empty')" = "$PROD_DESC" ] || cv_fail "$label: description changed: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.currency // empty')" = "$PROD_CURRENCY" ] || cv_fail "$label: currency changed: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r --argjson s "$PROD_STOCK" '.stock == $s')" = "true" ] || cv_fail "$label: stock changed: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.category // empty')" = "$PROD_CATEGORY" ] || cv_fail "$label: category changed: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.active == false')" = "true" ] || cv_fail "$label: active was reset from false: $body" "$line"
  [ "$(printf '%s' "$body" | jq -r '.createdAt // empty')" = "$INITIAL_CREATED_AT" ] || cv_fail "$label: createdAt changed: $body" "$line"
}

assert_partial_result "PATCH /api/products/:id" "$WHEN_BODY" $LINENO

cv_http GET "/api/products/${PRODUCT_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products/$PRODUCT_ID to return 200 got $CV_HTTP_STATUS" $LINENO
assert_partial_result "GET /api/products/:id" "$CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created product" $LINENO
if [ -n "$PRODUCT_ID" ]; then
  cv_http DELETE "/api/products/${PRODUCT_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_6"
