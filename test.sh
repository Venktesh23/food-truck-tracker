#!/usr/bin/env bash
# Food Truck Tracker — working test (Option 6 requirement).
# Tests the running app at $BASE_URL (default http://localhost:5000):
#   health, list, open-only filter, invalid-input rejection, add a truck,
#   toggle open/closed, and delete the test truck again.
# Exits 0 on success, non-zero on the first failure.
set -u
BASE_URL="${BASE_URL:-http://localhost:5000}"
PASS=0

check() {
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS: $name"; PASS=$((PASS + 1))
  else
    echo "FAIL: $name" >&2; exit 1
  fi
}

check "health endpoint returns ok" \
  bash -c "curl -sf '$BASE_URL/health' | grep -q '\"db\":\"ok\"'"

check "list trucks contains Taco Bus" \
  bash -c "curl -sf '$BASE_URL/api/trucks' | grep -q 'Taco Bus'"

# Parse the JSON: the filter must return at least one truck, and every
# truck it returns must be open.
check "open-only filter returns only open trucks" \
  bash -c "curl -sf '$BASE_URL/api/trucks?status=open' | python3 -c 'import json,sys; t=json.load(sys.stdin); sys.exit(0 if t and all(x[\"status\"]==\"open\" for x in t) else 1)'"

check "invalid status filter is rejected with 400" \
  bash -c "[ \"\$(curl -s -o /dev/null -w '%{http_code}' '$BASE_URL/api/trucks?status=banana')\" = 400 ]"

check "home page renders" \
  bash -c "curl -sf '$BASE_URL/' | grep -q 'Food Truck Tracker'"

# Add a test truck, keep its id, then clean it up again.
NEW_ID=$(curl -sf -X POST "$BASE_URL/api/trucks" \
  -H 'Content-Type: application/json' \
  -d '{"name":"Test Truck","cuisine":"Test","location":"Test Lot","status":"open","menu_item":"Test Dish","hours":"Test"}' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
[ -n "$NEW_ID" ] || { echo "FAIL: add truck returned no id" >&2; exit 1; }
echo "PASS: add truck (id $NEW_ID)"; PASS=$((PASS + 1))

# If a later check fails, still remove the test truck so reruns start clean.
cleanup() {
  [ "$TRUCK_DELETED" = 1 ] || curl -sf -X DELETE "$BASE_URL/api/trucks/$NEW_ID" >/dev/null 2>&1
}
TRUCK_DELETED=0
trap cleanup EXIT

check "new truck is retrievable" \
  bash -c "curl -sf '$BASE_URL/api/trucks/$NEW_ID' | grep -q 'Test Truck'"

check "toggle flips the test truck to closed" \
  bash -c "curl -sf -X POST '$BASE_URL/api/trucks/$NEW_ID/toggle' | grep -q '\"status\":\"closed\"'"

check "delete removes the test truck" \
  bash -c "curl -sf -X DELETE '$BASE_URL/api/trucks/$NEW_ID' | grep -q '\"deleted\":$NEW_ID'"
TRUCK_DELETED=1

check "deleted truck returns 404" \
  bash -c "[ \"\$(curl -s -o /dev/null -w '%{http_code}' '$BASE_URL/api/trucks/$NEW_ID')\" = 404 ]"

echo "All $PASS checks passed."
