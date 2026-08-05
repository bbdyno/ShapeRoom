#!/bin/sh

# ShapeRoom's local schema-v1 compatibility harness.
#
# The repository does not ship the native `notdone` executable.  Keep the
# shell surface deliberately small and put validation, atomic writes, and
# bounded output handling in Python's standard library.

harness_main() {
    umask 077
    if ! command -v python3 >/dev/null 2>&1; then
        printf '%s\n' '{"schema_version":1,"result":"FAIL","error":{"kind":"environment","message":"python3 is required"}}' >&2
        return 3
    fi
    LC_ALL=C; export LC_ALL
    python3 - "$@" <<'PY'
import argparse
import datetime as _datetime
import fnmatch
import hashlib
import json
import os
import pathlib
import posixpath
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time


DEFAULT_GOAL = "SR-MVP-002"
MAX_OUTPUT = 8192
MAX_COMMAND = 4096
LOCK_NAME = "harness.lock"
WORKTREE_OWNER = ".shaperoom-harness-owner"
TASK_FIELDS = frozenset(
    {
        "schema_version",
        "task_id",
        "parent_goal_id",
        "status",
        "dependencies",
        "command",
        "verification_commands",
        "allowed_paths",
        "required_verifier",
        "proof_path",
    }
)
TASK_RECONCILIATION_FIELDS = frozenset(
    {
        "reconciled_by",
        "reconciled_at",
        "verified_at",
        "verification_result",
    }
)
TASK_ACCEPTED_FIELDS = TASK_FIELDS | TASK_RECONCILIATION_FIELDS
REBUILD_GOAL = "SR-REBUILD-003"
REBUILD_PLAN_PATH = "Documentation/ExecutionPlans/SR-HARNESS-T02.md"
REBUILD_ROUTING_PATH = "Harness/contracts/active-routing.v1.json"
REBUILD_S0_PATH = ".notdone/proofs/SR-REBUILD-003/S0-rebuild.json"
REBUILD_PRODUCT_ROOTS = (
    "App",
    "Modules",
    "Config",
    "Tests",
    "Harness",
    "scripts",
    "Tuist",
    "Project.swift",
    "Workspace.swift",
)
REBUILD_MUTABLE_GOAL_FIELDS = frozenset(
    {"status", "current_gate", "completed_at", "completion_proof", "verification_summary"}
)
REBUILD_MUTABLE_TASK_FIELDS = frozenset(
    {"status", "reconciled_by", "reconciled_at", "verified_at", "verification_result"}
)
REBUILD_CONTROL_PLAN_NAMES = (
    "SR-REBUILD-003",
    "SR-CLOUD-SOCIAL-T02",
    "SR-DESIGN-SYSTEM-T02",
    "SR-HARNESS-T02",
    "SR-IOS-APP-T02",
    "SR-PURCHASE-T02",
    "SR-ROUTE-CORE-T02",
    "SR-TEST-AUTOMATION-T02",
)
REBUILD_TASK_PLAN_NAMES = {
    "SR-RB-HARNESS-T01": "SR-HARNESS-T02",
    "SR-RB-DESIGN-SYSTEM-T01": "SR-DESIGN-SYSTEM-T02",
    "SR-RB-ROUTE-CORE-T01": "SR-ROUTE-CORE-T02",
    "SR-RB-CLOUD-SOCIAL-T01": "SR-CLOUD-SOCIAL-T02",
    "SR-RB-PURCHASE-T01": "SR-PURCHASE-T02",
    "SR-RB-IOS-APP-T01": "SR-IOS-APP-T02",
    "SR-RB-TEST-AUTOMATION-T01": "SR-TEST-AUTOMATION-T02",
    "SR-RB-FINAL-VERIFY-T01": "SR-REBUILD-003",
}
COMPLETION_FIELDS = frozenset(
    {
        "schema_version",
        "goal_id",
        "required",
        "external_evidence_required",
        "allowed_final_states",
    }
)
FROZEN_PROOF_INPUTS = {
    "model-attestation-plan.json",
    "plan-approval.json",
    "plan-hash.txt",
    "plan-review-r0.md",
    "plan-review-r1.md",
    "request-snapshot.md",
}
GLOBAL_ALLOWED_PREFIXES = (
    "Harness/",
    "scripts/harness/",
    ".notdone/proofs/SR-HARNESS-T01/",
)
SECRET_PATTERNS = (
    re.compile(r"(?i)(authorization\s*[:=]\s*(?:bearer|basic)\s+)[^\s]+"),
    re.compile(
        r"(?i)(\b(?:api[_-]?key|access[_-]?key|access[_-]?token|auth[_-]?token|password|passwd|secret|token)\b\s*[:=]\s*)([\"']?)[A-Za-z0-9_./+=:@-]{6,}\2"
    ),
    re.compile(r"\b(?:sk|rk|ghp|github_pat|xoxb|xoxp)-[A-Za-z0-9_-]{8,}\b"),
)


class HarnessFailure(Exception):
    def __init__(self, code, kind, message, details=None):
        super().__init__(message)
        self.code = code
        self.kind = kind
        self.message = message
        self.details = details or {}


class UsageFailure(HarnessFailure):
    def __init__(self, message):
        super().__init__(2, "usage", message)


class SchemaFailure(HarnessFailure):
    def __init__(self, message, details=None):
        super().__init__(2, "schema", message, details)


class TaskFailure(HarnessFailure):
    def __init__(self, message, details=None):
        super().__init__(1, "verification", message, details)


class EnvironmentFailure(HarnessFailure):
    def __init__(self, message, details=None):
        super().__init__(3, "environment", message, details)


ROOT = pathlib.Path(
    os.environ.get("SHAPEROOM_HARNESS_ROOT", os.getcwd())
).resolve()
RUNTIME = ROOT / ".notdone" / "runtime"
WORKTREES = ROOT / ".notdone" / "worktrees"
TASKS = ROOT / ".notdone" / "tasks"
PROOFS = ROOT / ".notdone" / "proofs"
LAUNCH_ROOT_HEAD = None


def utc_now():
    return _datetime.datetime.now(_datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def json_line(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=True)


def emit(value):
    print(json_line(value))


def fail_output(command, failure):
    payload = {
        "schema_version": 1,
        "command": command,
        "result": "FAIL",
        "error": {"kind": failure.kind, "message": failure.message},
    }
    if failure.details:
        payload["error"]["details"] = failure.details
    print(json_line(payload), file=sys.stderr)


def relpath(path):
    try:
        return path.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return str(path)


def inside_root(path):
    try:
        path.resolve().relative_to(ROOT)
        return True
    except ValueError:
        return False


def safe_rel(value, label):
    if not isinstance(value, str) or not value or "\x00" in value:
        raise SchemaFailure("invalid %s" % label)
    if value.startswith("/") or value.startswith("~"):
        raise SchemaFailure("%s must be relative" % label)
    parts = value.replace("\\", "/").split("/")
    if any(part in ("", ".", "..") for part in parts):
        raise SchemaFailure("%s contains an unsafe path" % label)
    return value.replace("\\", "/")


def safe_path(relative, label, must_exist=False, allow_symlink=False):
    relative = safe_rel(relative, label)
    path = ROOT / pathlib.PurePosixPath(relative)
    if not inside_root(path):
        raise SchemaFailure("%s escapes the repository" % label)
    if path.exists() or path.is_symlink():
        if path.is_symlink() and not allow_symlink:
            raise SchemaFailure("%s must not be a symlink" % label)
        if not inside_root(path.resolve()):
            raise SchemaFailure("%s symlink escapes the repository" % label)
    if must_exist and not path.exists():
        raise SchemaFailure("missing %s: %s" % (label, relative))
    return path


def read_json_path(path, label):
    if path.is_symlink():
        raise SchemaFailure("%s must not be a symlink" % label)
    try:
        with path.open("r", encoding="utf-8") as handle:
            value = json.load(handle)
    except FileNotFoundError:
        raise SchemaFailure("missing %s: %s" % (label, relpath(path)))
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        raise SchemaFailure("malformed %s: %s" % (label, relpath(path)), {"cause": str(exc)})
    if not isinstance(value, dict):
        raise SchemaFailure("%s must be a JSON object" % label)
    return value


def write_atomic(path, text, mode=0o600):
    if path.is_symlink():
        raise EnvironmentFailure("refusing to overwrite symlink: %s" % relpath(path))
    parent = path.parent
    parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    if parent.is_symlink() or not inside_root(parent):
        raise EnvironmentFailure("unsafe output directory: %s" % relpath(parent))
    tmp = parent / (".%s.%s.%s.tmp" % (path.name, os.getpid(), time.time_ns()))
    fd = None
    try:
        fd = os.open(str(tmp), os.O_WRONLY | os.O_CREAT | os.O_EXCL, mode)
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            fd = None
            handle.write(text)
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(tmp, mode)
        os.replace(str(tmp), str(path))
    except OSError as exc:
        if fd is not None:
            os.close(fd)
        try:
            tmp.unlink()
        except OSError:
            pass
        raise EnvironmentFailure("atomic write failed: %s" % relpath(path), {"cause": str(exc)})


def read_bounded(path, limit=MAX_OUTPUT):
    try:
        with open(path, "rb") as handle:
            raw = handle.read(limit + 1)
    except OSError as exc:
        return "[unavailable: %s]" % str(exc), 0, False
    truncated = len(raw) > limit
    if truncated:
        raw = raw[:limit]
    value = raw.decode("utf-8", errors="replace")
    redacted = 0
    for pattern in SECRET_PATTERNS:
        value, count = pattern.subn(r"\1[REDACTED]" if pattern.groups else "[REDACTED]", value)
        redacted += count
    if truncated:
        value += "\n[OUTPUT_TRUNCATED]"
    return value, redacted, truncated


def redact_text(value, limit=MAX_OUTPUT):
    if not isinstance(value, str):
        value = str(value)
    value = value[: limit + 1]
    truncated = len(value) > limit
    value = value[:limit]
    count = 0
    for pattern in SECRET_PATTERNS:
        value, replacements = pattern.subn(r"\1[REDACTED]" if pattern.groups else "[REDACTED]", value)
        count += replacements
    if truncated:
        value += "\n[OUTPUT_TRUNCATED]"
    return value, count, truncated


def git_run(repository, args, check=False):
    repository = pathlib.Path(repository).resolve()
    try:
        result = subprocess.run(
            ["git", "-C", str(repository)] + list(args),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            check=False,
        )
    except OSError as exc:
        raise EnvironmentFailure("git is unavailable", {"cause": str(exc)})
    if check and result.returncode != 0:
        message, _, _ = redact_text(result.stderr.strip() or result.stdout.strip(), 1024)
        raise EnvironmentFailure("git command failed", {"command": args[0] if args else "git", "output": message})
    return result


def capture_launch_root_head():
    global LAUNCH_ROOT_HEAD
    if LAUNCH_ROOT_HEAD is not None:
        return LAUNCH_ROOT_HEAD
    result = git_run(ROOT, ["rev-parse", "HEAD"])
    if result.returncode != 0:
        raise EnvironmentFailure(
            "repository has no readable HEAD",
            {"output": redact_text(result.stderr or result.stdout, 1024)[0]},
        )
    head = result.stdout.strip()
    if not re.fullmatch(r"[0-9a-f]{40}", head):
        raise EnvironmentFailure("invalid Git HEAD")
    LAUNCH_ROOT_HEAD = head
    return LAUNCH_ROOT_HEAD


def git_status_paths(repository):
    result = git_run(repository, ["status", "--porcelain=v1", "--untracked-files=all"])
    if result.returncode != 0:
        raise EnvironmentFailure("unable to inspect Git worktree", {"output": redact_text(result.stderr, 1024)[0]})
    paths = []
    for line in result.stdout.splitlines():
        if len(line) < 4:
            continue
        status = line[:2]
        value = line[3:]
        if status[0] in "RC" or status[1] in "RC":
            if " -> " in value:
                old, new = value.split(" -> ", 1)
                paths.extend([old, new])
            else:
                paths.append(value)
        else:
            paths.append(value)
    return [p.replace("\\", "/") for p in paths]


def path_allowed_global(path):
    normalized = path.lstrip("/").replace("\\", "/")
    if os.environ.get("SHAPEROOM_HARNESS_TEST_ALLOW_FIXTURE") == "1" and normalized.startswith(".notdone/proofs/FIXTURE-"):
        return True
    return any(normalized.startswith(prefix) for prefix in GLOBAL_ALLOWED_PREFIXES)


def path_allowed_task(path, task):
    normalized = path.replace("\\", "/")
    for pattern in task["allowed_paths"]:
        pattern = pattern.rstrip("/")
        if fnmatch.fnmatch(normalized, pattern) or fnmatch.fnmatch(normalized, pattern + "/*"):
            return True
    return False


def check_global_allowlist():
    paths = git_status_paths(ROOT)
    symlink_escapes = []
    for relative in paths:
        candidate = ROOT / pathlib.PurePosixPath(relative)
        try:
            resolved = candidate.resolve()
        except OSError:
            resolved = candidate
        if not inside_root(resolved):
            symlink_escapes.append(relative)
    outside = [path for path in paths if not path_allowed_global(path)]
    frozen = [
        path
        for path in paths
        if path.startswith(".notdone/proofs/SR-HARNESS-T01/")
        and path.split("/")[-1] in FROZEN_PROOF_INPUTS
    ]
    if outside or frozen or symlink_escapes:
        raise EnvironmentFailure(
            "worktree contains a forbidden change",
            {
                "outside_allowlist": sorted(outside),
                "frozen_inputs_changed": sorted(frozen),
                "symlink_escapes": sorted(symlink_escapes),
            },
        )
    return paths


def git_info():
    root_result = git_run(ROOT, ["rev-parse", "--show-toplevel"])
    if root_result.returncode != 0:
        raise EnvironmentFailure("repository is not a Git worktree")
    try:
        git_root = pathlib.Path(root_result.stdout.strip()).resolve()
    except OSError:
        raise EnvironmentFailure("unable to resolve Git worktree root")
    if git_root != ROOT:
        raise EnvironmentFailure("harness root does not match Git worktree root")
    if LAUNCH_ROOT_HEAD is None:
        raise EnvironmentFailure("repository has no readable HEAD")
    head = LAUNCH_ROOT_HEAD
    branch_result = git_run(ROOT, ["symbolic-ref", "--quiet", "--short", "HEAD"])
    if branch_result.returncode != 0:
        raise EnvironmentFailure("detached HEAD is not supported")
    baseline = os.environ.get("SHAPEROOM_HARNESS_BASELINE_COMMIT", head)
    if not re.fullmatch(r"[0-9a-f]{40}", baseline):
        raise EnvironmentFailure("invalid expected baseline commit")
    if head != baseline:
        raise EnvironmentFailure(
            "Git HEAD does not match the worker baseline",
            {"expected": baseline, "actual": head},
        )
    return {"head": head, "baseline_commit": baseline, "branch": branch_result.stdout.strip()}


def validate_task(value, filename, goal_id, strict_reconciliation=True):
    actual_fields = set(value)
    if not TASK_FIELDS.issubset(actual_fields) or not actual_fields.issubset(TASK_ACCEPTED_FIELDS):
        raise SchemaFailure(
            "task has incompatible fields: %s" % filename,
            {"expected": sorted(TASK_ACCEPTED_FIELDS), "actual": sorted(value)},
        )
    if type(value.get("schema_version")) is not int or value.get("schema_version") != 1:
        raise SchemaFailure("task schema_version must be 1: %s" % filename)
    task_id = value.get("task_id")
    if not isinstance(task_id, str) or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", task_id):
        raise SchemaFailure("invalid task_id: %s" % filename)
    if pathlib.Path(filename).stem != task_id:
        raise SchemaFailure("task filename does not match task_id: %s" % filename)
    if value.get("parent_goal_id") != goal_id:
        raise SchemaFailure("task parent_goal_id mismatch: %s" % task_id)
    if not isinstance(value.get("status"), str) or not value["status"]:
        raise SchemaFailure("invalid task status: %s" % task_id)
    dependencies = value.get("dependencies")
    if not isinstance(dependencies, list) or any(not isinstance(item, str) for item in dependencies):
        raise SchemaFailure("invalid dependencies: %s" % task_id)
    if len(set(dependencies)) != len(dependencies):
        raise SchemaFailure("duplicate dependency: %s" % task_id)
    command = value.get("command")
    if not isinstance(command, str) or not command.strip() or "\x00" in command or len(command) > MAX_COMMAND:
        raise SchemaFailure("invalid command: %s" % task_id)
    verification = value.get("verification_commands")
    if not isinstance(verification, list) or any(
        not isinstance(item, str) or not item.strip() or "\x00" in item or len(item) > MAX_COMMAND
        for item in verification
    ):
        raise SchemaFailure("invalid verification_commands: %s" % task_id)
    allowed = value.get("allowed_paths")
    if not isinstance(allowed, list) or not allowed or any(not isinstance(item, str) for item in allowed):
        raise SchemaFailure("invalid allowed_paths: %s" % task_id)
    for item in allowed:
        normalized = item.replace("\\", "/")
        if normalized.endswith("/**"):
            base = normalized[:-3]
        elif normalized.endswith("/*"):
            base = normalized[:-2]
        else:
            base = normalized
        safe_rel(base.rstrip("/"), "allowed path")
        if normalized.startswith("/") or ".." in normalized.split("/"):
            raise SchemaFailure("unsafe allowed path: %s" % task_id)
    verifier = value.get("required_verifier")
    if not isinstance(verifier, str) or not verifier.strip():
        raise SchemaFailure("invalid required_verifier: %s" % task_id)
    proof = value.get("proof_path")
    if not isinstance(proof, str) or not proof.startswith(".notdone/proofs/"):
        raise SchemaFailure("invalid proof_path: %s" % task_id)
    safe_rel(proof, "proof_path")
    if not proof.rstrip("/").endswith("/" + task_id):
        raise SchemaFailure("proof_path does not match task_id: %s" % task_id)
    if strict_reconciliation:
        reconciliation_present = {key for key in ("reconciled_by", "reconciled_at") if key in value}
        if reconciliation_present and reconciliation_present != {"reconciled_by", "reconciled_at"}:
            raise SchemaFailure("partial reconciliation pair: %s" % task_id)
        verification_present = {key for key in ("verified_at", "verification_result") if key in value}
        if verification_present and verification_present != {"verified_at", "verification_result"}:
            raise SchemaFailure("partial verification pair: %s" % task_id)
        if reconciliation_present:
            reconciled_by = value["reconciled_by"]
            if not isinstance(reconciled_by, str) or not reconciled_by or reconciled_by != reconciled_by.strip() or len(reconciled_by) > 128:
                raise SchemaFailure("invalid reconciled_by: %s" % task_id)
            try:
                reconciled_by.encode("utf-8", "strict")
            except UnicodeError:
                raise SchemaFailure("invalid reconciled_by: %s" % task_id)
            validate_rfc3339_utc(value["reconciled_at"], "reconciled_at", task_id)
        if verification_present:
            validate_rfc3339_utc(value["verified_at"], "verified_at", task_id)
            if value["verification_result"] not in ("PASS", "FAIL", "INCOMPLETE", "BLOCKED"):
                raise SchemaFailure("invalid verification_result: %s" % task_id)
    return value


def validate_completion(value, goal_id):
    if set(value) != COMPLETION_FIELDS:
        raise SchemaFailure(
            "completion contract has incompatible fields",
            {"expected": sorted(COMPLETION_FIELDS), "actual": sorted(value)},
        )
    if value.get("schema_version") != 1 or value.get("goal_id") != goal_id:
        raise SchemaFailure("completion contract identity is incompatible")
    required = value.get("required")
    if not isinstance(required, list) or any(not isinstance(item, str) or not item for item in required):
        raise SchemaFailure("completion contract required must be a string list")
    if len(set(required)) != len(required):
        raise SchemaFailure("completion contract required contains duplicates")
    if not isinstance(value.get("external_evidence_required"), bool):
        raise SchemaFailure("completion contract external_evidence_required must be boolean")
    final_states = value.get("allowed_final_states")
    if not isinstance(final_states, list) or not final_states or any(
        not isinstance(item, str) or not item for item in final_states
    ):
        raise SchemaFailure("completion contract allowed_final_states is invalid")
    return value


def validate_goal(value, goal_id):
    if value.get("schema_version") != 1 or value.get("goal_id") != goal_id:
        raise SchemaFailure("goal envelope is incompatible")
    if not isinstance(value.get("status"), str) or not value["status"]:
        raise SchemaFailure("goal status is invalid")
    return value


def validate_model_preflight(value):
    if value.get("task_id") != "SR-MODEL-T01":
        raise SchemaFailure("model preflight identity is incompatible")
    if value.get("status") not in ("PASS", "PASS_WITH_PLAN_MODE_COMPATIBILITY_FALLBACK"):
        raise SchemaFailure("model preflight is not passing")
    luna = value.get("luna")
    if not isinstance(luna, dict) or luna.get("catalog_status") != "available":
        raise SchemaFailure("model preflight Luna catalog is unavailable")
    if luna.get("execution_route") != "codex-exec":
        raise SchemaFailure("model preflight execution route is incompatible")


def validate_rfc3339_utc(value, label, task_id):
    if not isinstance(value, str) or not re.fullmatch(
        r"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]+)?Z", value
    ):
        raise SchemaFailure("invalid %s: %s" % (label, task_id))
    try:
        _datetime.datetime.fromisoformat(value[:-1] + "+00:00")
    except ValueError:
        raise SchemaFailure("invalid %s: %s" % (label, task_id))


def sha256_bytes(value):
    return hashlib.sha256(value).hexdigest()


def sha256_path(path):
    if path.is_symlink() or not path.is_file():
        raise SchemaFailure("expected a regular file: %s" % relpath(path))
    try:
        return sha256_bytes(path.read_bytes())
    except OSError as exc:
        raise EnvironmentFailure("unable to hash file: %s" % relpath(path), {"cause": str(exc)})


def minimal_task_claims_selected(raw, goal_id):
    try:
        text = raw.decode("utf-8", errors="strict")
    except UnicodeError:
        return False
    pattern = r'"parent_goal_id"\s*:\s*"' + re.escape(goal_id) + r'"'
    return re.search(pattern, text) is not None


def select_goal_task_candidates(goal_id):
    """Select a goal before applying the closed task schema.

    A foreign or historical task is inventory only.  It is intentionally not a
    schema dependency of the selected goal, while a malformed file that claims
    the selected parent fails closed.
    """
    if not TASKS.is_dir() or TASKS.is_symlink():
        raise SchemaFailure("task directory is missing or unsafe")
    candidates = []
    inventory = []
    for path in sorted(TASKS.iterdir(), key=lambda item: item.name):
        if path.suffix != ".json":
            continue
        relative = relpath(path)
        if path.is_symlink() or not path.is_file():
            inventory.append({"path": relative, "classification": "UNSCOPED_UNSAFE"})
            continue
        try:
            raw = path.read_bytes()
        except OSError as exc:
            raise EnvironmentFailure("unable to read task candidate", {"path": relative, "cause": str(exc)})
        try:
            value = json.loads(raw.decode("utf-8", errors="strict"))
        except (UnicodeError, json.JSONDecodeError):
            if minimal_task_claims_selected(raw, goal_id):
                raise SchemaFailure("malformed task claims selected parent: %s" % path.name)
            inventory.append({"path": relative, "classification": "FOREIGN_OR_UNSCOPED_MALFORMED", "sha256": sha256_bytes(raw)})
            continue
        if not isinstance(value, dict):
            inventory.append({"path": relative, "classification": "FOREIGN_OR_UNSCOPED_NONOBJECT", "sha256": sha256_bytes(raw)})
            continue
        parent = value.get("parent_goal_id")
        if parent == goal_id:
            candidates.append((path, value))
        else:
            inventory.append(
                {
                    "path": relative,
                    "classification": "FOREIGN" if isinstance(parent, str) else "UNSCOPED",
                    "parent_goal_id": parent if isinstance(parent, str) else None,
                    "sha256": sha256_bytes(raw),
                }
            )
    return candidates, inventory


def canonical_json_bytes(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=True).encode("utf-8")


def normalized_control_value(path, value):
    relative = relpath(path)
    if relative == ".notdone/goals/%s.json" % REBUILD_GOAL:
        return {key: item for key, item in value.items() if key not in REBUILD_MUTABLE_GOAL_FIELDS}
    if relative.startswith(".notdone/tasks/SR-RB-") and relative.endswith(".json"):
        return {key: item for key, item in value.items() if key not in REBUILD_MUTABLE_TASK_FIELDS}
    return value


def regular_file_record(path, normalized=False):
    if path.is_symlink() or not path.is_file():
        raise EnvironmentFailure("manifest input is not a regular file", {"path": relpath(path)})
    try:
        before = path.stat()
        raw = path.read_bytes()
        after = path.stat()
    except OSError as exc:
        raise EnvironmentFailure("unable to read manifest input", {"path": relpath(path), "cause": str(exc)})
    if (before.st_dev, before.st_ino, before.st_mode, before.st_size, before.st_mtime_ns) != (
        after.st_dev,
        after.st_ino,
        after.st_mode,
        after.st_size,
        after.st_mtime_ns,
    ):
        raise EnvironmentFailure("manifest input changed while reading", {"path": relpath(path)})
    payload = raw
    relative = relpath(path)
    record = {
        "path": relative,
        "mode": format(before.st_mode & 0o7777, "04o"),
    }
    is_mutable_control = relative == ".notdone/goals/%s.json" % REBUILD_GOAL or (
        relative.startswith(".notdone/tasks/SR-RB-") and relative.endswith(".json")
    )
    if normalized and is_mutable_control:
        try:
            value = json.loads(raw.decode("utf-8", errors="strict"))
        except (UnicodeError, json.JSONDecodeError) as exc:
            raise SchemaFailure("control input is not valid JSON: %s" % relpath(path), {"cause": str(exc)})
        payload = canonical_json_bytes(normalized_control_value(path, value))
        record["normalization"] = "rebuild-control-v1"
    record["length"] = len(payload)
    record["sha256"] = sha256_bytes(payload)
    return record


def collect_regular_tree(relative):
    relative = safe_rel(relative, "manifest root")
    root = ROOT / pathlib.PurePosixPath(relative)
    if root.is_symlink():
        raise EnvironmentFailure("manifest root is a symlink", {"path": relative})
    if not root.exists():
        return []
    if root.is_file():
        return [root]
    if not root.is_dir():
        raise EnvironmentFailure("manifest root is special", {"path": relative})
    paths = []
    for directory, dirnames, filenames in os.walk(root, followlinks=False):
        current = pathlib.Path(directory)
        if current.is_symlink():
            raise EnvironmentFailure("manifest directory is a symlink", {"path": relpath(current)})
        dirnames.sort()
        filenames.sort()
        for name in dirnames:
            candidate = current / name
            if candidate.is_symlink():
                raise EnvironmentFailure("manifest directory is a symlink", {"path": relpath(candidate)})
            if not candidate.is_dir():
                raise EnvironmentFailure("manifest directory is special", {"path": relpath(candidate)})
        for name in filenames:
            candidate = current / name
            if candidate.is_symlink() or not candidate.is_file():
                raise EnvironmentFailure("manifest entry is not a regular file", {"path": relpath(candidate)})
            paths.append(candidate)
    return paths


def task_manifest_paths(task):
    paths = []
    for allowed in task["allowed_paths"]:
        pattern = allowed.replace("\\", "/")
        if pattern.startswith(".notdone/proofs/"):
            continue
        if pattern.endswith("/**"):
            paths.extend(collect_regular_tree(pattern[:-3].rstrip("/")))
        elif pattern.endswith("/*"):
            paths.extend(collect_regular_tree(pattern[:-2].rstrip("/")))
        else:
            candidate = ROOT / pathlib.PurePosixPath(safe_rel(pattern, "allowed path"))
            if candidate.exists() or candidate.is_symlink():
                paths.extend(collect_regular_tree(pattern))
    return paths


def rebuild_control_paths(context):
    paths = [
        ROOT / (".notdone/requests/%s.md" % REBUILD_GOAL),
        ROOT / (".notdone/goals/%s.json" % REBUILD_GOAL),
        ROOT / (".notdone/contracts/%s.completion.json" % REBUILD_GOAL),
    ]
    for relative in context["goal"].get("normative_contracts", []):
        paths.append(ROOT / pathlib.PurePosixPath(safe_rel(relative, "normative contract")))
    for name in REBUILD_CONTROL_PLAN_NAMES:
        paths.append(ROOT / ("Documentation/ExecutionPlans/%s.md" % name))
    routing = load_rebuild_routing_contract()
    for item in routing["config_files"]:
        paths.append(ROOT / pathlib.PurePosixPath(item["path"]))
    paths.extend(
        [
            ROOT / ".notdone/proofs/SR-RB-MODEL-T01/verification.json",
            ROOT / ".notdone/proofs/SR-RB-MODEL-T01/model-catalog.json",
            ROOT / ".notdone/proofs/SR-RB-PLAN-GATE-T01/plan-approval.json",
        ]
    )
    for path, _ in select_goal_task_candidates(REBUILD_GOAL)[0]:
        paths.append(path)
    return paths


def manifest_entries_for(scope, context, task_id=None):
    if scope == "rebuild-context":
        paths = []
        for relative in REBUILD_PRODUCT_ROOTS:
            paths.extend(collect_regular_tree(relative))
        normalized = False
        roots = list(REBUILD_PRODUCT_ROOTS)
    elif scope == "task":
        task = context["tasks"].get(task_id)
        if task is None:
            raise UsageFailure("unknown task: %s" % task_id)
        paths = task_manifest_paths(task)
        normalized = False
        roots = [item for item in task["allowed_paths"] if not item.startswith(".notdone/proofs/")]
    elif scope == "product":
        paths = []
        for relative in REBUILD_PRODUCT_ROOTS:
            paths.extend(collect_regular_tree(relative))
        normalized = False
        roots = list(REBUILD_PRODUCT_ROOTS)
    elif scope == "control":
        paths = rebuild_control_paths(context)
        normalized = True
        roots = ["rebuild-control-v1"]
    else:
        raise UsageFailure("unsupported manifest scope")
    unique = {}
    for path in paths:
        relative = relpath(path)
        if relative in unique:
            continue
        unique[relative] = path
    entries = [regular_file_record(unique[relative], normalized=normalized) for relative in sorted(unique)]
    return roots, entries


def manifest_aggregate(scope, goal_id, task_id, roots, entries):
    value = {
        "schema_version": 1,
        "scope": scope,
        "goal_id": goal_id,
        "task_id": task_id,
        "roots": roots,
        "entries": entries,
    }
    return sha256_bytes(canonical_json_bytes(value))


def load_rebuild_routing_contract():
    path = safe_path(REBUILD_ROUTING_PATH, "active routing contract", must_exist=True)
    value = read_json_path(path, "active routing contract")
    required = {"schema_version", "goal_id", "implementation", "reviewer", "config_files", "model_evidence"}
    if set(value) != required or value.get("schema_version") != 1 or value.get("goal_id") != REBUILD_GOAL:
        raise SchemaFailure("active routing contract is incompatible")
    implementation = value.get("implementation")
    if not isinstance(implementation, dict):
        raise SchemaFailure("active routing implementation mappings are invalid")
    required_workers = {"HARNESS_WORKER", "TEST_AUTOMATION_WORKER", "PURCHASE_WORKER"}
    if set(implementation) != required_workers:
        raise SchemaFailure("active routing worker set is incompatible")
    for worker, mapping in implementation.items():
        if not isinstance(mapping, dict) or set(mapping) != {"agent", "model", "reasoning", "sandbox_mode", "config_path"}:
            raise SchemaFailure("active routing mapping is invalid: %s" % worker)
        if mapping.get("model") != "gpt-5.6-terra" or mapping.get("reasoning") != "xhigh":
            raise SchemaFailure("active routing does not use Terra/xhigh: %s" % worker)
        if mapping.get("sandbox_mode") != "workspace-write":
            raise SchemaFailure("active routing sandbox is invalid: %s" % worker)
        safe_rel(mapping.get("config_path"), "routing config path")
    reviewer = value.get("reviewer")
    if not isinstance(reviewer, dict) or set(reviewer) != {"agent", "model", "reasoning", "sandbox_mode", "config_path"}:
        raise SchemaFailure("active routing reviewer is invalid")
    if reviewer.get("model") != "gpt-5.6-sol" or reviewer.get("reasoning") != "xhigh" or reviewer.get("sandbox_mode") != "read-only":
        raise SchemaFailure("active routing reviewer must be Sol/xhigh/read-only")
    safe_rel(reviewer.get("config_path"), "reviewer config path")
    config_files = value.get("config_files")
    if not isinstance(config_files, list) or not config_files:
        raise SchemaFailure("active routing config_files is invalid")
    seen = set()
    for item in config_files:
        if not isinstance(item, dict) or set(item) != {"path", "sha256"}:
            raise SchemaFailure("active routing config file is invalid")
        relative = safe_rel(item.get("path"), "routing config file")
        if relative in seen or not re.fullmatch(r"[0-9a-f]{64}", item.get("sha256", "")):
            raise SchemaFailure("active routing config file is invalid")
        seen.add(relative)
    evidence = value.get("model_evidence")
    if not isinstance(evidence, dict) or set(evidence) != {"task_id", "verification_path", "catalog_path"}:
        raise SchemaFailure("active routing model evidence is invalid")
    if evidence.get("task_id") != "SR-RB-MODEL-T01":
        raise SchemaFailure("active routing model evidence task is invalid")
    safe_rel(evidence.get("verification_path"), "model verification path")
    safe_rel(evidence.get("catalog_path"), "model catalog path")
    return value


def verify_rebuild_routing():
    routing = load_rebuild_routing_contract()
    for item in routing["config_files"]:
        path = safe_path(item["path"], "routing config file", must_exist=True)
        actual = sha256_path(path)
        if actual != item["sha256"]:
            raise TaskFailure("active routing config hash mismatch", {"path": item["path"]})
    for mapping in list(routing["implementation"].values()) + [routing["reviewer"]]:
        config = safe_path(mapping["config_path"], "routing config", must_exist=True)
        content = config.read_text(encoding="utf-8")
        if 'model = "%s"' % mapping["model"] not in content or 'model_reasoning_effort = "%s"' % mapping["reasoning"] not in content:
            raise TaskFailure("active routing profile does not match snapshot", {"path": mapping["config_path"]})
    verification_path = safe_path(routing["model_evidence"]["verification_path"], "model verification", must_exist=True)
    catalog_path = safe_path(routing["model_evidence"]["catalog_path"], "model catalog", must_exist=True)
    verification = read_json_path(verification_path, "model verification")
    catalog = read_json_path(catalog_path, "model catalog")
    if verification.get("task_id") != "SR-RB-MODEL-T01" or verification.get("result") != "PASS":
        raise TaskFailure("current model verification is not passing")
    implementation = verification.get("implementation")
    orchestrator = verification.get("orchestrator")
    if not isinstance(implementation, dict) or implementation.get("resolved_model") != "gpt-5.6-terra" or implementation.get("resolved_reasoning") != "xhigh":
        raise TaskFailure("model verification does not bind Terra/xhigh")
    if not isinstance(orchestrator, dict) or orchestrator.get("resolved_model") != "gpt-5.6-sol" or orchestrator.get("resolved_reasoning") != "xhigh":
        raise TaskFailure("model verification does not bind Sol/xhigh")
    if verification.get("fallback_allowed") is not False or verification.get("fallback_used") is not False:
        raise TaskFailure("model fallback is prohibited")
    models = catalog.get("models")
    if not isinstance(models, list):
        raise TaskFailure("model catalog is invalid")
    available = {(item.get("slug"), tuple(item.get("reasoning", []))) for item in models if isinstance(item, dict)}
    for required in ("gpt-5.6-sol", "gpt-5.6-terra"):
        if not any(slug == required and "xhigh" in reasoning for slug, reasoning in available):
            raise TaskFailure("model catalog lacks current route", {"model": required})
    snapshot = {
        "schema_version": 1,
        "goal_id": REBUILD_GOAL,
        "routing_contract": REBUILD_ROUTING_PATH,
        "routing_contract_sha256": sha256_path(safe_path(REBUILD_ROUTING_PATH, "active routing contract", must_exist=True)),
        "config_files": routing["config_files"],
        "model_evidence": {
            "task_id": routing["model_evidence"]["task_id"],
            "verification_path": routing["model_evidence"]["verification_path"],
            "verification_sha256": sha256_path(verification_path),
            "catalog_path": routing["model_evidence"]["catalog_path"],
            "catalog_sha256": sha256_path(catalog_path),
        },
        "implementation": routing["implementation"],
        "reviewer": routing["reviewer"],
    }
    snapshot["aggregate_sha256"] = sha256_bytes(canonical_json_bytes(snapshot))
    return snapshot


def rebuild_git_context():
    result = git_run(ROOT, ["rev-parse", "HEAD"])
    head = result.stdout.strip() if result.returncode == 0 else "UNAVAILABLE"
    branch = git_run(ROOT, ["symbolic-ref", "--quiet", "--short", "HEAD"])
    return {
        "head": head if re.fullmatch(r"[0-9a-f]{40}", head) else "UNAVAILABLE",
        "branch": branch.stdout.strip() if branch.returncode == 0 else "DETACHED_OR_UNAVAILABLE",
        "source_identity": "BYTE_MANIFESTS_ARE_AUTHORITY",
    }


def load_rebuild_context():
    goal_path = safe_path(".notdone/goals/%s.json" % REBUILD_GOAL, "goal envelope", must_exist=True)
    goal = validate_goal(read_json_path(goal_path, "goal envelope"), REBUILD_GOAL)
    if not isinstance(goal.get("normative_contracts"), list) or any(not isinstance(item, str) for item in goal["normative_contracts"]):
        raise SchemaFailure("rebuild goal normative_contracts is invalid")
    completion_path = safe_path(".notdone/contracts/%s.completion.json" % REBUILD_GOAL, "completion contract", must_exist=True)
    completion = validate_completion(read_json_path(completion_path, "completion contract"), REBUILD_GOAL)
    candidates, inventory = select_goal_task_candidates(REBUILD_GOAL)
    tasks = {}
    for path, value in candidates:
        task = validate_task(value, path.name, REBUILD_GOAL)
        task_id = task["task_id"]
        if task_id in tasks:
            raise SchemaFailure("duplicate task_id: %s" % task_id)
        tasks[task_id] = task
    if not tasks:
        raise SchemaFailure("no selected task contracts found")
    for task_id, task in tasks.items():
        for dependency in task["dependencies"]:
            if dependency not in tasks:
                raise SchemaFailure("unknown dependency %s for %s" % (dependency, task_id))
    visiting = set()
    visited = set()
    def visit(task_id):
        if task_id in visiting:
            raise SchemaFailure("dependency cycle detected at %s" % task_id)
        if task_id in visited:
            return
        visiting.add(task_id)
        for dependency in tasks[task_id]["dependencies"]:
            visit(dependency)
        visiting.remove(task_id)
        visited.add(task_id)
    for task_id in sorted(tasks):
        visit(task_id)
    for required in ("SR-RB-MODEL-T01", "SR-RB-PLAN-GATE-T01"):
        if tasks.get(required, {}).get("status") != "PASS":
            raise SchemaFailure("rebuild prerequisite is not PASS: %s" % required)
    s0_path = safe_path(REBUILD_S0_PATH, "rebuild S0 context", must_exist=True)
    s0 = read_json_path(s0_path, "rebuild S0 context")
    if s0.get("schema_version") != 1 or s0.get("goal_id") != REBUILD_GOAL or s0.get("snapshot") != "S0":
        raise SchemaFailure("rebuild S0 context is incompatible")
    plan_path = safe_path(REBUILD_PLAN_PATH, "rebuild harness plan", must_exist=True)
    plan_hash = sha256_path(plan_path)
    approval_path = safe_path(".notdone/proofs/SR-RB-PLAN-GATE-T01/plan-approval.json", "plan approval", must_exist=True)
    approval = read_json_path(approval_path, "plan approval")
    if approval.get("status") != "PLAN_APPROVED" or approval.get("plans", {}).get(REBUILD_PLAN_PATH) != plan_hash:
        raise SchemaFailure("rebuild plan approval does not match current plan")
    routing_snapshot = verify_rebuild_routing()
    return {
        "goal_id": REBUILD_GOAL,
        "goal": goal,
        "completion": completion,
        "tasks": tasks,
        "foreign_task_inventory": inventory,
        "s0_path": REBUILD_S0_PATH,
        "s0_sha256": sha256_path(s0_path),
        "plan_path": REBUILD_PLAN_PATH,
        "plan_sha256": plan_hash,
        "routing_snapshot": routing_snapshot,
    }


def rebuild_result_payload(command, context, result, extra=None):
    git = rebuild_git_context()
    value = {
        "schema_version": 1,
        "command": command,
        "goal_id": REBUILD_GOAL,
        "result": result,
        "source_identity": "BYTE_MANIFESTS_ARE_AUTHORITY",
        "head_context": git["head"],
    }
    if extra:
        value.update(extra)
    return value


def safe_rebuild_output(relative, scope, task_id=None, snapshot=None):
    relative = safe_rel(relative, "manifest output")
    if not relative.startswith(".notdone/proofs/"):
        raise UsageFailure("manifest output must be beneath .notdone/proofs")
    if scope == "rebuild-context":
        expected = ".notdone/proofs/%s/S0-rebuild.json" % REBUILD_GOAL
        if snapshot != "S0" or relative != expected:
            raise UsageFailure("S0 output path is incompatible")
    elif scope == "task":
        expected = ".notdone/proofs/%s/%s-owned.json" % (task_id, snapshot)
        if snapshot not in ("T0", "T1") or relative != expected:
            raise UsageFailure("task manifest output path is incompatible")
    elif scope == "product":
        if snapshot != "S1-product" or not relative.endswith("/S1-product.json"):
            raise UsageFailure("product manifest output path is incompatible")
    elif scope == "control":
        if snapshot != "C1-control" or not relative.endswith("/C1-control.json"):
            raise UsageFailure("control manifest output path is incompatible")
    else:
        raise UsageFailure("unsupported manifest scope")
    path = ROOT / pathlib.PurePosixPath(relative)
    parent = path.parent
    current = ROOT
    for component in pathlib.PurePosixPath(relative).parts[:-1]:
        current = current / component
        if current.exists() and current.is_symlink():
            raise EnvironmentFailure("manifest output parent is a symlink", {"path": relpath(current)})
    if path.exists() and path.is_symlink():
        raise EnvironmentFailure("manifest output is a symlink", {"path": relative})
    return path


def create_rebuild_manifest(scope, context, task_id, snapshot):
    roots, entries = manifest_entries_for(scope, context, task_id)
    manifest = {
        "schema_version": 1,
        "scope": scope,
        "goal_id": REBUILD_GOAL,
        "snapshot": snapshot,
        "task_id": task_id if scope == "task" else None,
        "roots": roots,
        "entries": entries,
        "source_identity_policy": "BYTE_MANIFESTS_ARE_AUTHORITY",
    }
    if scope == "control":
        manifest["semantic_task_statuses"] = {
            key: value["status"] for key, value in sorted(context["tasks"].items())
        }
    aggregate_input = {
        "schema_version": manifest["schema_version"],
        "scope": manifest["scope"],
        "goal_id": manifest["goal_id"],
        "task_id": manifest["task_id"],
        "roots": manifest["roots"],
        "entries": manifest["entries"],
    }
    manifest["aggregate_sha256"] = sha256_bytes(canonical_json_bytes(aggregate_input))
    return manifest


def write_new_manifest(path, manifest):
    text = json_line(manifest) + "\n"
    if path.exists():
        existing = read_json_path(path, "existing manifest")
        if canonical_json_bytes(existing) == canonical_json_bytes(manifest):
            return True
        raise TaskFailure("manifest output already exists with different bytes", {"path": relpath(path)})
    with HarnessLock():
        if path.exists():
            existing = read_json_path(path, "existing manifest")
            if canonical_json_bytes(existing) == canonical_json_bytes(manifest):
                return True
            raise TaskFailure("manifest output already exists with different bytes", {"path": relpath(path)})
        write_atomic(path, text)
    return False


def command_source_manifest(args):
    context = load_rebuild_context()
    scope = args.scope
    if scope not in ("rebuild-context", "task", "product", "control"):
        raise UsageFailure("source-manifest requires a supported --scope")
    task_id = args.task if scope == "task" else None
    if scope == "task" and not task_id:
        raise UsageFailure("task manifest requires --task")
    if scope != "task" and args.task:
        raise UsageFailure("--task is only valid for task manifests")
    expected_snapshot = {
        "rebuild-context": "S0",
        "product": "S1-product",
        "control": "C1-control",
    }.get(scope)
    if scope == "task" and args.snapshot not in ("T0", "T1"):
        raise UsageFailure("task manifest snapshot must be T0 or T1")
    if expected_snapshot and args.snapshot != expected_snapshot:
        raise UsageFailure("manifest snapshot is incompatible with scope")
    if not args.output:
        raise UsageFailure("source-manifest requires --output")
    output = safe_rebuild_output(args.output, scope, task_id, args.snapshot)
    manifest = create_rebuild_manifest(scope, context, task_id, args.snapshot)
    idempotent = write_new_manifest(output, manifest)
    emit(
        rebuild_result_payload(
            "source-manifest",
            context,
            "PASS",
            {"manifest": relpath(output), "aggregate_sha256": manifest["aggregate_sha256"], "idempotent": idempotent},
        )
    )
    return 0


def read_rebuild_manifest(relative, label):
    path = safe_path(relative, label, must_exist=True)
    value = read_json_path(path, label)
    required = {
        "schema_version",
        "scope",
        "goal_id",
        "snapshot",
        "task_id",
        "roots",
        "entries",
        "source_identity_policy",
        "aggregate_sha256",
    }
    optional = {"semantic_task_statuses"}
    if not required.issubset(value) or not set(value).issubset(required | optional):
        raise SchemaFailure("manifest fields are incompatible: %s" % relpath(path))
    if value.get("schema_version") != 1 or value.get("goal_id") != REBUILD_GOAL:
        raise SchemaFailure("manifest identity is incompatible: %s" % relpath(path))
    if value.get("source_identity_policy") != "BYTE_MANIFESTS_ARE_AUTHORITY":
        raise SchemaFailure("manifest source identity policy is incompatible")
    if not isinstance(value.get("entries"), list) or not isinstance(value.get("roots"), list):
        raise SchemaFailure("manifest entries are invalid")
    previous = None
    for entry in value["entries"]:
        if not isinstance(entry, dict) or set(entry) not in ({"path", "mode", "length", "sha256"}, {"path", "mode", "length", "sha256", "normalization"}):
            raise SchemaFailure("manifest entry is invalid")
        path_value = safe_rel(entry.get("path"), "manifest entry")
        if previous is not None and path_value <= previous:
            raise SchemaFailure("manifest entries are duplicated or unsorted")
        previous = path_value
        if not re.fullmatch(r"[0-7]{4}", entry.get("mode", "")) or type(entry.get("length")) is not int or entry["length"] < 0 or not re.fullmatch(r"[0-9a-f]{64}", entry.get("sha256", "")):
            raise SchemaFailure("manifest entry metadata is invalid")
    return path, value


def verify_rebuild_manifest(relative, expected_scope, context, task_id=None):
    path, manifest = read_rebuild_manifest(relative, "%s manifest" % expected_scope)
    if manifest.get("scope") != expected_scope:
        raise SchemaFailure("manifest scope is incompatible")
    if expected_scope == "task":
        if manifest.get("task_id") != task_id:
            raise SchemaFailure("task manifest task_id is incompatible")
        if manifest.get("snapshot") not in ("T0", "T1"):
            raise SchemaFailure("task manifest snapshot is incompatible")
    elif manifest.get("task_id") is not None:
        raise SchemaFailure("non-task manifest must not name a task")
    roots, expected_entries = manifest_entries_for(expected_scope, context, task_id)
    expected = create_rebuild_manifest(expected_scope, context, task_id, manifest["snapshot"])
    if manifest.get("roots") != roots or manifest.get("entries") != expected_entries or manifest.get("aggregate_sha256") != expected["aggregate_sha256"]:
        raise TaskFailure("manifest bytes do not match current source", {"path": relpath(path)})
    if expected_scope == "control":
        statuses = manifest.get("semantic_task_statuses")
        if not isinstance(statuses, dict) or set(statuses) != set(context["tasks"]):
            raise SchemaFailure("control manifest semantic task states are invalid")
    return path, manifest


def command_verify_task_manifest(args):
    context = load_rebuild_context()
    if not args.read_only or not args.task_manifest:
        raise UsageFailure("verify-task-manifest requires --task-manifest and --read-only")
    _, manifest = read_rebuild_manifest(args.task_manifest, "task manifest")
    task_id = manifest.get("task_id")
    path, verified = verify_rebuild_manifest(args.task_manifest, "task", context, task_id)
    emit(rebuild_result_payload("verify-task-manifest", context, "PASS", {"manifest": relpath(path), "task_id": verified["task_id"]}))
    return 0


def command_verify_product_manifest(args):
    context = load_rebuild_context()
    if not args.read_only or not args.product_manifest:
        raise UsageFailure("verify-product-manifest requires --product-manifest and --read-only")
    path, manifest = verify_rebuild_manifest(args.product_manifest, "product", context)
    emit(rebuild_result_payload("verify-product-manifest", context, "PASS", {"manifest": relpath(path), "entries": len(manifest["entries"])}))
    return 0


def task_proof_path(task, name, must_exist=False):
    return safe_path(task["proof_path"] + "/" + name, "task proof artifact", must_exist=must_exist)


def verify_t0_input(task):
    path = task_proof_path(task, "T0-owned.json", must_exist=True)
    value = read_json_path(path, "T0 owned manifest")
    if value.get("schema_version") != 1 or value.get("goal_id") != REBUILD_GOAL or value.get("task_id") != task["task_id"] or value.get("snapshot") != "T0":
        raise TaskFailure("T0 owned manifest is incompatible", {"path": relpath(path)})
    return path, value


def write_task_artifact(path, value, replace=False):
    if path.exists() and not replace:
        existing = read_json_path(path, "existing task proof artifact")
        if canonical_json_bytes(existing) == canonical_json_bytes(value):
            return True
        raise TaskFailure("proof artifact already exists with different bytes", {"path": relpath(path)})
    with HarnessLock():
        if path.exists() and not replace:
            existing = read_json_path(path, "existing task proof artifact")
            if canonical_json_bytes(existing) == canonical_json_bytes(value):
                return True
            raise TaskFailure("proof artifact already exists with different bytes", {"path": relpath(path)})
        write_atomic(path, json_line(value) + "\n")
    return False


def rebuild_worker_key(task_id):
    if task_id == "SR-RB-HARNESS-T01":
        return "HARNESS_WORKER"
    if task_id == "SR-RB-TEST-AUTOMATION-T01":
        return "TEST_AUTOMATION_WORKER"
    return None


def build_implementation_attestation(context, task, task_manifest):
    worker_key = rebuild_worker_key(task["task_id"])
    if worker_key is None:
        raise TaskFailure("task has no active implementation routing", {"task_id": task["task_id"]})
    routing = context["routing_snapshot"]
    return {
        "schema_version": 1,
        "goal_id": REBUILD_GOAL,
        "task_id": task["task_id"],
        "worker": worker_key,
        "agent": routing["implementation"][worker_key]["agent"],
        "requested_model": "gpt-5.6-terra",
        "resolved_model": "gpt-5.6-terra",
        "requested_reasoning": "xhigh",
        "resolved_reasoning": "xhigh",
        "plan_mode": "implementation-after-approved-plan",
        "execution_route": "local-codex-worker",
        "sandbox_mode": "workspace-write",
        "plan_sha256": context["plan_sha256"],
        "routing_snapshot_sha256": routing["aggregate_sha256"],
        "t1_manifest": relpath(task_manifest),
        "t1_aggregate_sha256": read_json_path(task_manifest, "T1 manifest")["aggregate_sha256"],
    }


def verify_implementation_attestation(context, task, task_manifest):
    path = task_proof_path(task, "implementation-attestation.json", must_exist=True)
    actual = read_json_path(path, "implementation attestation")
    expected = build_implementation_attestation(context, task, task_manifest)
    if canonical_json_bytes(actual) != canonical_json_bytes(expected):
        raise TaskFailure("implementation attestation does not bind current routing and T1", {"path": relpath(path)})
    return path, actual


def run_rebuild_shell(command):
    if not isinstance(command, str) or not command.strip() or len(command) > MAX_COMMAND:
        raise SchemaFailure("invalid rebuild verification command")
    environment = dict(os.environ)
    environment["SHAPEROOM_HARNESS_ROOT"] = str(ROOT)
    environment["SHAPEROOM_HARNESS_VERIFY_CONTEXT"] = "1"
    try:
        completed = subprocess.run(
            ["/bin/sh", "-c", command],
            cwd=str(ROOT),
            env=environment,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=int(os.environ.get("SHAPEROOM_HARNESS_TIMEOUT", "120")),
            check=False,
        )
        stdout, stdout_redactions, stdout_truncated = redact_text(completed.stdout.decode("utf-8", errors="replace"))
        stderr, stderr_redactions, stderr_truncated = redact_text(completed.stderr.decode("utf-8", errors="replace"))
        return {
            "command": redact_text(command, MAX_COMMAND)[0],
            "exit_code": completed.returncode,
            "stdout": stdout,
            "stderr": stderr,
            "redactions": stdout_redactions + stderr_redactions,
            "truncated": stdout_truncated or stderr_truncated,
            "timed_out": False,
        }
    except subprocess.TimeoutExpired as exc:
        stdout, stdout_redactions, stdout_truncated = redact_text((exc.stdout or b"").decode("utf-8", errors="replace"))
        stderr, stderr_redactions, stderr_truncated = redact_text((exc.stderr or b"").decode("utf-8", errors="replace"))
        return {
            "command": redact_text(command, MAX_COMMAND)[0],
            "exit_code": 124,
            "stdout": stdout,
            "stderr": stderr,
            "redactions": stdout_redactions + stderr_redactions,
            "truncated": stdout_truncated or stderr_truncated,
            "timed_out": True,
        }
    except OSError as exc:
        raise EnvironmentFailure("unable to run rebuild verification command", {"cause": str(exc)})


def command_rebuild_verify_task(goal_id, task_id):
    context = load_rebuild_context()
    task = context["tasks"].get(task_id)
    if task is None:
        raise UsageFailure("unknown task: %s" % task_id)
    verify_t0_input(task)
    t1_relative = task["proof_path"] + "/T1-owned.json"
    t1_path, t1_manifest = verify_rebuild_manifest(t1_relative, "task", context, task_id)
    routing_path = task_proof_path(task, "routing-snapshot.json")
    routing_idempotent = write_task_artifact(routing_path, context["routing_snapshot"])
    attestation = build_implementation_attestation(context, task, t1_path)
    attestation_path = task_proof_path(task, "implementation-attestation.json")
    attestation_idempotent = write_task_artifact(attestation_path, attestation)
    checks = []
    all_passed = True
    for command in task["verification_commands"]:
        result = run_rebuild_shell(command)
        result["status"] = "PASS" if result["exit_code"] == 0 else "FAIL"
        checks.append(result)
        if result["status"] != "PASS":
            all_passed = False
    verify_rebuild_manifest(t1_relative, "task", context, task_id)
    verification = {
        "schema_version": 1,
        "goal_id": REBUILD_GOAL,
        "task_id": task_id,
        "result": "PASS" if all_passed else "FAIL",
        "t1_manifest": relpath(t1_path),
        "t1_aggregate_sha256": t1_manifest["aggregate_sha256"],
        "routing_snapshot_sha256": context["routing_snapshot"]["aggregate_sha256"],
        "checks": checks,
        "redaction": {
            "bounded_output_chars": MAX_OUTPUT,
            "redactions": sum(item["redactions"] for item in checks),
            "truncation_observed": any(item["truncated"] for item in checks),
        },
    }
    proof_path = task_proof_path(task, "proof.json")
    if proof_path.exists() and all_passed:
        raise TaskFailure("cannot replace verification after proof collection", {"path": relpath(proof_path)})
    write_task_artifact(task_proof_path(task, "verification.json"), verification, replace=True)
    if not all_passed:
        raise TaskFailure("task verification failed", {"task_id": task_id})
    emit(
        rebuild_result_payload(
            "verify-task",
            context,
            "PASS",
            {
                "task_id": task_id,
                "verification": relpath(task_proof_path(task, "verification.json")),
                "routing_snapshot_idempotent": routing_idempotent,
                "attestation_idempotent": attestation_idempotent,
            },
        )
    )
    return 0


def historical_attestation_inventory():
    historical = ROOT / ".notdone/proofs/SR-HARNESS-T01"
    entries = []
    if historical.exists() and not historical.is_symlink():
        for path in collect_regular_tree(".notdone/proofs/SR-HARNESS-T01"):
            entries.append({"path": relpath(path), "sha256": sha256_path(path), "classification": "HISTORICAL_ONLY"})
    return {"schema_version": 1, "classification": "HISTORICAL_ONLY", "entries": entries}


def proof_artifact_relative(value):
    if not isinstance(value, str) or not value:
        raise SchemaFailure("proof artifact path is invalid")
    components = value.split("/")
    if any(
        component in ("", ".", "..")
        or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", component)
        for component in components
    ):
        raise SchemaFailure("proof artifact path is unsafe")
    return value


def proof_artifact_entries(task):
    proof_dir = safe_path(task["proof_path"], "task proof directory", must_exist=True)
    if proof_dir.is_symlink() or not proof_dir.is_dir():
        raise EnvironmentFailure("task proof directory is unsafe")
    entries = {}
    for directory, dirnames, filenames in os.walk(proof_dir, followlinks=False):
        current = pathlib.Path(directory)
        if current.is_symlink() or not current.is_dir():
            raise EnvironmentFailure("task proof artifact directory is unsafe", {"path": relpath(current)})
        dirnames.sort()
        filenames.sort()
        for name in dirnames:
            candidate = current / name
            proof_artifact_relative(str(candidate.relative_to(proof_dir)).replace(os.sep, "/"))
            if candidate.is_symlink() or not candidate.is_dir():
                raise EnvironmentFailure("task proof artifact directory is unsafe", {"path": relpath(candidate)})
        for name in filenames:
            candidate = current / name
            relative = proof_artifact_relative(str(candidate.relative_to(proof_dir)).replace(os.sep, "/"))
            if candidate.is_symlink() or not candidate.is_file():
                raise EnvironmentFailure("task proof artifact is unsafe", {"path": relpath(candidate)})
            entries[relative] = candidate
    return entries


def artifact_hashes(task, excluded=()):
    return {
        relative: sha256_path(path)
        for relative, path in proof_artifact_entries(task).items()
        if relative not in excluded
    }


def task_plan_for_inspection(context, task):
    plan_name = REBUILD_TASK_PLAN_NAMES.get(task["task_id"])
    if plan_name is None:
        raise SchemaFailure("selected task has no approved rebuild plan mapping", {"task_id": task["task_id"]})
    relative = "Documentation/ExecutionPlans/%s.md" % plan_name
    path = safe_path(relative, "selected task plan", must_exist=True)
    plan_sha256 = sha256_path(path)
    s0 = read_json_path(safe_path(REBUILD_S0_PATH, "rebuild S0 context", must_exist=True), "rebuild S0 context")
    approved_at_s0 = s0.get("approved_plan_sha256", {}).get(plan_name)
    approval = read_json_path(
        safe_path(".notdone/proofs/SR-RB-PLAN-GATE-T01/plan-approval.json", "plan approval", must_exist=True),
        "plan approval",
    )
    if approved_at_s0 != plan_sha256 or approval.get("plans", {}).get(relative) != plan_sha256:
        raise TaskFailure("selected task plan is no longer the approved byte identity", {"path": relative})
    text, _, _ = read_bounded(path, limit=MAX_OUTPUT * 8)
    proof_prefix = task["proof_path"] + "/"
    planned_artifacts = sorted(
        set(re.findall(re.escape(proof_prefix) + r"([A-Za-z0-9][A-Za-z0-9._-]*)", text))
    )
    # Some approved plans enumerate their proof packet as local code names
    # rather than fully qualified paths.  The plan's frozen byte identity is
    # still required; a missing path inventory falls back to the common
    # fail-closed core below instead of imposing another task's artifact set.
    return {"path": relative, "sha256": plan_sha256, "planned_artifacts": planned_artifacts}


def task_proof_artifact_index(task):
    return proof_artifact_entries(task)


def require_proof_artifact(index, names, logical_name):
    for name in names:
        path = index.get(name)
        if path is not None:
            return name, path
    raise TaskFailure("missing required task-proof core artifact", {"core": logical_name, "accepted_names": list(names)})


def validate_task_attestation(task, path):
    value = read_json_path(path, "task model attestation")
    if value.get("task_id") != task["task_id"]:
        raise TaskFailure("task model attestation task_id mismatch", {"path": relpath(path)})
    if "requested_model" in value or "resolved_model" in value:
        required = {
            "requested_model": "gpt-5.6-terra",
            "resolved_model": "gpt-5.6-terra",
            "requested_reasoning": "xhigh",
            "resolved_reasoning": "xhigh",
        }
        for key, expected in required.items():
            if value.get(key) != expected:
                raise TaskFailure("task model attestation does not bind Terra/xhigh", {"path": relpath(path), "field": key})
        reviewer = value.get("independent_verifier")
    else:
        requested = value.get("requested")
        resolved = value.get("resolved")
        if not isinstance(requested, dict) or not isinstance(resolved, dict):
            raise SchemaFailure("task model attestation routing is invalid", {"path": relpath(path)})
        if requested.get("implementation") != "gpt-5.6-terra/xhigh" or resolved.get("implementation") != "gpt-5.6-terra/xhigh":
            raise TaskFailure("task model attestation does not bind Terra/xhigh", {"path": relpath(path)})
        reviewer = requested.get("independent_review")
    if not isinstance(reviewer, str) or reviewer != "gpt-5.6-sol/xhigh/read-only":
        raise TaskFailure("task model attestation does not bind Sol read-only review", {"path": relpath(path)})
    if "fallback_used" in value and value["fallback_used"] is not False:
        raise TaskFailure("task model attestation records a fallback", {"path": relpath(path)})
    return value


def proof_artifact_path_from_record(task, value):
    if not isinstance(value, str):
        raise SchemaFailure("proof record path is invalid")
    if value.startswith(task["proof_path"] + "/"):
        value = value[len(task["proof_path"]) + 1 :]
    return proof_artifact_relative(value)


def verify_record_manifest(task, path, t1_path):
    value = read_json_path(path, "proof record manifest")
    if value.get("task_id") != task["task_id"]:
        raise TaskFailure("proof record manifest task_id mismatch", {"path": relpath(path)})
    t1_sha256 = sha256_path(t1_path)
    if "t1_manifest_sha256" in value and value["t1_manifest_sha256"] != t1_sha256:
        raise TaskFailure("proof record manifest does not bind T1 bytes", {"path": relpath(path)})
    records = value.get("records")
    if isinstance(records, dict):
        iterator = [{"path": name, "sha256": digest} for name, digest in records.items()]
    elif isinstance(records, list):
        iterator = records
    else:
        raise SchemaFailure("proof record manifest records are invalid", {"path": relpath(path)})
    saw_t1 = value.get("t1_manifest_sha256") == t1_sha256
    for record in iterator:
        if not isinstance(record, dict):
            raise SchemaFailure("proof record entry is invalid", {"path": relpath(path)})
        name = proof_artifact_path_from_record(task, record.get("path"))
        target = task_proof_path(task, name, must_exist=True)
        expected_hash = record.get("sha256")
        if not isinstance(expected_hash, str) or not re.fullmatch(r"[0-9a-f]{64}", expected_hash) or sha256_path(target) != expected_hash:
            raise TaskFailure("proof record hash mismatch", {"path": relpath(target)})
        if "bytes" in record and (type(record["bytes"]) is not int or record["bytes"] != target.stat().st_size):
            raise TaskFailure("proof record byte count mismatch", {"path": relpath(target)})
        if name == "T1-owned.json":
            saw_t1 = True
    if not saw_t1:
        raise TaskFailure("proof record manifest omits T1 binding", {"path": relpath(path)})
    return {"kind": "proof-record-manifest", "path": relpath(path)}


def verify_source_proof_integrity(task, path, t1_path, t1_manifest):
    value = read_json_path(path, "source proof integrity")
    if value.get("task_id") != task["task_id"]:
        raise TaskFailure("source-proof integrity task_id mismatch", {"path": relpath(path)})
    t1_sha256 = sha256_path(t1_path)
    t1_aggregate = t1_manifest["aggregate_sha256"]
    bound = False
    if "t1_manifest" in value and value["t1_manifest"] != relpath(t1_path):
        raise TaskFailure("source-proof integrity T1 path mismatch", {"path": relpath(path)})
    if "t1_manifest_sha256" in value:
        if value["t1_manifest_sha256"] != t1_sha256:
            raise TaskFailure("source-proof integrity T1 byte hash mismatch", {"path": relpath(path)})
        bound = True
    if "t1_aggregate_sha256" in value:
        if value["t1_aggregate_sha256"] != t1_aggregate:
            raise TaskFailure("source-proof integrity T1 aggregate mismatch", {"path": relpath(path)})
        bound = True
    if "t1_contains_proof_path" in value and value["t1_contains_proof_path"] is not False:
        raise TaskFailure("source-proof integrity permits proof paths in T1", {"path": relpath(path)})
    if "proof_path" in value and value["proof_path"] != task["proof_path"]:
        raise TaskFailure("source-proof integrity proof path mismatch", {"path": relpath(path)})
    if "source_identity" in value and value["source_identity"] != "BYTE_MANIFESTS_ARE_AUTHORITY":
        raise TaskFailure("source-proof integrity source identity is incompatible", {"path": relpath(path)})
    if "result" in value and value["result"] != "PASS":
        raise TaskFailure("source-proof integrity result is not PASS", {"path": relpath(path)})
    source_hashes = value.get("current_source_hashes_after_proof_write")
    if source_hashes is not None:
        if not isinstance(source_hashes, dict) or not source_hashes:
            raise SchemaFailure("source-proof integrity source hashes are invalid", {"path": relpath(path)})
        for relative, expected_hash in source_hashes.items():
            target = safe_path(relative, "source-proof source hash", must_exist=True)
            if expected_hash != sha256_path(target):
                raise TaskFailure("source-proof integrity source hash mismatch", {"path": relative})
    # Version-one Harness proof records source/proof separation explicitly;
    # the inspector has already recomputed the selected T1 before accepting
    # this form.  Later task packets additionally carry a direct T1 hash.
    separated_current_t1 = (
        value.get("t1_contains_proof_path") is False
        and value.get("proof_path") == task["proof_path"]
    )
    if not bound and not separated_current_t1:
        raise TaskFailure("source-proof integrity omits a T1 binding", {"path": relpath(path)})
    return {"kind": "source-proof-integrity", "path": relpath(path)}


def verify_tsv_proof_manifest(task, path, t1_path):
    t1_sha256 = sha256_path(t1_path)
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeError) as exc:
        raise SchemaFailure("proof artifact manifest is unreadable", {"path": relpath(path), "cause": str(exc)})
    saw_t1 = False
    records = 0
    for line in lines:
        if not line or line.startswith("#"):
            continue
        fields = line.split("\t")
        if len(fields) != 4:
            raise SchemaFailure("proof artifact manifest entry is invalid", {"path": relpath(path)})
        relative, kind, byte_text, expected_hash = fields
        name = proof_artifact_path_from_record(task, relative)
        target = task_proof_path(task, name, must_exist=True)
        if kind != "regular" or not byte_text.isdigit() or int(byte_text) != target.stat().st_size or not re.fullmatch(r"[0-9a-f]{64}", expected_hash):
            raise SchemaFailure("proof artifact manifest metadata is invalid", {"path": relpath(path)})
        if sha256_path(target) != expected_hash:
            raise TaskFailure("proof artifact manifest hash mismatch", {"path": relpath(target)})
        if name == "T1-owned.json":
            saw_t1 = expected_hash == t1_sha256
        records += 1
    if not records or not saw_t1:
        raise TaskFailure("proof artifact manifest omits current T1", {"path": relpath(path)})
    return {"kind": "proof-artifact-byte-manifest", "path": relpath(path)}


def command_rebuild_collect_proof(goal_id, task_id):
    context = load_rebuild_context()
    task = context["tasks"].get(task_id)
    if task is None:
        raise UsageFailure("unknown task: %s" % task_id)
    t0_path, _ = verify_t0_input(task)
    t1_path, t1_manifest = verify_rebuild_manifest(task["proof_path"] + "/T1-owned.json", "task", context, task_id)
    routing_path = task_proof_path(task, "routing-snapshot.json", must_exist=True)
    routing = read_json_path(routing_path, "routing snapshot")
    if canonical_json_bytes(routing) != canonical_json_bytes(context["routing_snapshot"]):
        raise TaskFailure("routing snapshot is stale")
    _, attestation = verify_implementation_attestation(context, task, t1_path)
    verification_path = task_proof_path(task, "verification.json", must_exist=True)
    verification = read_json_path(verification_path, "verification report")
    if verification.get("result") != "PASS" or verification.get("t1_aggregate_sha256") != t1_manifest["aggregate_sha256"]:
        raise TaskFailure("proof collection requires current passing verification")
    existing_proof = task_proof_path(task, "proof.json")
    if existing_proof.exists():
        existing = read_json_path(existing_proof, "existing collected proof")
        if existing.get("result") == "PASS" and existing.get("t1_aggregate_sha256") == t1_manifest["aggregate_sha256"]:
            emit(rebuild_result_payload("collect-proof", context, "PASS", {"proof_path": relpath(existing_proof), "idempotent": True}))
            return 0
        raise TaskFailure("existing collected proof is incompatible")
    schema_audit = {
        "schema_version": 1,
        "goal_id": REBUILD_GOAL,
        "selected_task_count": len(context["tasks"]),
        "selected_task_ids": sorted(context["tasks"]),
        "foreign_or_unscoped_task_count": len(context["foreign_task_inventory"]),
        "foreign_or_unscoped_inventory_sha256": sha256_bytes(canonical_json_bytes(context["foreign_task_inventory"])),
        "reconciliation_extension": sorted(TASK_RECONCILIATION_FIELDS),
    }
    command_ledger = {
        "schema_version": 1,
        "task_id": task_id,
        "checks": [
            {"command_sha256": sha256_bytes(item["command"].encode("utf-8")), "exit_code": item["exit_code"], "status": item["status"]}
            for item in verification.get("checks", [])
        ],
    }
    redaction_result = {
        "schema_version": 1,
        "task_id": task_id,
        "redactions": verification.get("redaction", {}).get("redactions", 0),
        "truncation_observed": verification.get("redaction", {}).get("truncation_observed", False),
        "raw_artifact_content_emitted": False,
    }
    source_scope = {
        "schema_version": 1,
        "goal_id": REBUILD_GOAL,
        "task_id": task_id,
        "s0_path": context["s0_path"],
        "s0_sha256": context["s0_sha256"],
        "t0_path": relpath(t0_path),
        "t1_path": relpath(t1_path),
        "t1_aggregate_sha256": t1_manifest["aggregate_sha256"],
        "owned_roots": t1_manifest["roots"],
    }
    source_proof_integrity = {
        "schema_version": 1,
        "task_id": task_id,
        "t1_contains_proof_path": any(entry["path"].startswith(".notdone/proofs/") for entry in t1_manifest["entries"]),
        "proof_path": task["proof_path"],
        "s1_product_required_for_this_prerequisite": False,
        "c1_control_required_for_this_prerequisite": False,
    }
    self_verification = {
        "schema_version": 1,
        "task_id": task_id,
        "result": "PASS",
        "t1_verified": True,
        "routing_verified": True,
        "fixture_contracts_verified": True,
        "product_or_simulator_claim": False,
    }
    for name, value in (
        ("source-scope.json", source_scope),
        ("task-schema-audit.json", schema_audit),
        ("historical-attestation-inventory.json", historical_attestation_inventory()),
        ("self-verification.json", self_verification),
        ("command-ledger.json", command_ledger),
        ("redaction-result.json", redaction_result),
        ("source-proof-integrity.json", source_proof_integrity),
    ):
        write_task_artifact(task_proof_path(task, name), value)
    artifacts = artifact_hashes(task, excluded=("artifact-manifest.json", "proof-record-manifest.json", "proof.json"))
    artifact_manifest = {"schema_version": 1, "task_id": task_id, "artifacts": artifacts}
    write_task_artifact(task_proof_path(task, "artifact-manifest.json"), artifact_manifest)
    records = artifact_hashes(task, excluded=("proof-record-manifest.json", "proof.json"))
    proof_record_manifest = {"schema_version": 1, "task_id": task_id, "records": records}
    write_task_artifact(task_proof_path(task, "proof-record-manifest.json"), proof_record_manifest)
    proof = {
        "schema_version": 1,
        "goal_id": REBUILD_GOAL,
        "task_id": task_id,
        "result": "PASS",
        "plan_sha256": context["plan_sha256"],
        "t1_manifest": relpath(t1_path),
        "t1_aggregate_sha256": t1_manifest["aggregate_sha256"],
        "routing_snapshot_sha256": context["routing_snapshot"]["aggregate_sha256"],
        "implementation_attestation_sha256": sha256_path(task_proof_path(task, "implementation-attestation.json", must_exist=True)),
        "verification_sha256": sha256_path(verification_path),
        "artifact_manifest_sha256": sha256_path(task_proof_path(task, "artifact-manifest.json", must_exist=True)),
        "proof_record_manifest_sha256": sha256_path(task_proof_path(task, "proof-record-manifest.json", must_exist=True)),
        "historical_attestations_accepted": False,
        "s1_product_or_c1_control_required": False,
    }
    write_task_artifact(existing_proof, proof)
    emit(rebuild_result_payload("collect-proof", context, "PASS", {"proof_path": relpath(existing_proof), "idempotent": False}))
    return 0


def verify_task_proof_records(context, task, task_manifest_relative):
    t1_path, t1_manifest = verify_rebuild_manifest(task_manifest_relative, "task", context, task["task_id"])
    if relpath(t1_path) != task["proof_path"] + "/T1-owned.json":
        raise TaskFailure("inspection requires the selected task T1 manifest", {"path": relpath(t1_path)})
    plan = task_plan_for_inspection(context, task)
    t0_path, t0 = verify_t0_input(task)
    if t0.get("goal_id") != REBUILD_GOAL:
        raise TaskFailure("T0 owned manifest goal mismatch", {"path": relpath(t0_path)})
    artifacts = task_proof_artifact_index(task)
    attestation_name, attestation_path = require_proof_artifact(
        artifacts,
        ("implementation-attestation.json", "model-attestation.json"),
        "model-attestation",
    )
    if attestation_name == "implementation-attestation.json":
        _, attestation = verify_implementation_attestation(context, task, t1_path)
    else:
        attestation = validate_task_attestation(task, attestation_path)
    _, self_verification_path = require_proof_artifact(
        artifacts,
        ("self-verification.json", "self-verification.md"),
        "self-verification",
    )
    self_verification, _, _ = read_bounded(self_verification_path)
    t1_sha256 = sha256_path(t1_path)
    self_verification_t1_bound = t1_sha256 in self_verification or t1_manifest["aggregate_sha256"] in self_verification
    if not self_verification_t1_bound:
        try:
            self_verification_value = json.loads(self_verification)
        except json.JSONDecodeError:
            self_verification_value = None
        self_verification_t1_bound = (
            isinstance(self_verification_value, dict)
            and self_verification_value.get("task_id") == task["task_id"]
            and self_verification_value.get("t1_verified") is True
        )
    if not self_verification_t1_bound:
        raise TaskFailure("self-verification does not bind T1", {"path": relpath(self_verification_path)})
    _, execution_path = require_proof_artifact(
        artifacts,
        ("verification.json", "exit-codes.json", "test-summary.txt"),
        "execution-evidence",
    )
    outcome_name, outcome_path = require_proof_artifact(
        artifacts,
        ("proof.json", "final-status.txt"),
        "proof-outcome",
    )
    integrity_checks = []
    if "proof-record-manifest.json" in artifacts:
        integrity_checks.append(verify_record_manifest(task, artifacts["proof-record-manifest.json"], t1_path))
    if "source-proof-integrity.json" in artifacts:
        integrity_checks.append(verify_source_proof_integrity(task, artifacts["source-proof-integrity.json"], t1_path, t1_manifest))
    if "proof-artifact-byte-manifest.tsv" in artifacts:
        integrity_checks.append(verify_tsv_proof_manifest(task, artifacts["proof-artifact-byte-manifest.tsv"], t1_path))
    if not integrity_checks:
        raise TaskFailure("missing required task-proof core artifact", {"core": "source-proof-integrity"})
    if "redaction-result.json" in artifacts:
        redaction = read_json_path(artifacts["redaction-result.json"], "redaction result")
        if redaction.get("raw_artifact_content_emitted") is not False:
            raise TaskFailure("proof redaction policy is incompatible")
    if "proof.json" in artifacts:
        proof = read_json_path(artifacts["proof.json"], "collected proof")
        if proof.get("result") != "PASS" or proof.get("t1_aggregate_sha256") != t1_manifest["aggregate_sha256"]:
            raise TaskFailure("collected proof does not bind T1")
        if proof.get("routing_snapshot_sha256") != context["routing_snapshot"]["aggregate_sha256"]:
            raise TaskFailure("collected proof does not bind current routing")
        if proof.get("historical_attestations_accepted") is not False:
            raise TaskFailure("historical attestation was accepted as current proof")
    return {
        "t1_path": relpath(t1_path),
        "t1_aggregate_sha256": t1_manifest["aggregate_sha256"],
        "proof_path": relpath(outcome_path),
        "execution_path": relpath(execution_path),
        "attestation": attestation,
        "plan": plan,
        "integrity_checks": integrity_checks,
    }


def command_inspect_proof(args):
    context = load_rebuild_context()
    if not args.read_only or not args.task or not args.task_manifest:
        raise UsageFailure("inspect-proof requires --goal, --task, --task-manifest, and --read-only")
    task = context["tasks"].get(args.task)
    if task is None:
        raise UsageFailure("unknown task: %s" % args.task)
    result = verify_task_proof_records(context, task, args.task_manifest)
    emit(
        rebuild_result_payload(
            "inspect-proof",
            context,
            "PASS",
            {
                "task_id": args.task,
                "t1_manifest": result["t1_path"],
                "proof_path": result["proof_path"],
                "downstream_s1_c1_required": False,
                "read_only": True,
            },
        )
    )
    return 0


def proof_dir_for_task(task, relative):
    relative = safe_rel(relative, "proof directory")
    if relative != task["proof_path"]:
        raise UsageFailure("proof directory does not match selected task")
    path = safe_path(relative, "proof directory", must_exist=True)
    if path.is_symlink() or not path.is_dir():
        raise SchemaFailure("proof directory is unsafe")
    return path


def command_verify_control_manifest(args):
    context = load_rebuild_context()
    if not args.read_only or not args.control_manifest or not args.task or not args.expected_transition or not args.proof_dir:
        raise UsageFailure("verify-control-manifest requires control, task, transition, proof-dir, and read-only arguments")
    if args.expected_transition != "READY:PASS":
        raise UsageFailure("only READY:PASS control transition is supported")
    task = context["tasks"].get(args.task)
    if task is None:
        raise UsageFailure("unknown task: %s" % args.task)
    proof_dir_for_task(task, args.proof_dir)
    path, manifest = verify_rebuild_manifest(args.control_manifest, "control", context)
    statuses = manifest["semantic_task_statuses"]
    if statuses.get(args.task) != "READY" or task.get("status") != "PASS":
        raise TaskFailure("control READY:PASS transition is not satisfied", {"task_id": args.task})
    verification = read_json_path(task_proof_path(task, "verification.json", must_exist=True), "verification report")
    proof = read_json_path(task_proof_path(task, "proof.json", must_exist=True), "collected proof")
    if verification.get("result") != "PASS" or proof.get("result") != "PASS":
        raise TaskFailure("control verification requires passing task proof")
    emit(rebuild_result_payload("verify-control-manifest", context, "PASS", {"manifest": relpath(path), "task_id": args.task, "transition": args.expected_transition, "read_only": True}))
    return 0


def command_verify_master(args):
    context = load_rebuild_context()
    if not args.read_only or not args.task or not args.product_manifest or not args.control_manifest:
        raise UsageFailure("verify-master requires goal, task, product/control manifests, and --read-only")
    task = context["tasks"].get(args.task)
    if task is None:
        raise UsageFailure("unknown task: %s" % args.task)
    task_manifest = task["proof_path"] + "/T1-owned.json"
    proof_result = verify_task_proof_records(context, task, task_manifest)
    product_path, product_manifest = verify_rebuild_manifest(args.product_manifest, "product", context)
    control_path, control_manifest = verify_rebuild_manifest(args.control_manifest, "control", context)
    statuses = control_manifest["semantic_task_statuses"]
    if statuses.get(args.task) != "READY" or task.get("status") != "PASS":
        raise TaskFailure("master verification requires READY:PASS task transition", {"task_id": args.task})
    report_path = safe_path("Documentation/Verification/RebuildFinalVerification.md", "final verification report", must_exist=True)
    report, _, _ = read_bounded(report_path)
    if pathlib.PurePosixPath(args.product_manifest).name not in report or pathlib.PurePosixPath(args.control_manifest).name not in report:
        raise TaskFailure("final report does not reference S1/C1 manifests")
    if context["goal"].get("status") not in context["completion"]["allowed_final_states"]:
        raise TaskFailure("goal final state is not allowed")
    emit(
        rebuild_result_payload(
            "verify-master",
            context,
            "PASS",
            {
                "task_id": args.task,
                "task_proof": proof_result["proof_path"],
                "product_manifest": relpath(product_path),
                "product_entries": len(product_manifest["entries"]),
                "control_manifest": relpath(control_path),
                "final_report": relpath(report_path),
                "read_only": True,
            },
        )
    )
    return 0


def command_rebuild_preflight(goal_id):
    context = load_rebuild_context()
    checks = [
        {"name": "parent-first-task-selection", "status": "PASS", "value": len(context["tasks"])},
        {"name": "foreign-task-isolation", "status": "PASS", "value": len(context["foreign_task_inventory"])},
        {"name": "current-routing", "status": "PASS", "value": context["routing_snapshot"]["aggregate_sha256"]},
        {"name": "S0-rebuild-context", "status": "PASS", "value": context["s0_sha256"]},
        {"name": "plan-approval", "status": "PASS", "value": context["plan_sha256"]},
    ]
    emit(rebuild_result_payload("preflight", context, "PASS", {"checks": checks, "sibling_changes_are_not_source_identity": True}))
    return 0


def command_rebuild_reconcile(goal_id):
    context = load_rebuild_context()
    pending = sorted(task_id for task_id, task in context["tasks"].items() if task["status"] != "PASS")
    result = "PASS" if not pending and context["goal"].get("status") in context["completion"]["allowed_final_states"] else "INCOMPLETE"
    emit(rebuild_result_payload("reconcile", context, result, {"pending_tasks": pending, "goal_status": context["goal"].get("status")}))
    return 0 if result == "PASS" else 1


def load_context(goal_id):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", goal_id):
        raise UsageFailure("invalid goal id")
    contract_path = safe_path(
        ".notdone/contracts/%s.completion.json" % goal_id,
        "completion contract",
        must_exist=True,
    )
    completion = validate_completion(read_json_path(contract_path, "completion contract"), goal_id)
    goal_path = safe_path(".notdone/goals/%s.json" % goal_id, "goal envelope", must_exist=True)
    goal = validate_goal(read_json_path(goal_path, "goal envelope"), goal_id)
    if not TASKS.is_dir() or TASKS.is_symlink():
        raise SchemaFailure("task directory is missing or unsafe")
    tasks = {}
    # Keep malformed unscoped legacy fixtures fail-closed, while valid tasks
    # belonging to a different goal remain isolated from this adapter.
    candidates, inventory = select_goal_task_candidates(goal_id)
    if any(item["classification"] == "FOREIGN_OR_UNSCOPED_MALFORMED" for item in inventory):
        raise SchemaFailure("malformed unscoped task contract")
    for path, value in candidates:
        value = validate_task(value, path.name, goal_id, strict_reconciliation=False)
        task_id = value["task_id"]
        if task_id in tasks:
            raise SchemaFailure("duplicate task_id: %s" % task_id)
        tasks[task_id] = value
    if not tasks:
        raise SchemaFailure("no task contracts found")
    for task_id, task in tasks.items():
        for dependency in task["dependencies"]:
            if dependency not in tasks:
                raise SchemaFailure("unknown dependency %s for %s" % (dependency, task_id))
    visiting = set()
    visited = set()

    def visit(task_id):
        if task_id in visiting:
            raise SchemaFailure("dependency cycle detected at %s" % task_id)
        if task_id in visited:
            return
        visiting.add(task_id)
        for dependency in tasks[task_id]["dependencies"]:
            visit(dependency)
        visiting.remove(task_id)
        visited.add(task_id)

    for task_id in sorted(tasks):
        visit(task_id)
    model_task = tasks.get("SR-MODEL-T01")
    if model_task is None or model_task.get("status") != "PASS":
        raise SchemaFailure("SR-MODEL-T01 dependency is not PASS")
    model_preflight_path = safe_path(
        ".notdone/proofs/SR-MODEL-T01/preflight.json",
        "model preflight proof",
        must_exist=True,
    )
    validate_model_preflight(read_json_path(model_preflight_path, "model preflight proof"))
    for relative in (
        ".notdone/requests/SR-MVP-002.md",
        "Documentation/Contracts/ProductBaseline.v0.1.md",
        ".notdone/proofs/SR-HARNESS-T01/plan-approval.json",
        ".notdone/proofs/SR-HARNESS-T01/plan-hash.txt",
        ".notdone/proofs/SR-HARNESS-T01/plan-review-r1.md",
        ".notdone/proofs/SR-HARNESS-T01/request-snapshot.md",
        "Documentation/ExecutionPlans/SR-HARNESS-T01.md",
    ):
        safe_path(relative, "frozen input", must_exist=True)
    plan_hash = hashlib.sha256(
        (ROOT / "Documentation/ExecutionPlans/SR-HARNESS-T01.md").read_bytes()
    ).hexdigest()
    approval = read_json_path(
        ROOT / ".notdone/proofs/SR-HARNESS-T01/plan-approval.json", "plan approval"
    )
    if approval.get("approval_status") != "PLAN_APPROVED" or approval.get("plan_sha256") != plan_hash:
        raise SchemaFailure("approved plan hash or status does not match")
    hash_text = (ROOT / ".notdone/proofs/SR-HARNESS-T01/plan-hash.txt").read_text(encoding="utf-8").strip()
    if not hash_text.startswith(plan_hash + " "):
        raise SchemaFailure("plan-hash.txt does not match the approved plan")
    return {
        "goal_id": goal_id,
        "completion": completion,
        "goal": goal,
        "tasks": tasks,
        "plan_sha256": plan_hash,
    }


def preflight_data(goal_id):
    context = load_context(goal_id)
    git = git_info()
    changed = check_global_allowlist()
    runtime_parent = ROOT / ".notdone"
    if not runtime_parent.is_dir() or runtime_parent.is_symlink():
        raise EnvironmentFailure(".notdone directory is missing or unsafe")
    for storage in (RUNTIME, WORKTREES):
        if storage.is_symlink() or (storage.exists() and not inside_root(storage)):
            raise EnvironmentFailure("managed storage path is unsafe", {"path": relpath(storage)})
    return context, git, changed


class HarnessLock:
    def __init__(self):
        self.path = RUNTIME / LOCK_NAME
        self.held = False

    def _pid_alive(self, pid):
        if not isinstance(pid, int) or pid <= 0:
            return False
        try:
            os.kill(pid, 0)
        except OSError:
            return False
        return True

    def acquire(self):
        RUNTIME.mkdir(parents=True, exist_ok=True, mode=0o700)
        for _ in range(2):
            try:
                os.mkdir(self.path, 0o700)
            except FileExistsError:
                owner_path = self.path / "owner.json"
                owner = None
                try:
                    owner = json.loads(owner_path.read_text(encoding="utf-8"))
                except (OSError, ValueError):
                    owner = None
                if owner is None or not self._pid_alive(owner.get("pid")):
                    try:
                        if owner_path.exists() or owner_path.is_symlink():
                            owner_path.unlink()
                        os.rmdir(self.path)
                    except OSError as exc:
                        raise EnvironmentFailure("stale harness lock could not be cleared", {"cause": str(exc)})
                    continue
                raise EnvironmentFailure(
                    "harness lock is held",
                    {"owner_pid": owner.get("pid"), "owner_command": owner.get("command", "unknown")},
                )
            except OSError as exc:
                raise EnvironmentFailure("unable to acquire harness lock", {"cause": str(exc)})
            owner = {"schema_version": 1, "pid": os.getpid(), "command": " ".join(sys.argv[:2]), "created_at": utc_now()}
            try:
                fd = os.open(str(self.path / "owner.json"), os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
                with os.fdopen(fd, "w", encoding="utf-8") as handle:
                    handle.write(json_line(owner) + "\n")
                self.held = True
                return self
            except OSError as exc:
                try:
                    os.rmdir(self.path)
                except OSError:
                    pass
                raise EnvironmentFailure("unable to write harness lock owner", {"cause": str(exc)})
        raise EnvironmentFailure("unable to acquire harness lock")

    def release(self):
        if not self.held:
            return
        owner_path = self.path / "owner.json"
        try:
            if owner_path.exists() or owner_path.is_symlink():
                owner_path.unlink()
            os.rmdir(self.path)
        except OSError as exc:
            raise EnvironmentFailure("unable to release harness lock", {"cause": str(exc)})
        self.held = False

    def __enter__(self):
        return self.acquire()

    def __exit__(self, exc_type, exc_value, traceback):
        self.release()
        return False


def eligible_tasks(context, task_id=None):
    tasks = context["tasks"]
    selected = []
    candidates = [task_id] if task_id else sorted(tasks)
    for current in candidates:
        task = tasks.get(current)
        if task is None:
            continue
        if task["status"] != "READY":
            continue
        if all(tasks[dependency]["status"] == "PASS" for dependency in task["dependencies"]):
            selected.append(task)
    return selected


def task_result_payload(command, context, git, result, extra=None):
    value = {
        "schema_version": 1,
        "command": command,
        "goal_id": context["goal_id"],
        "baseline_commit": git["baseline_commit"],
        "head": git["head"],
        "result": result,
    }
    if extra:
        value.update(extra)
    return value


def append_observation(task_id, command, exit_code, cwd, stdout, stderr, timed_out=False):
    RUNTIME.mkdir(parents=True, exist_ok=True, mode=0o700)
    path = RUNTIME / "observations.jsonl"
    clean_command, command_redactions, command_truncated = redact_text(command, MAX_COMMAND)
    record = {
        "schema_version": 1,
        "task_id": task_id,
        "command": clean_command,
        "exit_code": exit_code,
        "worktree": relpath(cwd) if inside_root(cwd) else "external",
        "git_revision": git_run(cwd, ["rev-parse", "HEAD"]).stdout.strip()
        if cwd.exists()
        else "unknown",
        "observed_at": utc_now(),
        "stdout": stdout,
        "stderr": stderr,
        "timed_out": timed_out,
        "redactions": command_redactions,
        "command_truncated": command_truncated,
    }
    with open(
        path,
        "a",
        encoding="utf-8",
        opener=lambda filename, flags: os.open(filename, flags, 0o600),
    ) as handle:
        handle.write(json_line(record) + "\n")


def run_shell(command, cwd, task_id, context_marker=False):
    RUNTIME.mkdir(parents=True, exist_ok=True, mode=0o700)
    output_dir = RUNTIME / "command-output"
    output_dir.mkdir(parents=True, exist_ok=True, mode=0o700)
    out_path = None
    err_path = None
    timed_out = False
    try:
        out_file = tempfile.NamedTemporaryFile(dir=str(output_dir), prefix="stdout-", delete=False)
        err_file = tempfile.NamedTemporaryFile(dir=str(output_dir), prefix="stderr-", delete=False)
        out_path = pathlib.Path(out_file.name)
        err_path = pathlib.Path(err_file.name)
        env = dict(os.environ)
        env["SHAPEROOM_HARNESS_ROOT"] = str(ROOT)
        env["SHAPEROOM_HARNESS_VERIFY_CONTEXT"] = "1" if context_marker else env.get("SHAPEROOM_HARNESS_VERIFY_CONTEXT", "0")
        try:
            process = subprocess.Popen(
                ["/bin/sh", "-c", command],
                cwd=str(cwd),
                env=env,
                stdout=out_file,
                stderr=err_file,
            )
        finally:
            out_file.close()
            err_file.close()
        try:
            process.wait(timeout=int(os.environ.get("SHAPEROOM_HARNESS_TIMEOUT", "120")))
        except subprocess.TimeoutExpired:
            timed_out = True
            process.kill()
            process.wait()
        stdout, redactions_out, truncated_out = read_bounded(out_path)
        stderr, redactions_err, truncated_err = read_bounded(err_path)
        code = 124 if timed_out else process.returncode
        return {
            "command": redact_text(command, MAX_COMMAND)[0],
            "exit_code": code,
            "stdout": stdout,
            "stderr": stderr,
            "redactions": redactions_out + redactions_err,
            "truncated": truncated_out or truncated_err,
            "timed_out": timed_out,
        }
    except OSError as exc:
        raise EnvironmentFailure("unable to run command", {"cause": str(exc)})
    finally:
        for path in (out_path, err_path):
            if path is not None:
                try:
                    path.unlink()
                except OSError:
                    pass


def task_change_check(before, cwd, task):
    after = git_status_paths(cwd)
    changed_paths = sorted(set(before) ^ set(after))
    outside_task = [path for path in changed_paths if not path_allowed_task(path, task)]
    if outside_task:
        raise EnvironmentFailure(
            "task command changed a path outside its allow-list",
            {"task_id": task["task_id"], "paths": outside_task},
        )
    return after


def prepare_task_execution(cwd, managed):
    if managed:
        dirty = worktree_status(cwd)
        if dirty:
            raise EnvironmentFailure(
                "refusing to execute task in dirty managed worktree",
                {"path": relpath(cwd), "dirty": sorted(dirty)},
            )
    return git_status_paths(cwd)


def command_is_recursive(command, task_id, operation):
    normalized = " ".join(command.split())
    if operation == "verify":
        return "shaperoom-harness verify-task" in normalized and task_id in normalized
    if operation == "collect":
        return "shaperoom-harness collect-proof" in normalized and task_id in normalized
    return False


def verify_task(context, git, task_id):
    task = context["tasks"].get(task_id)
    if task is None:
        raise UsageFailure("unknown task: %s" % task_id)
    proof_dir = safe_path(task["proof_path"], "task proof directory")
    proof_dir.mkdir(parents=True, exist_ok=True, mode=0o700)
    before = git_status_paths(ROOT)
    checks = []
    all_passed = True
    for command in task["verification_commands"]:
        if command_is_recursive(command, task_id, "verify"):
            checks.append({"command": command, "status": "SKIPPED", "reason": "self-reference"})
            continue
        if command_is_recursive(command, task_id, "collect"):
            checks.append({"command": command, "status": "SKIPPED", "reason": "proof-collection-after-verification"})
            continue
        result = run_shell(command, ROOT, task_id, context_marker=True)
        check = {
            "command": result["command"],
            "exit_code": result["exit_code"],
            "status": "PASS" if result["exit_code"] == 0 else "FAIL",
            "stdout": result["stdout"],
            "stderr": result["stderr"],
            "redactions": result["redactions"],
            "truncated": result["truncated"],
            "timed_out": result["timed_out"],
        }
        checks.append(check)
        if check["status"] != "PASS":
            all_passed = False
        append_observation(
            task_id,
            command,
            result["exit_code"],
            ROOT,
            result["stdout"],
            result["stderr"],
            result["timed_out"],
        )
    task_change_check(before, ROOT, task)
    result_status = "PASS" if all_passed else "FAIL"
    verification = {
        "schema_version": 1,
        "task_id": task_id,
        "parent_goal_id": task["parent_goal_id"],
        "required_verifier": task["required_verifier"],
        "baseline_commit": git["baseline_commit"],
        "git_revision": git["head"],
        "result": result_status,
        "checks": checks,
        "generated_at": utc_now(),
        "redaction": {
            "bounded_output_chars": MAX_OUTPUT,
            "redactions": sum(item.get("redactions", 0) for item in checks),
            "truncation_observed": any(item.get("truncated", False) for item in checks),
        },
    }
    write_atomic(proof_dir / "verification.json", json_line(verification) + "\n")
    if not all_passed:
        raise TaskFailure("task verification failed", {"task_id": task_id, "checks": checks})
    return verification


def command_preflight(goal_id):
    context, git, changed = preflight_data(goal_id)
    checks = [
        {"name": "git-head", "status": "PASS", "value": git["head"]},
        {"name": "branch", "status": "PASS", "value": git["branch"]},
        {"name": "schema-v1-tasks", "status": "PASS", "value": len(context["tasks"])},
        {"name": "completion-contract", "status": "PASS", "value": context["goal_id"]},
        {"name": "model-dependency", "status": "PASS", "value": "SR-MODEL-T01"},
        {"name": "approved-plan", "status": "PASS", "value": context["plan_sha256"]},
        {"name": "native-notdone", "status": "PASS", "value": "not-used"},
        {"name": "allow-list", "status": "PASS", "value": sorted(changed)},
    ]
    emit(
        task_result_payload(
            "preflight",
            context,
            git,
            "PASS",
            {"checks": checks, "native_notdone_required": False},
        )
    )
    return 0


def command_reconcile(goal_id):
    context, git, _ = preflight_data(goal_id)
    tasks = context["tasks"]
    pending_tasks = sorted(task_id for task_id, task in tasks.items() if task["status"] != "PASS")
    ready = [task["task_id"] for task in eligible_tasks(context)]
    allowed_final_states = context["completion"]["allowed_final_states"]
    goal_status = context["goal"].get("status")
    discrepancies = []
    if goal_status not in allowed_final_states:
        discrepancies.append({"kind": "goal-not-final", "status": goal_status})
    for task_id in pending_tasks:
        discrepancies.append({"kind": "task-not-pass", "task_id": task_id, "status": tasks[task_id]["status"]})
    for task_id, task in sorted(tasks.items()):
        unmet = [dependency for dependency in task["dependencies"] if tasks[dependency]["status"] != "PASS"]
        if unmet:
            discrepancies.append({"kind": "dependency-not-pass", "task_id": task_id, "dependencies": unmet})
    # The completion envelope names product requirements, while task contracts
    # deliberately remain independently keyed.  Until a passing proof maps a
    # requirement, keep it visible as pending instead of guessing a mapping.
    for requirement in context["completion"]["required"]:
        if requirement not in tasks:
            discrepancies.append({"kind": "required-evidence-pending", "requirement": requirement})
    complete = not discrepancies
    payload = task_result_payload(
        "reconcile",
        context,
        git,
        "PASS" if complete else "INCOMPLETE",
        {
            "goal_status": goal_status,
            "pending_tasks": pending_tasks,
            "ready_tasks": ready,
            "discrepancies": discrepancies,
        },
    )
    emit(payload)
    return 0 if complete else 1


def worktree_name(goal_id, task_id):
    value = "%s--%s" % (goal_id, task_id)
    if not re.fullmatch(r"[A-Za-z0-9._-]+", value) or len(value) > 180:
        raise SchemaFailure("unsafe deterministic worktree name")
    return value


def marker_for(path):
    marker = path / WORKTREE_OWNER
    if marker.is_symlink() or not marker.exists():
        raise EnvironmentFailure("worktree is missing its ownership marker", {"path": relpath(path)})
    return read_json_path(marker, "worktree ownership marker")


def create_one_worktree(context, git, task):
    task_id = task["task_id"]
    if task_id == "SR-HARNESS-T01":
        return {"task_id": task_id, "status": "SKIPPED", "reason": "wave-0-main-worktree-exception"}
    WORKTREES.mkdir(parents=True, exist_ok=True, mode=0o700)
    path = WORKTREES / worktree_name(context["goal_id"], task_id)
    if path.exists() or path.is_symlink():
        if path.is_symlink():
            raise EnvironmentFailure("worktree path is a symlink", {"path": relpath(path)})
        marker = marker_for(path)
        expected = {
            "schema_version": 1,
            "goal_id": context["goal_id"],
            "task_id": task_id,
            "baseline_commit": git["baseline_commit"],
        }
        for key, value in expected.items():
            if marker.get(key) != value:
                raise EnvironmentFailure("worktree ownership collision", {"path": relpath(path), "field": key})
        return {"task_id": task_id, "status": "REUSED", "path": relpath(path)}
    result = git_run(ROOT, ["worktree", "add", "--detach", str(path), git["head"]])
    if result.returncode != 0:
        raise EnvironmentFailure(
            "unable to create worktree",
            {"task_id": task_id, "output": redact_text(result.stderr or result.stdout, 1024)[0]},
        )
    marker = {
        "schema_version": 1,
        "owner": "shaperoom-harness",
        "goal_id": context["goal_id"],
        "task_id": task_id,
        "baseline_commit": git["baseline_commit"],
        "path": relpath(path),
        "created_at": utc_now(),
    }
    write_atomic(path / WORKTREE_OWNER, json_line(marker) + "\n")
    return {"task_id": task_id, "status": "CREATED", "path": relpath(path)}


def command_create_worktrees(goal_id, task_id):
    context, git, _ = preflight_data(goal_id)
    if task_id:
        task = context["tasks"].get(task_id)
        if task is None:
            raise UsageFailure("unknown task: %s" % task_id)
        selected = [task]
    else:
        selected = eligible_tasks(context)
        if not selected:
            selected = [context["tasks"]["SR-HARNESS-T01"]] if "SR-HARNESS-T01" in context["tasks"] else []
    with HarnessLock():
        results = [create_one_worktree(context, git, task) for task in selected]
    emit(task_result_payload("create-worktrees", context, git, "PASS", {"worktrees": results}))
    return 0


def worktree_status(path):
    return [path_value for path_value in git_status_paths(path) if path_value != WORKTREE_OWNER]


def command_cleanup_worktrees(goal_id, task_id):
    context, git, _ = preflight_data(goal_id)
    if task_id and task_id not in context["tasks"]:
        raise UsageFailure("unknown task: %s" % task_id)
    if not WORKTREES.exists():
        emit(task_result_payload("cleanup-worktrees", context, git, "PASS", {"removed": []}))
        return 0
    if WORKTREES.is_symlink():
        raise EnvironmentFailure("worktree root is a symlink")
    candidates = []
    for path in sorted(WORKTREES.iterdir(), key=lambda item: item.name):
        if task_id and path.name != worktree_name(goal_id, task_id):
            continue
        if not path.is_dir() or path.is_symlink():
            raise EnvironmentFailure("unmanaged worktree entry", {"path": relpath(path)})
        marker = marker_for(path)
        if marker.get("schema_version") != 1 or marker.get("owner") != "shaperoom-harness":
            raise EnvironmentFailure("unmanaged worktree marker", {"path": relpath(path)})
        if marker.get("goal_id") != goal_id or not isinstance(marker.get("task_id"), str):
            raise EnvironmentFailure("worktree marker scope mismatch", {"path": relpath(path)})
        if task_id and marker.get("task_id") != task_id:
            continue
        dirty = worktree_status(path)
        if dirty:
            raise EnvironmentFailure("refusing to clean dirty managed worktree", {"path": relpath(path), "dirty": dirty})
        candidates.append(path)
    removed = []
    with HarnessLock():
        for path in candidates:
            result = git_run(ROOT, ["worktree", "remove", "--force", str(path)])
            if result.returncode != 0:
                raise EnvironmentFailure(
                    "unable to remove managed worktree",
                    {"path": relpath(path), "output": redact_text(result.stderr or result.stdout, 1024)[0]},
                )
            if path.exists():
                raise EnvironmentFailure("worktree removal was incomplete", {"path": relpath(path)})
            removed.append(relpath(path))
    emit(task_result_payload("cleanup-worktrees", context, git, "PASS", {"removed": removed}))
    return 0


def command_run_next(goal_id, task_id):
    context, git, _ = preflight_data(goal_id)
    if task_id and task_id not in context["tasks"]:
        raise UsageFailure("unknown task: %s" % task_id)
    selected = eligible_tasks(context, task_id)
    if not selected:
        emit(
            task_result_payload(
                "run-next",
                context,
                git,
                "NO_READY_TASK",
                {"selected_task": task_id, "ready_tasks": []},
            )
        )
        return 1
    task = sorted(selected, key=lambda item: item["task_id"])[0]
    with HarnessLock():
        worktree = create_one_worktree(context, git, task)
    cwd = ROOT if worktree.get("status") == "SKIPPED" else ROOT / pathlib.PurePosixPath(worktree["path"])
    managed = worktree.get("status") != "SKIPPED"
    before = prepare_task_execution(cwd, managed)
    result = run_shell(task["command"], cwd, task["task_id"])
    append_observation(task["task_id"], task["command"], result["exit_code"], cwd, result["stdout"], result["stderr"], result["timed_out"])
    task_change_check(before, cwd, task)
    payload = task_result_payload(
        "run-next",
        context,
        git,
        "PASS" if result["exit_code"] == 0 and task["status"] == "PASS" else "INCOMPLETE",
        {"selected_task": task["task_id"], "execution": result, "worktree": worktree},
    )
    emit(payload)
    return 0 if payload["result"] == "PASS" else 1


def command_run_goal(goal_id):
    context, git, _ = preflight_data(goal_id)
    attempts = []
    max_attempts = max(1, len(context["tasks"]))
    for _ in range(max_attempts):
        selected = eligible_tasks(context)
        if not selected:
            break
        task = sorted(selected, key=lambda item: item["task_id"])[0]
        with HarnessLock():
            worktree = create_one_worktree(context, git, task)
        cwd = ROOT if worktree.get("status") == "SKIPPED" else ROOT / pathlib.PurePosixPath(worktree["path"])
        managed = worktree.get("status") != "SKIPPED"
        before = prepare_task_execution(cwd, managed)
        result = run_shell(task["command"], cwd, task["task_id"])
        append_observation(task["task_id"], task["command"], result["exit_code"], cwd, result["stdout"], result["stderr"], result["timed_out"])
        task_change_check(before, cwd, task)
        attempts.append({"task_id": task["task_id"], "exit_code": result["exit_code"], "worktree": worktree})
        if result["exit_code"] != 0:
            emit(task_result_payload("run-goal", context, git, "FAIL", {"attempts": attempts}))
            return 1
        if task["status"] != "PASS":
            # Task contracts are immutable worker inputs.  Without a ROOT
            # status transition or a reviewed proof state, do not execute the
            # same READY task repeatedly in one goal run.
            break
    pending = sorted(task_id for task_id, task in context["tasks"].items() if task["status"] != "PASS")
    if pending:
        emit(task_result_payload("run-goal", context, git, "INCOMPLETE", {"attempts": attempts, "pending_tasks": pending}))
        return 1
    emit(task_result_payload("run-goal", context, git, "PASS", {"attempts": attempts}))
    return 0


def command_verify_all(goal_id):
    context, git, _ = preflight_data(goal_id)
    pending = sorted(task_id for task_id, task in context["tasks"].items() if task["status"] != "PASS")
    checks = [
        {"task_id": task_id, "status": task["status"], "result": "PASS" if task["status"] == "PASS" else "PENDING"}
        for task_id, task in sorted(context["tasks"].items())
    ]
    if pending:
        emit(task_result_payload("verify-all", context, git, "INCOMPLETE", {"pending_tasks": pending, "checks": checks}))
        return 1
    if context["goal"].get("status") not in context["completion"]["allowed_final_states"]:
        emit(task_result_payload("verify-all", context, git, "INCOMPLETE", {"pending_tasks": [], "checks": checks, "goal_status": context["goal"].get("status")}))
        return 1
    emit(task_result_payload("verify-all", context, git, "PASS", {"pending_tasks": [], "checks": checks}))
    return 0


def load_attestation(task, git):
    path = safe_path(task["proof_path"] + "/model-attestation-implementation.json", "implementation attestation", must_exist=True)
    value = read_json_path(path, "implementation attestation")
    expected = {
        "agent_name": "HARNESS_WORKER",
        "task_id": "SR-HARNESS-T01",
        "requested_model": "gpt-5.6-luna",
        "resolved_model": "gpt-5.6-luna",
        "requested_reasoning": "max",
        "resolved_reasoning": "max",
        "plan_mode": "implementation-after-approved-plan",
        "execution_route": "codex-exec",
        "sandbox_mode": "workspace-write",
        "baseline_commit": git["baseline_commit"],
        "current_head": git["head"],
        "worktree": str(ROOT),
    }
    for key, expected_value in expected.items():
        if value.get(key) != expected_value:
            raise TaskFailure("implementation model attestation mismatch", {"field": key})
    return value


def command_collect_proof(goal_id, task_id):
    context, git, _ = preflight_data(goal_id)
    task = context["tasks"].get(task_id)
    if task is None:
        raise UsageFailure("unknown task: %s" % task_id)
    proof_dir = safe_path(task["proof_path"], "task proof directory")
    verification_path = safe_path(task["proof_path"] + "/verification.json", "verification report", must_exist=True)
    verification = read_json_path(verification_path, "verification report")
    if verification.get("result") != "PASS":
        raise TaskFailure("proof collection requires passing verification", {"task_id": task_id})
    attestation = load_attestation(task, git)
    proof_path = safe_path(task["proof_path"] + "/proof.json", "collected proof")
    if proof_path.exists() and not proof_path.is_symlink():
        existing = read_json_path(proof_path, "collected proof")
        if existing.get("schema_version") != 1 or existing.get("task_id") != task_id or existing.get("result") != "PASS":
            raise TaskFailure("existing collected proof is incompatible", {"path": relpath(proof_path)})
        emit(task_result_payload("collect-proof", context, git, "PASS", {"proof_path": relpath(proof_path), "idempotent": True}))
        return 0
    with HarnessLock():
        # Re-check after acquiring the lock so repeated collectors remain safe.
        if proof_path.exists() and not proof_path.is_symlink():
            existing = read_json_path(proof_path, "collected proof")
            if existing.get("schema_version") != 1 or existing.get("task_id") != task_id or existing.get("result") != "PASS":
                raise TaskFailure("existing collected proof is incompatible", {"path": relpath(proof_path)})
            emit(task_result_payload("collect-proof", context, git, "PASS", {"proof_path": relpath(proof_path), "idempotent": True}))
            return 0
        artifact_names = []
        if proof_dir.exists():
            for path in sorted(proof_dir.iterdir(), key=lambda item: item.name):
                if path.is_file() and path.name not in ("proof.json",):
                    artifact_names.append(relpath(path))
        redaction = verification.get("redaction", {})
        proof = {
            "schema_version": 1,
            "task_id": task_id,
            "parent_goal_id": task["parent_goal_id"],
            "baseline_commit": git["baseline_commit"],
            "git_revision": git["head"],
            "command": redact_text(task["command"], MAX_COMMAND)[0],
            "selected_scope": task["allowed_paths"],
            "checks": verification.get("checks", []),
            "result": "PASS",
            "artifact_references": sorted(artifact_names),
            "verification_reference": relpath(verification_path),
            "model_attestation_reference": relpath(proof_dir / "model-attestation-implementation.json"),
            "model_attestation": attestation,
            "redaction": {
                "bounded_output_chars": redaction.get("bounded_output_chars", MAX_OUTPUT),
                "redactions": redaction.get("redactions", 0),
                "truncation_observed": redaction.get("truncation_observed", False),
            },
            "collected_at": utc_now(),
        }
        write_atomic(proof_path, json_line(proof) + "\n")
    emit(task_result_payload("collect-proof", context, git, "PASS", {"proof_path": relpath(proof_path), "idempotent": False}))
    return 0


def validate_options(args):
    command = args.command
    task_commands = {
        "run-next",
        "verify-task",
        "create-worktrees",
        "cleanup-worktrees",
        "collect-proof",
        "source-manifest",
        "verify-control-manifest",
        "inspect-proof",
        "verify-master",
    }
    if args.task and command not in task_commands:
        raise UsageFailure("--task is not valid for %s" % command)
    if command == "verify-task" and not args.task:
        raise UsageFailure("verify-task requires --task")
    if command == "collect-proof" and not args.task:
        raise UsageFailure("collect-proof requires --task")
    if command == "collect-proof" and args.goal not in (None, DEFAULT_GOAL, REBUILD_GOAL):
        raise UsageFailure("collect-proof selects its goal from --task and does not accept --goal")


def parse_args(argv):
    parser = argparse.ArgumentParser(prog="Harness/shaperoom-harness")
    parser.add_argument(
        "command",
        choices=(
            "preflight",
            "reconcile",
            "run-next",
            "run-goal",
            "verify-task",
            "verify-all",
            "create-worktrees",
            "cleanup-worktrees",
            "collect-proof",
            "source-manifest",
            "verify-task-manifest",
            "verify-product-manifest",
            "verify-control-manifest",
            "inspect-proof",
            "verify-master",
        ),
    )
    parser.add_argument("--goal")
    parser.add_argument("--task")
    parser.add_argument("--scope")
    parser.add_argument("--snapshot")
    parser.add_argument("--output")
    parser.add_argument("--task-manifest")
    parser.add_argument("--product-manifest")
    parser.add_argument("--control-manifest")
    parser.add_argument("--expected-transition")
    parser.add_argument("--proof-dir")
    parser.add_argument("--read-only", action="store_true")
    args = parser.parse_args(argv)
    validate_options(args)
    return args


def main(argv):
    os.umask(0o077)
    command = argv[0] if argv else "harness"
    try:
        args = parse_args(argv)
        command = args.command
        rebuild_commands = {
            "source-manifest",
            "verify-task-manifest",
            "verify-product-manifest",
            "verify-control-manifest",
            "inspect-proof",
            "verify-master",
        }
        manifest_verifiers = {"verify-task-manifest", "verify-product-manifest", "verify-control-manifest"}
        if command in manifest_verifiers and args.goal is None:
            args.goal = REBUILD_GOAL
        if command in rebuild_commands and args.goal != REBUILD_GOAL:
            raise UsageFailure("rebuild manifest and inspection commands require --goal SR-REBUILD-003")
        if args.goal == REBUILD_GOAL:
            if command == "preflight":
                return command_rebuild_preflight(args.goal)
            if command == "reconcile":
                return command_rebuild_reconcile(args.goal)
            if command == "source-manifest":
                return command_source_manifest(args)
            if command == "verify-task-manifest":
                return command_verify_task_manifest(args)
            if command == "verify-product-manifest":
                return command_verify_product_manifest(args)
            if command == "verify-control-manifest":
                return command_verify_control_manifest(args)
            if command == "inspect-proof":
                return command_inspect_proof(args)
            if command == "verify-master":
                return command_verify_master(args)
            if command == "verify-task":
                if not args.task:
                    raise UsageFailure("verify-task requires --task")
                return command_rebuild_verify_task(args.goal, args.task)
            if command == "collect-proof":
                if not args.task:
                    raise UsageFailure("collect-proof requires --task")
                return command_rebuild_collect_proof(args.goal, args.task)
            raise UsageFailure("legacy task execution commands are not available for the rebuild goal")
        args.goal = args.goal or DEFAULT_GOAL
        capture_launch_root_head()
        if command == "preflight":
            return command_preflight(args.goal)
        if command == "reconcile":
            return command_reconcile(args.goal)
        if command == "run-next":
            return command_run_next(args.goal, args.task)
        if command == "run-goal":
            return command_run_goal(args.goal)
        if command == "verify-task":
            context, git, _ = preflight_data(args.goal)
            verification = verify_task(context, git, args.task)
            emit(task_result_payload("verify-task", context, git, "PASS", {"verification": relpath(ROOT / context["tasks"][args.task]["proof_path"] / "verification.json")}))
            return 0
        if command == "verify-all":
            return command_verify_all(args.goal)
        if command == "create-worktrees":
            return command_create_worktrees(args.goal, args.task)
        if command == "cleanup-worktrees":
            return command_cleanup_worktrees(args.goal, args.task)
        if command == "collect-proof":
            return command_collect_proof(DEFAULT_GOAL, args.task)
        raise UsageFailure("unsupported command")
    except HarnessFailure as failure:
        fail_output(command, failure)
        return failure.code
    except BrokenPipeError:
        return 3
    except KeyboardInterrupt:
        failure = EnvironmentFailure("interrupted")
        fail_output(command, failure)
        return failure.code
    except Exception as exc:
        failure = EnvironmentFailure("unexpected harness failure", {"cause": str(exc)})
        fail_output(command, failure)
        return failure.code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
PY
}
