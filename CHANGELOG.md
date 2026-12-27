# Changelog

`menvctl update` shows the sections between the installed release and the new
one. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and releases are `vX.Y.Z` tags.

## [Unreleased]

## [2.0.0] - 2026-12-27

### Added

- Native Antigravity plugin layout at the repository root (`plugin.json`,
  `rules/AGENTS.md`, `agents/code-reviewer.md`, `hooks.json`,
  `scripts/guard-git-push.sh`, and unified `skills/`), installed via a single
  symlink at `~/.gemini/config/plugins/menvctl`.
- Independent read-only review subagent (`agents/code-reviewer.md`,
  `tools: [read_file]`) with a 6-dimension evaluation rubric, objective input
  package policy, and two-tier model routing (`Gemini Neon (High)` by default,
  escalated to `Gemini Neon (XHigh)` for concurrency, persistence/migrations,
  security/permissions/signing, or core architecture/state-machine changes).
- `PreToolUse` safety hook (`hooks.json` + `scripts/guard-git-push.sh`)
  blocking force pushes (`-f`, `--force`, `--force-with-lease`, `--mirror`,
  `+refspec`) and direct pushes to `main`/`master`.
- Skill `blast-radius`: downstream impact analysis beyond surface grep,
  leveraging the `research` subagent and real code/test execution to prove
  safety.
- Repository-local `AGENTS.md` for the pre-release CHANGELOG workflow.

### Changed

- `result-brief`: upgraded from `/tmp` browser-opened HTML (`brief.css`) to a
  standalone Antigravity HTML artifact (`brief.html`) using native semantic
  theme tokens (`assets/brief-style.css`) and delegating review to the
  `code-reviewer` subagent.
- `review-change`: aligned with the 6-dimension rubric, objective `scratch/`
  input package, and `High`/`XHigh` model tiering.
- `menvctl` CLI: simplified to manage the unified Antigravity plugin symlink,
  shell update notice, `capture` from `~/.agents/skills` and
  `~/.gemini/config/skills`, `release` changelog generation from git diff, and
  automatic cleanup of legacy v1 symlinks pointing into this repo.

### Removed

- Claude Code configuration, settings merge, plugin CLI management, and
  `packages.json` (`claude/`, `packages.json`). The previous Claude Code setup
  remains restorable from tag `v1.10.0`.

## [1.10.0] - 2026-12-18

### Changed

- `claude/CLAUDE.md`: UI changes (layout, style, copy, animation,
  interaction) now stop for a real-device check after verification and
  before the diagrams and cross-review. The agent checks what a simulator or
  Preview can show first, leaves a short list of screens and states to look
  at, and runs the review only after the developer says it passed; fixes
  during that loop are not reviewed, and a review fix that changes the UI
  goes back to the device check.
- `skills/result-brief`: the user checklist no longer repeats what the
  developer already confirmed on a real device before the review.

## [1.9.0] - 2026-12-03

### Added

- Antigravity skill sync (`~/.agents/skills`): `packages.json` adds an
  `antigravity.skills` list (`liquid-glass`, `review-change`,
  `swift-concurrency-pro`, `swift-conventions`, `swift-testing-pro`,
  `swiftui-pro`). `menvctl` manages these links across `apply`,
  `--reconfigure`, `capture`, and `release`, checks for `agy`, and enables
  Antigravity sync by default when upgrading from an earlier state file.
- Skill `review-change` (Antigravity): read-only cross-review criteria with a
  one-line verdict, severity-tagged findings (`[Blocking]`, `[Non-blocking]`,
  `[Question]`), requirement and test-integrity checks, and SVG `data-ref`
  verification.

### Changed

- `claude/CLAUDE.md`: aligns the workflow order with `result-brief` (draw
  diagrams before cross-review), adds `--print-timeout 10m`, `--add-dir`, and
  a `git status --porcelain` working-tree check around `agy`, and relaxes the
  skip threshold to trivial/non-behavioral edits.
- `claude/settings.shared.json`: widens `permissions.deny` patterns so
  `git push` variants targeting `main`/`master` or using `--force`/`-f`
  (including `-C`, extra flags, and `*:main` refspecs) are also blocked.
- `result-brief`: adds the reviewer's one-line verdict to section 0, verbatim
  `git diff --stat` and sensitive-area checks to section 1, an 8–10 node SVG
  complexity cap, severity pills and evidence-backed `.opinion` rules in
  section 3, and UI inspection targets in section 4.
