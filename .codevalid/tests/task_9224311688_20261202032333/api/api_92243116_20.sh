#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
EXISTING_ID=""
INITIAL_BODY=""
BEFORE_TOTAL=""

# Given
cv_step Given "create an existing product and record baseline count before sending malformed JSON" $LINENO
cv_prereq "create existing product" $LINENO
CREATE_BODY="$(jq -n --arg name "ValidProd_${SUFFIX}" --arg sku "VLD-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 1100, stock: 4}')"
cv_http POST /api/products "$CREATE_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating product: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
INITIAL_BODY="$CV_HTTP_BODY"
EXISTING_ID="$(printf '%s' "$INITIAL_BODY" | jq -r '.id // empty')"
[ -n "$EXISTING_ID" ] || cv_fail "Given failed: missing product id" $LINENO

cv_prereq "record baseline product total" $LINENO
cv_http GET /api/products
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "Given failed listing products: HTTP $CV_HTTP_STATUS" $LINENO
BEFORE_TOTAL="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')"

# When
cv_step When "send malformed JSON bodies to POST /api/products and PATCH /api/products/:id" $LINENO
cv_http POST /api/products '{"name": "BrokenJson", '
S_POST="$CV_HTTP_STATUS"
B_POST="$CV_HTTP_BODY"

cv_http PATCH "/api/products/${EXISTING_ID}" '{bad json'
S_PATCH="$CV_HTTP_STATUS"
B_PATCH="$CV_HTTP_BODY"

# Then
cv_step Then "verify both requests return 400 INVALID_JSON and no product is created or changed" $LINENO
[ "$S_POST" = "400" ] || cv_fail "POST malformed JSON: expected HTTP 400 got $S_POST: $B_POST" $LINENO
[ "$(printf '%s' "$B_POST" | jq -r '.error.code // empty')" = "INVALID_JSON" ] || cv_fail "POST malformed JSON: expected error.code INVALID_JSON: $B_POST" $LINENO

[ "$S_PATCH" = "400" ] || cv_fail "PATCH malformed JSON: expected HTTP 400 got $S_PATCH: $B_PATCH" $LINENO
[ "$(printf '%s' "$B_PATCH" | jq -r '.error.code // empty')" = "INVALID_JSON" ] || cv_fail "PATCH malformed JSON: expected error.code INVALID_JSON: $B_PATCH" $LINENO

cv_http GET /api/products
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "$BEFORE_TOTAL" ] || cv_fail "product total changed after malformed JSON POST: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/products/${EXISTING_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET existing product to return 200 got $CV_HTTP_STATUS" $LINENO
UNCHANGED="$(jq -n --argjson a "$INITIAL_BODY" --argjson b "$CV_HTTP_BODY" '$a == $b')"
[ "$UNCHANGED" = "true" ] || cv_fail "existing product changed after malformed JSON PATCH: expected $INITIAL_BODY got $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created product" $LINENO
if [ -n "$EXISTING_ID" ]; then
  cv_http DELETE "/api/products/${EXISTING_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_20"
