#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
SKU_NO_NAME="NONAME-${SUFFIX}"
NAME_NO_SKU="NoSku_${SUFFIX}"
NAME_NO_PRICE="NoPrice_${SUFFIX}"
SKU_NO_PRICE="NOPRICE-${SUFFIX}"
DESC_NO_NAME="MissingNameDesc_${SUFFIX}"
EXTRA_IDS=()

# Given
cv_step Given "prepare product payloads each missing one required field (name, sku, or priceCents)" $LINENO
BODY_NO_NAME="$(jq -n --arg sku "$SKU_NO_NAME" --arg desc "$DESC_NO_NAME" '{sku: $sku, priceCents: 1000, description: $desc}')"
BODY_NO_SKU="$(jq -n --arg name "$NAME_NO_SKU" '{name: $name, priceCents: 1000}')"
BODY_NO_PRICE="$(jq -n --arg name "$NAME_NO_PRICE" --arg sku "$SKU_NO_PRICE" '{name: $name, sku: $sku}')"

# When
cv_step When "POST /api/products with each payload missing a required field" $LINENO
cv_http POST /api/products "$BODY_NO_NAME"
S_NO_NAME="$CV_HTTP_STATUS"; B_NO_NAME="$CV_HTTP_BODY"
ID_1="$(printf '%s' "$B_NO_NAME" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$ID_1" ] && EXTRA_IDS+=("$ID_1")

cv_http POST /api/products "$BODY_NO_SKU"
S_NO_SKU="$CV_HTTP_STATUS"; B_NO_SKU="$CV_HTTP_BODY"
ID_2="$(printf '%s' "$B_NO_SKU" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$ID_2" ] && EXTRA_IDS+=("$ID_2")

cv_http POST /api/products "$BODY_NO_PRICE"
S_NO_PRICE="$CV_HTTP_STATUS"; B_NO_PRICE="$CV_HTTP_BODY"
ID_3="$(printf '%s' "$B_NO_PRICE" | jq -r '.id // empty' 2>/dev/null || true)"
[ -n "$ID_3" ] && EXTRA_IDS+=("$ID_3")

# Then
cv_step Then "verify each request returns 400 VALIDATION_ERROR naming the missing field and no product is created" $LINENO
assert_missing_field() {
  local status="$1" body="$2" field="$3" line="$4"
  [ "$status" = "400" ] || cv_fail "missing $field: expected HTTP 400 got $status: $body" "$line"
  local code has_field
  code="$(printf '%s' "$body" | jq -r '.error.code // empty')"
  [ "$code" = "VALIDATION_ERROR" ] || cv_fail "missing $field: expected VALIDATION_ERROR got '$code': $body" "$line"
  has_field="$(printf '%s' "$body" | jq --arg f "$field" '[.error.details[]? | select(.path == $f)] | length')"
  [ "$has_field" -ge 1 ] || cv_fail "missing $field: expected error.details to name '$field': $body" "$line"
}

assert_missing_field "$S_NO_NAME" "$B_NO_NAME" "name" $LINENO
assert_missing_field "$S_NO_SKU" "$B_NO_SKU" "sku" $LINENO
assert_missing_field "$S_NO_PRICE" "$B_NO_PRICE" "priceCents" $LINENO

cv_http GET "/api/products?search=${SUFFIX}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "expected no products created for invalid payloads: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "remove any unexpectedly created products" $LINENO
for pid in "${EXTRA_IDS[@]:-}"; do
  if [ -n "$pid" ]; then
    cv_http DELETE "/api/products/${pid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_3"
