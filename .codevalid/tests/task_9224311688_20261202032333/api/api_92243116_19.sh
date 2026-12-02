#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
ACTIVE1_ID=""
ACTIVE2_ID=""
INACTIVE_ID=""

# Given
cv_step Given "create both active and inactive products" $LINENO
cv_prereq "create first active product" $LINENO
BODY1="$(jq -n --arg name "ActiveOne_${SUFFIX}" --arg sku "ACT1-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 1000, active: true}')"
cv_http POST /api/products "$BODY1"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating active product 1: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ACTIVE1_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$ACTIVE1_ID" ] || cv_fail "Given failed: missing active1 id" $LINENO

cv_prereq "create second active product" $LINENO
BODY2="$(jq -n --arg name "ActiveTwo_${SUFFIX}" --arg sku "ACT2-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 1500, active: true}')"
cv_http POST /api/products "$BODY2"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating active product 2: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
ACTIVE2_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$ACTIVE2_ID" ] || cv_fail "Given failed: missing active2 id" $LINENO

cv_prereq "create inactive product" $LINENO
BODY3="$(jq -n --arg name "InactiveOne_${SUFFIX}" --arg sku "INACT1-${SUFFIX}" '{name: $name, sku: $sku, priceCents: 2000, active: false}')"
cv_http POST /api/products "$BODY3"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating inactive product: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
INACTIVE_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$INACTIVE_ID" ] || cv_fail "Given failed: missing inactive id" $LINENO

# When
cv_step When "GET /api/products?active=true and GET /api/products?active=false" $LINENO
cv_http GET "/api/products?active=true"
S_TRUE="$CV_HTTP_STATUS"; B_TRUE="$CV_HTTP_BODY"

cv_http GET "/api/products?active=false"
S_FALSE="$CV_HTTP_STATUS"; B_FALSE="$CV_HTTP_BODY"

# Then
cv_step Then "verify active=true returns only active products and active=false returns only inactive products" $LINENO
[ "$S_TRUE" = "200" ] || cv_fail "active=true: expected HTTP 200 got $S_TRUE: $B_TRUE" $LINENO
[ "$S_FALSE" = "200" ] || cv_fail "active=false: expected HTTP 200 got $S_FALSE: $B_FALSE" $LINENO

BAD_IN_TRUE="$(printf '%s' "$B_TRUE" | jq '[.items[] | select(.active != true)] | length')"
[ "$BAD_IN_TRUE" = "0" ] || cv_fail "active=true returned non-active item(s): $B_TRUE" $LINENO
[ "$(printf '%s' "$B_TRUE" | jq --arg id "$ACTIVE1_ID" '[.items[] | select(.id == $id)] | length')" = "1" ] || cv_fail "active=true missing $ACTIVE1_ID: $B_TRUE" $LINENO
[ "$(printf '%s' "$B_TRUE" | jq --arg id "$ACTIVE2_ID" '[.items[] | select(.id == $id)] | length')" = "1" ] || cv_fail "active=true missing $ACTIVE2_ID: $B_TRUE" $LINENO
[ "$(printf '%s' "$B_TRUE" | jq --arg id "$INACTIVE_ID" '[.items[] | select(.id == $id)] | length')" = "0" ] || cv_fail "active=true included inactive $INACTIVE_ID: $B_TRUE" $LINENO
[ "$(printf '%s' "$B_TRUE" | jq -r '.total')" = "2" ] || cv_fail "active=true expected total=2: $B_TRUE" $LINENO

BAD_IN_FALSE="$(printf '%s' "$B_FALSE" | jq '[.items[] | select(.active != false)] | length')"
[ "$BAD_IN_FALSE" = "0" ] || cv_fail "active=false returned active item(s): $B_FALSE" $LINENO
[ "$(printf '%s' "$B_FALSE" | jq --arg id "$INACTIVE_ID" '[.items[] | select(.id == $id)] | length')" = "1" ] || cv_fail "active=false missing $INACTIVE_ID: $B_FALSE" $LINENO
[ "$(printf '%s' "$B_FALSE" | jq --arg id "$ACTIVE1_ID" '[.items[] | select(.id == $id)] | length')" = "0" ] || cv_fail "active=false included active $ACTIVE1_ID: $B_FALSE" $LINENO
[ "$(printf '%s' "$B_FALSE" | jq --arg id "$ACTIVE2_ID" '[.items[] | select(.id == $id)] | length')" = "0" ] || cv_fail "active=false included active $ACTIVE2_ID: $B_FALSE" $LINENO
[ "$(printf '%s' "$B_FALSE" | jq -r '.total')" = "1" ] || cv_fail "active=false expected total=1: $B_FALSE" $LINENO

# Cleanup
cv_step Cleanup "delete created products" $LINENO
for pid in "$ACTIVE1_ID" "$ACTIVE2_ID" "$INACTIVE_ID"; do
  if [ -n "$pid" ]; then
    cv_http DELETE "/api/products/${pid}"
  fi
done

echo "CODEVALID_TEST_ASSERTION_OK:api_92243116_19"
