#!/bin/sh
set -eu

udid=
artifacts=
result_bundle=
while [ "$#" -gt 0 ]; do
    case "$1" in
        --udid) udid=${2:-}; shift 2 ;;
        --artifacts) artifacts=${2:-}; shift 2 ;;
        --result-bundle) result_bundle=${2:-}; shift 2 ;;
        *) exit 2 ;;
    esac
done
[ -n "$udid" ] && [ -n "$artifacts" ] || exit 2
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
mkdir -p "$artifacts" || exit 4
temporary=$(mktemp -d /private/tmp/shaperoom-demo-smoke.XXXXXX) || exit 4
cleanup() { rm -rf "$temporary"; }
trap cleanup EXIT HUP INT TERM
attachment_export="$temporary/attachments"
if [ -z "$result_bundle" ]; then
    result_bundle="$temporary/demo-ui.xcresult"
    xcrun simctl boot "$udid" >/dev/null 2>&1 || true
    xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || exit 3
    xcrun simctl uninstall "$udid" io.shaperoom.app >/dev/null 2>&1 || true
    cd "$root"
    set +e
    xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$udid" -only-testing:ShapeRoomUITests test -resultBundlePath "$result_bundle"
    test_exit=$?
    set -e
    [ "$test_exit" -eq 0 ] || exit "$test_exit"
fi
[ -d "$result_bundle" ] || exit 4
summary=$(xcrun xcresulttool get test-results summary --path "$result_bundle") || exit 4
python3 - "$summary" <<'PY'
import json
import sys
summary = json.loads(sys.argv[1])
if summary.get("result") != "Passed" or summary.get("failedTests") != 0 or summary.get("passedTests", 0) < 1:
    raise SystemExit(1)
PY
xcrun xcresulttool export attachments --path "$result_bundle" --output-path "$attachment_export" >/dev/null || exit 4
selected=$(python3 - "$attachment_export/manifest.json" <<'PY'
import json
import pathlib
import sys
manifest = json.loads(pathlib.Path(sys.argv[1]).read_text())
expected = "ShapeRoomUITests/testOfflineDemoTraversesCreateCandidateRouteRunAndResult()"
for group in manifest:
    if group.get("testIdentifier") != expected:
        continue
    for item in group.get("attachments", []):
        if item.get("suggestedHumanReadableName", "").startswith("demo-result"):
            print(item["exportedFileName"] + "|" + item["suggestedHumanReadableName"])
            raise SystemExit(0)
raise SystemExit(1)
PY
) || exit 4
exported_file=${selected%%|*}
suggested_name=${selected#*|}
[ "$exported_file" != "$suggested_name" ] || exit 4
[ -f "$attachment_export/$exported_file" ] || exit 4
python3 - "$attachment_export/$exported_file" <<'PY'
import pathlib
import sys
if pathlib.Path(sys.argv[1]).read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
    raise SystemExit(1)
PY
cp "$attachment_export/$exported_file" "$artifacts/demo-result.png" || exit 4
sha=$(shasum -a 256 "$artifacts/demo-result.png" | awk '{print $1}')
python3 - "$artifacts/demo-result.json" "$udid" "$sha" "$exported_file" "$suggested_name" <<'PY'
import json
import pathlib
import sys
pathlib.Path(sys.argv[1]).write_text(json.dumps({"schemaVersion": 1, "fixture": "demo-heart-offline", "udid": sys.argv[2], "resultIdentifier": "result.title", "privacyIdentifier": "privacy.preview", "cleanInstall": True, "source": "xcresult-attachment", "testIdentifier": "ShapeRoomUITests/testOfflineDemoTraversesCreateCandidateRouteRunAndResult()", "exportedAttachment": sys.argv[4], "suggestedAttachment": sys.argv[5], "sha256": sys.argv[3]}, indent=2) + "\n")
PY
printf '%s\n' 'demo-smoke: PASS'
