# Known Limitations

- Live MapKit can only follow available walking roads. The app now rejects low-fidelity candidates,
  so an unsuitable area may honestly return no recognizable route. A route that is recognisable
  but just outside the selected distance is shown as a labelled nearby alternative.
- The previous Seoul Heart candidates scored 67/100 and 71/100 but were not visually identifiable
  as hearts. The current 0.75 shape-fidelity gate rejects them; at the default Seoul anchor and 5 km
  it therefore returns no candidate. Camera containment, repeated generation, progress state, and
  safe-area layout are verified, but a recognisable live Heart and the other templates still need
  positive visual evidence in multiple areas.
- Text input is a local deterministic shape-name/initial interpreter, not arbitrary generative
  geometry. Complex custom shapes use the sketch or GPX/TCX planned-route import path.
- Image-to-shape creation is not connected.
- FIT files are header-validated only; planned-route and completion FIT decoding needs a compatible
  binary profile decoder. GPX and TCX parsing are connected.
- CloudKit invitation URLs, room-zone discovery, and fetched challenge change tags now recover
  across relaunch in repository tests. A real two-account invite/join/reveal journey remains
  unverified and must not be presented as production-complete.
- CloudKit public report writes require the production container schema and permission.
- Store subscription management still needs an app-owned presentation context. Sandbox purchase,
  restore, expiration, and offer behavior are not verified here. Debug Pro mode validates paid
  feature gates only; it deliberately does not simulate StoreKit product, transaction, renewal, or
  expiration behavior.
- The complete monolithic Xcode test run stalled in test-runner cleanup. Focused affected suites and
  a generic Simulator build pass; a single clean all-tests exit is not claimed.
