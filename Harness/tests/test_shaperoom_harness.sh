#!/bin/sh

set -eu

TEST_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
ROOT=$(CDPATH= cd -- "$TEST_DIR/../.." && pwd -P)
HARNESS="$ROOT/Harness/shaperoom-harness"
FIXTURES="$TEST_DIR/fixtures"
TMP_ROOT=$(mktemp -d /private/tmp/shaperoom-harness-tests.XXXXXX)

cleanup() {
    if [ -n "${TMP_ROOT:-}" ] && [ -d "$TMP_ROOT" ]; then
        rm -rf "$TMP_ROOT"
    fi
}
trap cleanup EXIT HUP INT TERM

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

expect_exit() {
    expected=$1
    label=$2
    shift 2
    set +e
    output=$($@ 2>&1)
    actual=$?
    set -e
    if [ "$actual" -ne "$expected" ]; then
        printf '%s\n' "$output" >&2
        fail "$label expected exit $expected, got $actual"
    fi
    EXPECTED_OUTPUT=$output
}

assert_contains() {
    haystack=$1
    needle=$2
    label=$3
    case "$haystack" in
        *"$needle"*) ;;
        *) fail "$label did not contain $needle" ;;
    esac
}

assert_json_field() {
    json_value=$1
    field=$2
    expected=$3
    python3 - "$field" "$expected" "$json_value" <<'PY'
import json
import sys

field, expected, value = sys.argv[1:]
actual = json.loads(value).get(field)
if str(actual) != expected:
    raise SystemExit("field %s: expected %s, got %s" % (field, expected, actual))
PY
}

assert_run_goal_pass_without_attempts() {
    json_value=$1
    label=$2
    python3 - "$label" "$json_value" <<'PY'
import json
import sys

label, value = sys.argv[1:]
payload = json.loads(value)
if payload.get("result") != "PASS":
    raise SystemExit("%s result was not PASS" % label)
if payload.get("attempts") != []:
    raise SystemExit("%s attempts were not empty: %r" % (label, payload.get("attempts")))
PY
}

assert_run_goal_fixture_incomplete() {
    json_value=$1
    label=$2
    python3 - "$label" "$json_value" <<'PY'
import json
import sys

label, value = sys.argv[1:]
payload = json.loads(value)
if payload.get("result") != "INCOMPLETE":
    raise SystemExit("%s result was not INCOMPLETE" % label)
attempts = payload.get("attempts")
if not isinstance(attempts, list) or not any(
    attempt.get("task_id") == "FIXTURE-VALID" and attempt.get("exit_code") == 0
    for attempt in attempts
    if isinstance(attempt, dict)
):
    raise SystemExit("%s did not record a successful FIXTURE-VALID attempt" % label)
pending_tasks = payload.get("pending_tasks")
if not isinstance(pending_tasks, list) or "FIXTURE-VALID" not in pending_tasks:
    raise SystemExit("%s did not report FIXTURE-VALID as pending" % label)
PY
}

copy_harness() {
    destination=$1
    mkdir -p "$destination/scripts"
    cp -R "$ROOT/Harness" "$destination/"
    cp -R "$ROOT/scripts/harness" "$destination/scripts/"
}

make_fixture_repo() {
    destination=$1
    shift
    git clone --no-local "$ROOT" "$destination" >/dev/null 2>&1
    copy_harness "$destination"
    for fixture in "$@"; do
        cp "$FIXTURES/$fixture" "$destination/.notdone/tasks/$(basename "$fixture")"
    done
    git -C "$destination" add Harness scripts .notdone/tasks
    git -C "$destination" -c user.name=HarnessTest -c user.email=harness-test@example.invalid commit -m fixture >/dev/null
    FIXTURE_HEAD=$(git -C "$destination" rev-parse HEAD)
    FIXTURE_BRANCH=$(git -C "$destination" symbolic-ref --short HEAD)
}

