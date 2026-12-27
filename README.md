# menvctl

[![test](https://github.com/MuchanKim/menvctl/actions/workflows/test.yml/badge.svg)](https://github.com/MuchanKim/menvctl/actions/workflows/test.yml)
[![release](https://img.shields.io/github/v/tag/MuchanKim/menvctl?sort=semver&label=release)](https://github.com/MuchanKim/menvctl/tags)
[![license](https://img.shields.io/github/license/MuchanKim/menvctl)](LICENSE)
![platform](https://img.shields.io/badge/platform-macOS-lightgrey?logo=apple)
![agent](https://img.shields.io/badge/agent-Antigravity-blueviolet)

My personal **Antigravity** development environment as a single native plugin.
One command links this repository into `~/.gemini/config/plugins/menvctl` —
activating global rules, domain skills, an isolated read-only code reviewer
subagent, and a git-push safety hook — and `menvctl update` keeps every Mac on
the latest release.

> Looking for the previous Claude Code setup? It stays restorable from tag
> `v1.10.0`.

## Requirements

- macOS (system bash 3.2 is enough)
- `git` and `jq`
- Google Antigravity (App, IDE, or `agy` CLI)

## Quick start

```sh
git clone https://github.com/MuchanKim/menvctl.git ~/menvctl
~/menvctl/menvctl
```

The first run asks whether to link the Antigravity plugin and enable shell
update notices, prints a plan, and asks once before changing anything:

```text
Plan for v2.0.0:
  link   ~/.local/bin/menvctl
  link   ~/.gemini/config/plugins/menvctl
  + update notice in ~/.zshrc
Apply this plan? [y/n]
```

Upgrading from a v1.x installation also cleans up legacy v1 symlinks that
pointed into this repo (`~/.agents/skills/*`, `~/.claude/CLAUDE.md`,
`~/.claude/skills/*`, `~/.codex/AGENTS.md`) so nothing loads twice.

Answer `[y/n]` questions with a single key without pressing Enter; on a Korean
keyboard layout `ㅛ` and `ㅜ` work as `y` and `n`.

## What the plugin bundles

| Component | Source in repo | Purpose |
|---|---|---|
| Plugin manifest | `plugin.json` | Registers the bundle as `menvctl` in `~/.gemini/config/plugins/menvctl` |
| Global rules | `rules/AGENTS.md` | Communication, scope, verification, Git rules, real-device UI gate, and review workflow |
| Repo rules | `AGENTS.md` | Pre-release CHANGELOG workflow when working inside this repository |
| Subagent | `agents/code-reviewer.md` | Fresh-context, strictly read-only (`tools: [read_file]`) independent code & SVG reviewer |
| Safety hook | `hooks.json` + `scripts/guard-git-push.sh` | `PreToolUse` guard blocking force pushes (`-f`, `--force`, `--force-with-lease`, `--mirror`, `+refspec`) and direct pushes to `main`/`master` |
| Skills | `skills/*` | Progressive-disclosure domain and workflow skills |

## Workflow

The workflow is tailored for Google Antigravity (single Google AI subscription):

```text
Planning (/grill-me, /plan)
  → Impact Check (blast-radius, for risky plumbing)
  → Implementation (main agent + research subagent + domain skills)
  → Verification (build/tests)
  → [UI change] Real-Device Gate (Simulator/Preview first, stop for device pass)
  → Diagrams (Before/After SVG in scratch/) + Independent Review (code-reviewer)
  → Result Brief (standalone HTML artifact brief.html)
  → Wait for developer decisions
```

- **Independent Review (`code-reviewer`)**: Runs in a fresh, strictly read-only
  subagent (`tools: [read_file]`) fed an objective input package (`git diff`,
  `git diff --stat`, verification output, SVGs, and original requirements — no
  implementer explanations).
  - Default model: **Gemini 4 Neon (High)**
  - Escalated model: **Gemini 4 Neon (XHigh)** when touching concurrency,
    persistence/migrations, security/permissions/signing, or core architecture
    / state machines.
- **Result Brief (`result-brief`)**: Delivered as a standalone HTML artifact
  (`brief.html`) in Antigravity's artifact pane using native semantic theme
  tokens (auto light/dark sync) with reviewer-verified Before/After SVGs.

## Skills

| Skill | Purpose |
|---|---|
| `blast-radius` | Uncover hidden downstream breakages beyond surface grep and prove safety with real code/tests |
| `review-change` | Independent read-only review rubric: verdict, severity-tagged findings, test integrity, sensitive areas, and SVG `data-ref` checks |
| `result-brief` | Standalone Antigravity HTML artifact (`brief.html`) summarizing intent vs. applied changes, Before/After SVGs, verification, findings, and checklist |
| `swift-conventions` | Personal Swift naming, ownership boundary, Why/Invariant comment, and design conventions |
| `swiftui-pro`, `swift-concurrency-pro`, `swift-testing-pro` | Customized versions of Paul Hudson's Swift agent skills |
| `liquid-glass` | Apple Liquid Glass controls and navigation |
| `mac-app-release` | Sparkle auto-updates and tag-triggered GitHub Actions releases for Mac apps outside the App Store |
| `unslop` | Product-specific UI audit and refinement |

## Commands

| Command | What it does |
|---|---|
| `menvctl` | Apply this checkout using saved choices |
| `menvctl --reconfigure` | Ask setup questions again |
| `menvctl --yes` | Accept defaults and plan without prompting |
| `menvctl update` | Check out the latest `vX.Y.Z` release tag, show its changelog, and apply it |
| `menvctl check` | Print a notice if a newer release exists (runs from `~/.zshrc`) |
| `menvctl capture` | Find hand-installed skills in `~/.agents/skills` or `~/.gemini/config/skills` and copy them into `skills/` |
| `menvctl release [X.Y.Z]` | Run sandbox tests, scan for secrets, commit, tag, push atomically, create GitHub release, and apply locally |

## Tests

```sh
tests/install-test.sh
```

Verifies `guard-git-push.sh` unit cases, initial plugin install, v1 legacy
cleanup, idempotency, updates, prerelease filtering, reconfigure, `capture`,
secret scanning, and `release` in a throwaway `HOME` with macOS bash 3.2.

## License

[MIT](LICENSE). The `swiftui-pro`, `swift-concurrency-pro`, and
`swift-testing-pro` skills are adapted from Paul Hudson's
[SwiftUI](https://github.com/twostraws/SwiftUI-Agent-Skill),
[Swift Concurrency](https://github.com/twostraws/Swift-Concurrency-Agent-Skill),
and [Swift Testing](https://github.com/twostraws/Swift-Testing-Agent-Skill)
agent skills (MIT). `unslop` is by [Damir Sokolovsky](https://github.com/heydamir/unslop)
under [CC BY 4.0](skills/unslop/LICENSE). `blast-radius` is inspired by
Lauren Tan's (`@poteto`) `pstack` skill philosophy.
