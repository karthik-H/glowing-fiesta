#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PROD_NAME="ExtraFieldProd_${SUFFIX}"
PROD_SKU="EXF-${SUFFIX}"
EXTRA_ID=""

# Given
cv_step Given "prepare a create payload with valid required fields plus an unknown extra field" $LINENO
CREATE_BODY="$(jq -n \
  --arg name "$PROD_NAME" \
  --arg sku "$PROD_SKU" \
  '{name: $name, sku: $sku, priceCents: 1000, unexpectedExtra: "not-allowed"}')"

# When
cv_step When "POST /api/products with the unknown extra field" $LINENO
cv_http POST /api/products "$CREATE_BODY"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"
EXTRA_ID="$(printf '%s' "$WHEN_BODY" | jq -r '.id // empty' 2>/dev/null || true)"

# Then
cv_step Then "verify 400 VALIDATION_ERROR naming unexpectedExtra and that no product was created" $LINENO
[ "$WHEN_STATUS" = "400" ] || cv_fail "expected HTTP 400 got $WHEN_STATUS: $WHEN_BODY" $LINENO
ERR_CODE="$(printf '%s' "$WHEN_BODY" | jq -r '.error.code // empty')"
[ "$ERR_CODE" = "VALIDATION_ERROR" ] || cv_fail "expected error.code VALIDATION_ERROR got '$ERR_CODE': $WHEN_BODY" $LINENO

HAS_UNKNOWN="$(printf '%s' "$WHEN_BODY" | jq '[.error.details[]? | select(.path == "unexpectedExtra" or ((.message // "") | contains("unexpectedExtra")))] | length')"
[ "$HAS_UNKNOWN" -ge 1 ] || cv_fail "expected error.details to name 'unexpectedExtra': $WHEN_BODY" $LINENO

cv_http GET "/api/products?search=${PROD_NAME}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "product with unknown field was created unexpectedly: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "remove any unexpectedly created product" $LINENO
if [ -n "$EXTRA_ID" ]; then
  cv_http DELETE "/api/products/${EXTRA_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_14"
