#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
EXTRA_IDS=()

# Given
cv_step Given "prepare invalid product create payloads for empty name, negative priceCents, non-integer priceCents and negative stock" $LINENO
BODY_EMPTY_NAME="$(jq -n --arg sku "INV1-${SUFFIX}" --arg desc "EmptyName_${SUFFIX}" '{name: "", sku: $sku, priceCents: 500, description: $desc}')"
BODY_NEG_PRICE="$(jq -n --arg name "NegPrice_${SUFFIX}" --arg sku "INV2-${SUFFIX}" '{name: $name, sku: $sku, priceCents: -100}')"
BODY_FLOAT_PRICE="$(jq -n --arg name "FloatPrice_${SUFFIX}" --arg sku "INV3-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 9.99}')"
BODY_NEG_STOCK="$(jq -n --arg name "NegStock_${SUFFIX}" --arg sku "INV4-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 500, stock: -1}')"

# When
cv_step When "POST /api/products with each invalid payload" $LINENO
cv_http POST /api/products "$BODY_EMPTY_NAME"
S1="$CV_HTTP_STATUS"; B1="$CV_HTTP_BODY"
ID1="$(printf '%s' "$B1" | jq -r '.id // empty' 2>/dev/null || true)"; [ -n "$ID1" ] && EXTRA_IDS+=("$ID1")

cv_http POST /api/products "$BODY_NEG_PRICE"
S2="$CV_HTTP_STATUS"; B2="$CV_HTTP_BODY"
ID2="$(printf '%s' "$B2" | jq -r '.id // empty' 2>/dev/null || true)"; [ -n "$ID2" ] && EXTRA_IDS+=("$ID2")

cv_http POST /api/products "$BODY_FLOAT_PRICE"
S3="$CV_HTTP_STATUS"; B3="$CV_HTTP_BODY"
ID3="$(printf '%s' "$B3" | jq -r '.id // empty' 2>/dev/null || true)"; [ -n "$ID3" ] && EXTRA_IDS+=("$ID3")

cv_http POST /api/products "$BODY_NEG_STOCK"
S4="$CV_HTTP_STATUS"; B4="$CV_HTTP_BODY"
ID4="$(printf '%s' "$B4" | jq -r '.id // empty' 2>/dev/null || true)"; [ -n "$ID4" ] && EXTRA_IDS+=("$ID4")

# Then
cv_step Then "verify each request returns 400 VALIDATION_ERROR identifying the offending field and nothing is stored" $LINENO
assert_validation_field() {
  local label="$1" status="$2" body="$3" field="$4" line="$5"
  [ "$status" = "400" ] || cv_fail "$label: expected HTTP 400 got $status: $body" "$line"
  local code count
  code="$(printf '%s' "$body" | jq -r '.error.code // empty')"
  [ "$code" = "VALIDATION_ERROR" ] || cv_fail "$label: expected VALIDATION_ERROR got '$code': $body" "$line"
  count="$(printf '%s' "$body" | jq --arg f "$field" '[.error.details[]? | select(.path == $f)] | length')"
  [ "$count" -ge 1 ] || cv_fail "$label: expected error.details to identify field '$field': $body" "$line"
}

assert_validation_field "empty name" "$S1" "$B1" "name" $LINENO
assert_validation_field "negative priceCents" "$S2" "$B2" "priceCents" $LINENO
assert_validation_field "non-integer priceCents" "$S3" "$B3" "priceCents" $LINENO
assert_validation_field "negative stock" "$S4" "$B4" "stock" $LINENO

cv_http GET "/api/products?search=${SUFFIX}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "invalid products were stored unexpectedly: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "remove any unexpectedly created products" $LINENO
for pid in "${EXTRA_IDS[@]:-}"; do
  if [ -n "$pid" ]; then
    cv_http DELETE "/api/products/${pid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_12"
