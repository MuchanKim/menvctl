---
name: result-brief
description: Report completed code changes as a self-contained HTML page opened in the browser, with planned intent versus applied changes (including unplanned changes), before/after SVG diagrams checked by the reviewer, verification and review results, and a user checklist. Use when the user or project requests a result brief, work report or review handoff after implementation. Not for planning proposed work or performing code review itself.
---

# Result Brief

Show what was actually done, as one self-contained HTML file styled by `assets/brief.css`. The diagrams explain the change to the developer; they are the most important part. Use the user's language. Report only changes made and checks run; mark anything not run as `미실행`.

## Order

1. After implementation and before review, draw the diagrams (section 2) and save each as an `.svg` file in a temporary directory outside the repository, using the `dg` classes listed under Output. Keep each diagram readable (aim for at most 8–10 nodes with short labels; split complex flows into separate before/after pairs). These files are review inputs, not viewable on their own: their colors come from `brief.css` once inlined.
2. Record `git status --porcelain` before the review, then review with a model other than the implementer, without asking, in one read-only call covering code, requirements, test integrity, and diagrams (T3 Code `delegate_task`, otherwise `agy --mode plan --sandbox --model gemini-4-neon --effort xhigh --print-timeout 10m --add-dir <svg-dir> -p "<instructions>"`; omit `--add-dir` if no SVGs were drawn; headless agy refuses files outside the workspace, so `--add-dir` is required for the SVGs; a `delegate_task` reviewer whose file tool refuses that directory reads the SVGs with `cat`). The instructions forbid editing files, name the base revision, original requirements, and SVG files, and ask for a one-line verdict (`Approve` / `Approve with notes` / `Needs decision`), requirement/scope and test-integrity checks, severity-tagged findings (`[Blocking]` / `[Non-blocking]` / `[Question]`), and per-node/edge SVG verification against `data-ref`. After the call, check `git status --porcelain` again and flag any unexpected working-tree edit.
3. Do not change code for review findings; they go into the brief for the developer. Fix diagram errors the reviewer found, and mark each fixed diagram `리뷰 지적으로 수정`.
4. Write the brief, open it and stop. Wait for the developer's feedback before acting on any finding.

## Sections

0. **결론**: one line on the outcome, the reviewer's one-line verdict and status pill verbatim, plus remaining risks.
1. **의도 → 적용**: one row per item of the issue or planning document (linked); without one, use the user's request. Status `적용 / 부분 적용 / 미적용 / 변경됨` and where it landed. Then **기획에 없던 변경**: every change no item explains, with its reason, or `없음`. Then **변경 범위**: verbatim `git diff --stat` output against the base revision in `<pre>`, plus a compact **민감 영역 체크** noting any edits to dependencies, build/app settings, permissions/entitlements, or existing test expectations (`없음` if none).
2. **Before / After 다이어그램**: hand-drawn SVG files. Draw before from the base revision's code and after from the final code, never from the plan. Use the same layout in both and mark changed nodes and edges with color and a text label. Every node and edge carries `data-ref="path:line"`. Keep each diagram focused (at most ~8–10 nodes with short labels; split rather than crowd). Choose the form by what changed: call order or interaction between components → sequence; state transitions → state; type, module or dependency relations → structure; branches or processing steps → flow. If structure and behavior did not change, write `다이어그램 없음: <reason>`. Show the reviewer's verdict under each diagram.
3. **검증 / 리뷰**: commands run and their results, then the reviewer (model) and its findings verbatim, each carrying its severity pill (`Blocking` → `.pill.bad`, `Non-blocking` → `.pill.warn`, `Question` → `.pill.changed`) and `결정 대기`. Add the agent's `.opinion` as 1–2 neutral sentences on trade-offs; whenever disagreeing with a finding, cite concrete `path:line` or test evidence.
4. **사용자 체크리스트**: only what the agent could not verify, such as real devices, UX judgment, external services or real data. For UI changes, list the specific screens and states to inspect visually. Do not repeat checks that already passed, including what the developer confirmed on a real device before the review. `없음` if nothing remains.

## Output

Write `brief.html` in the same temporary directory as the SVGs. Start with `<!doctype html>`, `<html lang>`, `<meta charset="utf-8">` and `<meta name="viewport" content="width=device-width,initial-scale=1">`. Copy `assets/brief.css` verbatim into one `<style>` in `<head>`; add no other CSS, scripts or external resources. Inside `<main>`, one `<section>` per section in order; the header and section 0 share the first `<section>`, which starts with the `<h1>` and has no `<h2>`, and every later `<section>` starts with an `<h2>`. Inline each SVG (not an `<img>`) so it follows the light and dark theme.

| Section | Markup |
|---|---|
| Header, 0 | one `<section>`, no `<h2>`: `<h1>` title, `.meta` with `<span>`s (repo, branch, base revision, date), `.bluf` with `.line`, `.review-verdict` (`.pill` + reviewer one-line verdict), and a risk list |
| 1, 3, 4 | `<table>` inside `.table-wrap`; statuses as `.pill` `ok`, `warn`, `bad`, `changed` or `skip`; numbers in `td.num`; command output and `git diff --stat` in `<pre>` |
| 2 | `.compare` holding a before and an after `<figure>`, each with an `<h3>`, `<div class="scroll"><svg class="dg">`, and a `.verdict` with the reviewer's result; one `.legend` of `<span class="new">`, `changed` or `removed` |
| 3 findings | one `.finding` each: the finding verbatim in a `<blockquote>` with its severity `.pill` (`bad` / `warn` / `changed`) and `<span class="pill warn">결정 대기</span>`, then `.opinion` for the agent's neutral trade-off note |

SVG classes: `.box` with `new`, `changed` or `removed`; `.edge` with `hl` or `back`; `.life` for sequence lifelines; `.head` (`hl`) for arrowheads, drawn as `<path>` (no `<marker>` or other `id`s, since both SVGs share one page); `text` with `sub` or `mono`. Changed nodes and edges still carry a text label, not only color.

Open the brief in the browser with `open <path>`, in T3 Code too. The chat reply is the conclusion, the decisions waiting for the developer, and the brief's absolute path; nothing else. Do not save the brief or the SVGs in the repository. Planning-stage diagrams are drawn only when the developer asks for them.

This skill reports; it does not implement fixes, commit or merge.
