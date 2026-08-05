# SR-REBUILD-003 — ShapeRoom rebuild master ExecPlan

## Objective and boundary

Rebuild the current ShapeRoom source into the requested local, social, and
monetization MVP without treating the previous `SR-MVP-002` ledger or its
attestations as current proof.  This plan is executable only after ROOT records
an approved gate.  It does not authorize edits to historical plans, tasks, or
proofs.

## Routing and approval

| Stage | Role | Required route |
|---|---|---|
| plan and implementation | bounded worker | `gpt-5.6-terra` / `xhigh` |
| independent review | ROOT / Integration Verifier | `gpt-5.6-sol` / `xhigh`, read-only |

There is no model fallback.  The gate must record the resolved model, reasoning
level, Codex surface, and SHA-256 values of `.codex/config.toml`, the selected
agent TOML, this plan, and the relevant task JSON.  A route mismatch is a
blocked task, never a substituted PASS.

## Baseline and historical evidence

The worktree is currently dirty, so this plan intentionally names no presumed
commit and does not authorize a commit. Before implementation ROOT records an
approved baseline snapshot `S0`: current `git rev-parse HEAD`, the complete
porcelain status, hashes of every tracked diff and untracked source file, the
plan/task hashes, and a sorted source manifest. Existing Luna/max and Terra/high
documents are immutable historical attestations. They may be inventoried with
source hashes, but cannot satisfy a current-model or current-source completion
claim.

`S0` is shared context, not a claim that one parallel task owns the whole dirty
tree. At dispatch each worker records `T0` for only its task's allowed paths and
records `T1` for those same paths after implementation. Its allowlist proof
compares `T0` to `T1`; disjoint sibling edits outside those paths are permitted
and ignored by that task. A dependent task records its own `T0` only after the
required upstream `T1` handoffs exist.

## Dependency order

```text
SR-RB-MODEL-T01 + SR-RB-CONTRACT-T01
                 └─ SR-RB-PLAN-GATE-T01 (Sol/xhigh)
                     ├─ SR-RB-HARNESS-T01
                     ├─ SR-RB-DESIGN-SYSTEM-T01
                     ├─ SR-RB-ROUTE-CORE-T01
                     ├─ SR-RB-CLOUD-SOCIAL-T01
                     ├─ SR-RB-PURCHASE-T01
                     └─ SR-RB-IOS-APP-T01
          \          |          /
           └─ SR-RB-TEST-AUTOMATION-T01
                        └─ SR-RB-FINAL-VERIFY-T01
```

`SR-RB-TEST-AUTOMATION-T01` must wait for all implementation branches;
tests may not weaken a requirement to make an incomplete feature pass.

## Frozen contract task

`SR-RB-CONTRACT-T01` produces the rebuild baseline and verification matrix.  It
must freeze anonymous/local onboarding and creation; custom icon/font and
liquid-or-fallback surfaces; light/dark and accessibility; results; room
challenge/join/reveal; permitted purchase triggers; CloudKit/mock/offline
behavior; and import/privacy boundaries.  The contract also freezes: no custom
server, no raw route/HealthKit ID upload, no synthetic completion from prose,
and no human visual review substitute.

## Harness task

`SR-RB-HARNESS-T01` repairs the exact schema regression while keeping task JSON
schema v1 canonical.  It accepts only the canonical ten task fields plus the
already observed reconciliation metadata (`reconciled_by`, `reconciled_at`,
`verified_at`, `verification_result`), with strict type and paired-field
validation; unknown fields remain errors.  It must also select task contracts
by requested parent goal before full validation, so `SR-MVP-002` and
`SR-REBUILD-003` may coexist.

Executable Harness code must remove Luna/T01-specific model checks.  Current
routing is instead verified from the approved `.codex` files and the
`SR-RB-MODEL-T01` evidence. The Harness distinguishes immutable historical
attestations from current Terra/xhigh proof, and adds a read-only inspection
path that never writes proof data.

## Implementation tasks

- `SR-RB-DESIGN-SYSTEM-T01`: user-owned icon and font resources, token use,
  liquid-or-fallback navigation, contrast/reduced-transparency/reduced-motion,
  and stable accessibility semantics.
- `SR-RB-CLOUD-SOCIAL-T01`: private Room/Challenge/Reveal data, CloudKit and
  mock repositories, invite-only sharing, publication sanitization, and iCloud
  unavailable behavior.
