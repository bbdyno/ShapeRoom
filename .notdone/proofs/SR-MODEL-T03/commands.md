# SR-MODEL-T03 commands

| Command | Exit | Result |
|---|---:|---|
| bundled `codex --version` | 0 | `codex-cli 0.147.0-alpha.1.2` |
| bundled `codex debug models` filtered with `jq` | 0 | Sol and Terra are visible; both advertise `xhigh` |
| project config parse through bundled `codex debug models` | 0 | project routing configuration accepted |
| project routing scan | 0 | root Sol/xhigh; all future Terra roles xhigh |

Historical Luna/max and Terra/high plans and proofs remain unchanged. New work
must use a new approved plan and the routing recorded by this task.
