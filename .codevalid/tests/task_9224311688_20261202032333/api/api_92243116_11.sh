#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
SKU_A="SKUA-${SUFFIX}"
SKU_A_LOWER="skua-${SUFFIX}"
SKU_B="SKUB-${SUFFIX}"
ID_A=""
ID_B=""
INITIAL_B_BODY=""

# Given
cv_step Given "create product A and product B with distinct SKUs" $LINENO
cv_prereq "create product A" $LINENO
BODY_A="$(jq -n --arg name "ProductA_${SUFFIX}" --arg sku "$SKU_A" '{name: $name, sku: $sku, priceCents: 1000}')"
cv_http POST /api/products "$BODY_A"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating product A: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ID_A="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$ID_A" ] || cv_fail "Given failed: missing id for product A" $LINENO

cv_prereq "create product B" $LINENO
BODY_B="$(jq -n --arg name "ProductB_${SUFFIX}" --arg sku "$SKU_B" '{name: $name, sku: $sku, priceCents: 2000}')"
cv_http POST /api/products "$BODY_B"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating product B: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
INITIAL_B_BODY="$CV_HTTP_BODY"
ID_B="$(printf '%s' "$INITIAL_B_BODY" | jq -r '.id // empty')"
[ -n "$ID_B" ] || cv_fail "Given failed: missing id for product B" $LINENO

# When
cv_step When "PATCH B's sku to A's sku in different case, then PATCH A with its own current sku" $LINENO
PATCH_CONFLICT="$(jq -n --arg sku "$SKU_A_LOWER" '{sku: $sku}')"
cv_http PATCH "/api/products/${ID_B}" "$PATCH_CONFLICT"
S_CONFLICT="$CV_HTTP_STATUS"
B_CONFLICT="$CV_HTTP_BODY"

PATCH_SELF="$(jq -n --arg sku "$SKU_A" '{sku: $sku}')"
cv_http PATCH "/api/products/${ID_A}" "$PATCH_SELF"
S_SELF="$CV_HTTP_STATUS"
B_SELF="$CV_HTTP_BODY"

# Then
cv_step Then "verify patching B to A's SKU returns 409 CONFLICT with B unchanged, and patching A with own SKU returns 200" $LINENO
[ "$S_CONFLICT" = "409" ] || cv_fail "patching B to A's SKU: expected HTTP 409 got $S_CONFLICT: $B_CONFLICT" $LINENO
[ "$(printf '%s' "$B_CONFLICT" | jq -r '.error.code // empty')" = "CONFLICT" ] || cv_fail "expected error.code CONFLICT: $B_CONFLICT" $LINENO

[ "$S_SELF" = "200" ] || cv_fail "patching A with own SKU: expected HTTP 200 got $S_SELF: $B_SELF" $LINENO
[ "$(printf '%s' "$B_SELF" | jq -r '.sku // empty')" = "$SKU_A" ] || cv_fail "expected A's SKU '$SKU_A' after self-patch: $B_SELF" $LINENO

cv_http GET "/api/products/${ID_B}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET product B to return 200 got $CV_HTTP_STATUS" $LINENO
B_UNCHANGED="$(jq -n --argjson a "$INITIAL_B_BODY" --argjson b "$CV_HTTP_BODY" '$a == $b')"
[ "$B_UNCHANGED" = "true" ] || cv_fail "product B changed after conflicted PATCH: expected $INITIAL_B_BODY got $CV_HTTP_BODY" $LINENO

cv_http GET "/api/products/${ID_A}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected GET product A to return 200 got $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.sku // empty')" = "$SKU_A" ] || cv_fail "product A SKU mismatch: $CV_HTTP_BODY" $LINENO

# Cleanup
cv_step Cleanup "delete product A and product B" $LINENO
if [ -n "$ID_A" ]; then
  cv_http DELETE "/api/products/${ID_A}"
fi
if [ -n "$ID_B" ]; then
  cv_http DELETE "/api/products/${ID_B}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_11"
