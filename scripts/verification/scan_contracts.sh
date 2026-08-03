#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$root"
command -v rg >/dev/null 2>&1 || exit 3
command -v python3 >/dev/null 2>&1 || exit 3

python3 - Tests/IntegrationTests/Fixtures/scenarios.v1.json Tests/UITests/Fixtures/demo-heart.v1.json <<'PY'
import json
import pathlib
import sys

required = {"free_standard_quota", "pro_precision_entitlement", "guest_route_pass", "received_follow_free", "privacy_mask", "route_validation", "corrupt_capsule", "offline_room", "duplicate_completion", "icloud_unavailable"}
scenario = json.loads(pathlib.Path(sys.argv[1]).read_text())
demo = json.loads(pathlib.Path(sys.argv[2]).read_text())
if scenario.get("schemaVersion") != 1 or demo.get("schemaVersion") != 1:
    raise SystemExit(2)
if {item.get("category") for item in scenario.get("scenarios", [])} != required:
    raise SystemExit(2)
text = (pathlib.Path(sys.argv[1]).read_text() + pathlib.Path(sys.argv[2]).read_text()).lower()
if any(word in text for word in ("latitude", "longitude", "credential", "password", "secret", "http", "recorded")):
    raise SystemExit(1)
PY

rg -q 'public struct RouteCapsule' Modules/Domain/Sources/Domain.swift
! rg -A10 'public struct RouteCapsule' Modules/Domain/Sources/Domain.swift | rg -q 'latitude|longitude|localPath'
! rg -n 'Firebase|URLSession|https?://|API[_-]?KEY|CKContainer\.default' App Modules
for identifier in tab.create demo.choose demo.candidate demo.start demo.finish result.title privacy.preview; do
    rg -F -q "accessibilityIdentifier(\"$identifier\")" App Modules || exit 1
done
for identifier in tab.create tab.run tab.rooms tab.me; do
    rg -F -q "accessibilityIdentifier(\"$identifier\")" App Modules || exit 1
done
! rg -n 'PaywallView' Modules/FeatureOnboarding Modules/FeatureRun Modules/FeatureRooms >/dev/null
rg -q 'case invitationOnly' Modules/RoomData/Sources/RoomData.swift
rg -F -q '(1...12)' Modules/RoomData/Sources/RoomData.swift
! rg -n 'publicDiscovery|follower|ranking|leaderboard|chat|\bDM\b|liveLocation' Modules/RoomData Modules/CloudData Modules/FeatureRooms
! rg -n 'LocalRoutePath|CKRecord|recorded.*GPS|recordedSample' Modules/RoomData Modules/CloudData Modules/ShareKit
rg -q '4 Standard personal RouteProjects' Documentation/Contracts/ProductBaseline.v0.2.md
rg -q 'One lifetime Precision trial' Documentation/Contracts/ProductBaseline.v0.2.md
rg -q 'Guest Route Pass' Documentation/Contracts/ProductBaseline.v0.2.md
rg -q 'Unlimited Follow' Documentation/Contracts/ProductBaseline.v0.2.md
rg -q 'before following a received route' Documentation/Design/StateAccessibilityMotion.v0.1.md
rg -q 'before joining or participating in a base room challenge' Documentation/Design/StateAccessibilityMotion.v0.1.md
printf '%s\n' 'contract-scan: PASS'
