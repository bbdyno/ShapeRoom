#!/bin/sh
set -eu

artifacts=.notdone/proofs/SR-TEST-AUTOMATION-T01/artifacts
if [ "${1:-}" = "--artifacts" ]; then artifacts=${2:-}; shift 2; fi
[ "$#" -eq 0 ] || exit 2
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$root"
scripts/verification/scan_contracts.sh
scripts/verification/run_tuist.sh generate --no-open
destination=$(scripts/verification/select_simulator.sh) || exit $?
udid=$(printf '%s\n' "$destination" | sed -E 's/.*udid=([^ ]+).*/\1/')
temporary=$(mktemp -d /private/tmp/shaperoom-local-mvp.XXXXXX) || exit 4
cleanup() { rm -rf "$temporary"; }
trap cleanup EXIT HUP INT TERM
core_bundle="$temporary/core-tests.xcresult"
account_bundle="$temporary/account-ui.xcresult"
demo_bundle="$temporary/demo-ui.xcresult"
rooms_bundle="$temporary/rooms-ui.xcresult"
pricing_bundle="$temporary/pricing-ui.xcresult"
xcrun simctl boot "$udid" >/dev/null 2>&1 || true
xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || exit 3
xcrun simctl uninstall "$udid" io.shaperoom.app >/dev/null 2>&1 || true
xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" build-for-testing
xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" -skip-testing:ShapeRoomUITests test-without-building -resultBundlePath "$core_bundle"
xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" -parallel-testing-enabled NO -only-testing:ShapeRoomUITests/ShapeRoomUITests/testSignedOutLaunchShowsAccountGateWithoutLocationPromptOrMainApp test-without-building -resultBundlePath "$account_bundle"
xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" -parallel-testing-enabled NO -only-testing:ShapeRoomUITests/ShapeRoomUITests/testOfflineDemoTraversesCreateCandidateRouteRunAndResult test-without-building -resultBundlePath "$demo_bundle"
xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" -parallel-testing-enabled NO -only-testing:ShapeRoomUITests/ShapeRoomUITests/testSeededRoomsExposeMissionCanvasLogsAndRoomActions test-without-building -resultBundlePath "$rooms_bundle"
xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" -parallel-testing-enabled NO -only-testing:ShapeRoomUITests/ShapeRoomUITests/testProPolicyUsesCustomFullScreenPlanAndStoreKitOffers test-without-building -resultBundlePath "$pricing_bundle"
scripts/verification/run_demo_smoke.sh --udid "$udid" --artifacts "$artifacts" --result-bundle "$demo_bundle"
mkdir -p "$artifacts"
xcrun xcresulttool get test-results summary --path "$core_bundle" > "$artifacts/test-summary-core.json"
xcrun xcresulttool get test-results summary --path "$account_bundle" > "$artifacts/test-summary-ui-account.json"
xcrun xcresulttool get test-results summary --path "$demo_bundle" > "$artifacts/test-summary-ui-demo.json"
xcrun xcresulttool get test-results summary --path "$rooms_bundle" > "$artifacts/test-summary-ui-rooms.json"
xcrun xcresulttool get test-results summary --path "$pricing_bundle" > "$artifacts/test-summary-ui-pricing.json"
printf '%s\n' 'local-mvp-verification: PASS'
