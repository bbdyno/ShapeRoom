#!/bin/sh
set -eu

usage() { echo "usage: $0 --task-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/T1-owned.json" >&2; exit 2; }
[ "$#" -eq 2 ] && [ "$1" = "--task-manifest" ] || usage
manifest="$2"
case "$manifest" in
  .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/T1-owned.json) ;;
  *) echo '{"result":"INVALID_ARGUMENT","reason":"unbound_task_manifest"}' >&2; exit 2 ;;
esac

root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
[ -f "$manifest" ] || { echo '{"result":"FAIL","reason":"missing_task_manifest"}' >&2; exit 1; }
Harness/shaperoom-harness verify-task-manifest --goal SR-REBUILD-003 --task-manifest "$manifest" --read-only >/dev/null

python3 - "$manifest" <<'PY'
import json, re, sys
from pathlib import Path

root = Path.cwd()
manifest = sys.argv[1]
def fail(reason):
    print(json.dumps({"schema_version": 1, "result": "FAIL", "reason": reason}, sort_keys=True), file=sys.stderr)
    raise SystemExit(1)
def read(path):
    try:
        return (root / path).read_text(encoding="utf-8")
    except OSError:
        fail("missing_or_unreadable:" + path)

contract = json.loads(read(".notdone/contracts/SR-REBUILD-003.completion.json"))
required = contract.get("required")
if not isinstance(required, list) or len(required) != len(set(required)):
    fail("invalid_completion_contract")
coverage = read("Documentation/Verification/MasterCompletion.v1.md")
found = re.findall(r"^\|\s*`([^`]+)`\s*\|", coverage, flags=re.M)
if len(found) != len(set(found)) or set(found) != set(required):
    fail("completion_coverage_not_one_to_one")

for path in [
    "Tests/IntegrationTests/ShapeRoomIntegrationTests.swift",
    "Tests/UITests/ShapeRoomUITests.swift",
    "App/RootView.swift", "Modules/FeatureCreate/Sources/FeatureCreate.swift",
    "Project.swift", "App/Resources/Assets.xcassets", "App/Resources/Fonts",
]:
    if not (root / path).exists(): fail("missing_required_path:" + path)

integration = read("Tests/IntegrationTests/ShapeRoomIntegrationTests.swift")
ui = read("Tests/UITests/ShapeRoomUITests.swift")
create = read("Modules/FeatureCreate/Sources/FeatureCreate.swift")
root_view = read("App/RootView.swift")
project = read("Project.swift")
if integration.count("func test") < 5 or ui.count("func test") < 4:
    fail("insufficient_current_test_coverage")
for marker in ["tab.create", "tab.rooms", "tab.results", "tab.me", "onboarding.local", "run.fullscreen"]:
    if marker not in ui: fail("ui_identifier_not_asserted:" + marker)
if create.find("projects.persist") < 0 or create.find("quota.consumeAfterSuccessfulPersistence") < 0 or create.find("projects.persist") > create.find("quota.consumeAfterSuccessfulPersistence"):
    fail("persistence_before_quota_not_proven")
for marker in ["tab.create", "tab.rooms", "tab.results", "tab.me"]:
    if marker not in read("Modules/AppCore/Sources/AppCore.swift"): fail("tab_not_exposed:" + marker)
for marker in ["ShapeRoomIntegrationTests", "ShapeRoomUITests", "UIAppFonts"]:
    if marker not in project: fail("test_or_font_configuration_missing:" + marker)
stale = ["account.demo.signin", "SRDemoAccount", "tab.dock.", "create.offline-demo", "run.sanitized-confirmation"]
for path in [
    "Tests/IntegrationTests/ShapeRoomIntegrationTests.swift",
    "Tests/IntegrationTests/Fixtures/scenarios.v1.json",
    "Tests/IntegrationTests/Fixtures/import-first.v1.json",
    "Tests/UITests/ShapeRoomUITests.swift",
    "Tests/UITests/Fixtures/demo-heart.v1.json",
]:
    text = read(path)
    for marker in stale:
        if marker in text: fail("stale_fixture_or_test_marker:" + marker)
imagesets = list((root / "App/Resources/Assets.xcassets").glob("*.imageset"))
fonts = list((root / "App/Resources/Fonts").glob("*.ttf"))
if len(imagesets) < 36 or len(fonts) < 3: fail("custom_resource_inventory_too_small")

print(json.dumps({
    "schema_version": 1, "result": "PASS", "task_manifest": manifest,
    "completion_requirement_count": len(required), "coverage_count": len(found),
    "integration_test_count": integration.count("func test"), "ui_test_count": ui.count("func test"),
    "asset_imageset_count": len(imagesets), "font_count": len(fonts),
    "verification_scope": "STATIC_AND_FOCUSED_COMPILE_EVIDENCE_ONLY",
    "runtime": "NOT_RUN_BY_DIRECTION"
}, sort_keys=True))
PY
