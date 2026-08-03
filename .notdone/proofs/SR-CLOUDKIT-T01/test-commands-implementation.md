# SR-CLOUDKIT-T01 automated verification

1. `tuist generate --no-open` — exit 0.
2. Targeted RoomData/CloudData simulator tests — exit 0.
3. Negated no-server/no-GPS/no-default-container scan — exit 0.
4. Negated public typed-`Data`/legacy capsule record scan — exit 0.
5. `git diff --check` — exit 0.

The original broad `public .*Data` expression is intentionally not used: it
would incorrectly match required public names such as `CloudDataConfiguration`.
The executed scan checks the actual prohibited public `: Data` storage and
legacy untyped record symbols without manual allowlisting.
