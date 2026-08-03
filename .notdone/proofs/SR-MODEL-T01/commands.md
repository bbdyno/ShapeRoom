# SR-MODEL-T01 Commands

| Command | Exit | Result |
|---|---:|---|
| `codex --version` | 0 | `codex-cli 0.146.0-alpha.3.1` |
| `codex debug models` | 0 | `gpt-5.6-sol` and `gpt-5.6-luna`; Luna supports `max` |
| `codex features list` | 0 | `multi_agent stable true` |
| `codex --strict-config -C ... doctor --json` | 1 | configuration loaded; only failure was noninteractive `TERM=dumb` |
| `tuist version` | 0 | `4.202.6` |
| `xcodebuild -version` | 0 | `Xcode 26.6`, build `17F113` |
| `notdone --help` | 127 | CLI not installed |
| `git check-ref-format --branch work/integration` | 0 | worktree branch format supported |

Official Codex manual snapshot was fetched to `/var/folders/5p/lbsqpwcn6h7d9w1y2zzk_wdh0000gn/T/openai-docs-cache/codex-manual.md`. It documents project custom agents under `.codex/agents/`, the `[agents]` fields used here, `gpt-5.6-luna`, and the plan-mode reasoning override.

