#!/bin/sh
set -eu

artifacts=.notdone/proofs/SR-TEST-AUTOMATION-T01/artifacts
if [ "${1:-}" = "--artifacts" ]; then artifacts=${2:-}; shift 2; fi
[ "$#" -eq 0 ] || exit 2
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$root"
scripts/verification/scan_contracts.sh
tuist generate --no-open
destination=$(scripts/verification/select_simulator.sh) || exit $?
udid=$(printf '%s\n' "$destination" | sed -E 's/.*udid=([^ ]+).*/\1/')
temporary=$(mktemp -d /private/tmp/shaperoom-local-mvp.XXXXXX) || exit 4
cleanup() { rm -rf "$temporary"; }
trap cleanup EXIT HUP INT TERM
result_bundle="$temporary/all-tests.xcresult"
xcrun simctl boot "$udid" >/dev/null 2>&1 || true
xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || exit 3
xcrun simctl uninstall "$udid" io.shaperoom.app >/dev/null 2>&1 || true
xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" build-for-testing
xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" test-without-building -resultBundlePath "$result_bundle"
scripts/verification/run_demo_smoke.sh --udid "$udid" --artifacts "$artifacts" --result-bundle "$result_bundle"
printf '%s\n' 'local-mvp-verification: PASS'
