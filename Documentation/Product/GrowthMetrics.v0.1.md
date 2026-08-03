# Growth and metrics v0.1

## Growth loop

The product loop is private and artifact-led:

`Successful shape/run → safe result or normalized capsule → trusted invite or
received Follow → room completion/emoji recap → next weekly or weekend challenge`

There is no public feed, growth leaderboard, contact scraping, follower graph,
or viral obligation. Sharing is always an explicit user action.

## North-star and guardrails

**North-star:** weekly completed ShapeRoom sessions — a completed local/Demo or
live route that reaches a valid result state.

| Metric | Definition | Decision use |
| --- | --- | --- |
| Shape-to-route activation | Users with a confirmed ShapeSpec and a route candidate ÷ users starting Create | Find creation/feasibility friction. |
| First result completion | Users with first valid result ÷ users who reviewed a route | Validate core run value before monetization. |
| Private loop activation | Rooms joined or created with a completed challenge ÷ eligible invited/joined rooms | Check trusted-group utility, not reach. |
| Received Follow completion | Valid completions from received capsule ÷ received capsule Follow starts | Check share artifact quality. |
| Week-2 retained completion | Users with a valid completed session in days 8–14 ÷ new activated users | Evaluate recurring challenge value. |
| Pro value conversion | Pro activation after explicit eligible action ÷ users reaching that action | Evaluate capability value without coercion. |

Guardrails: permission denial recovery, route-generation fallback rate, room
join errors, CloudKit sync conflicts, and privacy-control use. A guardrail
regression blocks growth interpretation.

## Event data minimization

Events use opaque IDs, product state, entitlement state, and coarse timestamps
only. Never collect raw GPS coordinates, normalized-path geometry, raw model
intent, completion-message text, private invite contents, or member identity
for metrics. CloudKit is the remote product boundary; no custom analytics or
custom server is introduced by this plan.
