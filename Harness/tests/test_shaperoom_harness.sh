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
    git -C "$destination" -c user.name=HarnessTest -c user.email=harness-test@example.invalid commit -m fixture >/dev/null || :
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

make_rebuild_fixture_repo() {
    destination=$1
    git clone --no-local "$ROOT" "$destination" >/dev/null 2>&1
    copy_harness "$destination"
    mkdir -p "$destination/.notdone" "$destination/.codex" "$destination/Documentation"
    cp -R "$ROOT/.notdone/." "$destination/.notdone/"
    cp -R "$ROOT/.codex/." "$destination/.codex/"
    cp -R "$ROOT/Documentation/." "$destination/Documentation/"
    # The rebuild inspector fixtures exercise task-owned source manifests.  Do
    # not copy the full app asset catalog: Design's App/Resources root may be
    # empty in this synthetic fixture, while the task T1 still binds it
    # deterministically.  This keeps the self-hosted suite bounded.
    mkdir -p "$destination/Modules" "$destination/Config"
    cp -R "$ROOT/Modules/." "$destination/Modules/"
    cp -R "$ROOT/Config/." "$destination/Config/"
    git -C "$destination" add -A Harness scripts .notdone .codex Documentation
    git -C "$destination" -c user.name=HarnessTest -c user.email=harness-test@example.invalid commit -m rebuild-fixture >/dev/null
}

run_rebuild_fixture() {
    fixture_root=$1
    shift
    SHAPEROOM_HARNESS_ROOT="$fixture_root" \
    "$fixture_root/Harness/shaperoom-harness" "$@"
}

replace_fixture_json() {
    fixture_root=$1
    relative=$2
    python3 - "$fixture_root" "$relative" <<'PY'
import json
import pathlib
import sys

root, relative = sys.argv[1:]
path = pathlib.Path(root) / relative
value = json.loads(path.read_text(encoding="utf-8"))
if relative.endswith("SR-RB-HARNESS-T01.json"):
    value["reconciled_by"] = "HARNESS_WORKER"
    value["reconciled_at"] = "2026-08-06T01:15:00Z"
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY
}

