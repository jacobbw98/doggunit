#!/usr/bin/env bash
# Usage: tests/run_checks.sh [path-to-godot]. Share the Windows runner's suite order.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
godot=${1:-${GODOT:-godot}}
logs=$(mktemp -d "${TMPDIR:-/tmp}/doggunit-checks.XXXXXXXX")
echo "Logs: $logs"
suites=()
while IFS= read -r suite; do
    suites+=("$suite")
done < <(sed -nE "/^\\\$suites = @\\(/,/^\\)/s/^[[:space:]]*'([[:alnum:]_]+)',?[[:space:]]*$/\\1/p" "$root/tests/run_checks.ps1")
if (( ! ${#suites[@]} )); then echo 'No suites found' >&2; exit 1; fi
run() {
    local name=$1 log=$logs/$1.log
    shift
    if "$godot" --headless --path "$root" "$@" >"$log" 2>&1 && ! grep -Eq '^(SCRIPT ERROR|ERROR):' "$log"; then
        echo "PASS $name"
    else
        echo "FAIL $name — $log"
        tail -15 "$log"
        return 1
    fi
}
run import --import
failed=()
for suite in "${suites[@]}"; do
    run "$suite" --script "res://tests/$suite.gd" || failed+=("$suite")
done
if (( ${#failed[@]} )); then echo "Failed suites: ${failed[*]}"; exit 1; fi
echo "All ${#suites[@]} suites passed. Logs: $logs"
