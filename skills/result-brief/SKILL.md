---
name: result-brief
description: Report completed code changes as a standalone Antigravity HTML artifact (`brief.html`) with planned intent versus applied changes, before/after SVG diagrams verified by the independent `code-reviewer` subagent, verification and review results, and a user checklist. Use after implementation and verification when handing off work for user review. Not for planning proposed work or performing code review itself.
---

# Result Brief

Deliver a standalone HTML artifact (`brief.html`) in Antigravity's artifact pane so the developer can evaluate and decide on a completed change without reading every line of code. The before/after diagrams are the centerpiece. Use the user's language. Report only changes actually made and checks actually run; mark anything not run as `미실행`.

## Order

1. **Draw Before / After SVGs (before review):**
   - Save each diagram as an `.svg` file in the conversation's `scratch/` directory using the `.dg` classes from `assets/brief-style.css`.
   - Draw **Before** strictly from the base revision's code and **After** strictly from the final code — never from the plan.
   - Keep each diagram readable (aim for at most 8–10 nodes with short labels; split complex flows into separate pairs). Every node and edge must carry `data-ref="path:line"`.
2. **Prepare an objective review input package in `scratch/`:**
   - Write the base diff (`git diff <base>` → `scratch/review-diff.patch`), `git diff --stat <base>` (`scratch/review-stat.txt`), `git status --porcelain` (`scratch/review-status.txt`, so new untracked files are never missed), and executed verification commands/outputs (`scratch/review-verification.txt`).
   - Do not include self-justifying prose defending the implementation.
3. **Run the independent `code-reviewer` subagent:**
   - Call `invoke_subagent` with `TypeName: "code-reviewer"`, `Role: "Independent Code Reviewer"`.
   - Model tiering:
     - Default: `Model: "Gemini Neon (High)"`
     - Escalate to `Model: "Gemini Neon (XHigh)"` when the change touches concurrency (`actor`, `async`/`await`, `Sendable`, task lifetimes), persistence/migrations, security/permissions/signing, or core architecture/state machines.
   - Pass only: the original requirements/plan, the base revision, the changed and new untracked file list, and the absolute paths to `scratch/review-diff.patch`, `scratch/review-stat.txt`, `scratch/review-status.txt`, `scratch/review-verification.txt`, and the `.svg` files.
4. **Handle review results:**
   - Do **not** edit source code for review findings; place them verbatim in section 3 as pending decisions (`결정 대기`) and wait for the developer.
   - Fix any diagram inaccuracy the reviewer caught, and badge each fixed diagram `리뷰 지적으로 수정`.
5. **Write the standalone HTML artifact and stop:**
   - Use `write_file` to create `brief.html` in the conversation's artifact directory (`<Artifact Directory Path>/brief.html`) with `ArtifactMetadata: { Summary: "...", UserFacing: true, RequestFeedback: false }`.
   - Do **not** embed with `<agent-embed>` (full briefs belong in the standalone artifact pane, not height-capped inline frames) and do **not** save `brief.html` or SVGs inside the repository.
   - Keep the final chat reply minimal: the conclusion, pending decisions, and the clickable `[brief.html](file://...)` link. Wait for developer feedback.

## Sections

0. **Header & 0. 결론** (first `<section>`):
   - Metadata strip: repo name, branch, base revision, date.
   - `<h1>` title.
   - Summary card (`.border-l-4`): one-line outcome, the reviewer's one-line verdict + status pill verbatim (`Approve` → `pill-ok`, `Approve with notes` → `pill-ok`/`pill-warn`, `Needs decision` → `pill-bad`), and a remaining-risk list.
1. **1. 의도 → 적용**:
   - Table with one row per requirement from the issue, plan, or user request: status (`적용` / `부분 적용` / `변경됨` / `미적용`) and landing location.
   - **기획에 없던 변경**: every change not explained by a requirement, with its reason (or `없음`).
   - **민감 영역 체크**: third-party dependencies, build/app settings (`Info.plist`, permissions, entitlements), persistence/migrations, and modified existing test expectations (`없음` if none).
   - **변경 범위**: verbatim `git diff --stat` output inside `<pre>`.
2. **2. Before / After 다이어그램**:
   - Legend for `추가됨`, `변경됨`, `제거됨`.
   - Stacked `<figure>` blocks (Before, then After) with inline `<svg class="dg">`, `data-ref="path:line"` on every node and edge, and the reviewer's diagram verdict under each figure.
   - Choose diagram type by what changed: call order/interactions → sequence; state transitions → state; type/module relations → structure; branches/steps → flow. If structure and behavior did not change, write `다이어그램 없음: <reason>`.
3. **3. 검증 / 리뷰**:
   - Verification table: commands run, status pill (`통과` / `실패` / `미실행`), concise output summary.
   - Reviewer line: `code-reviewer` + exact model used (`Gemini 4 Neon (High)` or `Gemini 4 Neon (XHigh)`) + finding counts.
   - One finding block per reviewer finding: verbatim finding inside `<blockquote>` styled by severity (`Blocking` → `finding-bad` + `pill-bad`, `Non-blocking` → `finding-warn` + `pill-warn`, `Question` → `finding-question` + `pill-changed`) plus `<span class="pill-warn">결정 대기</span>`, followed by 1–2 neutral sentences of agent opinion (citing `path:line` or test evidence when disagreeing).
4. **4. 사용자 체크리스트**:
   - Only what the agent could not verify (real devices, UX judgment, external services, real data, and pending review decisions).
   - Omit checks already confirmed on a real device before review (note briefly if helpful). Write `없음` if nothing remains.

## Styling & Antigravity Theme Contract

- Include the allowlisted Tailwind script in `<head>`:
  `<script src="https://www.gstatic.com/antigravity/web/dev/tailwindcss.min.js"></script>`
- Paste `assets/brief-style.css` into `<style>` in `<head>`; add no external resources or custom scripts.
- Use **only** Antigravity semantic CSS variables (`--background`, `--card`, `--card-border`, `--border`, `--foreground`, `--muted-foreground`, `--code-foreground`, `--primary`, `--success`, `--warning`, `--error`) so light and dark themes sync automatically. Never declare `:root` color fallbacks or `var(--vscode-*)`.
- SVG rules: use `.dg` classes (`box`, `box new`, `box changed`, `box removed`, `edge`, `edge hl`, `edge warn`, `edge back`, `head`, `head hl`, `head warn`, `sub`, `mono`); draw arrowheads as `<path>` (no `<marker>` or duplicate `id`s since multiple SVGs share one document); keep text at least `12px`; mark changed nodes/edges with both color and text labels.

This skill reports; it does not implement fixes, commit, or merge.