make_status_fixture_repo() {
    destination=$1
    fixture_status=$2
    case "$fixture_status" in
        PASS|READY) ;;
        *) fail "unsupported status fixture state: $fixture_status" ;;
    esac
    git clone --no-local "$ROOT" "$destination" >/dev/null 2>&1
    copy_harness "$destination"
    cp "$FIXTURES/FIXTURE-VALID.json" "$destination/.notdone/tasks/FIXTURE-VALID.json"
    python3 - "$destination" "$fixture_status" <<'PY'
import json
import pathlib
import sys

repository, fixture_status = sys.argv[1:]
tasks_dir = pathlib.Path(repository) / ".notdone" / "tasks"
for path in sorted(tasks_dir.glob("*.json")):
    value = json.loads(path.read_text(encoding="utf-8"))
    value["status"] = "PASS"
    if value.get("task_id") == "FIXTURE-VALID":
        value["status"] = fixture_status
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY
    git -C "$destination" add Harness scripts .notdone/tasks
    git -C "$destination" -c user.name=HarnessTest -c user.email=harness-test@example.invalid commit -m status-fixture >/dev/null
    STATUS_FIXTURE_HEAD=$(git -C "$destination" rev-parse HEAD)
}

run_fixture_with_baseline() {
    fixture_root=$1
    baseline=$2
    shift 2
    SHAPEROOM_HARNESS_ROOT="$fixture_root" \
    SHAPEROOM_HARNESS_BASELINE_COMMIT="$baseline" \
    SHAPEROOM_HARNESS_TEST_ALLOW_FIXTURE=1 \
    "$fixture_root/Harness/shaperoom-harness" "$@"
}

run_fixture_default_baseline() {
    fixture_root=$1
    shift
    (
        unset SHAPEROOM_HARNESS_BASELINE_COMMIT
        SHAPEROOM_HARNESS_ROOT="$fixture_root" \
        SHAPEROOM_HARNESS_TEST_ALLOW_FIXTURE=1 \
        "$fixture_root/Harness/shaperoom-harness" "$@"
    )
}

cd "$ROOT"

# The harness must not discover or invoke a native notdone executable.
FAKE_BIN=$(mktemp -d "$TMP_ROOT/fake-bin.XXXXXX")
cp "$FIXTURES/notdone-forbidden.sh" "$FAKE_BIN/notdone"
chmod 700 "$FAKE_BIN/notdone"
PATH="$FAKE_BIN:$PATH" EXPECTED_OUTPUT=$($HARNESS preflight)
assert_json_field "$EXPECTED_OUTPUT" result PASS

# The pre-fix integration gate must not remain in production logic.
OLD_GATE_SHA=4c65acfa3f2d6b52e057945943d8f4c266c87541
if rg --fixed-strings "$OLD_GATE_SHA" "$ROOT/scripts/harness/lib.sh" "$ROOT/Harness/shaperoom-harness" >/dev/null 2>&1; then
    fail "old integration gate SHA remains in production"
fi

# Lifecycle status mappings are exercised only in committed temporary fixture
# repositories.  Keep these assertions independent of the root task set.
ALL_PASS_REPO="$TMP_ROOT/all-pass-repo"
make_status_fixture_repo "$ALL_PASS_REPO" PASS
ALL_PASS_HEAD=$STATUS_FIXTURE_HEAD
EXPECTED_OUTPUT= expect_exit 1 all-pass-run-next run_fixture_with_baseline "$ALL_PASS_REPO" "$ALL_PASS_HEAD" run-next
assert_contains "$EXPECTED_OUTPUT" '"result":"NO_READY_TASK"' all-pass-run-next
EXPECTED_OUTPUT= expect_exit 0 all-pass-run-goal run_fixture_with_baseline "$ALL_PASS_REPO" "$ALL_PASS_HEAD" run-goal
assert_run_goal_pass_without_attempts "$EXPECTED_OUTPUT" all-pass-run-goal