- `swift-conventions`: removes Xcode-navigation rules (`MARK Comments`,
  `Declaration Order`) while keeping `Role Naming`, `Extensions`, and design
  references; replaces comment rules with a Why/Invariant/Boundary policy that
  follows project/local language first and defaults to concise English.

### Fixed

- `menvctl check`: uses a PID-qualified temporary file when refreshing the
  background release cache so concurrent shells cannot collide.

## [1.8.0] - 2026-12-02

### Changed

- `result-brief`: the brief is a self-contained HTML page again, opened in the
  browser with `open`; the chat reply keeps only the conclusion, pending
  decisions and the page path (CLAUDE.md says the same). One stylesheet,
  `assets/brief.css`, fixes the layout, status pills, diagram classes and
  light and dark themes. Unlike v1.3, there is no builder, template, required
  build checks or tests: the agent writes the HTML and copies the stylesheet.

## [1.7.0] - 2026-11-28

### Changed

- Setup asks about the Claude Code CLI install only when `claude` is missing,
  in one question that names the install script.
- Cross-reviews move from Codex `gpt-6-astra` to Antigravity `gemini-4-neon`
  with thinking level fixed at `xhigh`: `delegate_task` in T3 Code, otherwise
  `agy --mode plan --sandbox ... -p "<prompt>"`. The review instructions forbid
  edits, because plan mode does not block writes; `result-brief` passes
  `--add-dir` so the reviewer can read its diagrams.

### Removed

- Codex support: the Codex setup question, the Codex CLI install,
  `codex/AGENTS.md`, `codex/config.shared.toml`, the `codex` section of
  `packages.json`, Codex plugin management, the OpenAI Docs MCP registration,
  the `[desktop]` settings check, and Codex skills and plugins in `capture`.
  Updating removes only links into this repo: `~/.codex/AGENTS.md` when it
  points to `codex/AGENTS.md`, and the `~/.agents/skills` entries that point to
  `skills/`. Your own files there, Codex plugins, and the rest of `~/.codex`
  are left in place.

## [1.6.0] - 2026-11-09

### Added

- Skill `unslop` (Claude Code only), by Damir Sokolovsky: audits AI-looking
  interfaces, sets a product-specific design direction, and refines spacing,
  color, icons, copy, typography, layout, visuals and motion. Vendored from
  `heydamir/unslop` at `97daa3eb365670ea3f87ed85356cbfcee18105a5`
  under CC BY 4.0, including references and optional snapshot/story scripts.
  Playwright, Chromium and ffmpeg are not installed automatically.

### Changed

- Claude Code cross-reviews use Codex `gpt-6-astra` with reasoning effort
  fixed at `xhigh`, both through T3 Code and the standalone Codex CLI.

### Fixed

- Initial-install sandbox checks follow each agent's skill list and verify
  that skills assigned only to the other agent are not installed.

## [1.5.0] - 2026-11-09

### Added

- Skill `mac-app-release` (Claude and Codex): sets up Sparkle auto-updates and
  tag-triggered GitHub Actions releases for macOS apps outside the App Store,
  and runs releases. Developer ID signing from a p12, notarization, public or
  private (token) feeds, version taken from the tag, a local rehearsal that
  runs the same build script as CI, and release notes from a reviewed draft.

## [1.4.1] - 2026-11-07

### Changed

- Claude Code: no AI attribution in commits and PRs. Shared settings set
  `attribution` to empty, and CLAUDE.md states the rule Codex already had.

## [1.4.0] - 2026-11-07

### Changed

- `result-brief`: no longer builds an HTML file. The brief is a Markdown reply
  in four sections: intent vs. applied changes (including unplanned changes),
  before/after SVG diagrams embedded as images and checked by the reviewer in
  the same review call, verification and review results, and a user checklist.
  The builder, template, browser checker and tests are removed.
- Workflow: the cross-review runs right after implementation without asking;
  its findings wait in the brief for the developer instead of being applied.
  The model that implements a change never reviews it.
- PR bodies follow the repository template, filled from the result brief,
  with diagrams in Mermaid.
- pstack is the implementation skill set; CLAUDE.md suggests installing it
  when missing.

### Removed

- Skill `plan-brief`. `menvctl update` unlinks it.
- gstack: the install offer, the missing-gstack warning and the
  `GSTACK_CODEX_MODEL` setting. Review runs through T3 Code `delegate_task` or
  `codex exec`.

