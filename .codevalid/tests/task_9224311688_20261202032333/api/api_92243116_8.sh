#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
UNKNOWN_ID="missing-prod-${SUFFIX}"
GHOST_NAME="GhostProd_${SUFFIX}"
WITNESS_ID=""
WITNESS_BODY=""
BEFORE_TOTAL=""

# Given
cv_step Given "create a witness product and prepare a non-existent id and valid PATCH payload" $LINENO
cv_prereq "create witness product" $LINENO
WITNESS_CREATE="$(jq -n --arg name "Witness_${SUFFIX}" --arg sku "WIT-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 1000, stock: 3}')"
cv_http POST /api/products "$WITNESS_CREATE"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating witness product: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
WITNESS_BODY="$CV_HTTP_BODY"
WITNESS_ID="$(printf '%s' "$WITNESS_BODY" | jq -r '.id // empty')"
[ -n "$WITNESS_ID" ] || cv_fail "Given failed: missing witness id" $LINENO

cv_prereq "record baseline product count" $LINENO
cv_http GET /api/products
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "Given failed listing products: HTTP $CV_HTTP_STATUS" $LINENO
BEFORE_TOTAL="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')"

PATCH_BODY="$(jq -n --arg name "$GHOST_NAME" '{name: $name, stock: 5}')"

# When
cv_step When "PATCH and DELETE a non-existent product id" $LINENO
cv_http PATCH "/api/products/${UNKNOWN_ID}" "$PATCH_BODY"
S_PATCH="$CV_HTTP_STATUS"
B_PATCH="$CV_HTTP_BODY"

cv_http DELETE "/api/products/${UNKNOWN_ID}"
S_DELETE="$CV_HTTP_STATUS"
B_DELETE="$CV_HTTP_BODY"

# Then
cv_step Then "verify both PATCH and DELETE return 404 NOT_FOUND and no product is created or changed" $LINENO
[ "$S_PATCH" = "404" ] || cv_fail "PATCH unknown id: expected HTTP 404 got $S_PATCH: $B_PATCH" $LINENO
[ "$(printf '%s' "$B_PATCH" | jq -r '.error.code // empty')" = "NOT_FOUND" ] || cv_fail "PATCH unknown id: expected error.code NOT_FOUND: $B_PATCH" $LINENO

[ "$S_DELETE" = "404" ] || cv_fail "DELETE unknown id: expected HTTP 404 got $S_DELETE: $B_DELETE" $LINENO
[ "$(printf '%s' "$B_DELETE" | jq -r '.error.code // empty')" = "NOT_FOUND" ] || cv_fail "DELETE unknown id: expected error.code NOT_FOUND: $B_DELETE" $LINENO

cv_http GET "/api/products/${UNKNOWN_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected GET unknown id to return 404 got $CV_HTTP_STATUS" $LINENO

cv_http GET "/api/products?search=${GHOST_NAME}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET search to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "expected no ghost product created: $CV_HTTP_BODY" $LINENO

cv_http GET /api/products
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET /api/products to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "$BEFORE_TOTAL" ] || cv_fail "expected total to remain $BEFORE_TOTAL: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/products/${WITNESS_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected witness product to still exist: HTTP $CV_HTTP_STATUS" $LINENO
UNCHANGED="$(jq -n --argjson a "$WITNESS_BODY" --argjson b "$CV_HTTP_BODY" '$a == $b')"
[ "$UNCHANGED" = "true" ] || cv_fail "witness product changed unexpectedly: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete witness product" $LINENO
if [ -n "$WITNESS_ID" ]; then
  cv_http DELETE "/api/products/${WITNESS_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_8"