READY_REPO="$TMP_ROOT/ready-repo"
make_status_fixture_repo "$READY_REPO" READY
READY_HEAD=$STATUS_FIXTURE_HEAD
EXPECTED_OUTPUT= expect_exit 1 ready-reconcile run_fixture_with_baseline "$READY_REPO" "$READY_HEAD" reconcile
assert_contains "$EXPECTED_OUTPUT" '"result":"INCOMPLETE"' ready-reconcile
assert_contains "$EXPECTED_OUTPUT" '"pending_tasks":["FIXTURE-VALID"]' ready-reconcile
EXPECTED_OUTPUT= expect_exit 1 ready-run-goal run_fixture_with_baseline "$READY_REPO" "$READY_HEAD" run-goal
assert_run_goal_fixture_incomplete "$EXPECTED_OUTPUT" ready-run-goal
EXPECTED_OUTPUT= expect_exit 1 ready-verify-all run_fixture_with_baseline "$READY_REPO" "$READY_HEAD" verify-all
assert_contains "$EXPECTED_OUTPUT" '"result":"INCOMPLETE"' ready-verify-all
assert_contains "$EXPECTED_OUTPUT" '"pending_tasks":["FIXTURE-VALID"]' ready-verify-all
READY_WORKTREE="$READY_REPO/.notdone/worktrees/SR-MVP-002--FIXTURE-VALID"
[ -d "$READY_WORKTREE" ] || fail "READY fixture worktree was not created"
EXPECTED_OUTPUT= expect_exit 0 ready-cleanup run_fixture_with_baseline "$READY_REPO" "$READY_HEAD" cleanup-worktrees --task FIXTURE-VALID
[ ! -e "$READY_WORKTREE" ] || fail "READY fixture worktree was not cleaned"

# Wave 0 uses the approved main-worktree exception; both management commands
# still exercise their lock and dispatch paths.
EXPECT_OUTPUT= expect_exit 0 create-worktrees "$HARNESS" create-worktrees
EXPECT_OUTPUT= expect_exit 0 cleanup-worktrees "$HARNESS" cleanup-worktrees

# A live lock is an environment failure and must not be treated as a task fail.
mkdir -p .notdone/runtime/harness.lock
python3 - "$$" > .notdone/runtime/harness.lock/owner.json <<'PY'
import json
import sys
print(json.dumps({"schema_version": 1, "pid": int(sys.argv[1]), "command": "test-lock"}))
PY
EXPECT_OUTPUT= expect_exit 3 live-lock "$HARNESS" create-worktrees
rm -f .notdone/runtime/harness.lock/owner.json
rmdir .notdone/runtime/harness.lock

# Valid schema, worktree ownership, dirty cleanup refusal, and redaction run in
# a committed temporary repository so the production allow-list stays frozen.
FIXTURE_REPO="$TMP_ROOT/fixture-repo"
make_fixture_repo "$FIXTURE_REPO" FIXTURE-VALID.json FIXTURE-REDACTION.json
FIXTURE_ENV="SHAPEROOM_HARNESS_ROOT=$FIXTURE_REPO SHAPEROOM_HARNESS_BASELINE_COMMIT=$FIXTURE_HEAD SHAPEROOM_HARNESS_TEST_ALLOW_FIXTURE=1"
eval "$FIXTURE_ENV \"$FIXTURE_REPO/Harness/shaperoom-harness\" preflight" >/dev/null
eval "$FIXTURE_ENV \"$FIXTURE_REPO/Harness/shaperoom-harness\" create-worktrees --task FIXTURE-VALID" >/dev/null
FIXTURE_WORKTREE="$FIXTURE_REPO/.notdone/worktrees/SR-MVP-002--FIXTURE-VALID"
[ -d "$FIXTURE_WORKTREE" ] || fail "managed worktree was not created"
touch "$FIXTURE_WORKTREE/dirty.txt"
set +e
eval "$FIXTURE_ENV \"$FIXTURE_REPO/Harness/shaperoom-harness\" cleanup-worktrees --task FIXTURE-VALID" >/dev/null 2>&1
dirty_exit=$?
set -e
[ "$dirty_exit" -eq 3 ] || fail "dirty cleanup expected exit 3, got $dirty_exit"
rm -f "$FIXTURE_WORKTREE/dirty.txt"
eval "$FIXTURE_ENV \"$FIXTURE_REPO/Harness/shaperoom-harness\" cleanup-worktrees --task FIXTURE-VALID" >/dev/null

