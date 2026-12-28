#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p testresults
work=$(mktemp -d "$PWD/testresults/runner-check.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/tests/unit/a" "$work/tests/integration" "$work/src"
cp tests/testrunner.nim "$work/tests/"
cd "$work"
nim c --parallelBuild:2 --hints:off -o:runner tests/testrunner.nim
printf '%s\n' 'echo "unit ran"' > tests/unit/a/test_same.nim
printf '%s\n' 'echo "integration ran"' > tests/integration/test_same.nim
printf '%s\n' 'discard' > src/buddydrive.nim
REAL_NIM=$(command -v nim)
export REAL_NIM
printf '%s\n' '#!/bin/sh' 'echo "$@" >> builds' "exec \"$REAL_NIM\" \"\$@\"" > nim
chmod +x nim
export PATH="$PWD:$PATH"
./runner pattern all --verbose > output
test "$(wc -l < builds)" -eq 2
test "$(grep -Ec -- '--parallelBuild:[12] ' builds)" -eq 2
test "$(grep -c -- '-d:testing' builds)" -eq 1
grep -qx 'unit ran' output
grep -qx 'integration ran' output
./runner pattern all --jobs:1 --filter:unit --verbose > output
grep -qx 'unit ran' output
if grep -q 'integration ran' output; then exit 1; fi
test "$(grep -c -- '--parallelBuild:1' builds)" -eq 1
printf '%s\n' 'quit(3)' > tests/integration/test_same.nim
if ./runner pattern all > output 2>&1; then exit 1; fi
grep -q 'exit code 3' output
printf '%s\n' 'notValidNim()' > tests/unit/a/test_same.nim
if ./runner pattern all > output 2>&1; then exit 1; fi
grep -q 'compile: exit code' output
