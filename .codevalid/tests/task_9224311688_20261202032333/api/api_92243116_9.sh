#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
PROD_NAME="DeleteTarget_${SUFFIX}"
PROD_SKU="DEL-${SUFFIX}"
PRODUCT_ID=""

# Given
cv_step Given "create a product to be deleted" $LINENO
CREATE_BODY="$(jq -n --arg name "$PROD_NAME" --arg sku "$PROD_SKU" '{name: $name, sku: $sku, priceCents: 999}')"
cv_http POST /api/products "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed: expected 201 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
PRODUCT_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$PRODUCT_ID" ] || cv_fail "Given failed: missing product id" $LINENO

# When
cv_step When "DELETE /api/products/:id for the existing product" $LINENO
cv_http DELETE "/api/products/${PRODUCT_ID}"
WHEN_STATUS="$CV_HTTP_STATUS"
WHEN_BODY="$CV_HTTP_BODY"

# Then
cv_step Then "verify 204 response, subsequent GET returns 404 NOT_FOUND, and product is absent from list" $LINENO
[ "$WHEN_STATUS" = "204" ] || cv_fail "expected HTTP 204 got $WHEN_STATUS: $WHEN_BODY" $LINENO

cv_http GET "/api/products/${PRODUCT_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected GET after DELETE to return 404 got $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ERR_CODE="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.error.code // empty')"
[ "$ERR_CODE" = "NOT_FOUND" ] || cv_fail "expected error.code NOT_FOUND got '$ERR_CODE': $CV_HTTP_BODY" $LINENO

cv_http GET "/api/products?search=${PROD_NAME}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products to return 200 got $CV_HTTP_STATUS" $LINENO
FOUND="$(printf '%s' "$CV_HTTP_BODY" | jq --arg id "$PRODUCT_ID" '[.items[] | select(.id == $id)] | length')"
[ "$FOUND" = "0" ] || cv_fail "deleted product $PRODUCT_ID still appears in list: $CV_HTTP_BODY" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "expected total=0 for deleted product search: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "ensure product is removed" $LINENO
echo "product ${PRODUCT_ID} already deleted in When"

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_9"
