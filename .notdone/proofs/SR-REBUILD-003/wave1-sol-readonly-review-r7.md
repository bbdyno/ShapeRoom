R7_CONFIRMED

- `ResultPublishContext` now carries `account`, `localProfile`, and `roomID`; result/room mismatch fails with `resultContextMismatch`.
- Pending recovery is keyed by account/profile/room. A distinct result in the same scope is rejected before `transport.saveShared`; different room/profile scopes remain allowed.
- Exact `resume` requires the pending result ID, performs only the local commit, removes the scope block, and does not repeat the remote save.
- The bounded test at `Modules/CloudData/Tests/CloudDataTests.swift:398` asserts all required cases and remote-save counts.
- Cloud T1 SHA `0d24b1ba…`, aggregate `686126b4…`; current bytes passed read-only manifest verification and generic proof inspection. Active iOS dependency input matches `0d24b1ba…`.
- Zero writes. Test execution, build, simulator, and live services remain outside this bounded confirmation.