- `SR-RB-ROUTE-CORE-T01`: Domain v0.2, capsule v1 import/v2 export, route and
  intelligence providers, privacy masking, read-only import, Guide Only, file
  boundaries, completion matching, the Domain `RouteProjectRepository`
  protocol, and RouteCore's profile-scoped local persistence actor.
- `SR-RB-PURCHASE-T01`: full StoreKit entitlement lifecycle, exact capability
  and paywall policy, idempotent success-only quota ledger, and reconciliation
  seams.
- `SR-RB-IOS-APP-T01`: anonymous onboarding/local create and result path,
  explicit iCloud room-capability boundary, approved paywall triggers, import-first
  flow, and feature wiring.  It must not turn a local feature into an account
  requirement.

## Test and proof task

`SR-RB-TEST-AUTOMATION-T01` owns a master matrix with behavioral integration
tests, deterministic UI tests, source-policy scans, and privacy-safe
screenshot attachments.  It verifies at least:

1. anonymous onboarding and local shape creation without account, CloudKit, or
   HealthKit prompt;
2. custom icon/font assets and liquid-or-fallback UI in light/dark, large type,
   reduced transparency, and reduced motion;
3. normalized result and disabled demo sharing;
4. private room challenge, completion, reaction, and reveal/recap;
5. only policy-approved paywall triggers;
6. CloudKit mock, local mock, and iCloud-unavailable/offline paths; and
7. explicit, read-only import and raw-location-safe publication.

Absence of custom brand assets or a required surface is a test failure, not an
environmental skip.  Fixtures, logs, screenshots, and manifests may contain
only normalized mock data: no raw coordinates, HealthKit UUIDs, CloudKit record
names, credentials, account identifiers, or exact timestamps.

## Verification and NotDone-compatible proof

After all implementation handoffs ROOT freezes `S1-product.json`. It contains
the base HEAD as context and byte hashes only for product source, resources,
configuration, tests, Harness, and scripts. It excludes `.notdone/**` and
`Documentation/Verification/**`, whose expected proof/status/report mutations
must not invalidate tested product bytes. Terra runs writable master
verification against exactly `S1-product.json` and records command exits,
changed-file manifest, XCResult attachment hashes, and redaction results.

ROOT separately freezes `C1-control.json` over one exact control set: request
snapshot; goal JSON normalized without `status`, `current_gate`, `completed_at`,
`completion_proof`, and `verification_summary`; completion contract; every
goal-listed normative contract; this integrated plan and all seven T02 plans;
`.codex/config.toml` and selected agent TOMLs; the SR-RB-MODEL-T01 verification
and catalog; Sol plan approval; and every SR-RB task JSON normalized without
`status`, `reconciled_by`, `reconciled_at`, `verified_at`, and
`verification_result`. Final verification requires those semantic hashes to
remain stable and permits only declared status/reconciliation transitions plus
proof and final-verification records.

Sol then runs only read-only commands: source/manifest comparison, proof
inspection, static contract scan, and parsing of the existing result summaries.
Sol does not invoke a proof-writing command or change the worktree. ROOT stores
the unmodified review as an artifact after the read-only turn. The final proof
records `verified_source_snapshot=S1-product`, `control_snapshot=C1-control`,
and a separate proof-record manifest; hash comparison proves that recording
review/proof data changed no product source or frozen control semantics.

Required final commands are:

```sh
scripts/verification/scan_master_completion.sh --task-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/T1-owned.json
scripts/verification/verify_master_completion.sh --task-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/T1-owned.json \
  --artifacts .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/artifacts
Harness/shaperoom-harness inspect-proof --goal SR-REBUILD-003 \
  --task SR-RB-TEST-AUTOMATION-T01 --task-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/T1-owned.json --read-only
Harness/shaperoom-harness verify-master --goal SR-REBUILD-003 \
  --task SR-RB-TEST-AUTOMATION-T01 --product-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/S1-product.json --control-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/C1-control.json --read-only
git diff --check
```

Exit `0` is PASS; `1` is an asserted product/coverage/hash failure; `2` is
invalid input/schema; `3` is unavailable tooling, simulator, or unstable source
head.  Only a transient simulator/toolchain failure may receive one clean retry;
assertion, schema, policy, privacy, routing, and source-hash failures receive
no retry.  A final `LOCAL_MVP_COMPLETE` claim requires every required command,
current Terra self proof, Sol read-only PASS, and the source/proof integrity
check.