mkdir "$FIXTURE_REPO/.notdone/worktrees/unowned"
set +e
eval "$FIXTURE_ENV \"$FIXTURE_REPO/Harness/shaperoom-harness\" cleanup-worktrees" >/dev/null 2>&1
unowned_exit=$?
set -e
[ "$unowned_exit" -eq 3 ] || fail "unowned cleanup expected exit 3, got $unowned_exit"
rmdir "$FIXTURE_REPO/.notdone/worktrees/unowned"

redaction_output=$(eval "$FIXTURE_ENV \"$FIXTURE_REPO/Harness/shaperoom-harness\" verify-task --task FIXTURE-REDACTION")
assert_contains "$redaction_output" '"result":"PASS"' redaction-verification
python3 - "$FIXTURE_REPO/.notdone/proofs/FIXTURE-REDACTION/verification.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    report = json.load(handle)
text = "\n".join(check.get("stdout", "") for check in report["checks"])
if "[REDACTED]" not in text:
    raise SystemExit("redaction marker missing")
if "super-secret-token-123456" in text or "bearer-secret-123456" in text:
    raise SystemExit("secret leaked into verification proof")
PY

# A fixture repository's committed HEAD is the default baseline when no
# override is supplied; an explicit mismatched override remains fatal.
DEFAULT_BASELINE_REPO="$TMP_ROOT/default-baseline-repo"
make_fixture_repo "$DEFAULT_BASELINE_REPO" FIXTURE-VALID.json
DEFAULT_BASELINE_HEAD=$FIXTURE_HEAD
EXPECTED_OUTPUT= expect_exit 0 default-derived-baseline run_fixture_default_baseline "$DEFAULT_BASELINE_REPO" preflight
assert_contains "$EXPECTED_OUTPUT" "\"baseline_commit\":\"$DEFAULT_BASELINE_HEAD\"" default-derived-baseline

MISMATCH_COMMIT=0000000000000000000000000000000000000000
set +e
mismatch_output=$(SHAPEROOM_HARNESS_ROOT="$DEFAULT_BASELINE_REPO" SHAPEROOM_HARNESS_BASELINE_COMMIT="$MISMATCH_COMMIT" "$DEFAULT_BASELINE_REPO/Harness/shaperoom-harness" preflight 2>&1)
mismatch_exit=$?
set -e
[ "$mismatch_exit" -eq 3 ] || fail "explicit baseline mismatch expected exit 3, got $mismatch_exit"
assert_contains "$mismatch_output" "\"expected\":\"$MISMATCH_COMMIT\"" explicit-baseline-mismatch

# Task execution uses the managed worktree's exact cwd.  A task write outside
# its own allow-list is rejected even when ROOT has an independently allowed
# Harness/ change; run-next and run-goal must both fail closed with exit 3.
FORBIDDEN_REPO="$TMP_ROOT/forbidden-repo"
make_fixture_repo "$FORBIDDEN_REPO" FIXTURE-FORBIDDEN.json
FORBIDDEN_HEAD=$FIXTURE_HEAD
FORBIDDEN_WORKTREE="$FORBIDDEN_REPO/.notdone/worktrees/SR-MVP-002--FIXTURE-FORBIDDEN"
touch "$FORBIDDEN_REPO/Harness/root-global-prefix.txt"
EXPECTED_OUTPUT= expect_exit 3 forbidden-run-next run_fixture_with_baseline "$FORBIDDEN_REPO" "$FORBIDDEN_HEAD" run-next --task FIXTURE-FORBIDDEN
assert_contains "$EXPECTED_OUTPUT" "forbidden-worktree.txt" forbidden-run-next-path
[ -f "$FORBIDDEN_WORKTREE/Harness/tests/fixtures/forbidden-worktree.txt" ] || fail "run-next did not execute in its managed worktree"
rm -f "$FORBIDDEN_WORKTREE/Harness/tests/fixtures/forbidden-worktree.txt"
EXPECTED_OUTPUT= expect_exit 0 forbidden-cleanup-after-run-next run_fixture_with_baseline "$FORBIDDEN_REPO" "$FORBIDDEN_HEAD" cleanup-worktrees --task FIXTURE-FORBIDDEN

