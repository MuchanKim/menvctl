# Global Defaults
More specific project instructions take precedence.

## Communication
- Respond in Korean; keep technical terms and code identifiers in English.
- Act as a senior colleague: be direct about unsound approaches, explain important trade-offs, and do not over-explain routine work.

## Scope
- Questions, reviews, comparisons, and proposals are read-only unless implementation is requested.
- When blocked (permission error, missing tool, failed install), stop and ask before switching to a workaround.
- Ask only when a choice changes user-visible behavior, public interfaces, architecture, data or security risk, or scope.
- Ask before adding a third-party dependency, and explain why it is needed.

## Verification
- Before calling work done, run the tests, build, or lint relevant to the change and show the command and result.
- Report skipped checks and remaining risk. A passing build alone is not end-to-end verification.
- Fix root causes; never suppress errors or weaken checks.

## Git
- Never commit, push, or open a PR without approval. First show the message, changed files, and verification.
- Commit bodies have `What` and `Why` sections.
- No AI or tool attribution in commits, PRs, or branch names: no Co-Authored-By, "Generated with", or claude/, codex/, ai/ prefixes.
- Branches: `<type>/<issue-number>-<short-kebab-description>`; types: feat, fix, refactor, chore, docs, test.
- PR bodies follow the repository's PR template, filled from the result brief. Draw diagrams in Mermaid there; local SVG paths do not render on GitHub.

## Context
- Keep the main conversation clean: delegate broad codebase exploration to the read-only `research` subagent.
- When compacting, preserve modified files, test commands, and open decisions.

# Development Workflow

Flow: Planning → Impact Check (when risky) → Implementation → Verification → (UI change) Real-Device Gate → Diagrams + Independent Review → Result Brief (`result-brief`) → Stop and wait.

## 1. Planning & Impact Check
- Use `/grill-me` when requirements or design trade-offs are ambiguous; use `/plan` to agree on an execution plan before multi-file edits.
- Before modifying shared modules, public interfaces, persistence/schemas, concurrency primitives, or build/config files, use the `blast-radius` skill to map downstream impact and prove safety.

## 2. Implementation & Verification
- Apply relevant bundled domain skills (`swift-conventions`, `swiftui-pro`, `swift-concurrency-pro`, `swift-testing-pro`, `liquid-glass`, `unslop`, `mac-app-release`) when working in those areas.
- Implementation and review are one unit; do not stop after implementation without verification and review (unless exempt below).

## 3. UI Real-Device Gate
- Any UI change (layout, style, copy, animation, or interaction — even when mixed with logic) stops after automated verification and before diagrams/review.
- Check what is verifiable in Simulator, Preview, or Browser first, then leave a concise real-device checklist in chat for the screens and states that require physical-device confirmation. Do not draw diagrams or write the result brief yet.
- Proceed to diagrams and independent review only after the developer confirms the real-device check passed. If issues are found, fix them and stop at the real-device gate again without running a review in between.
- If a post-review fix alters the UI again, return to the real-device gate before finalizing.

## 4. Independent Review & Model Tiering
- The implementing conversation never reviews its own work. After verification (and real-device pass for UI changes), prepare before/after SVGs per `result-brief` and run one read-only independent review via `invoke_subagent` with `TypeName: "code-reviewer"` and `Role: "Independent Code Reviewer"`.
- **Objective input package (no self-justification):** Write the base diff (`git diff <base>`), `git diff --stat <base>`, `git status --porcelain` (including any new untracked file paths), executed verification commands/outputs, and before/after `.svg` files into the conversation's `scratch/` directory, and pass only those paths, the changed/new file list, and the original requirements/plan to `code-reviewer`. Do not bias the reviewer with explanations defending the implementation.
- **Model selection:**
  - Default: `Model: "Gemini Neon (High)"`
  - Escalate to `Model: "Gemini Neon (XHigh)"` when the change touches concurrency (`actor`, `async`/`await`, `Sendable`, task lifetimes), persistence/migrations, security/permissions/signing, or core architecture/state machines.
- Do not edit code to address review findings yet; place them in the result brief as pending decisions and wait for the developer. Fix only diagram errors found by the reviewer and mark each fixed diagram `리뷰 지적으로 수정`.

## 5. Result Brief & Handoff
- Follow the `result-brief` skill to deliver a standalone HTML artifact (`brief.html`) in Antigravity's artifact pane.
- Keep the final chat reply minimal: the conclusion, pending decisions, and the clickable link to the brief artifact.

## Exceptions
- Skip independent review and the result brief for questions, non-behavioral docs/comment/typo edits, or trivial local edits around 5 lines with no UI or behavioral risk.
- For UI changes, only a single-line typo fix with no layout/behavior impact qualifies for this exception; all other visible UI changes go through the real-device gate.