## [1.3.2] - 2026-11-02

### Changed

- `result-brief`: the test verdict card no longer shows a 하한 (test count
  floor) cell; the verify record has no floor value anymore. The card lays
  out its six fields in three columns.

## [1.3.1] - 2026-11-02

### Changed

- `result-brief`: every commit in the plan needs a body tab with a What table
  broken down by file › type › function, and at least one diagram (sequence,
  object/type or state) or `data-diagram-na` with a reason. The build fails
  without them.
- `result-brief`: new required overview section `behavior` (동작과 사용법):
  flow diagram, outcomes, usage and real output.
- `result-brief`, `plan-brief`: diagram styles in the template (`svg.dg`,
  box states new/changed/removed/test/warn, legend) that follow light and
  dark themes.
- `result-brief`: issue numbers, commit SHAs and pushed branches written as
  text become GitHub links when `origin` is on GitHub.

### Fixed

- Release sandbox check: it no longer fails once a real release is newer than
  v1.3.0. The sandbox drops the real release sections from its CHANGELOG copy
  before simulating its own versions.

## [1.3.0] - 2026-11-02

### Changed

- `result-brief`: a report with changes now requires a commit plan (`--plan`);
  each commit gets its own tab with message, diff and notes.
- `result-brief`: new `--verify` and `--review` inputs. The builder inserts an
  automatic facts section after the hero: test verdict, folder diff as a file
  tree with colored add/delete counts, test and runtime config changes, test
  expectation changes, and the verbatim review. A record for a different
  working tree fails the build.
- `result-brief`: required sections add metrics, impact and device test items;
  the verification table adds a verifier column.
- `result-brief`, `plan-brief`: readability. Verdict card, body font for
  metadata and review text, table headers kept as written, long code wraps
  inside table cells, numeric columns right-aligned.

## [1.2.0] - 2026-11-01

### Added

- Claude plugin `pstack@cursor-plugins` (cursor/plugins): engineering
  playbooks and principle skills, entered through `/pstack:poteto-mode`.

### Changed

- `claude/CLAUDE.md`: adds the `/pstack:poteto-mode` row and a role split:
  gstack for planning and product direction, pstack for implementation,
  maintenance, and refactoring, `/codex review` for review.
- `.gitignore`: ignores `__pycache__/` so script caches are not published.

## [1.1.0] - 2026-10-31

### Added

- Skill `plan-brief` (Claude, Codex): builds a self-contained HTML planning
  brief with requirements, scope, scenarios, acceptance criteria, and open
  decisions, for review before implementation.
- Skill `result-brief` (Claude, Codex): builds a self-contained HTML result
  brief mapping requirements to actual changes and verification evidence,
  reviewer focus, and merge conditions.

### Changed

- `README.md`: lists both skills and the `result-brief` test command.

## [1.0.1] - 2026-10-27

### Added

- `menvctl release` creates the version's GitHub release page, with its
  CHANGELOG section as the text, so the notes show under the repo's Releases.
  It needs the `gh` CLI logged in; without it, release prints the command to
  run by hand.
- `menvctl release` without a version releases the next minor version
  (v1.0.0 -> v1.1.0). `menvctl release X.Y.Z` still picks one.

### Changed

- `[y/n]` questions take only `y` or `n`. Other keys, such as a typo, Enter,
  or an arrow key, are ignored instead of answering no, so a slip no longer
  cancels a release. On a Korean keyboard layout `ㅛ` and `ㅜ` work as `y` and
  `n`.

## [1.0.0] - 2026-10-27

### Added

- `menvctl` installer for Codex and Claude Code: global rules, per-agent skills
  and plugins, and shared settings, with a change plan confirmed before applying.
- `menvctl update` applies the latest release tag and removes the skills,
  plugins, and plugin files that the release dropped.
- `menvctl check` shows a notice in new shells when a release is published.
- `menvctl capture` adds skills and plugins installed by hand to `packages.json`.
- `menvctl release` checks menvctl in a sandbox, then commits, tags, and
  publishes a release, and records it on the machine that made it.
- Claude plugins: `ponytail`, `swift-lsp`.
- Codex plugins: `github`, `gmail`, `google-calendar`, `figma`,
  `product-design`, `build-ios-apps`.
- Skills for both agents: `swift-conventions`, `swiftui-pro`,
  `swift-concurrency-pro`, `swift-testing-pro`, `liquid-glass`.
