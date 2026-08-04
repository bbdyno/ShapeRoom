#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$root"
command -v rg >/dev/null 2>&1 || exit 3
command -v python3 >/dev/null 2>&1 || exit 3

python3 - Tests/IntegrationTests/Fixtures/scenarios.v1.json Tests/IntegrationTests/Fixtures/import-first.v1.json Tests/UITests/Fixtures/demo-heart.v1.json <<'PY'
import json
import pathlib
import sys

required = {"free_standard_quota", "pro_precision_entitlement", "guest_route_pass", "received_follow_free", "privacy_mask", "route_validation", "corrupt_capsule", "offline_room", "duplicate_completion", "icloud_unavailable"}
required_imports = {"healthkit-no-first-launch-request", "healthkit-denied-or-revoked", "missing-route-and-multiple-picker", "duplicate-import", "matching-review", "malformed-gpx", "free-import-and-pro-expiry", "guide-only", "explicit-sanitized-share"}
scenario = json.loads(pathlib.Path(sys.argv[1]).read_text())
import_first = json.loads(pathlib.Path(sys.argv[2]).read_text())
demo = json.loads(pathlib.Path(sys.argv[3]).read_text())
if any(document.get("schemaVersion") != 1 for document in (scenario, import_first, demo)):
    raise SystemExit(2)
if {item.get("category") for item in scenario.get("scenarios", [])} != required:
    raise SystemExit(2)
if {item.get("id") for item in import_first.get("scenarios", [])} != required_imports:
    raise SystemExit(2)
text = "".join(pathlib.Path(path).read_text() for path in sys.argv[1:]).lower()
if any(word in text for word in ("latitude", "longitude", "credential", "password", "secret", "http", "recorded")):
    raise SystemExit(1)
PY

rg -q 'public struct RouteCapsule' Modules/Domain/Sources/Domain.swift
if rg -A10 'public struct RouteCapsule' Modules/Domain/Sources/Domain.swift | rg -q 'latitude|longitude|localPath'; then exit 1; fi
if rg -n 'Firebase|URLSession|https?://|API[_-]?KEY|CKContainer\.default' App Modules >/dev/null; then exit 1; fi
for identifier in tab.create demo.choose demo.start demo.finish result.title privacy.preview; do
    rg -F -q "accessibilityIdentifier(\"$identifier\")" App Modules || exit 1
done
for identifier in account.gate account.apple.signin create.map create.location-source run.guide.map room.canvas-recap room.reaction pricing.purchase; do
    rg -F -q "accessibilityIdentifier(\"$identifier\")" App Modules || exit 1
done
rg -F -q 'accessibilityIdentifier("tab.dock.\(item.id)")' Modules/DesignSystem/Sources/Components/SRProductChrome.swift
rg -q 'demo\.candidate' Modules/FeatureCreate/Sources/FeatureCreate.swift
for identifier in run.tracking-method run.method.continue run.sanitized-confirmation run.room-submit run.reveal-result; do
    rg -F -q "accessibilityIdentifier(\"$identifier\")" App Modules || exit 1
done
for identifier in tab.create tab.run tab.rooms tab.me; do
    rg -F -q "accessibilityIdentifier(\"$identifier\")" App Modules || exit 1
done
[ ! -d Modules/FeatureOnboarding ] || exit 1
if rg -n 'PaywallView' Modules/FeatureRun Modules/FeatureRooms >/dev/null; then exit 1; fi
if rg -n 'HKHealthStore|HealthKitReadOnlyWorkoutImporter|requestAuthorization\(toShare' App Modules/FeatureCreate >/dev/null; then exit 1; fi
rg -q 'case invitationOnly' Modules/RoomData/Sources/RoomData.swift
rg -F -q '(1...12)' Modules/RoomData/Sources/RoomData.swift
if rg -n 'public (struct|class|enum|protocol).*\b(PublicDiscovery|Follower|Ranking|Leaderboard|Chat|DirectMessage|LiveLocation)\b' Modules/RoomData/Sources Modules/CloudData/Sources Modules/FeatureRooms/Sources >/dev/null; then exit 1; fi
if rg -n 'public (let|var).*\b(LocalRoutePath|CKRecord)\b|recorded(Sample|GPS)' Modules/RoomData/Sources Modules/ShareKit/Sources >/dev/null; then exit 1; fi
python3 - <<'PY'
import pathlib
import re

root = pathlib.Path(".")
for source in (root / "Modules" / "WorkoutImportKit" / "Sources").glob("*.swift"):
    text = source.read_text()
    forbidden = (r"\bHKWorkoutSession\b", r"\bHKLiveWorkoutBuilder\b", r"\bHKWorkoutBuilder\b", r"startWorkoutSession", r"requestAuthorizationToShare", r"toShare\s*:\s*\[(?!\s*\])", r"\.saveWorkout\s*\(", r"\.deleteWorkout\s*\(")
    if any(re.search(pattern, text) for pattern in forbidden):
        raise SystemExit(f"forbidden HealthKit write/session API in {source}")

for directory in ("Modules/CloudData/Sources", "Modules/RoomData/Sources", "Modules/ShareKit/Sources"):
    for source in (root / directory).glob("*.swift"):
        text = source.read_text()
        if re.search(r"\b(latitude|longitude|CLLocation|LocalRoutePath|HKWorkoutRoute)\b", text):
            raise SystemExit(f"raw HealthKit or absolute-coordinate CloudKit boundary value in {source}")

published = (root / "Modules/PublishedResultKit/Sources/PublishedResultKit.swift").read_text()
payload = published.split("public struct PublishedShapeResult", 1)[1].split("/// Non-Codable", 1)[0]
if re.search(r"\b(latitude|longitude|CLLocation|LocalRoutePath|HKWorkoutRoute)\b", payload):
    raise SystemExit("raw coordinate value in serializable published-result payload")
PY
rg -q 'Workout import-first override' Documentation/Contracts/ProductBaseline.v0.4.md
rg -q 'HealthKit access is read-only' Documentation/Contracts/ProductBaseline.v0.4.md
rg -q 'HealthKit identifiers' Documentation/Contracts/ProductBaseline.v0.4.md
rg -q 'enter CloudKit' Documentation/Contracts/ProductBaseline.v0.4.md
rg -q 'signed-out production launch' Documentation/Contracts/ProductBaseline.v0.4.md
rg -q 'custom four-destination dock' Documentation/Design/NavigationAndScreens.v0.2.md
rg -q '4 Standard personal projects' Documentation/Product/Monetization.v0.2.md
rg -q 'One lifetime Precision Preview' Documentation/Product/Monetization.v0.2.md
rg -q '60 Standard and 30 Precision' Documentation/Product/Monetization.v0.2.md
rg -q 'KRW 6,900/month' Documentation/Product/Monetization.v0.2.md
rg -q 'KRW 39,000/year' Documentation/Product/Monetization.v0.2.md
rg -q 'KRW 29,000 for the first year' Documentation/Product/Monetization.v0.2.md
rg -q 'Guest Pass' Documentation/Product/Monetization.v0.2.md
rg -q 'before following a received route' Documentation/Design/StateAccessibilityMotion.v0.1.md
rg -q 'before joining or participating in a base room challenge' Documentation/Design/StateAccessibilityMotion.v0.1.md
printf '%s\n' 'contract-scan: PASS'
