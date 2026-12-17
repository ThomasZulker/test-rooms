#!/bin/sh
# Run every headless test (or the ones named). Exit code 0 only if all pass.
#   tools/run_tests.sh            all tests
#   tools/run_tests.sh core ui    just these
cd "$(dirname "$0")/.." || exit 2
GODOT="${GODOT:-godot}"
SKIP="bench"
if [ $# -gt 0 ]; then LIST="$*"; else LIST=$(ls tests/*.tscn | sed 's|tests/||; s|\.tscn||'); fi
fail=0
for t in $LIST; do
	case " $SKIP " in *" $t "*) [ $# -eq 0 ] && continue ;; esac
	out=$(timeout "${TEST_TIMEOUT:-300}" "$GODOT" --headless "res://tests/$t.tscn" 2>&1)
	code=$?
	line=$(printf '%s\n' "$out" | grep "TEST DONE" | tail -1)
	if [ $code -ne 0 ] || [ -z "$line" ]; then
		fail=1
		echo "FAIL  $t  (exit $code) $line"
		printf '%s\n' "$out" | grep -E "FAIL|SCRIPT ERROR|ERROR:|Parse Error" | head -20 | sed 's/^/      /'
	else
		echo "ok    $t  $line"
	fi
done
exit $fail
