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


def validate_task(value, filename, goal_id):
    if set(value) != TASK_FIELDS:
        raise SchemaFailure(
            "task has incompatible fields: %s" % filename,
            {"expected": sorted(TASK_FIELDS), "actual": sorted(value)},
        )
    if value.get("schema_version") != 1:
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
    for path in sorted(TASKS.iterdir(), key=lambda item: item.name):
        if path.suffix != ".json":
            continue
        if path.is_symlink():
            raise SchemaFailure("task contract must not be a symlink: %s" % path.name)
        value = validate_task(read_json_path(path, "task contract"), path.name, goal_id)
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
    task_commands = {"run-next", "verify-task", "create-worktrees", "cleanup-worktrees", "collect-proof"}
    if args.task and command not in task_commands:
        raise UsageFailure("--task is not valid for %s" % command)
    if command == "verify-task" and not args.task:
        raise UsageFailure("verify-task requires --task")
    if command == "collect-proof" and not args.task:
        raise UsageFailure("collect-proof requires --task")
    if command == "collect-proof" and args.goal != DEFAULT_GOAL:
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
        ),
    )
    parser.add_argument("--goal", default=DEFAULT_GOAL)
    parser.add_argument("--task")
    args = parser.parse_args(argv)
    validate_options(args)
    return args


def main(argv):
    os.umask(0o077)
    command = argv[0] if argv else "harness"
    try:
        capture_launch_root_head()
        args = parse_args(argv)
        command = args.command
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
