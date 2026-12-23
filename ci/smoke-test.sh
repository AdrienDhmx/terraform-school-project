#!/usr/bin/env bash
# Functional test of the app: home page, list, add, update, delete.
# Usage: ci/smoke-test.sh <base-url>
set -euo pipefail
U="${1:?usage: $0 <base-url>}"
F="address=1 rue du Test&city=Paris&state=FR&email=ci@example.com&phone=0102030405"
NAME="CI-$(date +%s)"

check() { # check <description> <expected http code> <curl args...>
  local desc=$1 expected=$2; shift 2
  local code; code=$(curl -s -m 10 -o /dev/null -w '%{http_code}' "$@" || true)
  if [ "$code" != "$expected" ]; then echo "FAIL $desc: HTTP $code (expected $expected)"; exit 1; fi
  echo "ok   $desc"
}

check "home page" 200 "$U/"
check "list students" 200 "$U/students"
check "add student" 302 -d "name=$NAME&$F" "$U/supplier-add"

# The edit link of a row comes a few lines after the student name
ID=$(curl -s -m 10 "$U/students" | grep -A10 "$NAME" | grep -o 'supplier-update/[0-9]*' | head -1 | cut -d/ -f2 || true)
[ -n "$ID" ] || { echo "FAIL added student not found"; exit 1; }
echo "ok   added student found (id $ID)"

check "update student" 302 -d "id=$ID&name=$NAME-edited&$F" "$U/supplier-update"
curl -s -m 10 "$U/students" | grep -q "$NAME-edited" || { echo "FAIL update not visible"; exit 1; }
echo "ok   update visible"

check "delete student" 302 -X POST "$U/supplier-remove/$ID"
if curl -s -m 10 "$U/students" | grep -q "$NAME"; then echo "FAIL student still listed after delete"; exit 1; fi
echo "ok   delete visible"
echo "Smoke test passed."
