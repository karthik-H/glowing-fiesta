#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
EXISTING_NAME="LegitProd_${SUFFIX}"
EXISTING_SKU="LEGIT-${SUFFIX}"
FORCED_ID="forced-id-${SUFFIX}"
HIJACKED_ID="hijacked-id-${SUFFIX}"
FORCED_NAME="ForcedProd_${SUFFIX}"
FORCED_SKU="FORCED-${SUFFIX}"
FORGED_TS="2000-01-01T00:00:00.000Z"
EXISTING_ID=""
INITIAL_CREATED_AT=""
INITIAL_UPDATED_AT=""
EXTRA_CREATED_ID=""

# Given
cv_step Given "create an existing legitimate product and capture its server-generated id and timestamps" $LINENO
CREATE_LEGIT="$(jq -n --arg name "$EXISTING_NAME" --arg sku "$EXISTING_SKU" '{name: $name, sku: $sku, priceCents: 2500, stock: 10}')"
cv_http POST /api/products "$CREATE_LEGIT"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating legitimate product: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
EXISTING_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
INITIAL_CREATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.createdAt // empty')"
INITIAL_UPDATED_AT="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt // empty')"
[ -n "$EXISTING_ID" ] || cv_fail "Given failed: missing product id" $LINENO
[ -n "$INITIAL_CREATED_AT" ] || cv_fail "Given failed: missing createdAt" $LINENO
[ -n "$INITIAL_UPDATED_AT" ] || cv_fail "Given failed: missing updatedAt" $LINENO

# When
cv_step When "attempt POST with caller-supplied id and createdAt, then PATCH trying to overwrite id or updatedAt" $LINENO
POST_ATTACK="$(jq -n \
  --arg name "$FORCED_NAME" \
  --arg sku "$FORCED_SKU" \
  --arg id "$FORCED_ID" \
  --arg createdAt "$FORGED_TS" \
  '{name: $name, sku: $sku, priceCents: 1500, id: $id, createdAt: $createdAt}')"
cv_http POST /api/products "$POST_ATTACK"
S_POST="$CV_HTTP_STATUS"
B_POST="$CV_HTTP_BODY"
EXTRA_CREATED_ID="$(printf '%s' "$B_POST" | jq -r '.id // empty' 2>/dev/null || true)"

PATCH_ID_ATTACK="$(jq -n --arg id "$HIJACKED_ID" '{id: $id}')"
cv_http PATCH "/api/products/${EXISTING_ID}" "$PATCH_ID_ATTACK"
S_PATCH_ID="$CV_HTTP_STATUS"
B_PATCH_ID="$CV_HTTP_BODY"

PATCH_TS_ATTACK="$(jq -n --arg updatedAt "$FORGED_TS" '{updatedAt: $updatedAt}')"
cv_http PATCH "/api/products/${EXISTING_ID}" "$PATCH_TS_ATTACK"
S_PATCH_TS="$CV_HTTP_STATUS"
B_PATCH_TS="$CV_HTTP_BODY"

# Then
cv_step Then "verify all attempts are rejected with VALIDATION_ERROR and stored product keeps server-generated id and timestamps" $LINENO
[ "$S_POST" = "400" ] || cv_fail "POST with id/createdAt: expected HTTP 400 got $S_POST: $B_POST" $LINENO
[ "$(printf '%s' "$B_POST" | jq -r '.error.code // empty')" = "VALIDATION_ERROR" ] || cv_fail "POST with id/createdAt: expected VALIDATION_ERROR: $B_POST" $LINENO

[ "$S_PATCH_ID" = "400" ] || cv_fail "PATCH with id: expected HTTP 400 got $S_PATCH_ID: $B_PATCH_ID" $LINENO
[ "$(printf '%s' "$B_PATCH_ID" | jq -r '.error.code // empty')" = "VALIDATION_ERROR" ] || cv_fail "PATCH with id: expected VALIDATION_ERROR: $B_PATCH_ID" $LINENO

[ "$S_PATCH_TS" = "400" ] || cv_fail "PATCH with updatedAt: expected HTTP 400 got $S_PATCH_TS: $B_PATCH_TS" $LINENO
[ "$(printf '%s' "$B_PATCH_TS" | jq -r '.error.code // empty')" = "VALIDATION_ERROR" ] || cv_fail "PATCH with updatedAt: expected VALIDATION_ERROR: $B_PATCH_TS" $LINENO

cv_http GET "/api/products/${FORCED_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "forced id product should not exist, got HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/products?search=${FORCED_NAME}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected 200 searching forced product name" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.total')" = "0" ] || cv_fail "POST attack unexpectedly created a product: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/products/${HIJACKED_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "hijacked id product should not exist, got HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/products/${EXISTING_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "existing product should still be fetchable at original id: HTTP $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')" = "$EXISTING_ID" ] || cv_fail "existing product id changed: $CV_HTTP_BODY" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.createdAt // empty')" = "$INITIAL_CREATED_AT" ] || cv_fail "existing product createdAt changed: $CV_HTTP_BODY" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.updatedAt // empty')" = "$INITIAL_UPDATED_AT" ] || cv_fail "existing product updatedAt changed: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete created products" $LINENO
for pid in "$EXISTING_ID" "$EXTRA_CREATED_ID" "$FORCED_ID" "$HIJACKED_ID"; do
  if [ -n "$pid" ]; then
    cv_http DELETE "/api/products/${pid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_21"
