#!/bin/sh

set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd -P)
cd "$ROOT"

MODE=${1:-full}
case "$MODE" in
    full|--contracts-only) ;;
    *)
        printf 'usage: %s [--contracts-only]\n' "$0" >&2
        exit 2
        ;;
esac

fail() {
    printf 'rebuild-contract-scan: FAIL: %s\n' "$*" >&2
    exit 1
}

require_file() {
    [ -f "$1" ] || fail "missing $1"
}

require_text() {
    pattern=$1
    shift
    rg -q --fixed-strings "$pattern" "$@" || fail "missing contract text: $pattern"
}

REQUEST_SHA=9a26a15ad9522dea80def6531e305ffd23d6831db247ddb3a6121b02c62bf824

for file in \
    .notdone/requests/SR-REBUILD-003.md \
    .notdone/goals/SR-REBUILD-003.json \
    .notdone/contracts/SR-REBUILD-003.completion.json \
    Documentation/Contracts/ProductBaseline.v0.5.md \
    Documentation/Contracts/DomainContract.v0.2.md \
    Documentation/Contracts/Ownership.v0.4.md \
    Documentation/Contracts/CloudDataContract.v0.1.md \
    Documentation/Contracts/RepositoryContracts.v0.1.md \
    Documentation/Contracts/RecordSizeBudgets.v0.1.md \
    Documentation/Product/Monetization.v0.3.md \
    Documentation/Product/RoomMechanics.v0.2.md \
    Documentation/Product/EntitlementQuotaLifecycle.v0.1.md \
    Documentation/Product/HealthImportFlow.v0.1.md \
    Documentation/Design/DesignBaseline.v0.1.md \
    Documentation/Design/NavigationAndScreens.v0.3.md
do
    require_file "$file"
done

if [ "$MODE" = "full" ]; then
    for file in \
    Documentation/ExecutionPlans/SR-REBUILD-003.md \
    Documentation/ExecutionPlans/SR-CLOUD-SOCIAL-T02.md \
    Documentation/ExecutionPlans/SR-DESIGN-SYSTEM-T02.md \
    Documentation/ExecutionPlans/SR-HARNESS-T02.md \
    Documentation/ExecutionPlans/SR-IOS-APP-T02.md \
    Documentation/ExecutionPlans/SR-PURCHASE-T02.md \
    Documentation/ExecutionPlans/SR-ROUTE-CORE-T02.md \
    Documentation/ExecutionPlans/SR-TEST-AUTOMATION-T02.md
do
    require_file "$file"
done
fi

require_text "$REQUEST_SHA" .notdone/requests/SR-REBUILD-003.md Documentation/Contracts/ProductBaseline.v0.5.md
require_text 'Status: `APPROVED_FOR_IMPLEMENTATION`' Documentation/Contracts/ProductBaseline.v0.5.md
require_text 'A first launch enters local onboarding, not an account gate or paywall.' Documentation/Contracts/ProductBaseline.v0.5.md
require_text 'The root navigation is exactly `Create`, `Rooms`, `Results`, and `Me`.' Documentation/Contracts/ProductBaseline.v0.5.md
require_text 'iCloud/CloudKit is required at room create/join/sync' .notdone/requests/SR-REBUILD-003.md
require_text 'Run is modal/full-screen product work, not a tab.' Documentation/Design/NavigationAndScreens.v0.3.md
require_text 'There is no independently deployed custom server.' Documentation/Contracts/ProductBaseline.v0.5.md
require_text 'It never creates `HKWorkoutSession`' Documentation/Contracts/ProductBaseline.v0.5.md
require_text 'The following are prohibited in both public' Documentation/Contracts/CloudDataContract.v0.1.md
require_text 'APIs and stored records: payload, Data, arbitrary JSON, Base64' Documentation/Contracts/CloudDataContract.v0.1.md
require_text '`gracePeriod` is the code/API name' Documentation/Product/EntitlementQuotaLifecycle.v0.1.md

jq -e --arg sha "$REQUEST_SHA" '
  .goal_id == "SR-REBUILD-003"
  and .status == "IN_PROGRESS"
  and .source_sha256 == $sha
  and .model_policy.orchestration_product_design_review == "gpt-5.6-sol/xhigh"
  and .model_policy.implementation_and_native_planning == "gpt-5.6-terra/xhigh"
  and .model_policy.fallback_allowed == false
' .notdone/goals/SR-REBUILD-003.json >/dev/null || fail "goal authority or routing mismatch"

jq -e '
  keys == ["allowed_final_states","external_evidence_required","goal_id","required","schema_version"]
  and .goal_id == "SR-REBUILD-003"
  and .external_evidence_required == true
  and .allowed_final_states == [
    "LOCAL_MVP_COMPLETE",
    "LOCAL_MVP_COMPLETE_AWAITING_EXTERNAL_ASSETS",
    "LOCAL_MVP_COMPLETE_AWAITING_EXTERNAL_EVIDENCE",
    "BLOCKED_WITH_EXACT_CAUSE"
  ]
' .notdone/contracts/SR-REBUILD-003.completion.json >/dev/null || fail "completion schema or final states mismatch"

for task in .notdone/tasks/SR-RB-*.json; do
    jq -e '
      keys == ["allowed_paths","command","dependencies","parent_goal_id","proof_path","required_verifier","schema_version","status","task_id","verification_commands"]
      and .schema_version == 1
      and .parent_goal_id == "SR-REBUILD-003"
    ' "$task" >/dev/null || fail "noncanonical rebuild task: $task"
done

