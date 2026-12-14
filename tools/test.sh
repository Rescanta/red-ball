#!/usr/bin/env bash
# Run all tests headless (no window). Exit code 1 if any test fails.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(godot --headless --path . --script res://tests/run_tests.gd 2>&1) || status=$?
echo "$out" | grep -E "^\s+(ok|FAIL|-)|tests, |SCRIPT ERROR|Parse Error|ERROR:" || true
exit "${status:-0}"
