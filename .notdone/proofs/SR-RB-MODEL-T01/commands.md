# SR-RB-MODEL-T01 commands

- `/Applications/ChatGPT.app/Contents/Resources/codex debug models`
- `rg -n 'model = "gpt-5.6-sol"|model_reasoning_effort = "xhigh"' .codex/config.toml`
- `rg -n 'model = "gpt-5.6-terra"|model_reasoning_effort = "xhigh"' .codex/agents`
- `shasum -a 256 .codex/config.toml .codex/agents/*.toml`

The bundled CLI accepted the project config and advertised both requested
models with `xhigh`. Current custom implementation profiles resolve Terra/xhigh;
Sol orchestration is the repository default. No fallback was used.