EXPECTED_OUTPUT= expect_exit 3 forbidden-run-goal run_fixture_with_baseline "$FORBIDDEN_REPO" "$FORBIDDEN_HEAD" run-goal
assert_contains "$EXPECTED_OUTPUT" "forbidden-worktree.txt" forbidden-run-goal-path
[ -f "$FORBIDDEN_WORKTREE/Harness/tests/fixtures/forbidden-worktree.txt" ] || fail "run-goal did not execute in its managed worktree"
rm -f "$FORBIDDEN_WORKTREE/Harness/tests/fixtures/forbidden-worktree.txt"
EXPECTED_OUTPUT= expect_exit 0 forbidden-cleanup-after-run-goal run_fixture_with_baseline "$FORBIDDEN_REPO" "$FORBIDDEN_HEAD" cleanup-worktrees --task FIXTURE-FORBIDDEN
rm -f "$FORBIDDEN_REPO/Harness/root-global-prefix.txt"

# A dirty managed worktree is refused before the task command starts, for both
# execution entry points.
DIRTY_REPO="$TMP_ROOT/dirty-repo"
make_fixture_repo "$DIRTY_REPO" FIXTURE-DIRTY.json
DIRTY_HEAD=$FIXTURE_HEAD
DIRTY_WORKTREE="$DIRTY_REPO/.notdone/worktrees/SR-MVP-002--FIXTURE-DIRTY"
EXPECTED_OUTPUT= expect_exit 0 dirty-create run_fixture_with_baseline "$DIRTY_REPO" "$DIRTY_HEAD" create-worktrees --task FIXTURE-DIRTY
touch "$DIRTY_WORKTREE/dirty-before-execution.txt"
EXPECTED_OUTPUT= expect_exit 3 dirty-run-next run_fixture_with_baseline "$DIRTY_REPO" "$DIRTY_HEAD" run-next --task FIXTURE-DIRTY
assert_contains "$EXPECTED_OUTPUT" "dirty-before-execution.txt" dirty-run-next-path
[ ! -e "$DIRTY_WORKTREE/Harness/tests/fixtures/dirty-execution-marker.txt" ] || fail "run-next executed in a dirty worktree"
rm -f "$DIRTY_WORKTREE/dirty-before-execution.txt"
EXPECTED_OUTPUT= expect_exit 0 dirty-cleanup-after-run-next run_fixture_with_baseline "$DIRTY_REPO" "$DIRTY_HEAD" cleanup-worktrees --task FIXTURE-DIRTY

EXPECTED_OUTPUT= expect_exit 0 dirty-recreate run_fixture_with_baseline "$DIRTY_REPO" "$DIRTY_HEAD" create-worktrees --task FIXTURE-DIRTY
touch "$DIRTY_WORKTREE/dirty-before-execution.txt"
EXPECTED_OUTPUT= expect_exit 3 dirty-run-goal run_fixture_with_baseline "$DIRTY_REPO" "$DIRTY_HEAD" run-goal
assert_contains "$EXPECTED_OUTPUT" "dirty-before-execution.txt" dirty-run-goal-path
[ ! -e "$DIRTY_WORKTREE/Harness/tests/fixtures/dirty-execution-marker.txt" ] || fail "run-goal executed in a dirty worktree"
rm -f "$DIRTY_WORKTREE/dirty-before-execution.txt"
EXPECTED_OUTPUT= expect_exit 0 dirty-cleanup-after-run-goal run_fixture_with_baseline "$DIRTY_REPO" "$DIRTY_HEAD" cleanup-worktrees --task FIXTURE-DIRTY

