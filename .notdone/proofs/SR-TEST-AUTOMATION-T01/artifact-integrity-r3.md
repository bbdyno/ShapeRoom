# Demo-result attachment integrity

- Source: `xcresult-attachment`
- Test: `ShapeRoomUITests/testDemoCreatesCandidateRunsAndShowsPrivacySafeResult()`
- Clean install: `true`
- PNG signature: `89504e470d0a1a0a`
- SHA-256: `2b7f73fb24c9f7a14b494b30b3dffc3bda6c8d05db0bf868b68d0cfbd69124d8`

The SHA-256 equals `artifacts/demo-result.json`; the attachment is therefore
the UI test's declared `demo-result`, not a simulator home-screen capture.
