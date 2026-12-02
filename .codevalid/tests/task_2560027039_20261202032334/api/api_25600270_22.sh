#!/usr/bin/env bash
set -euo pipefail
source "${CODEVALID_ROOT:-.}/.codevalid/lib/cv.sh"

BASE_URL="${BASE_URL:-http://app:6713}"
SUFFIX="$(date +%s%N)_$$"
CUST_EMAIL="unauth_cust_${SUFFIX}@example.com"
ADMIN_EMAIL="unauth_admin_${SUFFIX}@example.com"
CUST_ID=""
ADMIN_ID=""

# Given
cv_step Given "create an existing customer user to promote later" $LINENO
CUST_BODY="$(jq -n --arg e "$CUST_EMAIL" --arg n "Customer ${SUFFIX}" '{email: $e, name: $n, password: "valid-password-1", role: "customer"}')"
cv_http POST /api/users "$CUST_BODY"
[ "$CV_HTTP_STATUS" = "201" ] || cv_fail "Given failed creating customer: HTTP $CV_HTTP_STATUS: $CV_HTTP_BODY" $LINENO
CUST_ID="$(printf '%s' "$CV_HTTP_BODY" | jq -r '.id // empty')"
[ -n "$CUST_ID" ] || cv_fail "Given failed: missing customer id" $LINENO

# When
cv_step When "unauthenticated caller creates an admin, lists and fetches it, promotes customer to admin, and deletes the admin" $LINENO
ADMIN_BODY="$(jq -n --arg e "$ADMIN_EMAIL" --arg n "Admin ${SUFFIX}" '{email: $e, name: $n, password: "valid-password-2", role: "admin"}')"
cv_http POST /api/users "$ADMIN_BODY"
S_CREATE="$CV_HTTP_STATUS"; B_CREATE="$CV_HTTP_BODY"
ADMIN_ID="$(printf '%s' "$B_CREATE" | jq -r '.id // empty' 2>/dev/null || true)"

cv_http GET "/api/users?search=${SUFFIX}"
S_LIST="$CV_HTTP_STATUS"; B_LIST="$CV_HTTP_BODY"

S_GET=""; B_GET=""
S_DELETE=""; B_DELETE=""
if [ -n "$ADMIN_ID" ]; then
  cv_http GET "/api/users/${ADMIN_ID}"
  S_GET="$CV_HTTP_STATUS"; B_GET="$CV_HTTP_BODY"
fi

cv_http PATCH "/api/users/${CUST_ID}" '{"role":"admin"}'
S_PATCH="$CV_HTTP_STATUS"; B_PATCH="$CV_HTTP_BODY"

if [ -n "$ADMIN_ID" ]; then
  cv_http DELETE "/api/users/${ADMIN_ID}"
  S_DELETE="$CV_HTTP_STATUS"; B_DELETE="$CV_HTTP_BODY"
fi

# Then
cv_step Then "verify every unauthenticated request succeeded and changes were persisted" $LINENO
[ "$S_CREATE" = "201" ] || cv_fail "unauthenticated POST admin: expected 201 got $S_CREATE: $B_CREATE" $LINENO
[ -n "$ADMIN_ID" ] || cv_fail "missing admin id from create response" $LINENO
[ "$(printf '%s' "$B_CREATE" | jq -r '.role // empty')" = "admin" ] || cv_fail "created admin role mismatch: $B_CREATE" $LINENO

[ "$S_LIST" = "200" ] || cv_fail "unauthenticated GET list: expected 200 got $S_LIST: $B_LIST" $LINENO
IN_LIST="$(printf '%s' "$B_LIST" | jq --arg id "$ADMIN_ID" '[.items[] | select(.id == $id)] | length')"
[ "$IN_LIST" = "1" ] || cv_fail "created admin $ADMIN_ID not found in list: $B_LIST" $LINENO

[ "$S_GET" = "200" ] || cv_fail "unauthenticated GET admin: expected 200 got $S_GET: $B_GET" $LINENO
[ "$(printf '%s' "$B_GET" | jq -r '.id // empty')" = "$ADMIN_ID" ] || cv_fail "GET admin id mismatch" $LINENO
[ "$(printf '%s' "$B_GET" | jq -r '.role // empty')" = "admin" ] || cv_fail "GET admin role mismatch" $LINENO

[ "$S_PATCH" = "200" ] || cv_fail "unauthenticated PATCH role to admin: expected 200 got $S_PATCH: $B_PATCH" $LINENO
[ "$(printf '%s' "$B_PATCH" | jq -r '.role // empty')" = "admin" ] || cv_fail "PATCH response role mismatch: $B_PATCH" $LINENO

[ "$S_DELETE" = "204" ] || cv_fail "unauthenticated DELETE admin: expected 204 got $S_DELETE: $B_DELETE" $LINENO

cv_http GET "/api/users/${CUST_ID}"
[ "$CV_HTTP_STATUS" = "200" ] || cv_fail "expected promoted customer to be readable: HTTP $CV_HTTP_STATUS" $LINENO
[ "$(printf '%s' "$CV_HTTP_BODY" | jq -r '.role // empty')" = "admin" ] || cv_fail "promoted customer role was not stored as admin: $CV_HTTP_BODY" $LINENO

cv_http GET "/api/users/${ADMIN_ID}"
[ "$CV_HTTP_STATUS" = "404" ] || cv_fail "expected deleted admin to return 404 got $CV_HTTP_STATUS" $LINENO

# Cleanup
cv_step Cleanup "delete remaining users" $LINENO
if [ -n "$CUST_ID" ]; then
  cv_http DELETE "/api/users/${CUST_ID}"
fi
if [ -n "$ADMIN_ID" ]; then
  cv_http DELETE "/api/users/${ADMIN_ID}"
fi

echo "CODEVALID_TEST_ASSERTION_OK:api_25600270_22"