# An allowed write in the managed worktree is accepted; READY remains an
# incomplete task, so the command's contract-level result is exit 1.
ALLOWED_REPO="$TMP_ROOT/allowed-repo"
make_fixture_repo "$ALLOWED_REPO" FIXTURE-ALLOWED.json
ALLOWED_HEAD=$FIXTURE_HEAD
ALLOWED_WORKTREE="$ALLOWED_REPO/.notdone/worktrees/SR-MVP-002--FIXTURE-ALLOWED"
EXPECTED_OUTPUT= expect_exit 1 allowed-run-next run_fixture_with_baseline "$ALLOWED_REPO" "$ALLOWED_HEAD" run-next --task FIXTURE-ALLOWED
assert_contains "$EXPECTED_OUTPUT" '"result":"INCOMPLETE"' allowed-write-result
[ -f "$ALLOWED_WORKTREE/Harness/tests/fixtures/allowed-worktree.txt" ] || fail "allowed task write was rejected or ran in ROOT"
rm -f "$ALLOWED_WORKTREE/Harness/tests/fixtures/allowed-worktree.txt"
EXPECTED_OUTPUT= expect_exit 0 allowed-cleanup run_fixture_with_baseline "$ALLOWED_REPO" "$ALLOWED_HEAD" cleanup-worktrees --task FIXTURE-ALLOWED

# Detached HEAD is a hard environment refusal.
git -C "$FIXTURE_REPO" checkout --detach HEAD >/dev/null 2>&1
set +e
eval "$FIXTURE_ENV \"$FIXTURE_REPO/Harness/shaperoom-harness\" preflight" >/dev/null 2>&1
detached_exit=$?
set -e
[ "$detached_exit" -eq 3 ] || fail "detached HEAD expected exit 3, got $detached_exit"
git -C "$FIXTURE_REPO" checkout "$FIXTURE_BRANCH" >/dev/null 2>&1

# Malformed, extra-field, and traversal fixtures fail closed with schema exit 2.
BAD_REPO="$TMP_ROOT/bad-repo"
make_fixture_repo "$BAD_REPO" FIXTURE-BAD.json
BAD_HEAD=$FIXTURE_HEAD
BAD_ENV="SHAPEROOM_HARNESS_ROOT=$BAD_REPO SHAPEROOM_HARNESS_BASELINE_COMMIT=$BAD_HEAD"
set +e
eval "$BAD_ENV \"$BAD_REPO/Harness/shaperoom-harness\" preflight" >/dev/null 2>&1
bad_exit=$?
set -e
[ "$bad_exit" -eq 2 ] || fail "extra-field schema expected exit 2, got $bad_exit"

MALFORMED_REPO="$TMP_ROOT/malformed-repo"
make_fixture_repo "$MALFORMED_REPO" invalid-json.json
MALFORMED_HEAD=$FIXTURE_HEAD
MALFORMED_ENV="SHAPEROOM_HARNESS_ROOT=$MALFORMED_REPO SHAPEROOM_HARNESS_BASELINE_COMMIT=$MALFORMED_HEAD"
set +e
eval "$MALFORMED_ENV \"$MALFORMED_REPO/Harness/shaperoom-harness\" preflight" >/dev/null 2>&1
malformed_exit=$?
set -e
[ "$malformed_exit" -eq 2 ] || fail "malformed JSON expected exit 2, got $malformed_exit"

TRAVERSAL_REPO="$TMP_ROOT/traversal-repo"
make_fixture_repo "$TRAVERSAL_REPO" FIXTURE-TRAVERSAL.json
TRAVERSAL_HEAD=$FIXTURE_HEAD
TRAVERSAL_ENV="SHAPEROOM_HARNESS_ROOT=$TRAVERSAL_REPO SHAPEROOM_HARNESS_BASELINE_COMMIT=$TRAVERSAL_HEAD"
set +e
eval "$TRAVERSAL_ENV \"$TRAVERSAL_REPO/Harness/shaperoom-harness\" preflight" >/dev/null 2>&1
traversal_exit=$?
set -e
[ "$traversal_exit" -eq 2 ] || fail "traversal schema expected exit 2, got $traversal_exit"

printf '%s\n' 'harness tests: PASS'