prepare_cross_task_inspection_packets() {
    fixture_root=$1
    case "$fixture_root" in
        "$TMP_ROOT"/*) ;;
        *) fail "refusing to prepare proof packets outside test temporary root" ;;
    esac
    for task_id in SR-RB-DESIGN-SYSTEM-T01 SR-RB-ROUTE-CORE-T01 SR-RB-CLOUD-SOCIAL-T01 SR-RB-PURCHASE-T01; do
        rm -rf "$fixture_root/.notdone/proofs/$task_id"
        mkdir -p "$fixture_root/.notdone/proofs/$task_id"
        python3 - "$fixture_root/.notdone/proofs/$task_id/T0-owned.json" "$task_id" <<'PY'
import json
import pathlib
import sys
path = pathlib.Path(sys.argv[1])
task_id = sys.argv[2]
path.write_text(json.dumps({
    "schema_version": 1,
    "goal_id": "SR-REBUILD-003",
    "task_id": task_id,
    "snapshot": "T0",
    "aggregate_sha256": "0" * 64,
}, sort_keys=True) + "\n", encoding="utf-8")
PY
        run_rebuild_fixture "$fixture_root" source-manifest --goal SR-REBUILD-003 --scope task --task "$task_id" --snapshot T1 --output ".notdone/proofs/$task_id/T1-owned.json" >/dev/null
    done
    python3 - "$fixture_root" <<'PY'
import hashlib
import json
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
tasks = [
    "SR-RB-DESIGN-SYSTEM-T01",
    "SR-RB-ROUTE-CORE-T01",
    "SR-RB-CLOUD-SOCIAL-T01",
    "SR-RB-PURCHASE-T01",
]

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def write_json(path, value):
    path.write_text(json.dumps(value, sort_keys=True) + "\n", encoding="utf-8")

for task in tasks:
    proof = root / ".notdone" / "proofs" / task
    t1 = proof / "T1-owned.json"
    t1_payload = json.loads(t1.read_text(encoding="utf-8"))
    t1_sha = digest(t1)
    t1_aggregate = t1_payload["aggregate_sha256"]
    if task == "SR-RB-CLOUD-SOCIAL-T01":
        write_json(proof / "model-attestation.json", {
            "task_id": task,
            "requested": {"implementation": "gpt-5.6-terra/xhigh", "independent_review": "gpt-5.6-sol/xhigh/read-only"},
            "resolved": {"implementation": "gpt-5.6-terra/xhigh"},
            "fallback_used": False,
        })
    else:
        write_json(proof / "model-attestation.json", {
            "task_id": task,
            "requested_model": "gpt-5.6-terra",
            "requested_reasoning": "xhigh",
            "resolved_model": "gpt-5.6-terra",
            "resolved_reasoning": "xhigh",
            "independent_verifier": "gpt-5.6-sol/xhigh/read-only",
            "fallback_used": False,
        })
    (proof / "self-verification.md").write_text(
        "verified T1 %s aggregate %s\n" % (t1_sha, t1_aggregate), encoding="utf-8"
    )
    write_json(proof / "exit-codes.json", {"task_id": task, "result": "PASS"})
    (proof / "final-status.txt").write_text("READY_FOR_SOL_READ_ONLY_REVIEW\n", encoding="utf-8")
    if task == "SR-RB-DESIGN-SYSTEM-T01":
        records = []
        for path in sorted(proof.iterdir()):
            if path.name == "proof-record-manifest.json":
                continue
            records.append({"path": path.name, "bytes": path.stat().st_size, "sha256": digest(path)})
        write_json(proof / "proof-record-manifest.json", {
            "schema_version": 1,
            "task_id": task,
            "t1_manifest_sha256": t1_sha,
            "records": records,
        })
    elif task == "SR-RB-CLOUD-SOCIAL-T01":
        rows = ["# path\ttype\tbytes\tsha256"]
        for path in sorted(proof.iterdir()):
            if path.name == "proof-artifact-byte-manifest.tsv":
                continue
            relative = ".notdone/proofs/%s/%s" % (task, path.name)
            rows.append("%s\tregular\t%d\t%s" % (relative, path.stat().st_size, digest(path)))
        (proof / "proof-artifact-byte-manifest.tsv").write_text("\n".join(rows) + "\n", encoding="utf-8")
    else:
        write_json(proof / "source-proof-integrity.json", {
            "schema_version": 1,
            "task_id": task,
            "t1_manifest": ".notdone/proofs/%s/T1-owned.json" % task,
            "t1_manifest_sha256": t1_sha,
            "t1_aggregate_sha256": t1_aggregate,
            "source_identity": "BYTE_MANIFESTS_ARE_AUTHORITY",
            "result": "PASS",
        })
PY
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
LEGACY_PREFLIGHT_REPO="$TMP_ROOT/legacy-preflight-repo"
make_fixture_repo "$LEGACY_PREFLIGHT_REPO"
FAKE_BIN=$(mktemp -d "$TMP_ROOT/fake-bin.XXXXXX")
cp "$FIXTURES/notdone-forbidden.sh" "$FAKE_BIN/notdone"
chmod 700 "$FAKE_BIN/notdone"
PATH="$FAKE_BIN:$PATH" EXPECTED_OUTPUT=$(SHAPEROOM_HARNESS_ROOT="$LEGACY_PREFLIGHT_REPO" "$LEGACY_PREFLIGHT_REPO/Harness/shaperoom-harness" preflight)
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
EXPECT_OUTPUT= expect_exit 0 create-worktrees env SHAPEROOM_HARNESS_ROOT="$LEGACY_PREFLIGHT_REPO" "$LEGACY_PREFLIGHT_REPO/Harness/shaperoom-harness" create-worktrees
EXPECT_OUTPUT= expect_exit 0 cleanup-worktrees env SHAPEROOM_HARNESS_ROOT="$LEGACY_PREFLIGHT_REPO" "$LEGACY_PREFLIGHT_REPO/Harness/shaperoom-harness" cleanup-worktrees

# A live lock is an environment failure and must not be treated as a task fail.
mkdir -p "$LEGACY_PREFLIGHT_REPO/.notdone/runtime/harness.lock"
python3 - "$$" > "$LEGACY_PREFLIGHT_REPO/.notdone/runtime/harness.lock/owner.json" <<'PY'
import json
import sys
print(json.dumps({"schema_version": 1, "pid": int(sys.argv[1]), "command": "test-lock"}))
PY
EXPECT_OUTPUT= expect_exit 3 live-lock env SHAPEROOM_HARNESS_ROOT="$LEGACY_PREFLIGHT_REPO" "$LEGACY_PREFLIGHT_REPO/Harness/shaperoom-harness" create-worktrees
rm -f "$LEGACY_PREFLIGHT_REPO/.notdone/runtime/harness.lock/owner.json"
rmdir "$LEGACY_PREFLIGHT_REPO/.notdone/runtime/harness.lock"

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

# Rebuild contracts are parent-first.  These focused fixture assertions run
# only at the outer level: verify-task re-runs this suite with the context
# marker and must not recursively collect rebuild proof.
if [ "${SHAPEROOM_HARNESS_VERIFY_CONTEXT:-0}" != "1" ]; then
    REBUILD_REPO="$TMP_ROOT/rebuild-repo"
    make_rebuild_fixture_repo "$REBUILD_REPO"
    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" <<'PY'
import json
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
value = json.loads(path.read_text(encoding="utf-8"))
value["status"] = "READY"
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY

    python3 - "$REBUILD_REPO/.notdone/tasks/FOREIGN-HISTORICAL-BAD.json" <<'PY'
import pathlib
import sys
pathlib.Path(sys.argv[1]).write_text('{"parent_goal_id":"SR-MVP-002","unexpected":true}\n', encoding="utf-8")
PY
    EXPECTED_OUTPUT= expect_exit 0 rebuild-parent-first-foreign run_rebuild_fixture "$REBUILD_REPO" preflight --goal SR-REBUILD-003
    assert_contains "$EXPECTED_OUTPUT" '"result":"PASS"' rebuild-parent-first-foreign

    replace_fixture_json "$REBUILD_REPO" .notdone/tasks/SR-RB-HARNESS-T01.json
    EXPECTED_OUTPUT= expect_exit 0 rebuild-valid-reconciliation-pair run_rebuild_fixture "$REBUILD_REPO" preflight --goal SR-REBUILD-003
    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" <<'PY'
import json
import pathlib
import sys
path = pathlib.Path(sys.argv[1])
value = json.loads(path.read_text(encoding="utf-8"))
value["verified_at"] = "2026-08-06T01:16:00Z"
value["verification_result"] = "PASS"
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY
    EXPECTED_OUTPUT= expect_exit 0 rebuild-valid-verification-pair run_rebuild_fixture "$REBUILD_REPO" preflight --goal SR-REBUILD-003
    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" <<'PY'
import json
import pathlib
import sys
path = pathlib.Path(sys.argv[1])
value = json.loads(path.read_text(encoding="utf-8"))
value["verification_result"] = "legacy prose is not an allowed result"
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY
    EXPECTED_OUTPUT= expect_exit 2 rebuild-invalid-verification-result run_rebuild_fixture "$REBUILD_REPO" preflight --goal SR-REBUILD-003
    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" <<'PY'
import json
import pathlib
import sys
path = pathlib.Path(sys.argv[1])
value = json.loads(path.read_text(encoding="utf-8"))
value.pop("verified_at", None)
value.pop("verification_result", None)
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY
    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" <<'PY'
import json
import pathlib
import sys
path = pathlib.Path(sys.argv[1])
value = json.loads(path.read_text(encoding="utf-8"))
del value["reconciled_at"]
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY
    EXPECTED_OUTPUT= expect_exit 2 rebuild-partial-reconciliation-pair run_rebuild_fixture "$REBUILD_REPO" preflight --goal SR-REBUILD-003
    assert_contains "$EXPECTED_OUTPUT" 'partial reconciliation pair' rebuild-partial-reconciliation-pair
    replace_fixture_json "$REBUILD_REPO" .notdone/tasks/SR-RB-HARNESS-T01.json

    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" <<'PY'
import json
import pathlib
import sys
path = pathlib.Path(sys.argv[1])
value = json.loads(path.read_text(encoding="utf-8"))
value["unexpected"] = "reject-me"
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY
    EXPECTED_OUTPUT= expect_exit 2 rebuild-selected-extra-field run_rebuild_fixture "$REBUILD_REPO" preflight --goal SR-REBUILD-003
    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" <<'PY'
import json
import pathlib
import sys
path = pathlib.Path(sys.argv[1])
value = json.loads(path.read_text(encoding="utf-8"))
value.pop("unexpected", None)
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY

    REBUILD_T1=.notdone/proofs/SR-RB-HARNESS-T01/T1-owned.json
    find "$REBUILD_REPO/.notdone/proofs/SR-RB-HARNESS-T01" -type f ! -name T0-owned.json -delete
    EXPECTED_OUTPUT= expect_exit 0 rebuild-create-t1 run_rebuild_fixture "$REBUILD_REPO" source-manifest --goal SR-REBUILD-003 --scope task --task SR-RB-HARNESS-T01 --snapshot T1 --output "$REBUILD_T1"
    EXPECTED_OUTPUT= expect_exit 0 rebuild-verify-t1 run_rebuild_fixture "$REBUILD_REPO" verify-task-manifest --goal SR-REBUILD-003 --task-manifest "$REBUILD_T1" --read-only
    mkdir -p "$REBUILD_REPO/App"
    touch "$REBUILD_REPO/App/sibling-owned-by-another-worker.swift"
    EXPECTED_OUTPUT= expect_exit 0 rebuild-sibling-disjoint-t1 run_rebuild_fixture "$REBUILD_REPO" verify-task-manifest --goal SR-REBUILD-003 --task-manifest "$REBUILD_T1" --read-only
    EXPECTED_OUTPUT= expect_exit 2 rebuild-manifest-traversal run_rebuild_fixture "$REBUILD_REPO" source-manifest --goal SR-REBUILD-003 --scope task --task SR-RB-HARNESS-T01 --snapshot T1 --output ../unsafe.json

    # verify-task / collect-proof are exercised for their proof lifecycle.
    # Keep that nested fixture command constant-time: invoking this entire
    # self-hosted suite recursively would only duplicate the assertions above.
    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" <<'PY'
import json
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
value = json.loads(path.read_text(encoding="utf-8"))
value["command"] = "true"
value["verification_commands"] = ["true"]
path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
PY
    EXPECTED_OUTPUT= expect_exit 0 rebuild-verify-task run_rebuild_fixture "$REBUILD_REPO" verify-task --goal SR-REBUILD-003 --task SR-RB-HARNESS-T01
    EXPECTED_OUTPUT= expect_exit 0 rebuild-collect-proof run_rebuild_fixture "$REBUILD_REPO" collect-proof --goal SR-REBUILD-003 --task SR-RB-HARNESS-T01
    PROOF_BEFORE=$(find "$REBUILD_REPO" -type f -print0 | sort -z | xargs -0 shasum -a 256)
    EXPECTED_OUTPUT= expect_exit 0 rebuild-inspect-proof run_rebuild_fixture "$REBUILD_REPO" inspect-proof --goal SR-REBUILD-003 --task SR-RB-HARNESS-T01 --task-manifest "$REBUILD_T1" --read-only
    PROOF_AFTER=$(find "$REBUILD_REPO" -type f -print0 | sort -z | xargs -0 shasum -a 256)
    [ "$PROOF_BEFORE" = "$PROOF_AFTER" ] || fail "inspect-proof wrote repository bytes"

    REBUILD_S1=.notdone/proofs/SR-REBUILD-003/S1-product.json
    REBUILD_C1=.notdone/proofs/SR-REBUILD-003/C1-control.json
    EXPECTED_OUTPUT= expect_exit 0 rebuild-create-s1 run_rebuild_fixture "$REBUILD_REPO" source-manifest --goal SR-REBUILD-003 --scope product --snapshot S1-product --output "$REBUILD_S1"
    EXPECTED_OUTPUT= expect_exit 0 rebuild-create-c1 run_rebuild_fixture "$REBUILD_REPO" source-manifest --goal SR-REBUILD-003 --scope control --snapshot C1-control --output "$REBUILD_C1"
    EXPECTED_OUTPUT= expect_exit 0 rebuild-verify-s1 run_rebuild_fixture "$REBUILD_REPO" verify-product-manifest --goal SR-REBUILD-003 --product-manifest "$REBUILD_S1" --read-only
    python3 - "$REBUILD_REPO/.notdone/tasks/SR-RB-HARNESS-T01.json" "$REBUILD_REPO/.notdone/goals/SR-REBUILD-003.json" <<'PY'
import json
import pathlib
import sys
task_path, goal_path = map(pathlib.Path, sys.argv[1:])
task = json.loads(task_path.read_text(encoding="utf-8"))
task["status"] = "PASS"
task_path.write_text(json.dumps(task, indent=2) + "\n", encoding="utf-8")
goal = json.loads(goal_path.read_text(encoding="utf-8"))
goal["status"] = "LOCAL_MVP_COMPLETE"
goal_path.write_text(json.dumps(goal, indent=2) + "\n", encoding="utf-8")
PY
    EXPECTED_OUTPUT= expect_exit 0 rebuild-verify-c1-transition run_rebuild_fixture "$REBUILD_REPO" verify-control-manifest --goal SR-REBUILD-003 --control-manifest "$REBUILD_C1" --task SR-RB-HARNESS-T01 --expected-transition READY:PASS --proof-dir .notdone/proofs/SR-RB-HARNESS-T01 --read-only
    mkdir -p "$REBUILD_REPO/Documentation/Verification"
    printf '%s\n' 'S1-product.json C1-control.json' > "$REBUILD_REPO/Documentation/Verification/RebuildFinalVerification.md"
    MASTER_BEFORE=$(find "$REBUILD_REPO" -type f -print0 | sort -z | xargs -0 shasum -a 256)
    EXPECTED_OUTPUT= expect_exit 0 rebuild-master-read-only run_rebuild_fixture "$REBUILD_REPO" verify-master --goal SR-REBUILD-003 --task SR-RB-HARNESS-T01 --product-manifest "$REBUILD_S1" --control-manifest "$REBUILD_C1" --read-only
    MASTER_AFTER=$(find "$REBUILD_REPO" -type f -print0 | sort -z | xargs -0 shasum -a 256)
    [ "$MASTER_BEFORE" = "$MASTER_AFTER" ] || fail "verify-master wrote repository bytes"

    ROUTE_MISMATCH_REPO="$TMP_ROOT/rebuild-route-mismatch-repo"
    make_rebuild_fixture_repo "$ROUTE_MISMATCH_REPO"
    printf '%s\n' '# stale route fixture' >> "$ROUTE_MISMATCH_REPO/.codex/agents/purchase-worker.toml"
    EXPECTED_OUTPUT= expect_exit 1 rebuild-routing-hash-mismatch run_rebuild_fixture "$ROUTE_MISMATCH_REPO" preflight --goal SR-REBUILD-003
    assert_contains "$EXPECTED_OUTPUT" 'routing config hash mismatch' rebuild-routing-hash-mismatch

    # inspect-proof supports each approved Wave 1 proof packet by its selected
    # plan and core bindings, rather than imposing the Harness artifact names.
    INSPECTION_REPO="$TMP_ROOT/inspection-repo"
    make_rebuild_fixture_repo "$INSPECTION_REPO"
    prepare_cross_task_inspection_packets "$INSPECTION_REPO"
    NESTED_ARTIFACT_DIR="$INSPECTION_REPO/.notdone/proofs/SR-RB-PURCHASE-T01/artifacts"
    mkdir -p "$NESTED_ARTIFACT_DIR"
    printf '%s\n' 'focused observer result: PASS' > "$NESTED_ARTIFACT_DIR/focused-observer.txt"
    INSPECTION_BEFORE=$(find "$INSPECTION_REPO" -type f -print0 | sort -z | xargs -0 shasum -a 256)
    for inspected_task in SR-RB-DESIGN-SYSTEM-T01 SR-RB-ROUTE-CORE-T01 SR-RB-CLOUD-SOCIAL-T01 SR-RB-PURCHASE-T01; do
        EXPECTED_OUTPUT= expect_exit 0 "inspect-$inspected_task" run_rebuild_fixture "$INSPECTION_REPO" inspect-proof --goal SR-REBUILD-003 --task "$inspected_task" --task-manifest ".notdone/proofs/$inspected_task/T1-owned.json" --read-only
        assert_contains "$EXPECTED_OUTPUT" '"result":"PASS"' "inspect-$inspected_task"
    done
    INSPECTION_AFTER=$(find "$INSPECTION_REPO" -type f -print0 | sort -z | xargs -0 shasum -a 256)
    [ "$INSPECTION_BEFORE" = "$INSPECTION_AFTER" ] || fail "cross-task inspect-proof wrote repository bytes"

    ln -s ../final-status.txt "$NESTED_ARTIFACT_DIR/unsafe-link"
    EXPECTED_OUTPUT= expect_exit 3 inspect-nested-symlink-rejected run_rebuild_fixture "$INSPECTION_REPO" inspect-proof --goal SR-REBUILD-003 --task SR-RB-PURCHASE-T01 --task-manifest .notdone/proofs/SR-RB-PURCHASE-T01/T1-owned.json --read-only
    rm -f "$NESTED_ARTIFACT_DIR/unsafe-link"
    mkfifo "$NESTED_ARTIFACT_DIR/unsafe-special"
    EXPECTED_OUTPUT= expect_exit 3 inspect-nested-special-rejected run_rebuild_fixture "$INSPECTION_REPO" inspect-proof --goal SR-REBUILD-003 --task SR-RB-PURCHASE-T01 --task-manifest .notdone/proofs/SR-RB-PURCHASE-T01/T1-owned.json --read-only
    rm -f "$NESTED_ARTIFACT_DIR/unsafe-special"

    EXPECTED_OUTPUT= expect_exit 2 inspect-wrong-task run_rebuild_fixture "$INSPECTION_REPO" inspect-proof --goal SR-REBUILD-003 --task SR-RB-ROUTE-CORE-T01 --task-manifest .notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/T1-owned.json --read-only
    rm -f "$INSPECTION_REPO/.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/model-attestation.json"
    EXPECTED_OUTPUT= expect_exit 1 inspect-missing-common-artifact run_rebuild_fixture "$INSPECTION_REPO" inspect-proof --goal SR-REBUILD-003 --task SR-RB-DESIGN-SYSTEM-T01 --task-manifest .notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/T1-owned.json --read-only
    printf '%s\n' '// post-T1 mutation fixture' >> "$INSPECTION_REPO/Modules/PurchaseKit/Sources/PurchaseKit.swift"
    EXPECTED_OUTPUT= expect_exit 1 inspect-post-t1-source-mutation run_rebuild_fixture "$INSPECTION_REPO" inspect-proof --goal SR-REBUILD-003 --task SR-RB-PURCHASE-T01 --task-manifest .notdone/proofs/SR-RB-PURCHASE-T01/T1-owned.json --read-only
fi

printf '%s\n' 'harness tests: PASS'
