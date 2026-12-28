#!/bin/bash
# Runs a package's unit tests: unit_tests.sh <package folder> <folder for the logs> [name of a test to leave out]
# GitHub's Macs are slow and all tests start at once, so one that gives a timer or a socket a moment can miss it.
# Tests that failed run once more, by themselves: what is really broken fails again, and fails the build.
set -uo pipefail
package=$1
name=$(basename "$package")
log="$2/test-$name.log"
again="$2/test-$name-again.log"
leave_out=${3:-}

run() { ${SWIFT:-xcrun swift} test --package-path "$package" --scratch-path ".build/swiftpm-$name" "$@"; }
stop() { echo "$package: $1"; exit 1; }

if run ${leave_out:+--skip "$leave_out"} > "$log" 2>&1; then
  echo "$package: $(grep 'Test run with' "$log" | tail -1)"
  exit 0
fi
grep -nE 'error:|✘|failed' "$log" | head -60
tail -20 "$log"

# Only failed expectations are tried again, never a compile error, a crash or a failed XCTest.
grep -qE '^✘ Test run with .* failed after' "$log" || stop "the tests did not run to their end"
if grep -qE 'Executed [0-9]+ tests?, with [1-9]' "$log"; then stop "an XCTest failed"; fi
failed=$(grep -E '^✘ .*( failed after | recorded an issue )' "$log" | grep -vE '^✘ (Test run with|Suite [^ ]+ failed after) ')
if grep -qvE '^✘ Test [A-Za-z_][A-Za-z0-9_]*\(' <<< "$failed"; then stop "a failure without a test's name"; fi
names=$(sed -E 's/^✘ Test ([A-Za-z0-9_]+)\(.*/\1/' <<< "$failed" | sort -u)
count=$(wc -l <<< "$names" | tr -d ' ')
[ "$count" -le 10 ] || stop "$count tests failed, too many to be a slow machine"

echo "$package: once more, by themselves:" $names
run --no-parallel --filter "[./]($(paste -sd '|' - <<< "$names"))\\(" > "$again" 2>&1 || {
  grep -nE 'error:|✘|failed' "$again" | head -60
  stop "failed again"
}
ran=$(sed -nE 's/^[^ ]+ Test run with ([0-9]+) tests? .* passed after .*/\1/p' "$again" | tail -1)
[ "${ran:-0}" -ge "$count" ] || stop "only ${ran:-0} of the $count tests ran again"
echo "$package: $(grep 'Test run with' "$log" | tail -1)"
echo "$package: the $count that failed passed by themselves: $(grep 'Test run with' "$again" | tail -1)"
