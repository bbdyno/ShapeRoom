#!/bin/sh
set -eu

usage() { echo "usage: $0 --product-manifest <S1-product.json> --control-manifest <C1-control.json> --proof-dir <task-proof-dir>" >&2; exit 2; }
[ "$#" -eq 6 ] || usage
product= control= proof=
while [ "$#" -gt 0 ]; do
  case "$1" in
    --product-manifest) product="$2" ;;
    --control-manifest) control="$2" ;;
    --proof-dir) proof="$2" ;;
    *) usage ;;
  esac
  shift 2
done
[ "$proof" = ".notdone/proofs/SR-RB-TEST-AUTOMATION-T01" ] || usage
[ -f "$product" ] && [ -f "$control" ] && [ -d "$proof" ] || { echo '{"result":"INCOMPLETE_OR_FAILED","reason":"missing_input"}'; exit 1; }
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
Harness/shaperoom-harness verify-task-manifest --goal SR-REBUILD-003 --task-manifest "$proof/T1-owned.json" --read-only >/dev/null
Harness/shaperoom-harness verify-product-manifest --goal SR-REBUILD-003 --product-manifest "$product" --read-only >/dev/null
Harness/shaperoom-harness inspect-proof --goal SR-REBUILD-003 --task SR-RB-TEST-AUTOMATION-T01 --task-manifest "$proof/T1-owned.json" --read-only >/dev/null
Harness/shaperoom-harness verify-master --goal SR-REBUILD-003 --task SR-RB-TEST-AUTOMATION-T01 --product-manifest "$product" --control-manifest "$control" --read-only >/dev/null
printf '%s\n' '{"schema_version":1,"result":"PASS","mode":"READ_ONLY","writes":false}'
