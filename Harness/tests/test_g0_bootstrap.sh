#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$repo_root"

fail() { printf '%s\n' "G0 bootstrap: $*" >&2; exit 1; }
missing() { printf '%s\n' "G0 bootstrap: $*" >&2; exit 3; }

command -v tuist >/dev/null 2>&1 || missing "tuist is unavailable"
command -v xcodebuild >/dev/null 2>&1 || missing "xcodebuild is unavailable"
command -v xcrun >/dev/null 2>&1 || missing "xcrun is unavailable"
command -v rg >/dev/null 2>&1 || missing "rg is unavailable"

required_modules="Domain AppCore DesignSystem ShapeIntelligence RouteCore WorkoutTracking PrivacyKit ShareKit RoomData CloudData PurchaseKit AfterpaceBridge FeatureOnboarding FeatureCreate FeatureRun FeatureRooms FeatureResult FeaturePaywall FeatureProfile"
module_count=0
for module in $required_modules; do
    [ -f "Modules/$module/Sources/$module.swift" ] || fail "missing $module source"
    [ -f "Modules/$module/Tests/${module}Tests.swift" ] || fail "missing $module test"
    module_count=$((module_count + 1))
done
[ "$module_count" -eq 19 ] || fail "expected 19 modules"
[ "$(find Modules -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')" -eq 19 ] || fail "module directory count drift"
[ "$(find Modules -path '*/Tests/*Tests.swift' -type f | wc -l | tr -d ' ')" -eq 19 ] || fail "test target source count drift"
rg -q 'name: "ShapeRoom"' Project.swift || fail "missing application target"
rg -q 'deploymentTargets: \.iOS\("18\.0"\)' Project.swift || fail "missing iOS 18 target"
rg -q 'testAction: \.targets' Project.swift || fail "missing shared test action"
rg -q 'public struct RouteCapsule' Modules/Domain/Sources/Domain.swift || fail "missing capsule"
rg -q 'public struct GeographicPoint' Modules/Domain/Sources/Domain.swift || fail "missing local geography type"
! rg -n '(Firebase|http://|https://|API[_-]?KEY\s*=|BEGIN (RSA|PRIVATE) KEY)' --glob '*.swift' --glob '*.json' --glob '*.xcconfig' App Modules Config Project.swift >/dev/null || fail "forbidden integration marker"
! rg -A8 'public struct RouteCapsule' Modules/Domain/Sources/Domain.swift | rg -q 'latitude|longitude|localPath' || fail "capsule contains local geography"

tuist generate --no-open
xcrun simctl list devices available --json >/dev/null
simulator_line=$(xcrun simctl list devices available | awk '/iPhone/ && /\([0-9A-F-]+\)/ { print; exit }')
[ -n "$simulator_line" ] || simulator_line=$(xcrun simctl list devices available | awk '/\([0-9A-F-]+\)/ { print; exit }')
[ -n "$simulator_line" ] || missing "no available iOS simulator"
simulator_udid=$(printf '%s\n' "$simulator_line" | sed -E 's/.*\(([0-9A-F-]+)\).*/\1/')
case "$simulator_udid" in
    *-*-*-*-*) ;;
    *) missing "could not resolve simulator UDID" ;;
esac
printf 'Resolved simulator: %s\n' "$simulator_line"

xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$simulator_udid" build-for-testing
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$simulator_udid" test-without-building
git diff --check
printf '%s\n' "G0 bootstrap: PASS"

