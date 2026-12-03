# menvctl

[![test](https://github.com/MuchanKim/menvctl/actions/workflows/test.yml/badge.svg)](https://github.com/MuchanKim/menvctl/actions/workflows/test.yml)
[![release](https://img.shields.io/github/v/tag/MuchanKim/menvctl?sort=semver&label=release)](https://github.com/MuchanKim/menvctl/tags)
[![license](https://img.shields.io/github/license/MuchanKim/menvctl)](LICENSE)
![platform](https://img.shields.io/badge/platform-macOS-lightgrey?logo=apple)
![agents](https://img.shields.io/badge/agents-Claude%20Code%20%2B%20Antigravity-blueviolet)

My AI coding agent environment as code. One command sets up Claude Code and
Antigravity skills on a new Mac — global rules, per-agent skills, plugins, and
shared settings — and `menvctl update` keeps every machine on the latest
release, including removing what a release dropped.

> This is a personal setup. Fork it and replace the rules, skills, and plugins
> with your own; the installer does not depend on what they contain.

## Requirements

- macOS (the system bash 3.2 is enough)
- `git` and `jq` (both ship with macOS and the Command Line Tools)
- [Claude Code](https://claude.com/claude-code) — menvctl can install it if missing
- Antigravity CLI (`agy`) — required for cross-reviews (`gemini-4-neon`)

## Quick start

```sh
git clone https://github.com/MuchanKim/menvctl.git ~/menvctl
~/menvctl/menvctl
```

The first run asks whether to set up Claude Code, link the global rules,
apply shared settings, sync Antigravity skills, and show update notices, and
which skills to link. It then prints a plan and asks once before changing
anything:

```text
Plan for v1.0.0:
  link   ~/.claude/CLAUDE.md
  + Claude skill swiftui-pro
  + plugin swift-lsp@claude-plugins-official
  + Antigravity skill review-change
  ~ merge ~/.claude/settings.json
  + update notice in ~/.zshrc
Apply this plan? [y/n]
```

Answer `[y/n]` questions with a single key; there is no need to press Enter.
Other keys are ignored, so a typo never answers a question, and on a Korean
keyboard layout `ㅛ` and `ㅜ` (the same keys) work as `y` and `n`.

menvctl links itself to `~/.local/bin/menvctl`, so later runs are just
`menvctl`.

## Commands

| Command | What it does |
|---|---|
| `menvctl` | Apply the checked-out version with this machine's saved choices |
| `menvctl --reconfigure` | Ask the setup questions again |
| `menvctl --yes` | Accept defaults and the plan without asking (skips the Claude Code CLI install) |
| `menvctl update` | Check out the latest release, show its changelog, and apply it |
| `menvctl check` | Print a notice if a newer release exists (runs from `~/.zshrc`) |
| `menvctl capture` | Add skills and plugins you installed by hand to `packages.json` |
| `menvctl release [X.Y.Z]` | Check menvctl in a sandbox, then commit, tag, and publish this checkout, and apply it here. Without a version: the next minor one (v1.4.2 -> v1.5.0) |

## Common tasks

Changes that every Mac should get are made in this repo and published with
`menvctl release`; other Macs pick them up with `menvctl update`. Changes for
one Mac only use `menvctl --reconfigure` and are never published.

| I want to… | Do this |
|---|---|
| Set up a new Mac | `git clone https://github.com/MuchanKim/menvctl.git ~/menvctl && ~/menvctl/menvctl` |
| Get the latest release | `menvctl update` (a new shell tells you when one is out) |
| Add a skill for every Mac | Put it in `skills/<name>/`, list it under `claude.skills` and/or `antigravity.skills` in `packages.json`, then release |
| Add a plugin for every Mac | Add `{ "id": "name@marketplace", "repo": "owner/repo", "cleanup": [] }` under `claude.plugins`, then release |
| Keep something I installed by hand on every Mac | `menvctl capture`, then release |
| Remove a skill or plugin from every Mac | Delete it from `packages.json` (and `skills/`), then release; `update` uninstalls it everywhere |
| Change the global rules | Edit `claude/CLAUDE.md`, then release. This Mac sees the edit at once: the rules file is a symlink into the repo |
| Change shared Claude settings | Edit `claude/settings.shared.json`, then release. Keys you remove are removed from each Mac unless edited there |
| Skip a skill or the update notice on this Mac only | `menvctl --reconfigure` |
| Publish my changes | `menvctl release` (next minor version), or `menvctl release X.Y.Z` to choose. It writes the CHANGELOG section if you have not |
| Undo something menvctl replaced or removed | Copy it back from `~/.menvctl-backup/<timestamp>/`, which mirrors paths under `~` |

Not managed, so set by hand on each Mac: model choice and credentials.

## What it manages

| What | Source in this repo | Installed to |
|---|---|---|
| Global rules | `claude/CLAUDE.md` | `~/.claude/CLAUDE.md` (symlink) |
| Claude skills | `skills/<name>/`, listed in `packages.json` | `~/.claude/skills` (symlinks) |
| Antigravity skills | `skills/<name>/`, listed in `packages.json` | `~/.agents/skills` (symlinks) |
| Plugins | `packages.json` | `claude plugin install` |
| Claude settings | `claude/settings.shared.json` | merged into `~/.claude/settings.json` |

`packages.json` says which skills and plugins each agent gets:

```json
{
  "claude": { "skills": ["swiftui-pro"], "plugins": [{ "id": "swift-lsp@claude-plugins-official", "repo": "anthropics/claude-plugins-official", "cleanup": [] }] },
  "antigravity": { "skills": ["review-change", "swiftui-pro"] }
}
```

- A skill in `skills/` that `packages.json` does not list is not linked, and
  the plan warns about it.
- `repo` is the GitHub repo of the plugin's marketplace, added when it is not
  configured yet. Plugins from `claude-plugins-official` need none.
- Only plugins in `packages.json` are managed. Anything you installed yourself
  is left alone, as are plugins you turned off.
- A plugin that fails to install is reported and retried on the next run; the
  rest of the setup continues.

Everything else stays local: model choice, credentials, and machine-specific
paths.

## Updates and removal

Releases are `vX.Y.Z` Git tags. Commits without a tag are never offered, and
prerelease tags such as `v1.2.0-rc.1` are ignored. With update notices on, a new
shell prints:

```text
menvctl v1.1.0 is available (installed v1.0.0). Run: menvctl update
```

The check runs at most once a day, in the background, so it never slows down a
shell start.

menvctl records what it installed in `~/.local/state/menvctl/state.json`, so an
update can remove what the new release no longer lists:

- **Skills:** a skill deleted from `skills/` or dropped from `packages.json` is
  unlinked. New skills are linked unless this machine
  excluded them.
- **Plugins:** uninstalled, their downloaded copy deleted, the files listed in
  their `cleanup` moved to the backup folder, and their marketplace removed
  when nothing else uses it.
- **Settings:** keys dropped from the shared settings are removed, unless you
  changed them locally. Local `permissions.deny` entries are always kept.

Anything menvctl replaces or removes goes to `~/.menvctl-backup/<timestamp>/`,
outside `~/.claude` so a backup is never loaded as a skill.

`update` refuses to run with uncommitted changes or unpushed commits. When the
checkout is already on the release commit, as on the machine that just tagged
it from `main`, `update` applies it in place and stays on the branch. Declining
the plan puts the previous checkout back.

## Making a release

1. Change `packages.json`, `skills/`, the rules, or the shared settings. If you
   installed something by hand, `menvctl capture` adds it for you:

   ```text
   Claude plugin warp@claude-code-warp
     installed with the plugin CLI
   Track it? [y/n] y

   Claude skill hatch-pet
     found at ~/.claude/skills/hatch-pet
   Track it? [y/n] n
   ```

   | Key | Effect | Next `capture` |
   |---|---|---|
   | `y` | Added to `packages.json` (a skill is copied into `skills/`) | Not shown: it is tracked now |
   | `n` | Left as it is; nothing changes | Shown again |

   `capture` explains these keys before the first question. Nothing is
   published until you run `menvctl release`.

   A captured skill's original moves to the backup folder, so the repo copy is
   the only one. Skills a tool installed (a git checkout) and turned-off plugins are
   never offered.
2. When you add a plugin that writes its own files, list them in its
   `cleanup`. Machines remove the paths recorded when they installed the plugin,
   since a later manifest no longer lists it. Cleanup paths must be under
   `~/.claude/`; others are skipped.
3. Release notes: you may write a `## [X.Y.Z]` section in `CHANGELOG.md`
   yourself. If there is none, release writes it from what changed since the
   last published version:

   ```text
   ## [1.1.0] - 2026-11-02

   ### Added

   - Claude plugin `superpowers@claude-plugins-official`

   ### Removed

   - Claude plugin `ponytail@ponytail`

   ### Changed

   - `claude/CLAUDE.md`
   - Skill `swiftui-pro` updated
   ```

   Skills and plugins come from comparing `packages.json`, so they are exact.
   Other edits are listed by file name only, so add a sentence under a file if
   what changed matters. `menvctl update` shows this section on every Mac, and
   the release commit uses it.
4. Run `menvctl release` for the next minor version (v1.4.2 -> v1.5.0), or
   `menvctl release X.Y.Z` to pick one, such as 1.4.3 for a small fix. It
   prints the version it chose and works in six numbered steps:

   ```text
   [1/6] Checking the version and release notes
   [2/6] Checking menvctl in a throwaway sandbox (simulated installs and releases, about 1-2 minutes)
   [3/6] Scanning for secrets
   [4/6] Committing and tagging vX.Y.Z
   [5/6] Pushing main and vX.Y.Z to https://github.com/..., and creating the GitHub release page
   [6/6] Applying vX.Y.Z on this Mac
   ```

   Step 5 also creates the version's page under the repo's **Releases**, with the
   CHANGELOG section as its text, so the notes show on GitHub. It needs the `gh`
   CLI logged in; without it, release prints the command to run by hand.

   Step 2 runs `tests/install-test.sh`: it builds a temporary home folder and a
   temporary Git server, then installs, updates, and releases made-up versions
   there. Your Mac and GitHub are not touched, and the versions it prints are
   part of the simulation. Release stops before publishing if the version is not
   newer than the published one, nothing changed since it, a file or commit
   looks like it holds a token or private key, or the sandbox check fails.
   Between steps 3 and 4 it lists the files (`new`, `changed`, `deleted`) and
   release notes and asks `Publish vX.Y.Z to ...? [y/n]`. Only `y` (or `--yes`)
   publishes. Answering `n` publishes nothing and leaves generated notes in
   `CHANGELOG.md` to edit before you run release again.

CI runs the same sandbox check on every push, pull request, and release tag.

## My workflow

The rules in this repo split implementation and review between different models:

| Stage | Agent | How |
|---|---|---|
| Planning | Claude Code | Issue or planning document |
| Implementation | Claude Code | [pstack](https://github.com/cursor/plugins) skills such as `/pstack:poteto-mode` |
| Review | Antigravity (`gemini-4-neon`) | Runs right after implementation, read-only; findings wait for the developer |
| Report | Claude Code | `result-brief`, a self-contained HTML page opened in the browser |

The model that implements a change never reviews it.

## Skills

| Skill | Purpose |
|---|---|
| `swift-conventions` | Personal Swift naming, ownership boundary, Why/Invariant comment, and design conventions |
| `swiftui-pro`, `swift-concurrency-pro`, `swift-testing-pro` | Customized versions of Paul Hudson's agent skills |
| `liquid-glass` | Apple Liquid Glass controls and navigation |
| `review-change` | Read-only cross-review criteria for Antigravity: verdict, severity-tagged findings, test integrity, and SVG `data-ref` checks |
| `mac-app-release` | Sparkle auto-updates and tag-triggered GitHub Actions releases for Mac apps outside the App Store |
| `unslop` | Product-specific UI audit and refinement; invoke `/unslop` |
| `result-brief` | Result briefs as one self-contained HTML page with a fixed stylesheet: intent vs. applied changes, `git diff --stat`, reviewer-checked before/after diagrams, verification, and a user checklist |

Implementation skills come from the pstack plugin, not from this repo.

## Tests

```sh
tests/install-test.sh
```

Publishes v1.0.0, v1.1.0, and a prerelease tag from a copy of the repo into a
temporary origin, then installs, updates, and reconfigures with macOS's bash
3.2, a temporary `HOME`, and a stubbed `claude` CLI.

## License

[MIT](LICENSE). The `swiftui-pro`, `swift-concurrency-pro`, and
`swift-testing-pro` skills are adapted from Paul Hudson's
[SwiftUI](https://github.com/twostraws/SwiftUI-Agent-Skill),
[Swift Concurrency](https://github.com/twostraws/Swift-Concurrency-Agent-Skill),
and [Swift Testing](https://github.com/twostraws/Swift-Testing-Agent-Skill)
agent skills, MIT-licensed; see the `LICENSE` file in each skill.

The `unslop` skill is by [Damir Sokolovsky](https://github.com/heydamir/unslop),
licensed under [CC BY 4.0](skills/unslop/LICENSE). Its optional snapshot feature
requires Playwright and Chromium; story videos also require ffmpeg. These tools
are not installed by menvctl.