if [ "$MODE" = "full" ]; then
require_text '`RouteCapsule` imports normalized v1 and exports v2.' Documentation/ExecutionPlans/SR-ROUTE-CORE-T02.md
require_text 'App/Resources, and the task' .codex/agents/design-system-worker.toml
require_text 'Project.swift; App/AppServices.swift' .codex/agents/ios-app-worker.toml
require_text 'Modules/AppCore, MemberData, FeatureOnboarding' .codex/agents/ios-app-worker.toml
require_text 'Modules/PurchaseKit and the' .codex/agents/purchase-worker.toml
require_text 'Worker: `PURCHASE_WORKER` (`gpt-5.6-terra`, `xhigh`)' Documentation/ExecutionPlans/SR-PURCHASE-T02.md
require_text 'agent_name: PURCHASE_WORKER' Documentation/ExecutionPlans/SR-PURCHASE-T02.md
require_text 'requiring downstream S1/C1.' Documentation/ExecutionPlans/SR-HARNESS-T02.md
require_text 'The sole plist-setting' Documentation/ExecutionPlans/SR-IOS-APP-T02.md
require_text '`CloudProfileProjectionStore`; CloudData never imports MemberData.' Documentation/ExecutionPlans/SR-IOS-APP-T02.md
require_text 'fixture tests prove the later S1-product/C1-control APIs' Documentation/ExecutionPlans/SR-HARNESS-T02.md

for plan in \
    Documentation/ExecutionPlans/SR-CLOUD-SOCIAL-T02.md \
    Documentation/ExecutionPlans/SR-DESIGN-SYSTEM-T02.md \
    Documentation/ExecutionPlans/SR-HARNESS-T02.md \
    Documentation/ExecutionPlans/SR-IOS-APP-T02.md \
    Documentation/ExecutionPlans/SR-PURCHASE-T02.md \
    Documentation/ExecutionPlans/SR-ROUTE-CORE-T02.md \
    Documentation/ExecutionPlans/SR-TEST-AUTOMATION-T02.md
do
    sections=$(rg -c '^## [0-9]+\.' "$plan")
    [ "$sections" -eq 27 ] || fail "$plan has $sections numbered sections; expected 27"
    require_text 'gpt-5.6-terra' "$plan"
    require_text 'xhigh' "$plan"
    if rg -q 'clean (baseline|source) commit|integration commit|proof-only commit|\.\.\.HEAD|`H[012]`|\$H[012]' "$plan"; then
        fail "$plan contains commit-dependent baseline semantics"
    fi
done

if jq -r '.command, .verification_commands[]' \
    .notdone/tasks/SR-RB-DESIGN-SYSTEM-T01.json \
    .notdone/tasks/SR-RB-CLOUD-SOCIAL-T01.json \
    .notdone/tasks/SR-RB-PURCHASE-T01.json \
    .notdone/tasks/SR-RB-IOS-APP-T01.json | rg -q 'scan_master_completion'; then
    fail "upstream task depends on downstream master scanner"
fi

jq -e '
  .allowed_paths == [
    "Tests/IntegrationTests/**",
    "Tests/UITests/**",
    "scripts/verification/scan_master_completion.sh",
    "scripts/verification/verify_master_completion.sh",
    "scripts/verification/verify_master_readonly.sh",
    "Documentation/Verification/MasterCompletion.v1.md",
    ".notdone/proofs/SR-RB-TEST-AUTOMATION-T01/**"
  ]
' .notdone/tasks/SR-RB-TEST-AUTOMATION-T01.json >/dev/null ||
    fail "test automation owns a passed upstream verification path"

if jq -r '.verification_commands[]' .notdone/tasks/SR-RB-HARNESS-T01.json |
    rg -q 'S1-product|C1-control|verify-master'; then
    fail "Harness prerequisite verification depends on downstream S1/C1"
fi

jq -e '
  (.command | contains("--task-manifest"))
  and ([.verification_commands[] | select(contains("scan_master_completion.sh") or contains("verify_master_completion.sh")) | contains("--task-manifest")]
       | all)
' .notdone/tasks/SR-RB-TEST-AUTOMATION-T01.json >/dev/null ||
    fail "task-level master commands do not bind T1 task manifest"

jq -e '
  (.verification_commands | any(contains("inspect-proof") and contains("--task-manifest")))
  and (.command | contains("verify-master") and contains("--product-manifest") and contains("--control-manifest"))
' .notdone/tasks/SR-RB-FINAL-VERIFY-T01.json >/dev/null ||
    fail "final task manifest interfaces are inconsistent"

plan_hash_command=$(jq -r '.verification_commands[] | select(startswith("shasum -a 256"))' \
    .notdone/tasks/SR-RB-PLAN-GATE-T01.json)
printf '%s' "$plan_hash_command" | rg -q --fixed-strings 'Documentation/ExecutionPlans/SR-REBUILD-003.md' ||
    fail "plan gate omits integrated plan hash"
printf '%s' "$plan_hash_command" | rg -q 'SR-\*-T02' &&
    fail "plan gate uses historical-plan wildcard"

for task in \
    .notdone/tasks/SR-RB-HARNESS-T01.json \
    .notdone/tasks/SR-RB-DESIGN-SYSTEM-T01.json \
    .notdone/tasks/SR-RB-ROUTE-CORE-T01.json \
    .notdone/tasks/SR-RB-CLOUD-SOCIAL-T01.json \
    .notdone/tasks/SR-RB-PURCHASE-T01.json \
    .notdone/tasks/SR-RB-IOS-APP-T01.json \
    .notdone/tasks/SR-RB-TEST-AUTOMATION-T01.json \
    .notdone/tasks/SR-RB-FINAL-VERIFY-T01.json
do
    jq -e '.dependencies | index("SR-RB-PLAN-GATE-T01") != null' "$task" >/dev/null ||
        fail "$task is not gated by current plan approval"
done

fi

printf 'rebuild-contract-scan: PASS (%s)\n' "$MODE"
